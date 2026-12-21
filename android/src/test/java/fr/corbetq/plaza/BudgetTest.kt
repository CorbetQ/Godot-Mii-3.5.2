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
