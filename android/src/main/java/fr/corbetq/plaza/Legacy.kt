package fr.corbetq.plaza

import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.spec.SecretKeySpec

/**
 * Read-only Kotlin adaptation of Arian Kordi's WrappedMiiData and WrapAesKeys
 * (zlib, see QR-LICENSE.md). Standard 3DS and Wii U QR data only.
 */
object Legacy {
    private val formatKey = "59fc817e6446ea6190347b20e9bdce52".chunked(2).map { it.toInt(16).toByte() }.toByteArray()

    fun decode(qr: ByteArray): ByteArray {
        require(qr.size == 112)
        val aes = Cipher.getInstance("AES/ECB/NoPadding")
        aes.init(Cipher.ENCRYPT_MODE, SecretKeySpec(formatKey, "AES"))
        fun block(flag: Int, counter: Int) = ByteArray(16).apply {
            this[0] = flag.toByte()
            qr.copyInto(this, 1, 0, 8)
            this[15] = counter.toByte()
        }
        // CCM with 12-byte nonce, no AAD, 16-byte tag, eight omitted padding bytes.
        val data = ByteArray(96)
        var mac = aes.doFinal(block(0x3a, 96))
        for (i in 0 until 6) {
            val stream = aes.doFinal(block(2, i+1))
            for (j in 0..15) {
                val k = 16*i+j
                if (k < 88) data[k] = (stream[j].toInt() xor qr[8+k].toInt()).toByte()
                mac[j] = (mac[j].toInt() xor data[k].toInt()).toByte()
            }
            mac = aes.doFinal(mac)
        }
        val s = aes.doFinal(block(2, 0))
        for (j in s.indices) mac[j] = (mac[j].toInt() xor s[j].toInt()).toByte()
        require(MessageDigest.isEqual(mac, qr.copyOfRange(96,112)))
        val store = data.copyOfRange(0,12)+qr.copyOfRange(0,8)+data.copyOfRange(12,88)
        var crc = 0
        for (byte in store) {
            crc = crc xor ((byte.toInt() and 255) shl 8)
            repeat(8) { crc = ((crc shl 1) xor if (crc and 0x8000 != 0) 0x1021 else 0) and 65535 }
        }
        require(crc == 0 && store[0].toInt() == 3)
        return convert(store)
    }

    private fun convert(s: ByteArray): ByteArray {
        val out = ByteArray(88)
        s.copyInto(out, 16, 26, 46)
        s.copyInto(out, 41, 46, 48)
        out[39] = ((s[25].toInt() ushr 2) and 15).toByte()
        out[40] = (s[24].toInt() and 1).toByte()
        var bit = 48*8
        fun get(n: Int): Int {
            var v = 0
            repeat(n) { v = v or (((s[bit/8].toInt() ushr (bit%8)) and 1) shl it); bit++ }
            return v
        }
        fun field(index: Int, n: Int) { out[index] = get(n).toByte() }
        get(1); field(45,4); field(46,3); field(47,4); field(48,4)
        field(49,8); field(50,3); field(51,1); get(4)
        field(52,6); field(53,3); field(54,4); field(55,3); field(56,5); field(57,4); field(58,5); get(2)
        field(59,5); field(60,3); field(61,4); field(62,3); get(1)
        field(63,5); field(64,4); field(65,5); get(2)
        field(66,5); field(67,4); field(68,5); get(2)
        field(69,6); field(70,3); field(71,4); field(72,3); field(73,5)
        field(76,3); get(8); field(75,3); field(74,3); field(77,4); field(78,5); get(1)
        field(79,4); field(80,3); field(81,4); field(82,5)
        field(83,1); field(84,4); field(85,5); field(86,5)
        // Ver3 uses per-feature color slots. CharInfo uses common palette IDs.
        // See ver3storedata_to_studio.go in ariankordi/nwf-mii-cemu-toy.
        for (index in intArrayOf(50, 60, 74)) {
            if (out[index].toInt() == 0) out[index] = 8
        }
        out[53] = (out[53] + 8).toByte()
        out[70] = (out[70] + 19).toByte()
        val frame = out[80].toInt()
        out[80] = when (frame) {
            0 -> 8
            in 1..5 -> frame + 13
            else -> frame
        }.toByte()
        for (index in 41..42) {
            if ((out[index].toInt() and 255) == 128) out[index] = 127
        }
        return out
    }
}
