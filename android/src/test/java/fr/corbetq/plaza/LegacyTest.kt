package fr.corbetq.plaza

import com.google.zxing.*
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import org.junit.Test
import org.junit.Assert.*
import ar.com.hjg.pngj.PngReader
import ar.com.hjg.pngj.ImageLineInt

class LegacyTest {
    @Test fun referenceQr() {
        for ((file, name) in listOf("3ds" to "Milo","wiiu" to "Lina")) {
            val im=PngReader(javaClass.getResourceAsStream("/$file.png"))
            val w=im.imgInfo.cols
            val h=im.imgInfo.rows
            val pixels=IntArray(w*h)
            for(y in 0 until h) {
                val row=(im.readRow() as ImageLineInt).scanline
                for(x in 0 until w) pixels[y*w+x]=if(row[x]==0) 0 else -1
            }
            im.end()
            val res=QRCodeReader().decode(BinaryBitmap(HybridBinarizer(RGBLuminanceSource(w,h,pixels))))
            val bytes=(res.resultMetadata[ResultMetadataType.BYTE_SEGMENTS] as List<*>)[0] as ByteArray
            val out=Legacy.decode(bytes)
            for (extra in listOf(null, out)) {
                val layers = Legacy.inspect(out,extra)
                val (wire,record,bits) = layers
                assertEquals(if (extra==null) 112 else 144,wire.size)
                assertArrayEquals(wire.copyOf(112), Legacy.wrap(record))
                assertEquals(192,bits.size)
                assertEquals(List(8) { 49.toByte() },bits.slice(16..23))
                assertEquals(out[49], Legacy.decode(wire)[49])
                Legacy.render(wire)
                if (extra!=null) {
                    assertEquals(15,layers[3].size)
                    for ((i,index) in layers[4].withIndex()) assertEquals(out[index.toInt()],layers[3][i+1])
                }
            }
            assertEquals(88,out.size)
            assertEquals(name,String(out,16,8,Charsets.UTF_16LE))
            assertEquals(33,out[49].toInt())
            assertEquals(12,out[58].toInt())
            assertEquals(11,out[65].toInt())
            assertEquals(5,out[69].toInt())
            assertEquals(1,out[50].toInt())
            assertEquals(8,out[53].toInt())
            assertEquals(1,out[60].toInt())
            assertEquals(19,out[70].toInt())
            assertEquals(8,out[74].toInt())
            assertEquals(8,out[80].toInt())
            // The synthetic fixtures have a zero author, sequential IDs and
            // different origin platforms. Reproduce both exact wire payloads.
            val ids=ByteArray(18)
            bytes.copyInto(ids,8,0,8)
            val store=Legacy.store(out,ids)
            if(file=="wiiu") {
                store[3]=0x40
                store[94]=0x9d.toByte()
                store[95]=0x6b
            }
            assertArrayEquals(bytes,Legacy.wrap(store))
            bytes[35]=(bytes[35].toInt() xor 1).toByte()
            assertTrue(runCatching { Legacy.decode(bytes) }.isFailure)
            assertTrue(runCatching { Legacy.decode(ByteArray(111)) }.isFailure)
        }
    }

    private fun sample() = ByteArray(88).apply {
        "Éloïse".toByteArray(Charsets.UTF_16LE).copyInto(this,16)
        this[39]=11; this[40]=1; this[41]=127
        this[49]=131.toByte(); this[50]=8; this[51]=1
        this[52]=59; this[53]=13; this[54]=7
        this[59]=23; this[60]=7; this[65]=3
        this[69]=35; this[70]=23; this[74]=6
        this[75]=4; this[76]=5; this[78]=16
        this[79]=8; this[80]=18; this[82]=20
        this[83]=1; this[85]=16; this[86]=30
    }

    private fun scan(bits:com.google.zxing.common.BitMatrix):ByteArray {
        val w=bits.width
        val pixels=IntArray(w*w) { if(bits[it%w,it/w]) 0xff172332.toInt() else -1 }
        val scan=QRCodeReader().decode(BinaryBitmap(HybridBinarizer(RGBLuminanceSource(w,w,pixels))))
        val segments=scan.resultMetadata[ResultMetadataType.BYTE_SEGMENTS] as List<*>
        return segments.single() as ByteArray
    }

    @Test fun alternativeMaskPreservesMii() {
        // Synthetic payload whose default ZXing 3.5.4 mask confuses the detector.
        val payload=java.util.Base64.getDecoder().decode(
            "kJ5J5KOS3QQlE6Dgfla5gVMskiQ5ndqxlzZHr9kThKKs/bgbUskMjwiEutQoHPQifSMzO64ILifl3C0jV2lbSAzdJfiZzXYNQhF20b6M1xauNlIespgl/74ADk42LJXbUYfj5CYzYVljVgfkLK4b+w==")
        assertArrayEquals(payload,scan(Legacy.render(payload)))
    }

    @Test fun scanExportedMatrix() {
        val info=sample()
        val (plain,marked)=Legacy.matrices(info)
        val payload=scan(plain)
        assertArrayEquals(payload,scan(marked))
        assertEquals(112,payload.size)
        assertEquals(0x90,payload[0].toInt() and 0xf0)
        assertArrayEquals(info,Legacy.decode(payload))
        assertFalse(payload.contentEquals(Legacy.encode(info)))
        payload[111]=(payload[111].toInt() xor 1).toByte()
        assertTrue(runCatching { Legacy.decode(payload) }.isFailure)
    }

    @Test fun rejectUnconvertedFields() {
        for ((key,value) in listOf(46 to 6,52 to 60,53 to 14,59 to 24,65 to 2,69 to 36,78 to 17,79 to 9,80 to 99)) {
            val info=sample()
            info[key]=value.toByte()
            assertTrue(runCatching { Legacy.encode(info) }.isFailure)
        }
    }

    @Test fun switchReference() {
        // Milo fixture extended with Arian Kordi's JS OunceMiiExtraData.
        val qr=java.util.Base64.getDecoder().decode(
            "AwQFBgcICQqVhrL52TfIX4pbLM1yh+15qdLQw6MxkXYVkK6k5iToA9BYt/8Dycs+2xacgkUKDP0/5vUK32VgKLRQRLmdG/k5Ke+pcS90Qk3OayEcrhTHHGKmKwndFpZmPjtggwoR3XXnvvF6xfuNQBEXHMELyfFKWelzCLlURkn2i9jPRtuGugeiZ52t4qZm")
        val expected=Legacy.decode(qr.copyOf(112))
        expected[46]=7; expected[50]=99; expected[53]=12; expected[60]=97
        expected[70]=23; expected[74]=98; expected[80]=8; expected[79]=11
        assertArrayEquals(expected,Legacy.decode(qr))
        assertArrayEquals(qr,Legacy.extend(qr.copyOf(112),expected))
        for (i in listOf(0,20,110,112,113,121,127,128,143)) {
            val damaged=qr.clone()
            damaged[i]=(damaged[i].toInt() xor 1).toByte()
            assertTrue(runCatching { Legacy.decode(damaged) }.isFailure)
        }
        for (size in listOf(113,128,143,145)) {
            assertTrue(runCatching { Legacy.decode(qr.copyOf(size)) }.isFailure)
        }
    }

    @Test fun switchScansBothFormats() {
        val base=sample()
        val expanded=base.clone()
        expanded[46]=9; expanded[50]=99; expanded[53]=72; expanded[60]=0
        expanded[70]=31; expanded[74]=95; expanded[80]=49; expanded[79]=19
        val (plain,marked)=Legacy.matrices(base,expanded)
        val data=scan(plain)
        assertEquals(144,data.size)
        assertArrayEquals(data,scan(marked))
        assertArrayEquals(expanded,Legacy.decode(data))
        assertArrayEquals(base,Legacy.decode(data.copyOf(112)))
        for ((key,value) in listOf(46 to 10,50 to 100,79 to 20,80 to 255)) {
            val invalid=expanded.clone()
            invalid[key]=value.toByte()
            assertTrue(runCatching { Legacy.extend(data.copyOf(112),invalid) }.isFailure)
        }
    }

    @Test fun miiMakerSegments() {
        val info=sample()
        val message=Legacy.encode(info)
        for (marker in listOf(0xa0,0xf0)) {
            val frame=ByteArray(1486)
            val b=java.nio.ByteBuffer.wrap(frame)
            b.put(byteArrayOf(-86,-86,3,0,0,0,-121,109))
            b.putShort(1478).putShort(1).putShort(1474).putShort(2)
            b.order(java.nio.ByteOrder.LITTLE_ENDIAN)
            "PRNN".toByteArray().copyInto(frame,22)
            b.putInt(38,512)
            b.putInt(46,marker)
            "CFPB".toByteArray().copyInto(frame,50)
            frame[54]=1
            frame[70]=1
            message.copyInto(frame,74)
            assertArrayEquals(info,MiiMakerData.decode(frame))
            assertArrayEquals(info,MiiMakerData.decode(frame.copyOfRange(22,1486)))
            assertArrayEquals(info,MiiMakerData.decode(frame.copyOfRange(46,558)))
            for (pos in listOf(0,8,12,14,22,36,38,46,50,54,70,78,180)) {
                val bad=frame.clone()
                bad[pos]=(bad[pos].toInt() xor 1).toByte()
                assertTrue(runCatching { MiiMakerData.decode(bad) }.isFailure)
            }
            assertFalse(MiiMakerData.recognizes(frame.copyOf(90)))
        }
    }
}
