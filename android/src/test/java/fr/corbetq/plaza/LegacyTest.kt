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
            bytes[35]=(bytes[35].toInt() xor 1).toByte()
            assertTrue(runCatching { Legacy.decode(bytes) }.isFailure)
            assertTrue(runCatching { Legacy.decode(ByteArray(111)) }.isFailure)
        }
    }
}
