package fr.corbetq.plaza;

import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Arrays;

/**
 * Le Bal des voisins. One score, one set of pre-rendered wind samples and one
 * continuous room. Called on the score worker, never from the render thread.
 * The desktop bounce uses this very class, including the population scheduler.
 */
public final class PlazaDance {
    public static final int RATE = 48000, BEAT = 24000, BAR = 4*BEAT, PERIOD = BAR*48;
    private static final int MORPH = 36000, SETTLE = 16800, PARTS = 7, VERSIONS = 10;
    private static final long NEVER = Long.MAX_VALUE;
    private final int[] thresholds = new int[8];
    private final float[] levels = new float[VERSIONS];
    private final Note[] events;
    private final Note[] ringing = new Note[64];
    private final Room room;
    private final float[] left = new float[480], right = new float[480], send = new float[480];
    private int count = -1, current = -1, pending = -1, source, target, attack, live, heard;
    private long position, deadline = NEVER, first = NEVER, ramp = -MORPH;
    private int solo = -1;
    private int peakVoices;
    private long sampleBytes;

    private static final class Note {
        final short[] sound;
        final int start, end, release, off, mask, instrument;
        final float l, r, wet;
        final double step;
        Note(DataInputStream d, short[][] samples) throws IOException {
            start = d.readInt();
            off = start + d.readInt();
            release = d.readInt();
            end = off + release;
            mask = d.readUnsignedShort();
            instrument = d.readUnsignedByte();
            int id = d.readUnsignedByte();
            step = d.readDouble();
            l = d.readFloat(); r = d.readFloat(); wet = d.readFloat();
            if (start < 0 || start >= PERIOD || off <= start || release <= 0 ||
                    end <= off || end > PERIOD+BAR || (mask & ~1023)!=0 || mask == 0 ||
                    instrument >= PARTS || id >= samples.length || !(step > 0 && step < 2) ||
                    !(Math.abs(l)+Math.abs(r)+Math.abs(wet)<8)) throw new IOException("Invalid Bal note");
            sound = samples[id];
            if ((end-start)*step+1 >= sound.length) throw new IOException("Short Bal sample");
        }
    }

    /** BAL1, big endian. Headers, roots and the union of notes are built in tools/audio/bal. */
    public PlazaDance(InputStream stream, int initialPopulation) throws IOException {
        try (DataInputStream d = new DataInputStream(new BufferedInputStream(stream, 32768))) {
            if (d.readInt() != 0x42414c31 || d.readInt() != PERIOD) throw new IOException("Not BAL1");
            for (int i=0;i<8;i++) {
                thresholds[i] = d.readUnsignedShort();
                if (i==0 ? thresholds[i]!=0 : thresholds[i]<=thresholds[i-1])
                    throw new IOException("Invalid Bal threshold");
            }
            for (int i=0;i<VERSIONS;i++) {
                levels[i] = d.readFloat();
                if (!(levels[i]>0 && levels[i]<=4)) throw new IOException("Invalid Bal level");
            }
            float seconds = d.readFloat();
            if (!(seconds>=.5f && seconds<=2f)) throw new IOException("Invalid Bal room");
            room = new Room(seconds);
            int n = d.readInt(), notes = d.readInt();
            if (n<1 || n>256 || notes<1 || notes>16384) throw new IOException("Invalid Bal sizes");
            short[][] samples = new short[n][];
            byte[] buf = new byte[16384];
            for (int i=0;i<n;i++) {
                int size = d.readInt();
                if (size<2 || size>120000 || (sampleBytes+=size*2L)>16000000)
                    throw new IOException("Invalid Bal sample");
                short[] pcm = samples[i] = new short[size];
                for (int k=0;k<size;) {
                    int take = Math.min(buf.length/2, size-k);
                    d.readFully(buf,0,take*2);
                    for (int j=0;j<take;j++)
                        pcm[k++] = (short)(buf[2*j]<<8 | (buf[2*j+1]&255));
                }
            }
            events = new Note[notes];
            for (int i=0;i<notes;i++) {
                events[i] = new Note(d,samples);
                if (i>0 && events[i].start < events[i-1].start) throw new IOException("Unsorted Bal score");
            }
            if (d.read()!=-1) throw new IOException("Trailing Bal data");
        }
        setPopulation(initialPopulation);
    }

    public long frame() { return position; }
    public int tier() { return current; }
    public int requested() { return pending; }
    public int voices() { return heard; }
    public int version() { return target; }
    public long sampleBytes() { return sampleBytes; }
    public int peakVoices() { return peakVoices; }
    public long switchFrame() { return deadline; }
    public int tierFor(int population) {
        for (int i=thresholds.length-1;i>=0;i--) if (population>=thresholds[i]) return i;
        return -1;
    }
    private int edition(int tier) {
        return tier<6 ? tier : 6+(tier-6)*2+(int)((position/PERIOD)&1);
    }
    /** A negative size denotes a catalogue still loading. Never stage an empty square for it. */
    public void setPopulation(int population) {
        if (population<0 || population==count) return;
        count = population;
        pending = tierFor(population);
        if (current<0) {
            current = pending;
            source = target = edition(current);
        }
        if (pending==current) {
            first = deadline = NEVER;
            return;
        }
        if (first==NEVER) first = position;
        long ready = Math.min(first+RATE, position+SETTLE);
        int quantum = current==0 && pending==1 ? BAR : 2*BAR;
        // A burst may outlive its one-second deadline. Keep the latest target,
        // never delay it into a later group just because updates keep coming.
        deadline = (Math.max(ready,position)+quantum-1)/quantum*quantum;
    }

    /** Used by the offline stem printer, not a preference. */
    void isolate(int instrument) { solo = instrument; }

    private void boundary(int barFrame) {
        if (position==deadline) {
            current = pending;
            first = deadline = NEVER;
        }
        if (barFrame==0) attack=0;
        int next=edition(current);
        if (next!=target) {
            // The shortest quantisation is a bar, longer than the entire ramp.
            // While it runs, incoming events replace only the next destination.
            source=target;
            target=next;
            ramp=position;
        }
    }
    private static float smooth(float t) {
        return t>=1?1:t*t*(3-2*t);
    }

    /** Exactly one output path. A common note has one oscillator and one reverb send. */
    public void render(short[] stereo, float gain) {
        mix(stereo,null,stereo.length/2,gain);
    }
    void renderMaster(float[] stereo, int frames) { mix(null,stereo,frames,1); }
    private void mix(short[] pcm, float[] master, int frames, float volume) {
        if (current<0) {
            if (master==null) Arrays.fill(pcm,(short)0); else Arrays.fill(master,0);
            return;
        }
        int out=0;
        heard=0;
        while (frames>0) {
            int tick=(int)(position%PERIOD);
            if (tick%BAR==0) boundary(tick);
            int size=Math.min(Math.min(frames,left.length),BAR-tick%BAR);
            Arrays.fill(left,0,size,0);
            Arrays.fill(right,0,size,0);
            Arrays.fill(send,0,size,0);
            while (attack<events.length && events[attack].start < tick+size) {
                Note e=events[attack++];
                if (solo<0 || solo==e.instrument) ringing[live++]=e;
            }
            peakVoices=Math.max(peakVoices,live);
            float a=smooth((position-ramp)/(float)MORPH);
            float b=smooth((position+size-ramp)/(float)MORPH);
            for (int j=0;j<live;) {
                Note e=ringing[j];
                int local=tick>=e.start-size+1 ? tick : tick+PERIOD;
                int start=Math.max(0,e.start-local), end=Math.min(size,e.end-local);
                float from=(e.mask & (1<<source))==0 ? 0 : levels[source];
                float to=(e.mask & (1<<target))==0 ? 0 : levels[target];
                if (to!=0 || (a<1 && from!=0)) {
                    heard|=1<<e.instrument;
                    float g=from+(to-from)*a, delta=(to-from)*(b-a)/size;
                    for (int k=start;k<end;k++) {
                        int t=local+k;
                        double index=(t-e.start)*e.step;
                        int i=(int)index;
                        float x=e.sound[i]+(e.sound[i+1]-e.sound[i])*(float)(index-i);
                        float env=t<e.off?1:smooth((e.end-t)/(float)e.release);
                        x*=env*(g+k*delta)*(1f/32768);
                        left[k]+=x*e.l;
                        right[k]+=x*e.r;
                        send[k]+=x*e.wet;
                    }
                }
                if (e.end<=local+size) ringing[j]=ringing[--live];
                else j++;
            }
            for (int k=0;k<size;k++) {
                room.process(send[k]);
                float l=(left[k]+room.left)*volume, r=(right[k]+room.right)*volume;
                if (master!=null) {
                    master[out++]=l; master[out++]=r;
                } else {
                    pcm[out++]=quantize(l); pcm[out++]=quantize(r);
                }
            }
            position+=size;
            frames-=size;
        }
    }
    private static short quantize(float value) {
        return (short)Math.max(-32768,Math.min(32767,Math.round(value*32768)));
    }

    /** Small damped orthogonal feedback network. All voices share one room.
     * Each delay decays by 60 dB after the same time. No per-block allocations. */
    private static final class Room {
        private final float[][] lines={new float[1423],new float[1723],new float[1951],new float[2161]};
        private final float[] decay=new float[4], lp=new float[4];
        private final int[] head=new int[4];
        float left,right,dc;
        Room(float seconds) {
            for(int i=0;i<4;i++) decay[i]=(float)Math.pow(.001,lines[i].length/(RATE*seconds));
        }
        private void write(int i,float v) {
            int cursor=head[i];
            lines[i][cursor]=v;
            head[i]=cursor+1==lines[i].length?0:cursor+1;
        }
        void process(float x) {
            dc+=.021f*(x-dc);
            float in=(x-dc)*.5f;
            for(int i=0;i<4;i++) {
                float v=lp[i]+.58f*(lines[i][head[i]]-lp[i]);
                lp[i]=Math.abs(v)<1e-14f?0:v;
            }
            float a=lp[0], b=lp[1], c=lp[2], d=lp[3];
            left=a+.65f*c-.4f*b;
            right=b+.65f*d-.4f*c;
            write(0,in+decay[0]*.5f*(a+b+c+d));
            write(1,in+decay[1]*.5f*(a-b+c-d));
            write(2,in+decay[2]*.5f*(a+b-c-d));
            write(3,in+decay[3]*.5f*(a-b-c+d));
        }
    }
}
