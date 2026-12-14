package fr.corbetq.plaza

import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.ReaderException
import com.google.zxing.common.BitMatrix
import com.google.zxing.qrcode.decoder.Decoder
import com.google.zxing.qrcode.detector.Detector
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.spec.SecretKeySpec

/**
 * Kotlin adaptation of Arian Kordi's WrappedMiiData and WrapAesKeys
 * (zlib, see QR-LICENSE.md). Standard 3DS and Wii U QR data only.
 */
object Legacy {
    private val formatKey = "59fc817e6446ea6190347b20e9bdce52".chunked(2).map { it.toInt(16).toByte() }.toByteArray()

    // Ver3 bit fields in wire order, starting at byte 48. A zero index skips
    // reserved bits. The two directions share this layout and the palette IDs.
    private class Field(val index: Int, val width: Int, val max: Int = 0, val min: Int = 0)
    private val fields = listOf(
        Field(0,1), Field(45,4,11), Field(46,3,5), Field(47,4,11), Field(48,4,11),
        Field(49,8,131), Field(50,3,7), Field(51,1,1), Field(0,4),
        Field(52,6,59), Field(53,3,5), Field(54,4,7), Field(55,3,6),
        Field(56,5,7), Field(57,4,12), Field(58,5,18), Field(0,2),
        Field(59,5,23), Field(60,3,7), Field(61,4,8), Field(62,3,6), Field(0,1),
        Field(63,5,11), Field(64,4,12), Field(65,5,18,3), Field(0,2),
        Field(66,5,17), Field(67,4,8), Field(68,5,18), Field(0,2),
        Field(69,6,35), Field(70,3,4), Field(71,4,8), Field(72,3,6),
        Field(73,5,18), Field(76,3,5), Field(0,8),
        Field(75,3,5), Field(74,3,7), Field(77,4,8), Field(78,5,16), Field(0,1),
        Field(79,4,8), Field(80,3,5), Field(81,4,7), Field(82,5,20),
        Field(83,1,1), Field(84,4,8), Field(85,5,16), Field(86,5,30), Field(0,1)
    )
    private val hair = intArrayOf(8,1,2,3,4,5,6,7)
    private val colors = mapOf(50 to hair, 60 to hair, 74 to hair,
        53 to intArrayOf(8,9,10,11,12,13), 70 to intArrayOf(19,20,21,22,23),
        80 to intArrayOf(8,14,15,16,17,18))

    private fun crc(bytes: ByteArray): Int {
        var crc = 0
        for (byte in bytes) {
            crc = crc xor ((byte.toInt() and 255) shl 8)
            repeat(8) { crc = ((crc shl 1) xor if (crc and 0x8000 != 0) 0x1021 else 0) and 65535 }
        }
        return crc
    }

    // CCM with 12-byte nonce, no AAD, 16-byte tag, eight omitted padding bytes.
    // The MAC always covers the plaintext, including the eight zeros.
    private fun transform(input: ByteArray, nonce: ByteArray, tag: ByteArray?): ByteArray {
        require(input.size == 88 && nonce.size == 8)
        val aes = Cipher.getInstance("AES/ECB/NoPadding")
        aes.init(Cipher.ENCRYPT_MODE, SecretKeySpec(formatKey, "AES"))
        fun block(flag: Int, counter: Int) = ByteArray(16).apply {
            this[0] = flag.toByte()
            nonce.copyInto(this, 1)
            this[15] = counter.toByte()
        }
        val output = ByteArray(88)
        val plain = if (tag == null) input else output
        var mac = aes.doFinal(block(0x3a, 96))
        for (i in 0 until 6) {
            val stream = aes.doFinal(block(2, i+1))
            for (j in 0..15) {
                val k = 16*i+j
                if (k >= input.size) break
                output[k] = (stream[j].toInt() xor input[k].toInt()).toByte()
                mac[j] = (mac[j].toInt() xor plain[k].toInt()).toByte()
            }
            mac = aes.doFinal(mac)
        }
        val s = aes.doFinal(block(2, 0))
        for (j in s.indices) mac[j] = (mac[j].toInt() xor s[j].toInt()).toByte()
        if (tag == null) return nonce + output + mac
        require(MessageDigest.isEqual(mac, tag))
        return output
    }

    fun decode(qr: ByteArray): ByteArray {
        require(qr.size == 112)
        val nonce = qr.copyOfRange(0,8)
        val data = transform(qr.copyOfRange(8,96), nonce, qr.copyOfRange(96,112))
        val s = data.copyOfRange(0,12) + nonce + data.copyOfRange(12,88)
        require(crc(s) == 0 && s[0].toInt() == 3)
        val out = ByteArray(88)
        s.copyInto(out, 16, 26, 46)
        s.copyInto(out, 41, 46, 48)
        out[39] = ((s[25].toInt() ushr 2) and 15).toByte()
        out[40] = (s[24].toInt() and 1).toByte()
        var bit = 48*8
        for (f in fields) {
            var v = 0
            repeat(f.width) {
                v = v or (((s[bit/8].toInt() ushr (bit%8)) and 1) shl it)
                bit++
            }
            if (f.index != 0) out[f.index] = (colors[f.index]?.getOrNull(v) ?: v).toByte()
        }
        for (index in 41..42) {
            if ((out[index].toInt() and 255) == 128) out[index] = 127
        }
        return out
    }

    // The caller supplies the same reduced CharInfo shown in the preview.
    // Never use a real console ID, device address or an imported creator ID.
    fun encode(info: ByteArray): ByteArray {
        val ids = ByteArray(18).also { SecureRandom().nextBytes(it) }
        ids[8] = (0x90 or (ids[8].toInt() and 15)).toByte() // normal, permanent, CTR
        return wrap(store(info, ids))
    }

    internal fun store(info: ByteArray, ids: ByteArray): ByteArray {
        require(info.size == 88 && ids.size == 18)
        require(info[39] in 0..11 && info[40] in 0..1 && info[41] >= 0 && info[42] >= 0)
        val s = ByteArray(96)
        s[0] = 3
        s[1] = 1 // copyable, unrestricted
        s[3] = 0x30 // CTR-compatible origin, including when read on Wii U
        ids.copyInto(s, 4)
        s[24] = info[40]
        s[25] = (info[39].toInt() shl 2).toByte()
        info.copyInto(s, 26, 16, 36)
        info.copyInto(s, 46, 41, 43)
        var bit = 48*8
        for (f in fields) {
            val value = if (f.index == 0) 0 else info[f.index].toInt() and 255
            val v = colors[f.index]?.indexOf(value) ?: value
            require(v in f.min..f.max) { "Unsupported CharInfo field ${f.index}" }
            repeat(f.width) {
                s[bit/8] = (s[bit/8].toInt() or (((v ushr it) and 1) shl (bit%8))).toByte()
                bit++
            }
        }
        check(bit == 72*8)
        val checksum = crc(s.copyOf(94))
        s[94] = (checksum ushr 8).toByte()
        s[95] = checksum.toByte()
        return s
    }

    internal fun wrap(s: ByteArray): ByteArray {
        require(s.size == 96 && crc(s) == 0 && s[0].toInt() == 3)
        return transform(s.copyOfRange(0,12) + s.copyOfRange(20,96), s.copyOfRange(12,20), null)
    }

    fun matrices(info: ByteArray): Pair<BitMatrix,BitMatrix> {
        val payload = encode(info)
        return render(payload) to render(payload, true)
    }

    // Draw the three letters before the read-back check. The white panel
    // stays within 19 x 15 modules of a version 10-H code (12 px/module).
    private fun mark(bits: BitMatrix) {
        for (y in 300 until 480) for (x in 276 until 504) bits.unset(x,y)
        fun stroke(x0: Int,y0: Int,x1: Int,y1: Int,r: Int) {
            val dx=x1-x0
            val dy=y1-y0
            for (y in minOf(y0,y1)-r..maxOf(y0,y1)+r) {
                for (x in minOf(x0,x1)-r..maxOf(x0,x1)+r) {
                    val t=(((x-x0)*dx+(y-y0)*dy).toDouble()/maxOf(1,dx*dx+dy*dy)).coerceIn(0.0,1.0)
                    val a=x-x0-t*dx
                    val b=y-y0-t*dy
                    if (a*a+b*b<=r*r) bits.set(x,y)
                }
            }
        }
        stroke(304,432,304,350,13)
        stroke(304,350,346,430,13)
        stroke(346,430,388,350,13)
        stroke(388,350,388,432,13)
        for (x in intArrayOf(428,470)) {
            stroke(x,382,x,432,13)
            stroke(x,348,x,348,14)
        }
    }

    internal fun render(payload: ByteArray, marked: Boolean = false): BitMatrix {
        require(payload.size == 112)
        // ZXing defaults to Latin-1 in byte mode. No ECI, text prefix or Base64
        // inside the QR. Version 7-M has 45 modules plus a four-module quiet zone.
        val binary = String(payload, Charsets.ISO_8859_1)
        val hints = mutableMapOf<EncodeHintType, Any>(
            EncodeHintType.ERROR_CORRECTION to if (marked) ErrorCorrectionLevel.H else ErrorCorrectionLevel.M,
            EncodeHintType.QR_VERSION to if (marked) 10 else 7
        )
        val size = if (marked) 780 else 848
        val writer = QRCodeWriter()
        // Some patterns resemble extra finder marks. Try the automatic mask
        // first, then the eight standard masks without changing the Mii ID.
        for (mask in -1..7) {
            if (mask >= 0) hints[EncodeHintType.QR_MASK_PATTERN] = mask
            val bits = writer.encode(binary, BarcodeFormat.QR_CODE, size, size, hints)
            if (marked) mark(bits)
            try {
                val scanned = Decoder().decode(Detector(bits).detect().bits)
                if (scanned.byteSegments?.singleOrNull()?.contentEquals(payload) == true) return bits
            } catch (_: ReaderException) {
                continue
            }
        }
        error("Unable to read back the generated QR")
    }
}
