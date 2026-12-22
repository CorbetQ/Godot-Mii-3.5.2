package fr.corbetq.plaza

import org.junit.Assert.*
import org.junit.Test

class PixelIconsTest {
    private val styles = listOf("nes", "snes", "gb", "vb", "n64")
    private val icons = """
        arcade body brand brows center closet countdown editor eyes face file gallery
        glasses hair handheld home library moon mouth music muted nose photo plus
        portrait qr quality reading receive rotate scan search settings share sound
        star trash turn wifi
    """.trim().split(Regex("\\s+"))

    @Test fun allMenuSpritesHaveDistinctShapesAndUseConsolePalettes() {
        val greens = setOf(0x0b251b, 0x3e6334, 0x93ae3b, 0xdef080)
        val reds = setOf(0x000000, 0x550000, 0xaa0000, 0xff0000)
        val fiveBits = (0..31).map { (it * 255 + 15) / 31 }.toSet()
        for (style in styles) for (tint in listOf(-1, 0xff000000.toInt())) {
            val seen = mutableSetOf<List<Int>>()
            for (name in icons) {
                val image = requireNotNull(PixelIcons.raster(style, name, tint)) { "$style/$name" }
                assertEquals(PixelIcons.SIDE * PixelIcons.SIDE, image.size)
                assertTrue("$style/$name duplicate", seen.add(image.toList()))
                assertTrue(image.count { it != 0 } >= 20)
                assertTrue(0 in image)
                val colors = image.filter { it != 0 }.toSet()
                for (color in colors) {
                    assertEquals(255, color ushr 24)
                    when (style) {
                        "nes" -> assertTrue(colors.size <= 3)
                        "gb" -> assertTrue((color and 0xffffff) in greens)
                        "vb" -> assertTrue((color and 0xffffff) in reds)
                        else -> for (bit in 0..16 step 8) assertTrue(((color ushr bit) and 255) in fiveBits)
                    }
                }
            }
        }
        assertNull(PixelIcons.raster("satin", "arcade", -1))
        assertNull(PixelIcons.raster("nes", "unknown", -1))
    }

    @Test fun pairedControlsAreMirroredAndKeepTheirContrastTint() {
        val n = PixelIcons.SIDE
        val ink = 0xff0b251b.toInt()
        fun mark(id: String) = requireNotNull(PixelIcons.raster("gb", id, ink))
        for ((left, right) in listOf("‹" to "›", "↶" to "↷", "up" to "down")) {
            val a = mark(left)
            val b = mark(right)
            assertEquals(setOf(0, ink), a.toSet())
            for (y in 0 until n) for (x in 0 until n) {
                val mirror = if (left == "up") (n - 1 - y) * n + x else y * n + n - 1 - x
                assertEquals(a[y * n + x], b[mirror])
            }
        }
        assertFalse(mark("+").contentEquals(mark("−")))
        assertFalse(mark("check").contentEquals(mark("close")))
    }

    @Test fun scalingAfterPaddingKeepsWholeCells() {
        for (size in 1..220) {
            val span = PixelIcons.span(size)
            assertTrue(span in 1..size)
            if (size >= PixelIcons.SIDE) assertEquals(0, span % PixelIcons.SIDE)
            assertTrue(size - span < PixelIcons.SIDE)
        }
    }
}
