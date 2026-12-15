package fr.corbetq.plaza

import com.google.zxing.RGBLuminanceSource
import org.junit.Assert.assertEquals
import org.junit.Test

class AnimationQrTest {
    @Test fun smallAndFullSizeCodes() {
        for (text in listOf("ANIM1:AAAAAAAAAAAAAAAAAAAA", "ANIM1:" + "a8E+".repeat(675))) {
            val bits = AnimationQr.matrix(text)
            val pixels = IntArray(bits.width * bits.height) {
                if (bits[it % bits.width,it / bits.width]) 0xff172332.toInt() else -1
            }
            val source = RGBLuminanceSource(bits.width, bits.height, pixels)
            assertEquals(text, AnimationQr.scan(source, true).text)
        }
    }

    @Test(expected = IllegalArgumentException::class)
    fun invalidLength() { AnimationQr.matrix("ANIM1:" + "a".repeat(2701)) }
}
