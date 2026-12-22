package fr.corbetq.plaza

import org.junit.Assert.*
import org.junit.Test
import kotlin.math.pow

class ConsoleSkinTest {
    private fun luminance(rgb: Int): Double {
        fun channel(bit: Int): Double {
            val x = ((rgb ushr bit) and 255) / 255.0
            return if (x <= 0.04045) x / 12.92 else ((x + 0.055) / 1.055).pow(2.4)
        }
        return channel(16)*0.2126 + channel(8)*0.7152 + channel(0)*0.0722
    }
    @Test fun palettesAreLegibleAndSatinIsUnchanged() {
        for (dark in listOf(false,true)) {
            for (id in listOf("satin","cel","flat","")) assertNull(ConsoleSkin.find(id,dark))
            for (id in listOf("nes","snes","gb","vb","n64","wii","3ds","wiiu","switch")) {
                val s = requireNotNull(ConsoleSkin.find(id,dark))
                assertSame(s,ConsoleSkin.find(id,dark))
                fun checkPair(text: Int, fill: Int) {
                    val a = luminance(text)+0.05
                    val b = luminance(fill)+0.05
                    assertTrue("$id dark=$dark", maxOf(a,b)/minOf(a,b) >= 4.5)
                }
                checkPair(s.onPrimary,s.primary)
                checkPair(s.accent,s.selected)
                checkPair(s.ink,s.selected)
                for (bg in listOf(s.card,s.paper)) {
                    checkPair(s.ink,bg)
                    checkPair(s.muted,bg)
                    checkPair(s.accent,bg)
                }
            }
        }
    }

    @Test fun retroSurfacesUseTheSameStepsAsThePortraits() {
        val greens = setOf(0x0b251b,0x3e6334,0x93ae3b,0xdef080)
        val reds = setOf(0,0x550000,0xaa0000,0xff0000)
        val five = (0..31).map{(it*255+15)/31}.toSet()
        for (name in listOf("nes","snes","gb","vb","n64")) for (dark in listOf(false,true)) {
            val p = requireNotNull(ConsoleSkin.find(name,dark))
            assertTrue(p.pixel)
            for(c in listOf(p.paper,p.ink,p.card,p.muted,p.edge,p.selected,p.accent,p.primary,p.onPrimary)) {
                assertEquals(255,c ushr 24)
                when(name) {
                    "gb" -> assertTrue((c and 0xffffff) in greens)
                    "vb" -> assertTrue((c and 0xffffff) in reds)
                    "n64","snes" -> for(shift in 0..16 step 8) assertTrue((c ushr shift and 255) in five)
                }
            }
        }
    }
}
