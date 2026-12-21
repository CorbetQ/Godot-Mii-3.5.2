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
}
