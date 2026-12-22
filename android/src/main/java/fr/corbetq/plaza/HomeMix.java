package fr.corbetq.plaza;

/** One sample clock for Chassé-croisé. Android and the offline listening
 * reel use this same mixer. No Android API, timer or allocation per block. */
public final class HomeMix {
    public static final int BEAT = 25_000;
    public static final int PERIOD = 48 * 4 * BEAT;
    private static final int EIGHTH = BEAT / 2;

    private long cursor;
    private int wait, elapsed, length;
    private float from, gain, target;

    /** Set the orchestration before the first sample, even on a deep link. */
    public HomeMix(boolean reduced) {
        gain = from = target = reduced ? 0f : 1f;
    }

    /** Unwrapped position of the next stereo frame. */
    public long frame() { return cursor; }
    public float gain() { return gain; }
    public boolean reduced() { return target == 0; }

    /** Replace a pending ramp, retaining its current value on reversal. */
    public void target(boolean reduced) {
        if (reduced() == reduced) return;
        target = reduced ? 0f : 1f;
        from = gain;
        length = gain == target ? 0 : reduced ? BEAT : BEAT + EIGHTH;
        elapsed = 0;
        // Hold only a fully muted solo. A reversal in motion reacts immediately.
        wait = !reduced && gain == 0 ? (int)((EIGHTH - cursor % EIGHTH) % EIGHTH) : 0;
    }

    private float next() {
        float value = gain;
        if (wait != 0) {
            --wait;
        } else if (elapsed < length) {
            if (++elapsed == length) gain = target;
            else {
                float t = (float) elapsed / length;
                gain = from + (target - from) * t * t * (3 - 2 * t);
            }
        }
        return value;
    }

    /** Inputs and output are interleaved stereo in signed PCM16 units. The
     * HD base already contains B + P + H, with no cross-bus effects.
     * Only the four-channel arrangements supply an additional pad. That pad
     * borrows the solo lane, so they never sound together during a switch. */
    public void mix(float[] base, float[] theme, float[] pad, short[] out, float volume) {
        if ((out.length & 1) != 0 || base.length != out.length || theme.length != out.length
                || (pad != null && pad.length != out.length) || !(volume >= 0 && volume <= 1))
            throw new IllegalArgumentException("Invalid stereo block or volume");
        for (int i = 0; i < out.length; i += 2) {
            float g = next(), left = base[i], right = base[i+1];
            if (pad != null) {
                g = 2 * g - 1;
                if (g < 0) {
                    left -= pad[i] * g;
                    right -= pad[i+1] * g;
                }
            }
            if (g > 0) {
                left += theme[i] * g;
                right += theme[i+1] * g;
            }
            out[i] = pcm(left * volume);
            out[i+1] = pcm(right * volume);
        }
        cursor += out.length / 2;
    }

    private static short pcm(float sample) {
        return (short) Math.max(-32768, Math.min(32767, Math.round(sample)));
    }
}
