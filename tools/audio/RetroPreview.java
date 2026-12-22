package fr.corbetq.plaza;

import java.io.*;
import java.util.Arrays;

/** Exercise the Android player directly on a host JVM. Writes stereo 48 kHz signed 16-bit. */
public final class RetroPreview {
    public static void main(String[] args) throws Exception {
        RetroScore b = new RetroScore(new FileInputStream(args[0]));
        try (BufferedOutputStream stream = new BufferedOutputStream(new FileOutputStream(args[1]))) {
            float[] stereo = new float[960];
            for (int id : new int[]{4,1,2,3,11,12,13,14,15,16,17,18,19,5,6,20,21,22,23}) {
                int n = b.part(id).period;
                double sum = 0;
                float max = 0;
                for (int i = 0; i < n; i+=480) {
                    Arrays.fill(stereo,0f);
                    if (id==1 || id==2) b.part(0).mix(stereo,i,1,1);
                    if (id==2) b.part(1).mix(stereo,i,1,1);
                    if (id>=11 && id<=19) b.part(10).mix(stereo,i,1,1);
                    b.part(id).mix(stereo,i,1,1);
                    float gain = (id==4 ? .88f : id<=3 ? .881f : id>=11 && id<=19 ? .708f : 1f);
                    for (int j=0; j<Math.min(stereo.length,2*(n-i));j++) {
                        float x = stereo[j]*gain;
                        sum += x*x;
                        max = Math.max(max,Math.abs(x));
                        if (id==4 || id < 4 && i<6*48000 || id==11 && i<6*48000 || id==5) {
                            // These are excerpts, separated by a short release in the preview only.
                            float fade = Math.min(1f,(6*48000-i-j/2)/1440f);
                            int sample = Math.round(x*fade);
                            stream.write(sample);
                            stream.write(sample>>8);
                        }
                    }
                }
                System.out.printf("%2d %+5.1f dBFS pk %+5.1f rms%n",id,20*Math.log10(max/32768.),10*Math.log10(sum/(2*n*32768.*32768.)));
                if (max >= 32767 || sum < 1) throw new AssertionError("Invalid signal");
            }
        }
    }
}
