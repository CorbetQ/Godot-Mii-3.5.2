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

    @Test fun onlyTheActivePlazaOwnsTheDance() {
        routing.place("home", 500)
        assertEquals(Source.HOME, select().source)
        routing.focus(true)
        routing.place("life", null)
        assertEquals(Source.HOME, select().source)
        routing.place("life", -1)
        assertEquals(Source.OFF, select().source)
        routing.place("life", 316)
        assertEquals(Source.PLAZA, select().source)
        routing.focus(true)
        routing.place("life", -1)
        assertEquals(316, routing.population)
        for (residents in listOf(316, 700, 500, 15, 16, 0, 1)) {
            routing.place("life", residents)
            val r = select()
            assertEquals(Source.PLAZA, r.source)
            assertEquals(residents, routing.population)
            assertTrue(r.audible && !r.request && !r.reduced)
        }
        routing.place("life", null)
        assertNull(routing.population)
        assertEquals(Source.HOME, select().source)
        routing.place("life", -1)
        assertEquals(Source.OFF, select().source)
    }

    @Test fun danceRespectsPriorityRetroAndInterruptedPlayback() {
        routing.place("life", 0)
        assertEquals(Source.PLAZA, select().source)
        routing.focus(true)
        assertEquals(Source.PERSONAL, select(custom = true).source)
        assertEquals(Source.SCORE, select(adaptive = true).source)
        assertEquals(Source.FILM, select(film = true).source)
        fun other(preview:Boolean=false, retro:Boolean=false, settings:Boolean=false) =
            routing.select(true,.7f,false,false,false,preview=preview,retro=retro,homeReduced=settings)
        assertEquals(Source.HOME, other(preview = true).source)
        assertEquals(Source.HOME, other(retro = true).source)
        assertTrue(other(settings = true).reduced)
        assertFalse(select(active = false).audible)
        routing.focus(true)
        assertFalse(select().audible)
        routing.focus(true)
        assertTrue(select().audible)
        routing.focus(false)
        assertFalse(select().audible)
        assertEquals(Source.OFF, select(level = 0f).source)
        routing.place("life", 16)
        assertEquals(Source.PLAZA, select().source)
        assertEquals(16, routing.population)
        routing.place("settings", null)
        assertNull(routing.population)
        assertEquals(Source.HOME, select().source)
    }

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

    @Test fun listenToEveryArrangementWithoutEnablingItsAutomaticSwitch() {
        fun arrangement(share:Int, layer:Int, preview:Boolean) =
            routing.scoreMode(share,layer,shareEnabled=false,editorEnabled=false,preview=preview)
        for (share in 1..3) {
            assertEquals(share, arrangement(share,0,true))
            assertEquals(0, arrangement(share,0,false))
            assertEquals(share, routing.scoreMode(share,0,true,true,false))
        }
        for (part in 1..9) {
            assertEquals(10+part, arrangement(0,part,true))
            assertEquals(0, arrangement(0,part,false))
            assertEquals(10+part, routing.scoreMode(0,part,true,true,false))
        }
        assertEquals(0, arrangement(4,10,true))
        assertEquals(0, arrangement(0,0,true))
    }

    @Test fun auditionPausesPersonalMusicAndKeepsFocusAndMuteRules() {
        fun listen(reduced:Boolean=false, score:Boolean=false, gain:Float=.8f, film:Boolean=false) =
            routing.select(true,gain,score,true,film,explicit=true,homeReduced=reduced,preview=true)
        assertTrue(select(custom=true).request)
        routing.focus(true)
        for (reduced in listOf(false,true)) {
            val home = listen(reduced)
            assertEquals(Source.HOME,home.source)
            assertEquals(reduced,home.reduced)
            assertTrue(home.audible && !home.request)
        }
        assertEquals(Source.SCORE,listen(score=true).source)
        assertEquals(Source.FILM,listen(score=true,film=true).source)
        assertEquals(Source.PERSONAL,select(custom=true).source)
        routing.focus(false)
        assertTrue(listen().renew)
        assertEquals(Source.OFF,listen(gain=0f).source)
        assertFalse(routing.requested)
    }

    @Test fun settingsOnlyChangeTheIntegratedMusic() {
        for (inSettings in listOf(false, true)) {
            fun route(custom:Boolean=false, score:Boolean=false, film:Boolean=false, level:Float=.8f) =
                routing.select(true,level,score,custom,film,homeReduced=inSettings)
            val builtIn = route()
            assertEquals(Source.HOME,builtIn.source)
            assertEquals(inSettings,builtIn.reduced)
            for ((source,r) in listOf(
                Source.PERSONAL to route(custom=true),
                Source.SCORE to route(score=true,custom=true),
                Source.FILM to route(film=true,custom=true,score=true),
                Source.OFF to route(level=0f)
            )) {
                assertEquals(source,r.source)
                assertFalse(r.reduced)
            }
        }
        // Restoring from the native music dialog must select the reduced
        // arrangement before the first block, even with no previous loop.
        val restored = routing.select(true,.8f,false,false,false,true,true)
        assertTrue(restored.reduced)
        assertEquals(Source.HOME,restored.source)
    }
}
