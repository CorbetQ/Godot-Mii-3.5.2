package fr.corbetq.plaza

import com.google.zxing.*
import com.google.zxing.common.BitMatrix
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader

internal object AnimationQr {
    const val PREFIX = "ANIM1:"
    fun scan(src: LuminanceSource, pure: Boolean = false): Result {
        val hint = if (pure) DecodeHintType.PURE_BARCODE else DecodeHintType.TRY_HARDER
        return QRCodeReader().decode(BinaryBitmap(HybridBinarizer(src)), mapOf(hint to true))
    }

    fun matrix(text: String): BitMatrix {
        require(text.startsWith(PREFIX) && text.length <= 2706)
        return QrSymbol.matrix(text)
    }
}
