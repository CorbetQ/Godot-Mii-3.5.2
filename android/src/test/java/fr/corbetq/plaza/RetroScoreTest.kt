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
            val parts = (0..7)+(10..23)+if(b.voices==4) listOf(8) else emptyList()
            for (id in parts) {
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
            val home = FloatArray(960)
            b.part(RetroScore.HOME).mix(home,28_000L,1f,1f)
            b.part(RetroScore.HOME_LEAD).mix(home,28_000L,1f,1f)
            // A 100-second clip would allocate 19.2 MB per profile.
            assertThrows(IllegalArgumentException::class.java) { b.clip(RetroScore.HOME) }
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

    @Test fun commonClockAndHeldGuideNotes() {
        for ((key,count) in profiles) {
            val b = load(key)
            val core = b.part(RetroScore.HOME)
            val lead = b.part(RetroScore.HOME_LEAD)
            val extra = b.part(RetroScore.HOME_PAD)
            assertEquals(HomeMix.PERIOD,core.period)
            assertEquals(core.period,lead.period)
            assertEquals(0,core.lanes and lead.lanes)
            assertTrue(Integer.bitCount(core.lanes or lead.lanes) <= count)
            if (count==4) {
                assertEquals(3,Integer.bitCount(core.lanes))
                assertEquals(1,Integer.bitCount(lead.lanes))
                assertEquals(lead.lanes,extra.lanes)
                assertEquals(core.period,extra.period)
                // The second pulse sustains each chord instead of sweeping
                // through a sequence of notes. It enters after the pickup.
                val v = FloatArray(960)
                extra.mix(v,0,1f,1f)
                assertTrue(v.all { it==0f })
                for (i in 0 until 96) {
                    v.fill(0f)
                    extra.mix(v,i*50_000L+26_000,1f,1f)
                    assertTrue(v.any { it>100f })
                }
            } else assertNull(extra)
        }
    }

    @Test fun settingsAreSoloFreeAcrossSeamAndRepeatedVisits() {
        for (key in profiles.keys) {
            val b=load(key)
            val base=FloatArray(960)
            val color=FloatArray(960)
            val pad=if(b.voices==4) FloatArray(960) else null
            val out=ShortArray(960)
            val mix=HomeMix(false)
            // 480-frame blocks. Exit and re-enter across the 100 s seam.
            for(i in 0..10_100) {
                when(i) {
                    9_970 -> mix.target(true)
                    10_072 -> mix.target(false)
                    10_083 -> mix.target(true)
                }
                base.fill(0f); color.fill(0f); pad?.fill(0f)
                val frame=mix.frame()
                assertEquals(i*480L,frame)
                b.part(RetroScore.HOME).mix(base,frame,1f,1f)
                b.part(RetroScore.HOME_LEAD).mix(color,frame,1f,1f)
                if (pad!=null) b.part(RetroScore.HOME_PAD).mix(pad,frame,1f,1f)
                mix.mix(base,color,pad,out,1f)
                if(i in 10_025..10_071) {
                    assertEquals(0f,mix.gain(),0f)
                    // Exact PCM null after the exit ramp, including a held
                    // note on the pulse that previously carried the solo.
                    for(j in out.indices)
                        assertEquals(Math.round(base[j]+(pad?.get(j) ?: 0f)),out[j].toInt())
                }
                assertTrue(out.none { it==Short.MIN_VALUE || it==Short.MAX_VALUE })
            }
        }
    }

    @Test(expected=IOException::class) fun rejectBrokenScore() {
        RetroScore(byteArrayOf(0,1,2,3).inputStream())
    }
}
