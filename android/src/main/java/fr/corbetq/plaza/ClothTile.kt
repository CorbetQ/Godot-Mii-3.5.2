package fr.corbetq.plaza

import android.graphics.Bitmap

/** Area average the centre square on the picker worker before crossing JNI.
 * Weight RGB by coverage so transparent backgrounds never darken the edges. */
internal object ClothTile {
    fun rgba(source: Bitmap): ByteArray {
        val n = minOf(source.width, source.height)
        val pixels = IntArray(n * n)
        source.getPixels(pixels, 0, n, (source.width - n) / 2, (source.height - n) / 2, n, n)
        val out = ByteArray(12 * 12 * 4)
        for (j in 0..11) for (i in 0..11) {
            val left = i * n / 12
            val top = j * n / 12
            val right = maxOf(left + 1, (i + 1) * n / 12)
            val bottom = maxOf(top + 1, (j + 1) * n / 12)
            var r = 0L
            var g = 0L
            var b = 0L
            var a = 0L
            for (y in top until bottom) for (x in left until right) {
                val p = pixels[y * n + x]
                val alpha = (p ushr 24).toLong()
                a += alpha
                r += ((p ushr 16) and 255) * alpha
                g += ((p ushr 8) and 255) * alpha
                b += (p and 255) * alpha
            }
            if (a == 0L) continue
            val at = (j * 12 + i) * 4
            out[at] = (r / a).toByte()
            out[at + 1] = (g / a).toByte()
            out[at + 2] = (b / a).toByte()
            out[at + 3] = (a / ((right - left) * (bottom - top))).toByte()
        }
        return out
    }
}
