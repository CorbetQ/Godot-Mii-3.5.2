package fr.corbetq.plaza

import com.google.zxing.EncodeHintType
import com.google.zxing.ReaderException
import com.google.zxing.common.BitMatrix
import com.google.zxing.qrcode.decoder.Decoder
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import com.google.zxing.qrcode.decoder.Mode
import com.google.zxing.qrcode.decoder.Version
import com.google.zxing.qrcode.detector.Detector
import com.google.zxing.qrcode.encoder.ByteMatrix
import com.google.zxing.qrcode.encoder.Encoder
import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import java.util.Base64
import java.util.zip.CRC32
import java.util.zip.DeflaterOutputStream

/** No Android dependencies: the same export is exercised by JVM camera tests. */
internal object QrSymbol {
    private const val BORDER = 4

    // Only console requests and PlazaPass set target. Even a failed generation
    // must acknowledge the original request, so Rust can leave the pending UI.
    fun response(id: Long, field: (String) -> String, console: (String, String) -> String): String {
        val png = try {
            when (field("target")) {
                "switch", "ver3" -> console(field("base"), field("expanded")).substringBefore(':')
                else -> {
                    val text = field("text")
                    export(if (text.startsWith(AnimationQr.PREFIX)) AnimationQr.matrix(text) else matrix(text))
                }
            }
        } catch (_: Exception) { "" }
        return "$id:$png"
    }

    // Prefer stronger correction while the modules are large enough. A compact
    // invitation can afford H; don't force a full animation into a denser QR.
    private fun correction(text: String, utf8: Boolean): ErrorCorrectionLevel {
        val mode = Encoder.chooseMode(text)
        val payloadBits = when (mode) {
            Mode.NUMERIC -> (text.length * 10 + 2) / 3
            Mode.ALPHANUMERIC -> (text.length * 11 + 1) / 2
            else -> if (utf8) 12 + text.toByteArray().size * 8 else text.length * 8
        }
        fun fits(v: Int, level: ErrorCorrectionLevel): Boolean {
            val version = Version.getVersionForNumber(v)
            val capacity = version.totalCodewords - version.getECBlocksForLevel(level).totalECCodewords
            return 4 + mode.getCharacterCountBits(version) + payloadBits <= capacity * 8
        }
        return when {
            fits(10, ErrorCorrectionLevel.H) -> ErrorCorrectionLevel.H
            fits(20, ErrorCorrectionLevel.Q) -> ErrorCorrectionLevel.Q
            fits(40, ErrorCorrectionLevel.M) -> ErrorCorrectionLevel.M
            else -> ErrorCorrectionLevel.L
        }
    }

    private fun raster(code: ByteMatrix, pitch: Int): BitMatrix {
        val bits = BitMatrix((code.width + 2 * BORDER) * pitch)
        for (y in 0 until code.height) for (x in 0 until code.width) {
            if (code[x, y].toInt() != 0)
                bits.setRegion((x + BORDER) * pitch, (y + BORDER) * pitch, pitch, pitch)
        }
        return bits
    }

    private fun readable(bits: BitMatrix, text: String): Boolean = try {
        Decoder().decode(Detector(bits).detect().bits).text == text
    } catch (_: ReaderException) { false }

    fun matrix(text: String): BitMatrix {
        require(text.length in 1..7089)
        val utf8 = text.any { it.code > 127 }
        val level = correction(text, utf8)
        val hints = mutableMapOf<EncodeHintType, Any>()
        if (utf8) hints[EncodeHintType.CHARACTER_SET] = "UTF-8"
        // Repetitive data can spoof a finder pattern. Prefer ZXing's best
        // mask, retry the others only on a failed camera-scale read-back.
        var automatic = -1
        var fullSize: BitMatrix? = null
        var pure: ByteMatrix? = null
        for (mask in -1..7) {
            if (mask >= 0) {
                if (mask == automatic) continue
                hints[EncodeHintType.QR_MASK_PATTERN] = mask
            }
            val qr = Encoder.encode(text, level, hints)
            if (mask < 0) automatic = qr.maskPattern
            val code = qr.matrix
            val bits = raster(code, 1024 / (code.width + 2 * BORDER))
            if (readable(bits, text)) {
                if (readable(raster(code, 3), text)) return bits
                if (fullSize == null) fullSize = bits
            }
            if (pure == null) pure = code
        }
        fullSize?.let { return it }
        // Keep file sharing possible for dense animations if camera detection
        // fails, but only after verifying the exact encoded modules.
        val code = requireNotNull(pure)
        val bare = BitMatrix(code.width)
        for (y in 0 until code.width) for (x in 0 until code.width)
            if (code[x, y].toInt() != 0) bare.set(x, y)
        check(Decoder().decode(bare).text == text)
        return raster(code, 1024 / (code.width + 2 * BORDER))
    }

    // The top-left finder begins exactly four modules from either edge.
    fun gridSize(width: Int, firstBlack: Int): Int? {
        val pitch = firstBlack / BORDER
        if (pitch < 1 || firstBlack % BORDER != 0 || width % pitch != 0) return null
        return (width / pitch).takeIf { it in 29..185 && (it - 29) % 4 == 0 }
    }

    // PNG grayscale 1-bit, no alpha or colour management. Stream packed rows
    // instead of building two full-size ARGB surfaces just to save a QR.
    fun export(bits: BitMatrix): String {
        val output = ByteArrayOutputStream()
        val out = DataOutputStream(output)
        fun chunk(type: String, data: ByteArray) {
            val tag = type.toByteArray(Charsets.US_ASCII)
            out.writeInt(data.size)
            out.write(tag)
            out.write(data)
            out.writeInt(CRC32().apply { update(tag); update(data) }.value.toInt())
        }
        out.writeLong(0x89504E470D0A1A0AuL.toLong())
        val header = ByteArrayOutputStream()
        DataOutputStream(header).apply {
            writeInt(bits.width)
            writeInt(bits.height)
            write(byteArrayOf(1, 0, 0, 0, 0))
        }
        chunk("IHDR", header.toByteArray())
        val compressed = ByteArrayOutputStream()
        DeflaterOutputStream(compressed).use { stream ->
            val row = ByteArray(1 + (bits.width + 7) / 8)
            for (y in 0 until bits.height) {
                row.fill(-1)
                row[0] = 0 // No PNG filter.
                for (x in 0 until bits.width) if (bits[x, y]) {
                    val i = 1 + x / 8
                    row[i] = (row[i].toInt() xor (128 ushr (x % 8))).toByte()
                }
                stream.write(row)
            }
        }
        chunk("IDAT", compressed.toByteArray())
        chunk("IEND", byteArrayOf())
        return Base64.getEncoder().encodeToString(output.toByteArray())
    }
}
