package fr.corbetq.plaza

/** Static palettes. Models and image data (including QR and colour pickers) remain independent.
 * Fields are opaque sRGB. Foreground pairs are exercised by ConsoleSkinTest. */
internal class ConsoleSkin private constructor(
    val radius: Int, val pixel: Boolean, val gloss: Boolean,
    val paper: Int, val card: Int, val ink: Int, val muted: Int, val edge: Int,
    val accent: Int, val selected: Int, val primary: Int, val onPrimary: Int
) {
    companion object {
        private fun skin(radius: Int, colors: String, pixel: Boolean = false, gloss: Boolean = false): ConsoleSkin {
            val p = colors.split(' ').map { it.toInt(16) or (255 shl 24) }
            return ConsoleSkin(radius,pixel,gloss,p[0],p[1],p[2],p[3],p[4],p[5],p[6],p[7],p[8])
        }
        // Page, card, text, secondary text, border, selection text, selection fill, action, action text.
        private val light = mapOf(
            "nes" to skin(0,"b8d8ff ffffff 101033 222766 101033 103090 fff2a0 b51412 ffffff",pixel=true),
            "snes" to skin(4,"ded5fa fffaff 302450 514370 8165ac 572198 f1ddff 5e3596 ffffff",pixel=true),
            "gb" to skin(0,"accb69 e1eea4 142e21 142e21 486d40 142e21 accb69 142e21 e1eea4",pixel=true),
            "vb" to skin(0,"000000 210000 ff6864 ff6864 a30000 ffb4ae 4d0000 ff6864 000000",pixel=true),
            "n64" to skin(7,"153378 152852 ffffd9 c9dcff 668bd0 ffe04c 214587 f7c325 15203b"),
            "wii" to skin(22,"e3fafa ffffff 233d40 415b60 91b4b6 006045 c0f6dd 006449 ffffff",gloss=true),
            "3ds" to skin(6,"b0f4e3 f4fff7 17372b 31574a 5b9984 114f37 ffe6bc 176345 ffffff",gloss=true),
            "wiiu" to skin(15,"e6fac8 ffffff 263c0a 405727 9cc064 285600 f9ef87 386700 ffffff",gloss=true),
            "switch" to skin(2,"eceff0 ffffff 202329 474e55 b9c4c6 005465 c8f9fa c41220 ffffff")
        )
        private val night = mapOf(
            "nes" to skin(0,"101033 172255 ffffff b8d8ff b8d8ff fff2a0 103090 b51412 ffffff",pixel=true),
            "snes" to skin(4,"1e1339 302450 fffaff ded5fa 8165ac f1ddff 572198 d8c2ff 302450",pixel=true),
            "gb" to skin(0,"142e21 142e21 e1eea4 accb69 486d40 e1eea4 486d40 accb69 142e21",pixel=true),
            "wii" to skin(22,"113536 1b4546 f4ffff bbe2df 64989a 96ffe0 0b5949 006449 ffffff",gloss=true),
            "3ds" to skin(6,"092d24 163d30 f1fff9 addec8 548666 ffe6bc 205638 176345 ffffff",gloss=true),
            "wiiu" to skin(15,"1c2b0d 273c14 f9ffe1 cce59a 73974e f9ef87 39521d 386700 ffffff",gloss=true),
            "switch" to skin(2,"202225 2a2d31 f5f8fa c6cbd2 60676b 64f3f6 10444d c41220 ffffff")
        )
        fun find(style: String, dark: Boolean): ConsoleSkin? =
            if (dark) night[style] ?: light[style] else light[style]
    }
}
