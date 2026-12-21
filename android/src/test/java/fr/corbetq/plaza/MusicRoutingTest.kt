package fr.corbetq.plaza

import fr.corbetq.plaza.MusicRouting.Source
import org.junit.Assert.*
import org.junit.Test

class MusicRoutingTest {
    private val routing = MusicRouting()
    private fun select(
        custom: Boolean = false, explicit: Boolean = false, active: Boolean = true,
        level: Float = .8f, adaptive: Boolean = false, film: Boolean = false
    ) = routing.select(active,level,adaptive,custom,film,explicit)

    @Test fun personalThenResetRecoversLostFocusWithoutOverridingMute() {
        assertTrue(select(custom = true).request)
        routing.focus(true)
        assertTrue(select(custom = true).audible)
        routing.focus(false)
        val reset = select(explicit = true)
        assertTrue(reset.renew && reset.request && !reset.audible)
        assertEquals(Source.HOME, reset.source)
        assertFalse(select().request)
        routing.focus(true)
        assertTrue(select().audible)
        val silent = select(level = 0f, explicit = true)
        assertEquals(Source.OFF, silent.source)
        assertFalse(routing.requested)
    }

    @Test fun pauseAndHeadphoneRemovalDoNotReactToAStaleGain() {
        select()
        routing.focus(true)
        assertFalse(select(active = false).audible)
        routing.focus(true)
        assertFalse(select(active = false).audible)
        assertFalse(select(active = true).audible)
        routing.focus(true)
        assertTrue(select().audible)
    }

    @Test fun filmOverridesMusicOnlyDuringPreview() {
        assertEquals(Source.PERSONAL, select(custom = true).source)
        routing.focus(true)
        assertEquals(Source.SCORE, select(custom = true, adaptive = true).source)
        assertEquals(Source.FILM, select(custom = true, film = true).source)
        assertEquals(Source.PERSONAL, select(custom = true).source)
        assertEquals(Source.FILM, select(film = true, level = 0f).source)
        assertTrue(routing.requested)
        assertEquals(Source.OFF, select(level = 0f).source)
        assertFalse(routing.requested)
    }

    @Test fun delayedLoadAndRepeatedResetLeaveExactlyOneLoop() {
        var next = 0
        val live = mutableSetOf<Int>()
        var gain = 0f
        val loop = HomeVoice(
            { level -> gain = level; (++next).also { live.add(it) } },
            { id -> assertTrue(live.remove(id)) },
            { id, level -> assertTrue(id in live); gain = level }
        )
        loop.select(.25f)
        assertTrue(live.isEmpty())
        loop.loaded(true)
        loop.select(0f)
        assertTrue(live.isEmpty())
        loop.select(.25f, restart = true)
        repeat(30) { loop.select(.7f) }
        assertEquals(setOf(1), live)
        assertEquals(.7f, gain)
        loop.select(.7f, restart = true)
        assertEquals(setOf(2), live)
        loop.select(0f)
        assertTrue(live.isEmpty())
    }

    @Test fun decoderOrPlayFailureRequestsSynthesisOnlyWhenAudible() {
        val loop = HomeVoice({ 0 }, {}, { _, _ -> })
        loop.loaded(false)
        assertFalse(loop.select(.8f))
        assertTrue(loop.select(0f))
        loop.loaded(true)
        assertFalse(loop.select(.8f))
    }
}
