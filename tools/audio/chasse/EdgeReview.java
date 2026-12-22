package fr.corbetq.plaza;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.ShortBuffer;
import java.nio.file.Files;
import java.nio.file.Path;

/** Mix only the captured Android PCM at the real loop boundary. */
public final class EdgeReview {
    private static final int SIDE=62667, LEAD=7200;
    private static ShortBuffer capture(String path) throws Exception {
        byte[] raw=Files.readAllBytes(Path.of(path));
        if (raw.length!=SIDE*8) throw new AssertionError("short capture");
        return ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
    }

    public static void main(String[] args) throws Exception {
        ShortBuffer base=capture(args[0]), colour=capture(args[1]);
        ByteBuffer mix=ByteBuffer.allocate(SIDE*8).order(ByteOrder.LITTLE_ENDIAN);
        ShortBuffer pcm=mix.asShortBuffer();
        HomeMix clock=new HomeMix(false);
        // Advance only the clock. No part of this warm-up enters the reel.
        float[] silence=new float[960];
        short[] sink=new short[960];
        while (clock.frame()+480<=HomeMix.PERIOD-SIDE)
            clock.mix(silence,silence,null,sink,0);
        int tail=2*(HomeMix.PERIOD-SIDE-(int)clock.frame());
        clock.mix(new float[tail],new float[tail],null,new short[tail],0);
        int nullFrames=0;
        for (int frame=-SIDE;frame<SIDE;) {
            if (frame==-LEAD) clock.target(true);
            int n=Math.min(480,(frame < -LEAD ? -LEAD : SIDE)-frame);
            float[] b=new float[2*n], m=new float[2*n];
            short[] out=new short[2*n];
            for (int i=0;i<2*n;i++) {b[i]=base.get(); m[i]=colour.get();}
            clock.mix(b,m,null,out,1);
            for (int j=0;j<n;++j) {
                if (frame+j < HomeMix.BEAT-LEAD) continue;
                if (out[2*j]!=b[2*j] || out[2*j+1]!=b[2*j+1])
                    throw new AssertionError("leak");
                ++nullFrames;
            }
            pcm.put(out);
            frame+=n;
        }
        if (clock.frame()!=HomeMix.PERIOD+SIDE || nullFrames!=SIDE-HomeMix.BEAT+LEAD)
            throw new AssertionError("cursor");
        Files.write(Path.of(args[2]),mix.array());
        System.out.println("Android edges, muted frames equal to base: "+nullFrames);
    }
}
