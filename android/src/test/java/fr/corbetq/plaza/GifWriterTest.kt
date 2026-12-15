package fr.corbetq.plaza

import java.io.ByteArrayOutputStream
import org.junit.Test
import org.junit.Assert.assertEquals

class GifWriterTest {
    @Test fun loopAndResetDictionary() {
        val random=java.util.Random(48)
        val raw=IntArray(240*240) { random.nextInt() }
        val output=ByteArrayOutputStream()
        GifWriter(output,240).use {
            it.frame(IntArray(raw.size) { 0x00ff00 },7)
            it.frame(raw,6)
            it.frame(IntArray(raw.size) { 0xff0000 },7)
        }
        // java.desktop is available on the JVM running these tests, but not
        // part of the Android SDK compile classpath.
        val noisyBytes=ByteArrayOutputStream()
        GifWriter(noisyBytes,240).use { it.frame(raw,7) }
        val decode=Class.forName("javax.imageio.ImageIO").getMethod("read",java.io.InputStream::class.java)
        val noisy=decode.invoke(null,noisyBytes.toByteArray().inputStream())
        val rgb=noisy.javaClass.getMethod("getRGB",Integer.TYPE,Integer.TYPE)
        for(i in raw.indices) {
            val c=raw[i]
            val quantized=(((c ushr 21) and 7)*255/7 shl 16) or (((c ushr 13) and 7)*255/7 shl 8) or (((c ushr 6) and 3)*85)
            assertEquals(quantized,(rgb.invoke(noisy,i%240,i/240) as Int) and 0xffffff)
        }
        val loop=decode.invoke(null,output.toByteArray().inputStream())
        assertEquals(0x00ff00,(rgb.invoke(loop,239,239) as Int) and 0xffffff)
        assertEquals(59,output.toByteArray().last().toInt())
    }
}
