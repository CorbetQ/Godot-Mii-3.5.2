package fr.corbetq.plaza;

import android.media.MediaExtractor;
import android.media.MediaFormat;
import android.os.Process;
import android.os.SystemClock;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.ShortBuffer;

/** Exercise the production decoder in app_process on a disposable Android
 * emulator. The first output is saved for comparison to the masters. Next
 * read through a loop boundary and compare a random-access tail on device. */
public final class AndroidProbe implements HomeDecoder.Sink {
    private static final int TAIL = 62667;
    private static final int FIRST = 9600;
    private static final int FRAMES = HomeMix.PERIOD;
    private int pos, stop;
    private long first;
    private FileOutputStream file;
    private final ByteBuffer scratch = ByteBuffer.allocate(8192*4).order(ByteOrder.LITTLE_ENDIAN);
    private final byte[] head = new byte[FIRST*4], tail = new byte[TAIL*4];

    @Override public boolean write(ShortBuffer stereo, int count) {
        if (first < 0) first = SystemClock.elapsedRealtime();
        count = Math.min(stop-pos, count);
        stereo.limit(stereo.position()+count*2);
        scratch.asShortBuffer().put(stereo);
        if (file != null) {
            try { file.write(scratch.array(), 0, count*4); }
            catch (IOException e) { throw new RuntimeException(e); }
            if (pos < FIRST) System.arraycopy(scratch.array(), 0, head, pos*4, Math.min(FIRST-pos,count)*4);
            int next = Math.max(pos,FRAMES-TAIL);
            if (next < pos+count)
                System.arraycopy(scratch.array(), (next-pos)*4, tail, (next-FRAMES+TAIL)*4, (pos+count-next)*4);
        } else {
            byte[] expected = stop == FIRST ? head : tail;
            int dest = stop == FIRST ? pos : pos-FRAMES+TAIL;
            for (int i=0; i<count*4; ++i) {
                if (scratch.array()[i] != expected[dest*4+i])
                    throw new AssertionError("Different PCM at frame " + (pos+i/4));
            }
        }
        pos += count;
        return pos != stop || stop == FRAMES;
    }

    private void run(String name, boolean edgesOnly) throws Exception {
        long start = SystemClock.elapsedRealtime();
        long cpu = Process.getElapsedCpuTime();
        first = -1;
        MediaExtractor extractor = new MediaExtractor();
        MediaFormat format;
        try {
            extractor.setDataSource(name);
            format = extractor.getTrackFormat(0);
        } finally { extractor.release(); }
        try (HomeDecoder decoder = new HomeDecoder(format)) {
            pos=edgesOnly ? FRAMES-TAIL : 0;
            stop=FRAMES;
            try (FileInputStream src = new FileInputStream(name);
                 FileOutputStream dst = new FileOutputStream(name + ".pcm")) {
                file = dst;
                decoder.decode(src, pos, this);
                if (pos != FRAMES) throw new AssertionError(pos);
                // Slow software emulators can capture the exact seek and
                // wrap windows for an independent comparison with FFmpeg.
                if (edgesOnly) {
                    pos = 0;
                    stop = TAIL;
                    try (FileInputStream next = new FileInputStream(name)) {
                        decoder.decode(next, pos, this);
                        if (pos != TAIL) throw new AssertionError(pos);
                    }
                    System.out.println("SEEK_WRAP_CAPTURED last=" + TAIL + " first=" + TAIL
                            + " first_ms=" + (first-start)
                            + " total_ms=" + (SystemClock.elapsedRealtime()-start)
                            + " client_cpu_ms=" + (Process.getElapsedCpuTime()-cpu));
                    return;
                }
            }
            System.out.println(name + " frames=" + pos + " first_ms=" + (first-start)
                    + " total_ms=" + (SystemClock.elapsedRealtime()-start)
                    + " client_cpu_ms=" + (Process.getElapsedCpuTime()-cpu));
            file=null;
            pos=FRAMES-TAIL;
            try (FileInputStream src = new FileInputStream(name)) {
                decoder.decode(src,pos,this);
                if (pos != FRAMES) throw new AssertionError(pos);
            }
            pos=0;
            stop=FIRST;
            try (FileInputStream src = new FileInputStream(name)) {
                decoder.decode(src,pos,this);
                if (pos != FIRST) throw new AssertionError(pos);
            }
            System.out.println("SEEK_WRAP_OK last=" + TAIL + " first=" + FIRST);
        }
    }

    public static void main(String[] args) throws Exception {
        boolean edgesOnly = "--edges".equals(args[0]);
        for (int i = edgesOnly ? 1 : 0; i < args.length; i++) new AndroidProbe().run(args[i], edgesOnly);
        System.out.flush();
        System.exit(0);
    }
}
