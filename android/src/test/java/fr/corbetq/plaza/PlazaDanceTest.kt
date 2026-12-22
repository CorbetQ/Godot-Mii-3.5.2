package fr.corbetq.plaza

import java.io.File
import java.io.IOException
import org.junit.Assert.*
import org.junit.Test

class PlazaDanceTest {
    private val raw = File("src/main/res/raw/neighbors.bin")
    private fun player(count: Int) = PlazaDance(raw.inputStream(), count)
    private val pcm = ShortArray(960)

    private fun PlazaDance.step(blocks: Int = 1) = repeat(blocks) { render(pcm, 1f) }

    @Test fun thresholdsAndDirectEntry() {
        val labels = listOf(0 to 0, 1 to 1, 5 to 1, 6 to 2, 15 to 2, 16 to 3, 30 to 3,
            31 to 4, 50 to 4, 51 to 5, 100 to 5, 101 to 6, 250 to 6, 251 to 7, 500 to 7,
            999999 to 7)
        val p = player(-1)
        assertEquals(-1, p.tierFor(-1))
        pcm.fill(10)
        p.step(10)
        assertTrue(pcm.all { it == 0.toShort() })
        assertEquals(0L, p.frame())
        for ((count, tier) in labels + labels.reversed()) {
            assertEquals(tier, player(count).tier())
            p.setPopulation(count)
            p.step(401)
            assertEquals(tier, p.tier())
            assertEquals(tier, p.requested())
        }
        assertTrue(p.peakVoices() < 64)
    }

    @Test fun firstArrivalNextBarAndNoEmptyInterlude() {
        val p = player(0)
        p.step(45)
        p.setPopulation(1)
        assertEquals(96000L, p.switchFrame())
        p.step(155)
        assertEquals(0, p.tier())
        p.step()
        assertEquals(1, p.tier())
        p.setPopulation(-1)
        assertEquals(1, p.requested())
        p.setPopulation(300)
        p.step(200)
        assertEquals(7, p.tier())
    }

    @Test fun bassoonOnMeasure21() {
        val p = player(15)
        p.step(3720)
        p.setPopulation(16)
        assertEquals(40L * 48000, p.switchFrame())
        p.step(280)
        assertEquals(2, p.tier())
        assertEquals(40L * 48000, p.frame())
        p.step(2)
        assertEquals(3, p.tier())
        assertTrue(p.voices() and (1 shl 4) != 0)
    }

    @Test fun burstCancellationAndMaximumWait() {
        val p = player(15)
        repeat(13) {
            p.setPopulation(16)
            p.step(10)
            p.setPopulation(15)
            p.step(10)
        }
        assertEquals(Long.MAX_VALUE, p.switchFrame())
        assertEquals(2, p.tier())
        repeat(14) {
            p.setPopulation(16 + it)
            p.step(10)
        }
        assertEquals(4L * 48000, p.switchFrame())
        p.step()
        assertEquals(3, p.tier())
        p.setPopulation(500)
        p.step(20)
        p.setPopulation(6)
        p.step(380)
        assertEquals(2, p.tier())
    }

    @Test fun loadAndRemoveHundredsAtRestAndWrap() {
        val p = player(0)
        p.step(6350)
        p.setPopulation(300)
        p.step(50)
        assertEquals(0, p.tier())
        p.step()
        assertEquals(7, p.tier())
        p.step(3149)
        p.setPopulation(0)
        p.step(51)
        assertEquals(0, p.tier())
        assertEquals(PlazaDance.PERIOD + 480L, p.frame())
        p.render(pcm, 0f)
        assertTrue(pcm.all { it == 0.toShort() })
    }

    @Test fun alternatingSoloists() {
        for ((count, first) in listOf(101 to 6, 500 to 8)) {
            val p = player(count)
            p.step()
            for (v in listOf(first, first+1, first)) {
                assertEquals(v, p.version())
                p.step(9600)
            }
        }
    }

    @Test(expected = IOException::class)
    fun invalidBank() {
        PlazaDance(byteArrayOf(0, 0, 0, 0).inputStream(), 1)
    }
}
