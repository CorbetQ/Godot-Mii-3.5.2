package fr.corbetq.plaza

import org.junit.Assert.*
import org.junit.Test

class HomeMixTest {
    private val base = FloatArray(960) { if (it % 2 == 0) 1100f else -1300f }
    private val theme = FloatArray(960) { 2000f }
    private val out = ShortArray(960)

    private fun feed(m:HomeMix, n:Int, pad:FloatArray?=null, level:Float=1f) {
        repeat(n) { m.mix(base,theme,pad,out,level) }
    }

    @Test fun exactTimingAndReversedNavigation() {
        val m=HomeMix(false)
        feed(m,1200) // Home
        m.target(false)
        feed(m,600) // Library
        assertEquals(18*48000L,m.frame())
        assertEquals(3100,out[0].toInt())
        m.target(true)
        feed(m,25)
        val midway = m.gain()
        assertTrue(midway in .50f.. .56f)
        m.target(true)
        feed(m,27)
        assertTrue(m.gain()>0)
        feed(m,1)
        assertEquals(0f,m.gain(),0f)
        // The last 440 frames of the final ramp block null exactly.
        for(i in 80 until out.size) assertEquals(base[i].toInt(),out[i].toInt())
        feed(m,1347)
        assertEquals(32*48000L,m.frame())
        m.target(true)
        feed(m,600)
        assertEquals(38*48000L,m.frame())
        for(i in out.indices) assertEquals(base[i].toInt(),out[i].toInt())
        m.target(false) // Eighth note at frame 1,825,000
        feed(m,2)
        assertEquals(0f,m.gain(),0f)
        feed(m,1)
        assertTrue(m.gain()>0)
        feed(m,1197)
        assertEquals(50*48000L,m.frame())
        assertEquals(1f,m.gain(),0f)
    }

    @Test fun twentyReversalsKeepTheGainAndClock() {
        val m=HomeMix(true)
        feed(m,1)
        assertEquals(base[0].toInt(),out[0].toInt())
        repeat(20) {
            val current = m.gain()
            m.target(it%2==1)
            assertEquals(current,m.gain(),0f)
            feed(m,7)
        }
        feed(m,60)
        assertEquals((1+20*7+60)*480L,m.frame())
        assertEquals(0f,m.gain(),0f)
        m.target(false)
        feed(m,110)
        assertEquals(1f,m.gain(),0f)
        feed(m,1,level=0f)
        assertTrue(out.all { it.toInt() == 0 })
    }

    @Test fun tenLoopsAndEntryDuringTheLastBeat() {
        val m=HomeMix(false)
        repeat(10) { loop ->
            feed(m,if (loop==0) 9970 else 9970-132)
            m.target(true)
            feed(m,30)
            assertEquals((loop+1L)*HomeMix.PERIOD,m.frame())
            assertTrue(m.gain() in .35f.. .42f)
            feed(m,24)
            for(i in out.indices) assertEquals(base[i].toInt(),out[i].toInt())
            m.target(false)
            feed(m,108)
            assertEquals(1f,m.gain(),0f)
        }
    }

    @Test fun fourChannelsNeverDoubleTheBorrowedPulse() {
        val m = HomeMix(false)
        val pad = FloatArray(960) { -2000f }
        repeat(53) { i ->
            m.target(true)
            feed(m,1,pad)
            for (j in 0 until 480) {
                val x = out[j*2]-1100
                val frame = i*480+j
                if(frame<12500) assertTrue(x>=0) else assertTrue(x<=0)
                if(frame==12500) assertEquals(0,x)
            }
        }
        assertEquals(-3300,out.last().toInt())
    }
}
