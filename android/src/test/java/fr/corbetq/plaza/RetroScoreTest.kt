package fr.corbetq.plaza

import java.io.File
import java.io.IOException
import org.junit.Assert.*
import org.junit.Test

class RetroScoreTest {
    private val profiles = mapOf("nes" to 4, "gb" to 4, "vb" to 6, "snes" to 8, "n64" to 12)
    private fun load(name:String) = RetroScore(File("src/main/res/raw/retro_$name.bin").inputStream())

    @Test fun laneBudgetsAndSections() {
        for ((key,count) in profiles) {
            val score = load(key)
            assertEquals(count, score.voices)
            // Core must leave the entire solo lane free, even for the Profile medley.
            for (voice in 11..19) {
                val lead = score.part(voice)
                assertEquals(0, score.part(10).lanes and lead.lanes)
                assertEquals(4189091, lead.period)
                assertNotEquals(0, lead.lanes)
            }
            val drums = score.part(0).lanes
            val bass = score.part(1).lanes
            val ensemble = score.part(2).lanes
            val reading = score.part(3)
            assertEquals(1, Integer.bitCount(bass))
            assertEquals(0, drums and bass)
            assertEquals(0, (drums or bass) and ensemble)
            assertEquals(0, reading.lanes and drums)
            assertEquals(bass, reading.lanes and bass)
            assertEquals(2880000,score.part(2).period)
            assertEquals(3840000,reading.period)
        }
    }

    @Test fun phaseAndSeamMatchEvenWithPartialBlocks() {
        for (key in profiles.keys) {
            val b = load(key)
            for (id in (0..6)+(10..23)) {
                val p = b.part(id)
                val seam = FloatArray(960)
                val beginning = FloatArray(960)
                val wrap = 173
                p.mix(seam,10L*p.period-wrap,1f,1f)
                p.mix(beginning,0,1f,1f)
                assertArrayEquals(beginning.copyOfRange(0,960-2*wrap),seam.copyOfRange(2*wrap,960),0f)
                val muted = FloatArray(960)
                p.mix(muted,0,0f,0f)
                assertTrue(muted.all { it == 0f })
                val next = FloatArray(480)
                p.mix(next,240,1f,1f)
                assertArrayEquals(beginning.copyOfRange(480,960),next,0f)
            }
        }
    }

    @Test fun fiveDistinctHomeTimbresAndPlayableCues() {
        val hashes = mutableSetOf<Int>()
        for (key in profiles.keys) {
            val b = load(key)
            val home = b.clip(RetroScore.HOME)
            assertEquals(284160*2,home.size)
            assertTrue(hashes.add(home.contentHashCode()))
            if (key == "nes") {
                assertTrue((home.indices step 2).all { home[it]==home[it+1] })
            } else assertTrue((home.indices step 2).any { home[it]!=home[it+1] })
            for (id in listOf(5,6,20,21,22,23)) {
                val samples = b.clip(id)
                assertTrue(samples.any { it>512 })
                assertTrue(samples.any { it< -512 })
            }
        }
    }

    @Test(expected=IOException::class) fun rejectBrokenScore() {
        RetroScore(byteArrayOf(0,1,2,3).inputStream())
    }
}
