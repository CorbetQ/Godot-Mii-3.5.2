package fr.corbetq.plaza

import com.google.zxing.*
import com.google.zxing.common.BitMatrix
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import com.google.zxing.qrcode.QRCodeWriter

internal object AnimationQr {
    const val PREFIX = "ANIM1:"
    private const val EDGE = 760
    fun scan(src: LuminanceSource, pure: Boolean = false): Result {
        val hint = if (pure) DecodeHintType.PURE_BARCODE else DecodeHintType.TRY_HARDER
        return QRCodeReader().decode(BinaryBitmap(HybridBinarizer(src)), mapOf(hint to true))
    }

    // Some repetitive animations produce false finder patterns. Try the
    // normal writer first, then alternate standard masks on a read failure.
    fun matrix(text: String): BitMatrix {
        require(text.startsWith(PREFIX) && text.length <= 2706)
        val writer = QRCodeWriter()
        var backup: BitMatrix? = null
        val pixels = IntArray(EDGE * EDGE)
        for (mask in -1..7) {
            val hints = if (mask < 0) emptyMap() else mapOf(EncodeHintType.QR_MASK_PATTERN to mask)
            val bits = writer.encode(text, BarcodeFormat.QR_CODE, EDGE, EDGE, hints)
            for (i in pixels.indices) pixels[i] = if (bits[i % EDGE,i / EDGE]) 0xff172332.toInt() else -1
            val src = RGBLuminanceSource(EDGE, EDGE, pixels)
            try {
                if (scan(src).text == text) return bits
            } catch (_: ReaderException) {
                if (backup == null && runCatching { scan(src, true).text }.getOrNull() == text) backup = bits
            }
        }
        return requireNotNull(backup)
    }
}
