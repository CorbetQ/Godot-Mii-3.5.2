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
 * Kotlin adaptation of Arian Kordi's WrappedMiiData, WrapAesKeys,
 * OunceMiiExtraData and ExtraAesKeys (zlib, see QR-LICENSE.md).
 * Switch 2 extends the 3DS / Wii U payload with a second authenticated record.
 */
object Legacy {
    private val formatKey = "59fc817e6446ea6190347b20e9bdce52".chunked(2).map { it.toInt(16).toByte() }.toByteArray()

    private val switchKey = "a93cb12e94861ac1d074bb6019fd0e92".chunked(2).map { it.toInt(16).toByte() }.toByteArray()
    // Skin, hair, iris, eyebrows, lips, facial hair, frame and glasses style.
    private val switchFields = intArrayOf(46,50,53,60,70,74,80,79)
    const val BASE_SIZE = 112
    const val SWITCH_SIZE = 144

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

    // CCM with a 12-byte nonce, no AAD and a 16-byte tag. Only the base
    // record authenticates eight additional zeros omitted on the wire.
    private fun transform(input: ByteArray, nonce: ByteArray, tag: ByteArray?, extension: Boolean = false): ByteArray {
        require(input.size == (if (extension) 15 else 88) && nonce.size == 8)
        val authenticatedSize = if (extension) 15 else 96
        val aes = Cipher.getInstance("AES/ECB/NoPadding")
        aes.init(Cipher.ENCRYPT_MODE, SecretKeySpec(if (extension) switchKey else formatKey, "AES"))
        fun block(flag: Int, counter: Int) = ByteArray(16).apply {
            this[0] = flag.toByte()
            nonce.copyInto(this, 1)
            this[15] = counter.toByte()
        }
        val output = ByteArray(input.size)
        val plain = if (tag == null) input else output
        var mac = aes.doFinal(block(0x3a, authenticatedSize))
        for (i in 0 until (authenticatedSize+15)/16) {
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
        if (tag == null) return output + mac
        require(MessageDigest.isEqual(mac, tag))
        return output
    }

    private fun checkField(index: Int, value: Byte) {
        val max = when (index) { 46 -> 9; 79 -> 19; else -> 99 }
        require(value.toInt() in 0..max) { "Invalid Switch 2 field $index" }
    }

    internal fun extend(base: ByteArray, expanded: ByteArray): ByteArray {
        require(base.size == BASE_SIZE && expanded.size == 88)
        return base + 0x11.toByte() + transform(extraBytes(expanded), base.copyOf(8), null, true)
    }

    private fun extraBytes(expanded: ByteArray): ByteArray {
        val extra = ByteArray(15)
        extra[0] = 1
        switchFields.forEachIndexed { i,index ->
            checkField(index, expanded[index])
            extra[i+1] = expanded[index]
        }
        return extra
    }

    fun decode(qr: ByteArray): ByteArray {
        require(qr.size == BASE_SIZE || qr.size == SWITCH_SIZE)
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
        if (qr.size == SWITCH_SIZE) {
            require(qr[BASE_SIZE].toInt() == 0x11)
            val extra = transform(qr.copyOfRange(113,128), nonce, qr.copyOfRange(128,144), true)
            require(extra[0].toInt() == 1 && (9..14).all { extra[it].toInt() == 0 })
            switchFields.forEachIndexed { i,index ->
                checkField(index, extra[i+1])
                out[index] = extra[i+1]
            }
        }
        return out
    }

    // The caller supplies the same reduced CharInfo shown in the preview.
    // Never use a real console ID, device address or an imported creator ID.
    fun encode(info: ByteArray): ByteArray = wrap(record(info))

    // One random identity per inspection. Never derive the display from a
    // second encode: its nonce, ciphertext and authentication tag would differ.
    internal fun inspect(info: ByteArray, expanded: ByteArray?): List<ByteArray> {
        val plain = record(info)
        val base = wrap(plain)
        val layout = fields.flatMap { field -> List(field.width) { field.index.toByte() } }.toByteArray()
        if (expanded == null) return listOf(base, plain, layout)
        return listOf(extend(base, expanded), plain, layout, extraBytes(expanded),
            switchFields.map { it.toByte() }.toByteArray())
    }

    private fun record(info: ByteArray): ByteArray {
        val ids = ByteArray(18).also { SecureRandom().nextBytes(it) }
        ids[8] = (0x90 or (ids[8].toInt() and 15)).toByte() // normal, permanent, CTR
        return store(info, ids)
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
        val nonce = s.copyOfRange(12,20)
        return nonce + transform(s.copyOfRange(0,12) + s.copyOfRange(20,96), nonce, null)
    }

    fun matrices(info: ByteArray, expanded: ByteArray? = null): Pair<BitMatrix,BitMatrix> {
        val base = encode(info)
        val payload = if (expanded == null) base else extend(base, expanded)
        return render(payload) to render(payload, true)
    }

    // Draw before read-back. The Switch 2 layout reserves a smaller area
    // (13 by 11 modules) so that version 8-M still has correction capacity.
    private fun mark(bits: BitMatrix, switch2: Boolean) {
        val center = bits.width/2
        val w = if (switch2) 91 else 114
        val h = if (switch2) 77 else 90
        for (y in center-h until center+h) for (x in center-w until center+w) bits.unset(x,y)
        fun scale(v:Int) = if (switch2) v*4/5 else v
        fun coord(v:Int) = center + scale(v-390)
        fun stroke(ax: Int,ay: Int,bx: Int,by: Int,radius: Int) {
            val x0=coord(ax)
            val y0=coord(ay)
            val x1=coord(bx)
            val y1=coord(by)
            val r=scale(radius)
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
        val switch2 = payload.size == SWITCH_SIZE
        require(switch2 || payload.size == BASE_SIZE)
        // ZXing defaults to Latin-1 in byte mode. No ECI, text prefix or Base64
        // inside the QR. All sizes include a four-module quiet zone.
        val binary = String(payload, Charsets.ISO_8859_1)
        val hints = mutableMapOf<EncodeHintType, Any>(
            EncodeHintType.ERROR_CORRECTION to if (marked && !switch2) ErrorCorrectionLevel.H else ErrorCorrectionLevel.M,
            EncodeHintType.QR_VERSION to when { switch2 -> 8; marked -> 10; else -> 7 }
        )
        val size = when { switch2 -> 798; marked -> 780; else -> 848 }
        val writer = QRCodeWriter()
        // Some patterns resemble extra finder marks. Try the automatic mask
        // first, then the eight standard masks without changing the Mii ID.
        for (mask in -1..7) {
            if (mask >= 0) hints[EncodeHintType.QR_MASK_PATTERN] = mask
            val bits = writer.encode(binary, BarcodeFormat.QR_CODE, size, size, hints)
            if (marked) mark(bits, switch2)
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
