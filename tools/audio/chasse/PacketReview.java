package fr.corbetq.plaza;

import java.io.ByteArrayInputStream;
import java.io.DataInputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.util.Arrays;

/** Match the exact Vorbis packet bytes and valid frame counts passed to
 * Android against FFprobe. Exercise the overlap primer at every Ogg page. */
public final class PacketReview {
    public static void main(String[] args) throws Exception {
        byte[] file = Files.readAllBytes(Path.of(args[0]));
        DataInputStream reference = new DataInputStream(Files.newInputStream(Path.of(args[1])));
        MessageDigest sha = MessageDigest.getInstance("SHA-256");
        ByteBuffer packet = ByteBuffer.allocate(8192+4).order(ByteOrder.nativeOrder());
        int frame=0, pages=0, count=0;
        byte[] previous=null;
        HomePackets all = new HomePackets(new ByteArrayInputStream(file),0);
        while (frame < HomeMix.PERIOD) {
            int end=reference.readInt(), packets=reference.readInt();
            if (end<=frame || packets<1) throw new AssertionError();
            HomePackets jump = new HomePackets(new ByteArrayInputStream(file),end-1);
            if (jump.firstFrame!=frame) throw new AssertionError("cursor "+frame);
            if (previous != null) {
                int n=jump.next(packet)-4;
                if (packet.getInt(n)!=-1 || !Arrays.equals(previous,Arrays.copyOf(packet.array(),n)))
                    throw new AssertionError("primer "+frame);
            }
            for (int i=0;i<packets;++i) {
                int n=all.next(packet)-4;
                int valid=(i==0 ? end-frame : -1);
                if (packet.getInt(n)!=valid) throw new AssertionError("valid frames "+frame);
                previous=Arrays.copyOf(packet.array(),n);
                if (!Arrays.equals(sha.digest(previous),reference.readNBytes(32)))
                    throw new AssertionError("packet "+count);
                if (jump.next(packet)!=n+4 || packet.getInt(n)!=valid ||
                        !Arrays.equals(previous,Arrays.copyOf(packet.array(),n)))
                    throw new AssertionError("seek "+frame);
                ++count;
            }
            ++pages;
            frame=end;
        }
        if (all.next(packet)!=-1 || reference.read()!=-1 || frame!=HomeMix.PERIOD)
            throw new AssertionError("unaccounted data");
        reference.close();
        System.out.println("frames="+frame+" pages="+pages+" packets="+count);
    }
}
