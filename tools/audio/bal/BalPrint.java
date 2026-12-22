package fr.corbetq.plaza;

import java.io.*;
import java.nio.*;
import java.nio.file.*;
import java.util.*;

/** Headless print of the Android score worker. stdout is interleaved stereo float32 LE. */
public final class BalPrint {
    public static void main(String[] args) throws Exception {
        byte[] bank=Files.readAllBytes(Paths.get(args[0]));
        int population=Integer.parseInt(args[1]), solo=Integer.parseInt(args[2]);
        int skip=Integer.parseInt(args[3]), total=Integer.parseInt(args[4]);
        long start=System.nanoTime();
        PlazaDance bal=new PlazaDance(new ByteArrayInputStream(bank),population);
        long open=System.nanoTime()-start;
        bal.isolate(solo);
        int[] requests=new int[(args.length-5)/2], values=new int[requests.length];
        for(int i=0;i<requests.length;i++){
            requests[i]=Integer.parseInt(args[5+2*i]); values[i]=Integer.parseInt(args[6+2*i]);
        }
        int next=0, prior=-1;
        float[] pcm=new float[960];
        ByteBuffer bytes=ByteBuffer.allocate(4*pcm.length).order(ByteOrder.LITTLE_ENDIAN);
        FloatBuffer f=bytes.asFloatBuffer();
        long[] times=new long[(total+skip)/480+1];
        long cpu=0;
        int n=0;
        try(BufferedOutputStream out=new BufferedOutputStream(System.out,65536)){
            for(int t=0;t<skip+total;t+=480) {
                if (next<requests.length && requests[next]==t) bal.setPopulation(values[next++]);
                long before=System.nanoTime();
                bal.renderMaster(pcm,480);
                long elapsed=System.nanoTime()-before;
                if(t>=skip){
                    cpu+=elapsed;
                    times[n++]=elapsed;
                    f.clear(); f.put(pcm);
                    out.write(bytes.array());
                    if (prior!=bal.version()) {
                        System.err.printf(Locale.ROOT,"%.3f > %d%n",(t-skip)/48000.,bal.version());
                        prior=bal.version();
                    }
                }
            }
        }
        Arrays.sort(times,0,n);
        System.err.printf(Locale.ROOT,
            "{\"pcm_bytes\":%d,\"open_ms\":%.3f,\"render_ms\":%.3f,\"p99_us\":%.2f,\"max_us\":%.2f,\"voices_max\":%d}%n",
            bal.sampleBytes(),open/1e6,cpu/1e6,times[n*99/100]/1e3,times[n-1]/1e3,bal.peakVoices());
    }
}
