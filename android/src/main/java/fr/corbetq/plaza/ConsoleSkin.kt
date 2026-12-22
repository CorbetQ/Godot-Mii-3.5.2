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
            "nes" to skin(0,"A8CCEC ECEEEC 000000 001E74 000000 001E74 ECDC78 982220 ECEEEC",pixel=true),
            "snes" to skin(0,"DED6F7 FFF7EF 211942 52427B 3A295A 4A2184 FFDE8C 52318C FFF7EF",pixel=true),
            "gb" to skin(0,"93AE3B DEF080 0B251B 0B251B 0B251B 0B251B 93AE3B 0B251B DEF080",pixel=true),
            "vb" to skin(0,"000000 000000 FF0000 FF0000 AA0000 FF0000 000000 FF0000 000000",pixel=true),
            "n64" to skin(0,"10214A 213A6B FFFFFF C5E6FF 081029 FFDE42 29427B FFCE31 081942",pixel=true),
            "wii" to skin(22,"e3fafa ffffff 233d40 415b60 91b4b6 006045 c0f6dd 006449 ffffff",gloss=true),
            "3ds" to skin(6,"b0f4e3 f4fff7 17372b 31574a 5b9984 114f37 ffe6bc 176345 ffffff",gloss=true),
            "wiiu" to skin(15,"e6fac8 ffffff 263c0a 405727 9cc064 285600 f9ef87 386700 ffffff",gloss=true),
            "switch" to skin(2,"eceff0 ffffff 202329 474e55 b9c4c6 005465 c8f9fa c41220 ffffff")
        )
        private val night = mapOf(
            "nes" to skin(0,"001E74 001E74 ECEEEC A8CCEC A8CCEC ECDC78 000000 982220 ECEEEC",pixel=true),
            "snes" to skin(0,"191031 312152 FFF7EF D6C5EF 9484C5 FFDE8C 422963 3A216B FFF7EF",pixel=true),
            "gb" to skin(0,"0B251B 0B251B DEF080 93AE3B 93AE3B DEF080 3E6334 DEF080 0B251B",pixel=true),
            "wii" to skin(22,"113536 1b4546 f4ffff bbe2df 64989a 96ffe0 0b5949 006449 ffffff",gloss=true),
            "3ds" to skin(6,"092d24 163d30 f1fff9 addec8 548666 ffe6bc 205638 176345 ffffff",gloss=true),
            "wiiu" to skin(15,"1c2b0d 273c14 f9ffe1 cce59a 73974e f9ef87 39521d 386700 ffffff",gloss=true),
            "switch" to skin(2,"202225 2a2d31 f5f8fa c6cbd2 60676b 64f3f6 10444d c41220 ffffff")
        )
        fun find(style: String, dark: Boolean): ConsoleSkin? =
            if (dark) night[style] ?: light[style] else light[style]
    }
}
