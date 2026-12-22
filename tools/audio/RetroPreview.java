package fr.corbetq.plaza;

import java.io.*;
import java.util.Arrays;

/** Exercise the Android player directly on a host JVM. Writes stereo 48 kHz signed 16-bit. */
public final class RetroPreview {
    private static final int FRAMES = 480, RATE = 48_000;
    private static final int PREVIEW = 6 * RATE, COMPARISON = 16 * RATE;

    private static void write(OutputStream stream, int x) throws IOException {
        stream.write(x);
        stream.write(x >> 8);
    }

    private static void home(RetroScore b, OutputStream stream, String mode) throws IOException {
        boolean reduced = mode.equals("settings");
        boolean alternating = mode.equals("compare") || mode.equals("ramps");
        int length = mode.equals("reel") ? PREVIEW :
                mode.equals("compare") ? COMPARISON : HomeMix.PERIOD;
        HomeMix mix = new HomeMix(reduced);
        RetroScore.Part pad = b.part(RetroScore.HOME_PAD);
        float[] base = new float[FRAMES*2], lead = new float[FRAMES*2];
        float[] extra = pad == null ? null : new float[FRAMES*2];
        short[] out = new short[FRAMES*2];
        long[] times = new long[HomeMix.PERIOD / FRAMES];
        boolean loopTest = mode.equals("loops");
        long[] checks = loopTest ? new long[times.length] : null;
        int frames = HomeMix.PERIOD * (loopTest ? 10 : 1);
        long total=0;
        int peak=0;
        // Render the full loop even when writing only a listening excerpt.
        for (int i=0; i<frames; i+=FRAMES) {
            if (mix.frame() != i) throw new AssertionError("Reader drift");
            long start = System.nanoTime();
            int pos = i % COMPARISON;
            if (alternating) mix.target(pos>=5*RATE && pos<10*RATE);
            if (loopTest) {
                int t = i % HomeMix.PERIOD;
                mix.target(t>=18*RATE && t<38*RATE);
            }
            Arrays.fill(base,0f);
            Arrays.fill(lead,0f);
            b.part(RetroScore.HOME).mix(base,mix.frame(),1f,1f);
            b.part(RetroScore.HOME_LEAD).mix(lead,mix.frame(),1f,1f);
            if (pad!=null) {
                Arrays.fill(extra,0f);
                pad.mix(extra,mix.frame(),1f,1f);
            }
            mix.mix(base,lead,extra,out,1f);
            int index=(i % HomeMix.PERIOD) / FRAMES;
            times[index]=System.nanoTime()-start;
            if(loopTest) {
                // Check every block, without materialising a 100-second clip.
                long signature = 1;
                for(short sample:out) signature = signature*31 + sample;
                if(i<HomeMix.PERIOD) checks[index]=signature;
                else if(checks[index]!=signature) throw new AssertionError("Loop mismatch at " + i);
                continue;
            }
            total+=times[index];
            for(int j=0; j<out.length; j++){
                peak = Math.max(peak,Math.abs((int)out[j]));
                if(i>=length) continue;
                // The short excerpts alone have a 30 ms release.
                float fade = length==HomeMix.PERIOD ? 1f : Math.min(1f,(length-i-j/2)/1440f);
                write(stream,Math.round(out[j]*fade));
            }
        }
        if(mix.frame()!=frames) throw new AssertionError("Frame count");
        if(loopTest) {
            System.out.println("10 complete loops verified, frames=" + mix.frame());
            return;
        }
        Arrays.sort(times);
        System.out.printf("Chassé-croisé %s, peak %.1f dBFS, %.1f ms per 100s, p99 %.1f µs per block%n",
                mode,20*Math.log10(peak/32768.), total/1e6,times[times.length*99/100]/1e3);
        if(peak>=32767 || peak==0)
            throw new AssertionError("Invalid home signal");
    }

    public static void main(String[] args) throws Exception {
        RetroScore b = new RetroScore(new FileInputStream(args[0]));
        try (BufferedOutputStream stream = new BufferedOutputStream(new FileOutputStream(args[1]))) {
            String mode = args.length>2 ? args[2] : "reel";
            if (!Arrays.asList("reel","full","settings","compare","ramps","loops").contains(mode))
                throw new IllegalArgumentException(mode);
            home(b,stream,mode);
            if (!mode.equals("reel")) return;
            float[] stereo = new float[960];
            for (int id : new int[]{1,2,3,11,12,13,14,15,16,17,18,19,5,6,20,21,22,23}) {
                int n = b.part(id).period;
                double sum = 0;
                float max = 0;
                for (int i = 0; i < n; i+=480) {
                    Arrays.fill(stereo,0f);
                    if (id==1 || id==2) b.part(0).mix(stereo,i,1,1);
                    if (id==2) b.part(1).mix(stereo,i,1,1);
                    if (id>=11 && id<=19) b.part(10).mix(stereo,i,1,1);
                    b.part(id).mix(stereo,i,1,1);
                    float gain = (id<=3 ? .881f : id>=11 && id<=19 ? .708f : 1f);
                    for (int j=0; j<Math.min(stereo.length,2*(n-i));j++) {
                        float x = stereo[j]*gain;
                        sum += x*x;
                        max = Math.max(max,Math.abs(x));
                        if (id < 4 && i<6*48000 || id==11 && i<6*48000 || id==5) {
                            float fade = Math.min(1f,(6*48000-i-j/2)/1440f);
                            write(stream,Math.round(x*fade));
                        }
                    }
                }
                System.out.printf("%2d %+5.1f dBFS pk %+5.1f rms%n",id,20*Math.log10(max/32768.),10*Math.log10(sum/(2*n*32768.*32768.)));
                if (max >= 32767 || sum < 1) throw new AssertionError("Invalid signal");
            }
        }
    }
}
