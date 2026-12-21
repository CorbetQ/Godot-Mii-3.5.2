package fr.corbetq.plaza

import org.junit.Test
import org.junit.Assert.*

class BudgetTest {
    @Test fun batteryChoiceAndThermalProtection() {
        for (follow in listOf(false,true)) {
            assertFalse(Budget.limit(false,false,follow))
            assertTrue(Budget.limit(false,true,follow))
            assertTrue(Budget.limit(true,true,follow))
            assertEquals(follow,Budget.limit(true,false,follow))
        }
        assertTrue(Budget.interval(2,true,true)>Budget.interval(2,false,true))
    }
    @Test fun fixedScenesAndFinishedClipsHaveNoClock() {
        assertFalse(Budget.nextFrame(false,false,false,0.0,true,0f))
        assertFalse(Budget.nextFrame(false,false,false,3.0,false,3.0f))
        assertTrue(Budget.nextFrame(false,true,false,0.0,false,20f))
        assertTrue(Budget.nextFrame(true,false,false,0.0,false,20f))
        assertTrue(Budget.nextFrame(false,false,true,0.0,false,20f))
        assertTrue(Budget.nextFrame(false,false,false,3.0,true,100f))
    }
}

class FrameBudgetTest {
    @Test fun adaptationHasBoundsAndHysteresis() {
        val fixed=FrameBudget(30,false)
        val live=FrameBudget(60,true)
        assertEquals(34L,fixed.gestureInterval)
        assertEquals(17L,live.gestureInterval)
        assertEquals(9L,FrameBudget(120,true).gestureInterval)
        repeat(19) { assertFalse(live.sample(160,100)) }
        assertTrue(live.sample(105,100))
        assertEquals(88,live.percent)
        repeat(120) { live.sample(120,100);fixed.sample(300,100) }
        assertEquals(64,live.percent)
        assertEquals(100,fixed.percent)
        repeat(49) { assertFalse(live.sample(10,100)) }
        assertTrue(live.sample(10,100))
        assertEquals(70,live.percent)
        repeat(500) { live.sample(4,100) }
        assertEquals(100,live.percent)
    }
}
