package fr.corbetq.plaza;

import java.io.DataInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/**
 * Sample-accurate seeking for the two private, fixed-format Vorbis stems.
 *
 * A MediaExtractor time seek can land one overlap window apart on two
 * different encodings. Each Ogg granule gives the exact end of a page, so
 * seek to the beginning of the containing page and prime the Vorbis overlap
 * with the previous page's last packet. Decode and discard up to the exact
 * requested sample. At a wrap we restart with the file's own priming packet.
 *
 * Restricted to the checked, single-stream application assets (whole packets
 * on each page). Never used for a personal file. MediaExtractor still reads
 * the Vorbis initialization data for MediaCodec.
 */
final class HomePackets {
    private final DataInputStream input;
    private final byte[] header = new byte[27];
    private final ByteBuffer fields = ByteBuffer.wrap(header).order(ByteOrder.LITTLE_ENDIAN);
    private final byte[] lace = new byte[255];
    private final byte[] packet = new byte[8192];
    private int segments, index, preRoll, pageEnd, pageStart;
    private boolean last;
    final int firstFrame;

    HomePackets(InputStream stream, int seek) throws IOException {
        input = new DataInputStream(stream);
        check(seek >= 0 && seek < HomeMix.PERIOD);
        int headers = 0;
        for (;;) {
            page();
            if (pageEnd > seek) break;
            int skip = 0, size = 0;
            while (index < segments) {
                skip += size;
                size = packetLength();
                if (pageEnd == 0) ++headers;
            }
            check(input.skipBytes(skip) == skip);
            // Keep at most one audio packet even on a seek to bar 48.
            input.readFully(packet, 0, size);
            if (pageEnd != 0) preRoll = size;
        }
        check(headers == 3);
        firstFrame = pageStart;
    }

    private static void check(boolean ok) throws IOException {
        if (!ok) throw new IOException("Unexpected Chassé-croisé Ogg page");
    }

    private void page() throws IOException {
        input.readFully(header);
        check(fields.getInt(0) == 0x5367674f && header[4] == 0 && (header[5] & 1) == 0);
        last = (header[5] & 4) != 0;
        pageStart = pageEnd;
        long end = fields.getLong(6);
        check(end >= pageStart && end <= HomeMix.PERIOD && last == (end == HomeMix.PERIOD));
        pageEnd = (int) end;
        segments = header[26] & 255;
        index = 0;
        input.readFully(lace, 0, segments);
        check(segments > 0 && lace[segments-1] != -1);
    }

    private int packetLength() throws IOException {
        int n = 0, b;
        do {
            b = lace[index++] & 255;
            n += b;
        } while (b == 255);
        check(n > 0 && n <= packet.length);
        return n;
    }

    /** Android's Vorbis packet ABI ends with a native-endian, signed count
     * of valid samples for the whole page, or -1 on subsequent packets. */
    int next(ByteBuffer out) throws IOException {
        int size, valid = -1;
        if (preRoll > 0) {
            size = preRoll;
            preRoll = 0;
        } else {
            if (index == segments) {
                if (last) return -1;
                page();
            }
            if (index == 0) valid = pageEnd - pageStart;
            size = packetLength();
            input.readFully(packet, 0, size);
        }
        check(out.capacity() >= size + 4);
        out.clear();
        out.put(packet, 0, size);
        out.order(ByteOrder.nativeOrder()).putInt(valid);
        return size + 4;
    }
}
