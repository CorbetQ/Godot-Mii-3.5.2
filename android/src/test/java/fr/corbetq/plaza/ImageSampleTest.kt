package fr.corbetq.plaza

import org.junit.Assert.assertEquals
import org.junit.Test

class ImageSampleTest {
    @Test fun portraitsAndQrUsePositivePowerOfTwo() {
        assertEquals(1, imageSample(512, 512, 1536))
        assertEquals(1, imageSample(1536, 1024, 1536))
        assertEquals(2, imageSample(1024, 1537, 1536))
        assertEquals(4, imageSample(3073, 1536, 1536))
        assertEquals(4, imageSample(3024, 4032, 1536))
        assertEquals(1, imageSample(2200, 2200, 2200))
        assertEquals(2, imageSample(4032, 3024, 2200))
    }

    @Test(expected = IllegalArgumentException::class)
    fun invalidBounds() { imageSample(-1, -1, 1536) }
}
