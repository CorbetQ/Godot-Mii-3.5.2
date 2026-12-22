package fr.corbetq.plaza;

import java.io.BufferedOutputStream;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.ShortBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.zip.CRC32;

/** Offline transport harness. Uses the exact production mixer, including its
 * gain ramp, sample clock and rounding rule. No simulated crossfade here. */
public final class HomeReview {
    private static final int RATE = 48000, PERIOD = HomeMix.PERIOD, BLOCK = RATE / 100;

    private static ShortBuffer read(String name) throws Exception {
        byte[] raw = Files.readAllBytes(Path.of(name));
        if (raw.length != PERIOD * 4) throw new AssertionError(name);
        return ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
    }

    private static boolean target(int tick, int loop) {
        // Accueil 0, Bibliothèque 12, Réglages 18, Graphismes 32,
        // Bibliothèque 38, Accueil 45. Repeated state notifications are intentional.
        if (tick >= 1800 && tick < 3800) return true;
        if (tick >= 5500 && tick < 5660) return ((tick - 5500) / 8) % 2 == 0;
        return tick >= 9985 || (loop != 0 && tick < 100);
    }

    public static void main(String[] args) throws Exception {
        ShortBuffer base = read(args[0]), colour = read(args[1]);
        Path dir = Path.of(args[2]);
        HomeMix mix = new HomeMix(false);
        float[] b = new float[BLOCK * 2], m = new float[BLOCK * 2];
        short[] out = new short[b.length];
        ByteBuffer bytes = ByteBuffer.allocate(BLOCK * 4).order(ByteOrder.LITTLE_ENDIAN);
        ShortBuffer pcm = bytes.asShortBuffer();
        long expected = -1, silentFrames = 0;
        long[] cost = new long[9 * PERIOD / BLOCK];
        try (OutputStream demo = new BufferedOutputStream(Files.newOutputStream(dir.resolve("demo.pcm")));
             OutputStream wrap = new BufferedOutputStream(Files.newOutputStream(dir.resolve("wrap.pcm")))) {
            for (int loop = 0; loop <= 10; ++loop) {
                CRC32 checksum = new CRC32();
                for (int tick = 0; tick < (loop < 10 ? PERIOD / BLOCK : 100); ++tick) {
                    int frame = tick * BLOCK;
                    if (mix.frame() != (long) loop * PERIOD + frame) throw new AssertionError("cursor");
                    for (int i = 0; i < b.length; ++i) {
                        b[i] = base.get(2*frame+i);
                        m[i] = colour.get(2*frame+i);
                    }
                    mix.target(target(tick,loop));
                    float before = mix.gain();
                    long start = System.nanoTime();
                    mix.mix(b, m, null, out, 1f);
                    if (loop > 0 && loop < 10)
                        cost[(loop-1) * (PERIOD/BLOCK) + tick] = System.nanoTime()-start;
                    if (before == mix.gain() && (before == 0 || before == 1)) {
                        if (before == 0) silentFrames += BLOCK;
                        for (int i = 0; i < b.length; ++i)
                            if (out[i] != b[i] + before*m[i]) throw new AssertionError("residual or clip");
                    }
                    if ((tick == 1900 || tick == 3799 || (loop > 0 && tick == 50)) && mix.gain() != 0)
                        throw new AssertionError("theme leak");
                    if ((tick == 1799 || tick == 4000 || tick == 5800) && mix.gain() != 1)
                        throw new AssertionError("late return");
                    pcm.clear();
                    pcm.put(out);
                    checksum.update(bytes.array());
                    if (loop == 0 && tick < 5000) demo.write(bytes.array());
                    if ((loop == 0 && tick >= 9500) || (loop == 1 && tick < 500)) wrap.write(bytes.array());
                }
                if (loop == 1) expected = checksum.getValue();
                if (loop > 1 && loop < 10 && checksum.getValue() != expected)
                    throw new AssertionError("loop "+loop);
            }
        }
        if (mix.frame() != PERIOD*10L+RATE) throw new AssertionError("drift");
        Arrays.sort(cost);
        System.out.println("JVM mix only p99_ns="+cost[cost.length*99/100]);
        System.out.println("frames="+mix.frame()+" muted_frames="+silentFrames+" cycle_crc32="+expected);
    }
}
