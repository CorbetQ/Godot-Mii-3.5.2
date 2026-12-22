package fr.corbetq.plaza

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.drawable.Drawable
import android.util.LruCache

/** Hand-drawn sprites shared by the toolbar, navigation, menus and editor.
 * Source cells are square and never filtered. Cache only the small source tile,
 * never the stretched result or a mutable Drawable owned by an ImageView. */
internal object PixelIcons {
    const val SIDE = 14
    private data class Key(val style: String, val name: String, val tint: Int)
    private val cache by lazy { LruCache<Key, Bitmap>(144) }

    fun drawable(style: String, name: String, tint: Int, size: Int): Drawable? {
        if (style !in profiles || name.isEmpty() || size < 1) return null
        val key = Key(style, name, tint)
        val image = cache.get(key) ?: run {
            val pixels = raster(style, name, tint) ?: return null
            Bitmap.createBitmap(pixels, SIDE, SIDE, Bitmap.Config.ARGB_8888)
                .also { cache.put(key, it) }
        }
        return object : Drawable() {
            private val paint = Paint(0).apply {
                isFilterBitmap = false
                isAntiAlias = false
                isDither = false
            }
            private val area = Rect()

            override fun onBoundsChange(bounds: Rect) {
                val limit = minOf(bounds.width(), bounds.height())
                val side = span(limit)
                val x = bounds.left + (bounds.width() - side) / 2
                val y = bounds.top + (bounds.height() - side) / 2
                area.set(x, y, x + side, y + side)
            }

            override fun draw(canvas: Canvas) = canvas.drawBitmap(image, null, area, paint)
            override fun getIntrinsicWidth() = size
            override fun getIntrinsicHeight() = size
            override fun getAlpha() = paint.alpha
            override fun setAlpha(alpha: Int) { paint.alpha = alpha; invalidateSelf() }
            override fun setColorFilter(filter: ColorFilter?) { paint.colorFilter = filter; invalidateSelf() }
            @Deprecated("Drawable opacity is unused")
            override fun getOpacity() = PixelFormat.TRANSLUCENT
        }
    }

    // Below 14 physical pixels an integral step is impossible. Keep the
    // complete mark visible even in a very narrow chip.
    internal fun span(limit: Int) = if (limit < SIDE) limit.coerceAtLeast(0) else limit / SIDE * SIDE

    private val profiles = setOf("nes", "snes", "gb", "vb", "n64")

    // NES swatch, then shadow, body and detail for the two 15-bit profiles.
    private enum class Hue(val flat: Int, val shadow: Int, val mid: Int, val detail: Int) {
        RED(0xec6a64, 0x9c294a, 0xf74242, 0xffc631),
        ROSE(0xec58b4, 0xa5296b, 0xff609c, 0x42c6ff),
        GOLD(0xd48820, 0xbd5210, 0xffbd19, 0xff5263),
        GREEN(0x38cc6c, 0x08735a, 0x31ce73, 0xffde42),
        SKY(0x4c9aec, 0x3129a5, 0x298cef, 0xff525a),
        STEEL(0x989698, 0x4a4294, 0x84a5ce, 0xffab29),
        COCOA(0xd48820, 0x6b314a, 0xbd6331, 0xffde31),
        VIOLET(0xb062ec, 0x63317b, 0x945aff, 0xff9431),
        MARK(0, 0, 0, 0)
    }

    private fun channel5(value: Int): Int = ((value * 31 + 127) / 255 * 255 + 15) / 31
    private fun blend(from: Int, to: Int, weight: Int): Int {
        fun channel(bit: Int) = channel5(
            (((from shr bit) and 255) * (16 - weight) + ((to shr bit) and 255) * weight) / 16
        )
        return (channel(16) shl 16) or (channel(8) shl 8) or channel(0)
    }

    // Index 0 is transparent. The same outline can face a light card,
    // a dark task bar or an inverted primary button.
    private fun colors(style: String, hue: Hue, tint: Int): IntArray {
        val r = tint shr 16 and 255
        val g = tint shr 8 and 255
        val b = tint and 255
        val light = if (style == "vb") r >= 170 else 3 * r + 6 * g + b >= 1280
        val table = when (style) {
            "gb" -> intArrayOf(0, 0x0b251b, 0x0b251b, 0x93ae3b, 0x3e6334, 0xdef080, 0xdef080, 0x3e6334)
            "vb" -> intArrayOf(0, 0, 0, 0xaa0000, 0x550000, 0xaa0000, 0xff0000, 0x550000)
            "nes" -> intArrayOf(0, 0, 0, hue.flat, 0, 0xeceeec, 0xeceeec, 0xeceeec)
            else -> {
                val ink = if (style == "n64") 0x08103a else 0x21103a
                intArrayOf(0, ink, ink, blend(hue.mid, hue.mid, 0), blend(hue.shadow, hue.shadow, 0),
                    blend(hue.mid, 0xffffff, 9), 0xffffff, blend(hue.detail, hue.detail, 0),
                    blend(hue.mid, 0xffffff, 4), blend(hue.mid, hue.shadow, 7))
            }
        }
        if (light) table[1] = if (style == "n64") blend(hue.mid, 0xffffff, 11) else table[6]
        for (i in 1 until table.size) table[i] = table[i] or (255 shl 24)
        return table
    }

    private val aliases = mapOf(
        "‹" to "back", "›" to "next", "left" to "back", "right" to "next",
        "↶" to "undo", "↷" to "redo", "+" to "zoom_in", "−" to "minus", "-" to "minus",
        "✓" to "check", "×" to "close", "▲" to "up", "▼" to "down",
        "▶" to "play", "■" to "stop", "⏸" to "pause", "new" to "plus",
        "camera" to "photo", "book" to "reading", "delete" to "trash"
    )

    /** Row-major ARGB, independent of Android so the art can be checked on the JVM. */
    internal fun raster(style: String, name: String, tint: Int): IntArray? {
        if (style !in profiles) return null
        val symbol = aliases[name] ?: name
        val source = when (symbol) {
            "next" -> "back"
            "redo" -> "undo"
            "down" -> "up"
            "arcade" -> if (style == "snes") "arcade" else "arcade_$style"
            else -> symbol
        }
        val tile = art[source] ?: return null
        val table = colors(style, tile.hue, tint)
        val pixels = IntArray(SIDE * SIDE)
        val x0 = (SIDE - tile.rows.first().length) / 2
        val y0 = (SIDE - tile.rows.size) / 2
        for ((j, row) in tile.rows.withIndex()) {
            val y = if (symbol == "down") SIDE - 1 - y0 - j else y0 + j
            for (i in row.indices) {
                val x = if (symbol == "next" || symbol == "redo") SIDE - 1 - x0 - i else x0 + i
                val cell = row[i]
                if (cell == '.') continue
                val odd = (x + y) and 1 != 0
                val entry = when (cell) {
                    '#' -> 1
                    'x' -> 2
                    'o' -> when {
                        // Diagonal facets on the 64-bit menu badges. The
                        // lower bevel darkens opposite the top-left glint.
                        style == "n64" && x + y < 10 -> 8
                        style == "n64" && x + y >= 17 -> 9
                        style == "vb" && (x + y >= 16 || y == 8 && odd) -> 4
                        else -> 3
                    }
                    's' -> if (style == "nes" && odd) 3 else 4
                    '+' -> if (style == "gb" && odd && x > 7) 3 else 5
                    'w' -> 6
                    'a' -> 7
                    else -> error("Invalid sprite cell in $name")
                }
                pixels[y * SIDE + x] = if (tile.hue == Hue.MARK) tint else table[entry]
            }
        }
        return pixels
    }

    // . clear, # outer ink, x inner ink, o body, s shadow, + gleam, w white, a accent.
    private class Tile(val hue: Hue, vararg val rows: String)
    private val art = mapOf(
        "brand" to Tile(Hue.SKY,
            "...########...", ".##wwwwwwww##.", ".#wooooooooo#.", "#woooooooooos#",
            "#woxxooooxxos#", "#woxxooooxxos#", "#woooooooooos#", "#wooxooooxoos#",
            "#woosxxxxsoos#", ".#ooooooooos#.", ".##ossssss##..", "...#ooo###....",
            "...#o##.......", "...##.........",
        ),
        "home" to Tile(Hue.RED,
            "......##......", ".....#w+#.##..", "....#w+oo#oo#.", "...#w+oooo#o#.",
            "..#w+oooooo+#.", ".#w+oooooooo#.", "#o+ooooooooos#", "#sss######sss#",
            ".##wwwwwwww##.", "..#w++xx++w#..", "..#w+xoox+w#..", "..#w+xoax+w#..",
            "..#w+xoox+w#..", "..##########..",
        ),
        "library" to Tile(Hue.SKY,
            "...########...", "..#wwwwwwww#..", "..#wxxwwxxw#..", "..#wxxwwxxw#..",
            ".##wwwwwwww##.", "#+#wxwwwwxw#+#", "#o#wwxxxxww#o#", "#o##########o#",
            "#wooooooooooo#", "#o+oxxxxxxooo#", "#ooowwwwwwooo#", "#ooooooooooss#",
            "#ssssssssssss#", ".############.",
        ),
        "plus" to Tile(Hue.GREEN,
            "....######....", "..##wwww++##..", ".#w+ooooooo+#.", ".#wooxxxxooo#.",
            "#woowxwwxooso#", "#wooxxwwxxoos#", "#woxwwwwwwxos#", "#+oxwwwwwwxos#",
            "#oosxxwwxxoss#", "#ooosxwwxosss#", ".#oooxxxxoss#.", ".#soooosssss#.",
            "..##ssssss##..", "....######....",
        ),
        "share" to Tile(Hue.SKY,
            "............##", ".........###w#", ".......##www+#", ".....##wwww+o#",
            "..###wwwwwo+o#", "##wwwwwwoo+o#.", "#wwwwwoo+ooo#.", ".##wooo++++o#.",
            "...#osw++++s#.", "...#osww++o#..", "...#sx##wws#..", "...##...##s#..",
            "..........##..",
        ),
        "settings" to Tile(Hue.STEEL,
            ".....####.....", "..##.#ww#.##..", ".#ww##++##ww#.", ".#+w++++++o+#.",
            "..#++xxxxoo#..", "##w+x....xoo##", "#w++x....xooo#", "#o+ox....xoss#",
            "##oox....xos##", "..#ooxxxxos#..", ".#o+oooossss#.", ".#oo##os##ss#.",
            "..##.#ss#.##..", ".....####.....",
        ),
        "star" to Tile(Hue.GOLD,
            "......##......", ".....#w+#.....", ".....#wo#.....", "....#w+oo#....",
            "####w+oooo####", "#wwwoooooooos#", ".#woxooooxos#.", "..#oxooooxs#..",
            "...#oooooos#..", "..#ooooooos#..", "..#oooxxoss#..", "..#os#..#ss#..",
            "..###....###..",
        ),
        "editor" to Tile(Hue.GOLD,
            "....######....", "..##wwww++##..", ".#w+ooooooo+#.", ".#woooooooos#.",
            "#woxxoooxxoss#", "#woxxoooxxoss#", "#+ooooooooo###", "#ooxooooox#wa#",
            "#oooxxxx##xa#.", ".#ooooo#wwx#..", ".#sooo#wwo#...", "..##s#wwo#....",
            "....#wo##.....", "....###.......",
        ),
        "face" to Tile(Hue.GOLD,
            "....######....", "..##wwww++##..", ".#w+ooooooos#.", ".#woooooooos#.",
            "#woxxooooxxos#", "#woxxooooxxos#", "#+oooooooooos#", "#oooxooooxoos#",
            "#oooxxxxxxoos#", "#ooooooooooss#", ".#ooooooooos#.", ".#sooooooss+#.",
            "..##ssssss##..", "....######....",
        ),
        "photo" to Tile(Hue.ROSE,
            "....#####.....", "...#w++os#.##.", ".############.", "#wwwwwwwwwwoo#",
            "#+oooxxxxooos#", "#ooox+wwoxoxs#", "#oox+wwoosxos#", "#oox+wooxsxos#",
            "#oox+ooxssxos#", "#oooxssssxoos#", "#soooxxxxosss#", ".############.",
        ),
        "closet" to Tile(Hue.GREEN,
            "...##....##...", "..#w+#..#++#..", ".#w+++##+oo+#.", "#w++++++ooooo#",
            "#wo+oooooooos#", "#ooxooooooxos#", ".##xoooooox##.", "...#oooooos#..",
            "...#oooooos#..", "...#oooooos#..", "...#oooooos#..", "...#+ooooss#..",
            "...########...",
        ),
        "arcade" to Tile(Hue.VIOLET,
            "..###....###..", ".#w++####+++#.", ".#w++++++++o#.", "#wooxoooooxoo#",
            "#ooxxxooooaos#", "#oooxoooxooos#", "#oooooooaosos#", "#oooo####ooos#",
            "#oos#....#oss#", ".###......###.",
        ),
        "arcade_nes" to Tile(Hue.RED,
            ".############.", "#wwwwwwwwwwww#", "#wxxxxxxxxxxw#", "#wxxwxxxxxxxw#",
            "#wxwwwxooxxxw#", "#wxxwxxxxooxw#", "#wxxxxxxxxxxw#", "#wwwwwwwwwwww#",
            ".############.",
        ),
        "arcade_gb" to Tile(Hue.GREEN,
            ".#########.", "#wwwwwwwww#", "#wxxxxxxx+#", "#wxooooox+#",
            "#wxowooox+#", "#wxooooox+#", "#wxxxxxxx+#", "#++++++++o#",
            "#+ox+++oxs#", "#+xxxox+os#", "#+ox++++os#", "#++o++oos#.",
            "#o++++os#..", ".#######...",
        ),
        "arcade_vb" to Tile(Hue.RED,
            "..####..####..", ".#wwww##wwww#.", ".#wooowwooos#.", ".#oxxooooxxo#.",
            "#ooxxooooxxoo#", "#ooooo##ooooo#", "#oos##..##soo#", "#os#......#so#",
            "#os#......#so#", ".##........##.",
        ),
        "arcade_n64" to Tile(Hue.STEEL,
            "..###....###..", ".#w++####+++#.", ".#w+++++oaoo#.", "#wooxoooaaaoo#",
            "#ooxxxoooaoss#", "#ooox+xxooass#", "#ooosxwwxosos#", "#oos#xwwx#oss#",
            "#os#.#oo#.#ss#", "#os#.#oo#.#ss#", ".##..#os#..##.", ".....#ss#.....",
            "......##......",
        ),
        "handheld" to Tile(Hue.SKY,
            ".############.", "#w++wwwwwwwaa#", "#wo#xxxxxx#ao#", "#xo#oo+++o#xa#",
            "#oo#o+++oo#aa#", "#ox#+++ooo#ax#", "#oo#xxxxxx#aa#", "#os#oooooo#as#",
            ".############.",
        ),
        "hair" to Tile(Hue.COCOA,
            ".....####.#...", "...##w+oo##...", "..#w+oooooo#..", ".#w+ooooooo+#.",
            ".#w++ooooooo#.", "#+o+oooooooos#", "#oooooosoosos#", "#oooooos#osos#",
            "#ooooos#.#sss#", "#oooss#...#ss#", "#oss##....#ss#", "#ss#.......#s#",
            ".#s#.......#s#", "..#.........#.",
        ),
        "brows" to Tile(Hue.COCOA,
            "...##....##...", "..#w+#..#w+#..", ".#ooo#..#ooo#.", "#ooss#..#ssoo#",
            "#ss##....##ss#", "###........###",
        ),
        "eyes" to Tile(Hue.SKY,
            "..###....###..", ".#www#..#www#.", "#wwoox##wwoox#", "#wwowx##wwowx#",
            "#wwxxx##wwxxx#", "#wwoxx##wwoxx#", ".#www#..#www#.", "..###....###..",
        ),
        "glasses" to Tile(Hue.STEEL,
            ".#####..#####.", "#wwwww##wwwww#", "#x++ooxx++oox#", "#x+oooxx+ooox#",
            "#xooox##xooox#", ".#xxx#..#xxx#.", "..###....###..",
        ),
        "body" to Tile(Hue.SKY,
            "....####....", "...#w++s#...", "...#woos#...", "...#ooos#...",
            "....####....", "..##wwww##..", ".#w+ooooos#.", "#woooooooos#",
            "#os#oooo#os#", ".##xo##ox##.", "...xo##ox...", "...xs##sx...",
            "..#oo##oo#..", "..###..###..",
        ),
        "portrait" to Tile(Hue.SKY,
            "....####....", "...#w++s#...", "..#woooos#..", "..#oxoxos#..",
            "..#ooooos#..", "...#osos#...", "....####....", "..##w++w##..",
            ".#w+ooooos#.", "#woooooooos#", "#ooooooooos#", "#ooooooooos#",
            "#ssssssssss#", ".##########.",
        ),
        "mouth" to Tile(Hue.RED,
            "..###....###..", ".#w++####+oo#.", "#woooooooooss#", "#xxxxxxxxxxxx#",
            ".#xwwwwwwwwx#.", "..#xwwwwwwx#..", "...#xxxxxx#...", "....######....",
        ),
        "nose" to Tile(Hue.GOLD,
            "....##...", "...#wo#..", "...#wo#..", "..#w+o#..",
            "..#w+o#..", ".#w+oo#..", ".#w+oo#..", "#w+oos##.",
            "#oooosso#", ".#sssoos#", "..######.",
        ),
        "gallery" to Tile(Hue.SKY,
            ".############.", "#wwwwwwwwwwww#", "#w++++o++++aw#", "#w+++ooo+++aw#",
            "#w++oxsoo+++w#", "#w+oxxxsoo+ow#", "#wooxxxxsoosw#", "#woxxxxxxossw#",
            "#wxxxxxxxsssw#", "#wwwwwwwwwwww#", ".############.",
        ),
        "music" to Tile(Hue.VIOLET,
            "..........###.", "......####wo#.", "..####w++++o#.", "..#w++++ooos#.",
            "..#oo####ooo#.", "..#os#...#os#.", "..#os#...#os#.", "..#os#.###os#.",
            "..#os##w+oos#.", ".##os##oooss#.", "#w+os#.#####..", "#ooos#........",
            "#ooss#........", ".####.........",
        ),
        "sound" to Tile(Hue.SKY,
            ".....##....#..", "....#wo#....#.", "...#w+o#.#..#.", ".##w+oo#..#..#",
            "#w++ooo#..#..#", "#oooooo#..#..#", "#ooooos#..#..#", "#sssoss#..#..#",
            ".##ooss#..#..#", "...#oss#.#..#.", "....#ss#....#.", ".....##....#..",
        ),
        "muted" to Tile(Hue.ROSE,
            ".....##.......", "....#wo#......", "...#w+o#......", ".##w+oo#.##.##",
            "#w++ooo#.##.##", "#oooooo#..###.", "#ooooos#..###.", "#sssoss#.##.##",
            ".##ooss#.##.##", "...#oss#......", "....#ss#......", ".....##.......",
        ),
        "reading" to Tile(Hue.VIOLET,
            ".####....####.", "#w+++####++w+#", "#wowwwoowwwso#", "#w+++soow++so#",
            "#wowwwoowwwso#", "#w+++soow++so#", "#wowwwoowwwso#", "#w+++soow++so#",
            "#w+++soow++so#", "#xxxxooooxxxx#", "#oooo####oooo#", ".####....####.",
        ),
        "file" to Tile(Hue.SKY,
            "#########...", "#w++++++x#..", "#w++++++xo#.", "#w++++++xoo#",
            "#w++++++xxx#", "#wxxxxxxxxo#", "#w++++++++o#", "#wxxxxxxxxo#",
            "#w++++++++o#", "#wxxxx++++o#", "#w++++++++o#", "#ooooooooos#",
            "############",
        ),
        "receive" to Tile(Hue.GREEN,
            ".....####.....", ".....#wo#.....", ".....#wo#.....", ".....#wo#.....",
            "...###wo###...", "...#woooos#...", "....#woos#....", ".....#os#.....",
            "####..##..####", "#ww#......#ww#", "#oo########oo#", "#ooooooooooos#",
            "#ssssssssssss#", ".############.",
        ),
        "search" to Tile(Hue.SKY,
            "...#####......", "..#wwwww#.....", ".#w++o+oo#....", "#w++.+.+os#...",
            "#w+.....os#...", "#w+.....os#...", "#w+.....os#...", ".#o+...os#....",
            "..#ooooo##....", "...#####wo#...", "........#wo#..", ".........#wo#.",
            "..........#os#", "...........##.",
        ),
        "trash" to Tile(Hue.ROSE,
            "....####....", "...#w++s#...", ".##########.", "#wwwwwwwwwo#",
            "############", ".#woooooos#.", ".#woxxoxos#.", ".#woxxoxos#.",
            ".#woxxoxos#.", ".#woxxoxos#.", ".#ooooooos#.", ".#ooooooos#.",
            "..########..",
        ),
        "quality" to Tile(Hue.VIOLET,
            ".....####.....", "...##w++o##...", ".##ww++++os##.", "#ww+++++++oos#",
            "#oo#++++++#ss#", "#ooo##++##sss#", "#woooo##oooss#", "#woooo#ooooss#",
            "#woooo#ooosss#", "#woooo#oossss#", ".#oooo#ossss#.", "..##oo#sss##..",
            "....##ss##....", "......##......",
        ),
        "wifi" to Tile(Hue.SKY,
            "....######....", "..##w+++++##..", ".#w+ooooooss#.", "#os########os#",
            ".#..######..#.", "...#w+oooos#..", "..#os####os#..", "...##....##...",
            ".....####.....", "....#w+os#....", ".....#os#.....", "......##......",
        ),
        "qr" to Tile(Hue.GREEN,
            "######..######", "#oooo#xx#oooo#", "#oxxo#..#oxxo#", "#oxxo#xx#oxxo#",
            "#oooo#..#oooo#", "######xx######", "......x.......", "xx..xx..##xx##",
            "######..##..##", "#oooo#xx..##..", "#oxxo#..##oo##", "#oxxo#xx..##..",
            "#oooo#..##..##", "######xx..####",
        ),
        "center" to Tile(Hue.GREEN,
            "#####....#####", "#ooo#....#ooo#", "#o##......##o#", "#o#..####..#o#",
            "###.#w++o#.###", "...#w+ooos#...", "...#ooooos#...", "...#ooooss#...",
            "###.#ssss#.###", "#o#..####..#o#", "#o##......##o#", "#ooo#....#ooo#",
            "#####....#####",
        ),
        "scan" to Tile(Hue.GREEN,
            "#####....#####", "#ooo#....#ooo#", "#o##......##o#", "#o#.##.##..#o#",
            "###.##..##.###", "....##.##.....", ".############.", ".#wwwwwwwwww#.",
            ".############.", "###.#...##.###", "#o#.###..#.#o#", "#o##......##o#",
            "#ooo#....#ooo#", "#####....#####",
        ),
        "moon" to Tile(Hue.GOLD,
            ".....####....", "...##w+#.....", "..#w+o#......", ".#w+oo#...#..",
            ".#woos#..###.", "#w+oos#...#..", "#woooos#.....", "#wooooos##...",
            "#oooooooos###", ".#ooooooooos#", ".#oooooooos#.", "..##oooss##..",
            "....#####....",
        ),
        "countdown" to Tile(Hue.RED,
            "....####....", "....#ww#....", ".....##..##.", "...######o#.",
            ".##woo+ooo#.", ".#owwxxwwo#.", "#w+wwxxww+s#", "#w+wwxxww+s#",
            "#w+wwwxxw+s#", "#w+wwwwxw+s#", ".#oowwwwoo#.", ".#soooooss#.",
            "..##ssss##..", "....####....",
        ),
        "rotate" to Tile(Hue.SKY,
            "...########...", "...#wwwwwo#...", ".#.#x++++x#...", "##.#x++++x#...",
            "##.#xoooox#...", ".#.#xoooox#...", ".#.#xoooox#.#.", ".#.#xoooox#.#.",
            "...#xoooox#.##", "...#xoooox#.##", "...#xxxxxx#.#.", "...#oowwoo#...",
            "...########...",
        ),
        "turn" to Tile(Hue.GREEN,
            "...########...", ".##wwwwwwwo##.", "#w+oo####ooos#", "#oo##....##os#",
            "#os#......#os#", "#os#....#.#os#", ".##....##.#os#", "......#o###os#",
            ".....#oooooss#", "......#osss##.", ".......##.....", "........#.....",
        ),
        "back" to Tile(Hue.MARK,
            ".......##.....", "......###.....", ".....###......", "....###.......",
            "...###........", "..###.........", "..###.........", "...###........",
            "....###.......", ".....###......", "......###.....", ".......##.....",
        ),
        "check" to Tile(Hue.MARK,
            "............##", "...........###", "..........###.", ".........###..",
            "##......###...", "###....###....", ".###..###.....", "..######......",
            "...####.......", "....##........",
        ),
        "close" to Tile(Hue.MARK,
            ".##......##.", ".###....###.", "..###..###..", "...######...",
            "....####....", "....####....", "...######...", "..###..###..",
            ".###....###.", ".##......##.",
        ),
        "up" to Tile(Hue.MARK,
            "......##......", ".....####.....", "....######....", "...###..###...",
            "..###....###..", ".###......###.", "###........###", "##..........##",
        ),
        "minus" to Tile(Hue.MARK,
            "############", "############", "############",
        ),
        "zoom_in" to Tile(Hue.MARK,
            "....###....", "....###....", "....###....", "....###....",
            "###########", "###########", "###########", "....###....",
            "....###....", "....###....", "....###....",
        ),
        "play" to Tile(Hue.MARK,
            "##........", "####......", "######....", "########..",
            "##########", "##########", "########..", "######....",
            "####......", "##........",
        ),
        "pause" to Tile(Hue.MARK,
            "####..####", "####..####", "####..####", "####..####",
            "####..####", "####..####", "####..####", "####..####",
            "####..####", "####..####",
        ),
        "stop" to Tile(Hue.MARK,
            "##########", "##########", "##########", "##########",
            "##########", "##########", "##########", "##########",
            "##########", "##########",
        ),
        "undo" to Tile(Hue.MARK,
            "....#.........", "...##.........", "..#########...", ".###########..",
            "#####....####.", ".####.....###.", "..###......###", "...##......###",
            "....#......###", "...........###", "...........###",
        ),
    )
}
