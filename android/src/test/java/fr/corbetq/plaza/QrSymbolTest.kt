package fr.corbetq.plaza

import com.google.zxing.RGBLuminanceSource
import com.google.zxing.Result
import com.google.zxing.ResultMetadataType
import org.junit.Assert.*
import org.junit.Test
import ar.com.hjg.pngj.PngReader
import java.io.File
import java.util.Base64
import java.util.Random
import ar.com.hjg.pngj.ImageLineInt

class QrSymbolTest {
    private class Raster(val width: Int, val pixels: IntArray) {
        fun getRGB(x: Int, y: Int) = pixels[y * width + x]
    }

    private fun png(encoded: String, name: String): Raster {
        val raw = Base64.getDecoder().decode(encoded)
        assertEquals(1, raw[24].toInt()) // Bit depth.
        assertEquals(0, raw[25].toInt()) // Grayscale.
        val reader = PngReader(raw.inputStream())
        val w = reader.imgInfo.cols
        assertEquals(w, reader.imgInfo.rows)
        val img = Raster(w, IntArray(w * w))
        for (y in 0 until w) {
            val row = (reader.readRow() as ImageLineInt).scanline
            for (x in 0 until w) img.pixels[y * w + x] = if (row[x] == 0) 0xff000000.toInt() else -1
        }
        reader.end()
        System.getenv("PLAZA_QR_PROOFS")?.let {
            val folder = File(it).apply { mkdirs() }
            File(folder, "$name.png").writeBytes(raw)
        }
        println("$name — ${img.width}px, ${raw.size} octets")
        return img
    }

    private fun grid(img: Raster): Int {
        val quiet = (0 until img.width).first { img.getRGB(it, it) == 0xff000000.toInt() }
        val count = requireNotNull(QrSymbol.gridSize(img.width, quiet))
        assertEquals(4 * (img.width / count), quiet)
        for (i in 0 until quiet) for (j in 0 until img.width) {
            check(img.getRGB(i, j) == -1 && img.getRGB(j, i) == -1)
            check(img.getRGB(img.width - i - 1, j) == -1 && img.getRGB(j, img.width - i - 1) == -1)
        }
        return count
    }

    private fun scan(img: Raster): Result {
        val w = img.width
        val pixels = img.pixels
        return AnimationQr.scan(RGBLuminanceSource(w, w, pixels))
    }

    // Quarter turn, grey paper, reduced contrast and nine erased modules.
    private fun degraded(img: Raster, count: Int): Result {
        val pitch = img.width / count
        val edge = count * 3
        val pixels = IntArray(edge * edge)
        for (y in 0 until edge) for (x in 0 until edge) {
            val dark = img.getRGB(x / 3 * pitch + pitch / 2, y / 3 * pitch + pitch / 2) != -1
            val erase = x / 3 in 12..14 && y / 3 in 11..13
            pixels[x * edge + edge - 1 - y] = if (dark && !erase) 0xff373737.toInt() else 0xffd0d0d0.toInt()
        }
        return AnimationQr.scan(RGBLuminanceSource(edge, edge, pixels))
    }

    private fun payload(n: Int): String =
        Base64.getEncoder().encodeToString(ByteArray(n).also { Random(n.toLong()).nextBytes(it) })

    @Test fun textRoutesIncludingMissingTarget() {
        for ((text, level) in listOf(
            "LOCAL1:192.0.2.1:34000:Plaza-TEST" to "H",
            "PASS1:" + payload(54) to "H",
            "LOOK1:" + payload(144) to "Q",
            "MP1:" + payload(518) to "M",
            "ANIM1:" + payload(2025) to "L",
            "LOCAL1:192.0.2.42:34001:Été" to "H"
        )) {
            val kind = text.substringBefore(':')
            val req = mutableMapOf("text" to text)
            if (kind == "PASS1") req["target"] = "pass"
            val response = QrSymbol.response(3300000000L, { req[it].orEmpty() }) { _, _ -> error("console") }
            assertEquals("3300000000", response.substringBefore(':'))
            val img = png(response.substringAfter(':'), if ('É' in text) "unicode" else kind)
            val count = grid(img)
            val decoded = scan(img)
            assertEquals(text, decoded.text)
            assertEquals(level, decoded.resultMetadata[ResultMetadataType.ERROR_CORRECTION_LEVEL])
            assertEquals(text, degraded(img, count).text)
        }
    }

    @Test fun consolePngRetainsOpaqueBytes() {
        for ((target, size) in listOf("ver3" to 112, "switch" to 144)) {
            val bytes = ByteArray(size) { (it * 37 + 9).toByte() }
            val req = mapOf("target" to target, "base" to "test-base", "expanded" to "test-expanded")
            val response = QrSymbol.response(41, { req[it].orEmpty() }) { base, expanded ->
                assertEquals(req["base"], base)
                assertEquals(req["expanded"], expanded)
                QrSymbol.export(Legacy.render(bytes)) + ":inspection-data"
            }
            assertTrue(response.startsWith("41:"))
            val img = png(response.substringAfter(':'), target)
            val count = grid(img)
            assertEquals(if (target == "switch") 57 else 53, count)
            for (decoded in listOf(scan(img), degraded(img, count))) {
                val segments = decoded.resultMetadata[ResultMetadataType.BYTE_SEGMENTS] as List<*>
                assertArrayEquals(bytes, segments.single() as ByteArray)
                assertEquals("M", decoded.resultMetadata[ResultMetadataType.ERROR_CORRECTION_LEVEL])
            }
        }
    }

    @Test fun failedGenerationStillAcknowledgesCorrectId() {
        for (bad in listOf("", "ANIM1:" + "a".repeat(2701), "MP1:" + "a".repeat(3000))) {
            assertEquals("73:", QrSymbol.response(73, { if (it == "text") bad else "" }) { _, _ -> "" })
        }
        assertNull(QrSymbol.gridSize(760, 53))
    }
}
