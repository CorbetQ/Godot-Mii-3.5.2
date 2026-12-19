// Standalone Android diagnostic. No APK, permissions, microphone or network.
import android.media.MediaCodec;
import android.media.MediaExtractor;
import android.media.MediaFormat;
import android.os.Process;
import android.os.SystemClock;
import java.io.FileOutputStream;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;

public class CodecProbe {
    public static void main(String[] args) throws Exception {
        for (String file : args) {
            MediaExtractor src = new MediaExtractor();
            src.setDataSource(file);
            MediaFormat fmt = src.getTrackFormat(0);
            src.selectTrack(0);
            MediaCodec codec = MediaCodec.createDecoderByType(fmt.getString(MediaFormat.KEY_MIME));
            codec.configure(fmt, null, null, 0);
            long start = SystemClock.elapsedRealtime();
            long cpu = Process.getElapsedCpuTime(), first = -1, size = 0;
            codec.start();
            MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
            boolean eof = false;
            try (FileChannel out = new FileOutputStream(file + ".pcm").getChannel()) {
                while (true) {
                    if (!eof) {
                        int i = codec.dequeueInputBuffer(1000);
                        if (i >= 0) {
                            ByteBuffer buf = codec.getInputBuffer(i);
                            int length = src.readSampleData(buf, 0);
                            eof = length < 0;
                            codec.queueInputBuffer(i, 0, Math.max(0, length), eof ? 0 : src.getSampleTime(),
                                eof ? MediaCodec.BUFFER_FLAG_END_OF_STREAM : 0);
                            if (!eof) src.advance();
                        }
                    }
                    int i = codec.dequeueOutputBuffer(info, 2000);
                    if (i < 0) continue;
                    if (info.size > 0) {
                        if (first < 0) first = SystemClock.elapsedRealtime() - start;
                        ByteBuffer buf = codec.getOutputBuffer(i);
                        buf.position(info.offset);
                        buf.limit(info.offset + info.size);
                        while (buf.hasRemaining()) size += out.write(buf);
                    }
                    codec.releaseOutputBuffer(i, false);
                    if ((info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0 || size >= 4L * 48000 * 4) break;
                }
                System.out.println(file + " " + codec.getName() + " frames " + size/4 +
                    " first_ms " + first + " total_ms " + (SystemClock.elapsedRealtime()-start) +
                    " client_cpu_ms " + (Process.getElapsedCpuTime()-cpu) + " " + codec.getOutputFormat());
            } finally {
                codec.stop();
                codec.release();
                src.release();
            }
        }

        // app_process has no Activity. End the diagnostic after explicitly
        // releasing the codecs, before native service singleton destruction.
        System.out.flush();
        System.exit(0);
    }
}
