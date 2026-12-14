package fr.corbetq.plaza

import org.junit.Assert.*
import org.junit.Test

class SingleUseTest {
    @Test fun resultIsDeliveredOnce() {
        val slot=SingleUse<String>()
        val id=slot.offer("photo")
        assertNull(slot.take(0L))
        assertEquals("photo",slot.take(id))
        assertNull(slot.take(id))
    }
    @Test fun staleTimeoutCannotConsumeNextPortrait() {
        val slot=SingleUse<String>()
        val previous=slot.offer("first")
        val next=slot.offer("second")
        assertNull(slot.take(previous))
        assertEquals("second",slot.take(next))
    }
}
