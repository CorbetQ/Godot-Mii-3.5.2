package fr.corbetq.plaza;

import android.media.AudioFormat;
import android.media.MediaCodec;
import android.media.MediaFormat;

import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.ShortBuffer;

/** A single Vorbis decoder. Reuse across wraps. Called only on its stem worker. */
final class HomeDecoder implements AutoCloseable {
    interface Sink {
        /** Blocks when the ring is full. Return false to cancel the worker. */
        boolean write(ShortBuffer stereo, int frames);
    }

    private final MediaCodec codec;
    private static final int RATE = 48000;

    HomeDecoder(MediaFormat format) throws IOException {
        validate(format);
        codec = MediaCodec.createDecoderByType(MediaFormat.MIMETYPE_AUDIO_VORBIS);
        try {
            codec.configure(format, null, null, 0);
            codec.start();
        } catch (RuntimeException e) {
            codec.release();
            throw e;
        }
    }

    private static void validate(MediaFormat f) throws IOException {
        if (f.getInteger(MediaFormat.KEY_SAMPLE_RATE) != RATE ||
                f.getInteger(MediaFormat.KEY_CHANNEL_COUNT) != 2 ||
                (f.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                        f.getInteger(MediaFormat.KEY_PCM_ENCODING) != AudioFormat.ENCODING_PCM_16BIT))
            throw new IOException("Chassé-croisé requires stereo PCM16 at 48 kHz");
    }

    /** Decode [start, PERIOD), never invent padding samples. The next cycle
     * is prefetched into the same ring before playback reaches the boundary. */
    void decode(InputStream stream, int start, Sink sink) throws IOException {
        HomePackets packets = new HomePackets(stream, start);
        int frame = packets.firstFrame;
        int packet = 0;
        MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
        boolean eos = false;
        while (frame < HomeMix.PERIOD) {
            if (!eos) {
                int i = codec.dequeueInputBuffer(1000);
                if (i >= 0) {
                    int n = packets.next(codec.getInputBuffer(i));
                    eos = n < 0;
                    // Monotonic buffer labels only. The sample clock is the
                    // granule plus the actual decoded frames, never a PTS.
                    codec.queueInputBuffer(i, 0, Math.max(0, n), packet++ * 10000L,
                            eos ? MediaCodec.BUFFER_FLAG_END_OF_STREAM : 0);
                }
            }
            int i = codec.dequeueOutputBuffer(info, 2000);
            if (i == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) validate(codec.getOutputFormat());
            if (i < 0) continue;
            try {
                if (info.size > 0) {
                    ByteBuffer buf = codec.getOutputBuffer(i).order(ByteOrder.nativeOrder());
                    buf.position(info.offset);
                    buf.limit(info.offset + info.size);
                    int n = info.size / 4;
                    if ((info.size & 3) != 0 || n > 8192)
                        throw new IOException("Invalid Vorbis output size " + info.size);
                    int skip = Math.min(n, Math.max(0, start - frame));
                    int count = Math.min(n, HomeMix.PERIOD - frame) - skip;
                    if (count > 0) {
                        ShortBuffer pcm = buf.asShortBuffer();
                        pcm.position(2 * skip);
                        if (!sink.write(pcm, count)) return;
                    }
                    frame += n;
                }
            } finally {
                codec.releaseOutputBuffer(i, false);
            }
            if ((info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0 && frame < HomeMix.PERIOD)
                throw new IOException("Vorbis ended at " + frame + " of " + HomeMix.PERIOD + " frames");
        }
        codec.flush();
    }

    @Override public void close() { codec.release(); }
}
