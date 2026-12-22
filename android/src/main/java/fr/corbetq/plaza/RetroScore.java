package fr.corbetq.plaza;

import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;

/** A single console's note schedules. No Android dependency, no decoding during mix(). */
final class RetroScore {
    static final int HOME = 4;
    static final int SAVE_F = 5;
    static final int SAVE_AB = 6;
    static final int GAME = 20;
    private static final int BLOCK = 480;
    private final Part[] parts = new Part[24];
    final int voices;

    private static void require(boolean valid) throws IOException {
        if (!valid) throw new IOException("Invalid Mii Plaza retro score");
    }

    private static final class Wave {
        final short[] pcm;
        final boolean looping;

        Wave(DataInputStream in) throws IOException {
            int length = in.readInt();
            looping = in.readBoolean();
            require(looping ? length == 128 : length >= 2 && length < 96000);
            byte[] data = new byte[length * 2];
            in.readFully(data);
            pcm = new short[length + 1];
            ByteBuffer.wrap(data).asShortBuffer().get(pcm, 0, length);
            pcm[length] = looping ? pcm[0] : 0;
        }
    }

    private static final class Note {
        final int start, end, step, lane;
        final Wave wave;
        final float left, right, decay;
        final int release;

        Note(DataInputStream in, Wave[] waves, int period, int voices) throws IOException {
            start = in.readInt();
            end = in.readInt();
            step = in.readInt();
            int id = in.readUnsignedByte();
            lane = in.readUnsignedByte();
            left = in.readFloat();
            right = in.readFloat();
            decay = in.readFloat();
            require(start >= 0 && end > start && end <= period && end - start <= 192000);
            require(id < waves.length && lane < voices && step > 0 && step < 32768);
            require(left >= 0 && left <= 2 && right >= 0 && right <= 2 && decay >= 0 && decay <= 16);
            wave = waves[id];
            require(wave.looping || ((long)(end-start)*step >> 12) < wave.pcm.length - 1);
            release = Math.min((end - start)/3, wave.looping ? 360 : 900);
        }

        void mix(float[] out, int index, int cursor, int frames, float volume, float delta) {
            int skip = Math.max(start - cursor, 0);
            int age = cursor + skip - start;
            int count = Math.min(end - cursor, frames) - skip;
            int phase = step * age;
            float gain = volume + delta * skip;
            int pos = 2 * (index + skip);
            int duration = end - start;
            short[] waveData = wave.pcm;
            int mask = wave.looping ? 127 : -1;
            float slope = 1f / Math.max(1, release);
            for (int i = 0; i < count; i++, age++, phase += step, gain += delta) {
                int sample = (phase >>> 12) & mask;
                float alpha = (phase & 4095) * (1f/4096f);
                float value = waveData[sample] + alpha * (waveData[sample+1] - waveData[sample]);
                float env = Math.min(1f, Math.min(age * (1f/96f), (duration-age) * slope));
                // Clocked four-bit volume for handheld and 8-bit channels.
                if (wave.looping) {
                    int level = (int)(15f / (1f + decay * (age/800) * (1f/60f)) + .5f);
                    env *= level * (1f/15f);
                }
                float x = value * gain * env;
                out[pos++] += x * left;
                out[pos++] += x * right;
            }
        }
    }

    static final class Part {
        final int period;
        final int lanes;
        private final Note[] notes;
        private final int longest;

        Part(DataInputStream in, Wave[] waves, int voices) throws IOException {
            period = in.readInt();
            int size = in.readUnsignedShort();
            require(period > 0 && period <= 48000*90 && size > 0 && size <= 2500);
            notes = new Note[size];
            int[] stops = new int[voices];
            int max = 0, mask = 0;
            for (int i = 0; i < size; i++) {
                Note n = new Note(in, waves, period, voices);
                require(stops[n.lane] <= n.start && (i == 0 || notes[i-1].start <= n.start));
                stops[n.lane] = n.end;
                notes[i] = n;
                mask |= 1 << n.lane;
                max = Math.max(max, n.end - n.start);
            }
            longest = max;
            lanes = mask;
        }

        /** Stateless for immediate phase-aligned seeks when changing tempo or editor layer. */
        void mix(float[] stereo, long frame, float from, float to) {
            int total = stereo.length/2;
            float delta = (to-from)/total;
            for (int index = 0; index < total;) {
                int cursor = (int)((frame+index)%period);
                int frames = Math.min(total-index, period-cursor);
                int lo = 0, hi = notes.length;
                while (lo < hi) {
                    int mid = (lo + hi) >>> 1;
                    if (notes[mid].start <= cursor-longest) lo = mid + 1;
                    else hi = mid;
                }
                for (int i = lo; i < notes.length && notes[i].start < cursor+frames; i++) {
                    if (notes[i].end > cursor)
                        notes[i].mix(stereo, index, cursor, frames, from + delta*index, delta);
                }
                index += frames;
            }
        }
    }

    RetroScore(InputStream src) throws IOException {
        try (DataInputStream in = new DataInputStream(new BufferedInputStream(src))) {
            require(in.readInt() == 0x4d525031); // MRP1
            voices = in.readUnsignedByte();
            int count = in.readUnsignedByte();
            Wave[] waves = new Wave[in.readUnsignedByte()];
            require(voices >= 4 && voices <= 12 && count == 21 && waves.length <= 32);
            for (int i = 0; i < waves.length; i++) waves[i] = new Wave(in);
            for (int i = 0; i < count; i++) {
                int id = in.readUnsignedByte();
                require((id <= 6 || (id >= 10 && id <= 23)) && parts[id] == null);
                parts[id] = new Part(in, waves, voices);
                int period = id <= 2 ? 2880000 : id == 3 ? 3840000 : id == HOME ? 284160 :
                        id <= SAVE_AB ? 133440 : id < GAME ? 4189091 : 12000;
                require(parts[id].period == period);
            }
            require(in.read() == -1);
        }
    }

    Part part(int id) { return parts[id]; }

    /** Short sounds are uploaded once to a static AudioTrack. The home loop sleeps on playback. */
    short[] clip(int id) {
        Part part = parts[id];
        short[] pcm = new short[part.period * 2];
        float[] scratch = new float[BLOCK * 2];
        for (int i = 0; i < part.period; i += BLOCK) {
            java.util.Arrays.fill(scratch, 0);
            part.mix(scratch, i, 1, 1);
            int count = Math.min(scratch.length, pcm.length-2*i);
            for (int k = 0; k < count; k++)
                pcm[i*2+k] = (short)Math.min(32767, Math.max(-32768, Math.round(scratch[k])));
        }
        return pcm;
    }
}
