package fr.corbetq.plaza

import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.Inet4Address
import java.net.InetAddress
import java.net.Socket
import java.nio.ByteBuffer
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.MessageDigest
import java.security.SecureRandom
import java.security.interfaces.ECPublicKey
import java.security.spec.ECGenParameterSpec
import java.security.spec.X509EncodedKeySpec
import java.util.Locale
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import javax.crypto.Cipher
import javax.crypto.KeyAgreement
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/** The QR only locates a listener. It never grants permission to transfer. */
internal data class LocalPeer(val address: Inet4Address, val port: Int, val alias: String) {
    val invitation get() = "LOCAL1:${address.hostAddress}:$port:$alias"

    init {
        require(address.isSiteLocalAddress && port in 1024..65535 && valid(alias))
    }

    fun onLan(ip: Inet4Address, prefix: Int): Boolean {
        if (ip == address || !ip.isSiteLocalAddress || prefix !in 8..31) return false
        val bits = 32 - prefix
        val host = ByteBuffer.wrap(address.address).int
        val mask = -1 shl bits
        return host ushr bits == ByteBuffer.wrap(ip.address).int ushr bits &&
            (prefix == 31 || (host and mask.inv()) !in listOf(0, mask.inv()))
    }

    companion object {
        fun valid(name: String) = name.matches(Regex("Plaza-[A-F0-9]{6}"))
        fun parse(qr: String): LocalPeer {
            require(qr.length <= 48)
            val f = qr.split(':')
            require(f.size == 4 && f[0] == "LOCAL1" && f[2].matches(Regex("[0-9]{4,5}")))
            val ip = f[1].split('.')
            require(ip.size == 4 && ip.all { it.matches(Regex("[0-9]{1,3}")) && it.toInt() <= 255 })
            return LocalPeer(InetAddress.getByAddress(ip.map { it.toInt().toByte() }.toByteArray()) as Inet4Address, f[2].toInt(), f[3])
        }
    }
}

/**
 * One connection per invitation. Both users must compare the short code.
 * The sender commits before seeing the receiver key, preventing either side
 * from picking its key after learning the full transcript. No long-term ID.
 */
internal class NearbyWire(private val socket: Socket, private val sender: Boolean, private val alias: String) {
    companion object {
        const val LIMIT = 256 * 1024
        private val MAGIC = "PlazaLocal1".toByteArray()
        private const val APPROVE = 1
        private const val DECLINE = 2
        private const val DATA = 3
        private const val SAVED = 4
        private const val DUPLICATE = 5
    }
    class Refused : Exception()
    private val input = DataInputStream(socket.getInputStream())
    private val output = DataOutputStream(socket.getOutputStream())
    private val consent = CountDownLatch(1)
    private var accepted = false
    private var paired = false
    private lateinit var writeKey: SecretKeySpec
    private lateinit var readKey: SecretKeySpec
    private var written = 0L
    private var read = 0L

    private fun bytes(n: Int) = ByteArray(n).also { input.readFully(it) }
    private fun digest(data: ByteArray) = MessageDigest.getInstance("SHA-256").digest(data)
    private fun hmac(key: ByteArray, data: ByteArray) = Mac.getInstance("HmacSHA256").run {
        init(SecretKeySpec(key, "HmacSHA256"))
        doFinal(data)
    }

    fun pair(): String {
        require(LocalPeer.valid(alias))
        socket.tcpNoDelay = true
        socket.soTimeout = 7000
        val context = MAGIC + alias.toByteArray()
        val keys = KeyPairGenerator.getInstance("EC").apply { initialize(ECGenParameterSpec("secp256r1")) }.generateKeyPair()
        val own = keys.public.encoded
        require(own.size == 91)
        val local = own + ByteArray(32).also { SecureRandom().nextBytes(it) }
        val remote = if (sender) {
            output.write(context + digest(context + local))
            bytes(local.size).also { output.write(local) }
        } else {
            require(MessageDigest.isEqual(bytes(context.size), context))
            val commitment = bytes(32)
            output.write(local)
            bytes(local.size).also { require(MessageDigest.isEqual(commitment, digest(context + it))) }
        }
        val peer = KeyFactory.getInstance("EC").generatePublic(X509EncodedKeySpec(remote.copyOf(91))) as ECPublicKey
        require(peer.params.order == (keys.public as ECPublicKey).params.order)
        val secret = KeyAgreement.getInstance("ECDH").run {
            init(keys.private)
            doPhase(peer, true)
            generateSecret()
        }
        val transcript = if (sender) local + remote else remote + local
        // HKDF-SHA256, independent output blocks for each direction and the comparison code.
        val prk = hmac(digest(context + transcript), secret)
        fun expand(label: String) = hmac(prk, label.toByteArray() + 1.toByte())
        val forward = SecretKeySpec(expand("send"), "AES")
        val reverse = SecretKeySpec(expand("receive"), "AES")
        writeKey = if (sender) forward else reverse
        readKey = if (sender) reverse else forward
        val number = (ByteBuffer.wrap(expand("compare")).int and Int.MAX_VALUE) % 1000000
        socket.soTimeout = 75000
        return String.format(Locale.ROOT, "%06d", number)
    }

    private fun crypt(mode: Int, key: SecretKeySpec, seq: Long, data: ByteArray): ByteArray {
        val iv = ByteBuffer.allocate(12).putInt(0).putLong(seq).array()
        return Cipher.getInstance("AES/GCM/NoPadding").run {
            init(mode, key, GCMParameterSpec(128, iv))
            updateAAD(MAGIC)
            doFinal(data)
        }
    }

    @Synchronized private fun send(tag: Int, data: ByteArray = byteArrayOf()) {
        require(data.size <= LIMIT)
        val frame = crypt(Cipher.ENCRYPT_MODE, writeKey, written++, byteArrayOf(tag.toByte()) + data)
        output.writeInt(frame.size)
        output.write(frame)
        output.flush()
    }

    private fun receive(max: Int = 0): ByteArray {
        val length = input.readInt()
        require(length in 17..(max + 17))
        val frame = crypt(Cipher.DECRYPT_MODE, readKey, read++, bytes(length))
        if (frame[0].toInt() == DECLINE) throw Refused()
        return frame
    }

    // Called off the UI thread, independently of the blocking peer read.
    @Synchronized fun confirm(yes: Boolean) {
        if (consent.count == 0L) return
        try {
            send(if (yes) APPROVE else DECLINE)
            accepted = yes
        } finally { consent.countDown() }
    }

    fun release() = consent.countDown()

    fun waitForBoth() {
        require(receive()[0].toInt() == APPROVE)
        if (!consent.await(75, TimeUnit.SECONDS) || !accepted) throw Refused()
        paired = true
        socket.soTimeout = 100000
    }

    fun transmit(text: String): String {
        check(sender && paired)
        val data = text.toByteArray()
        require(data.isNotEmpty())
        send(DATA, data)
        return when (receive()[0].toInt()) {
            SAVED -> "saved"
            DUPLICATE -> "duplicate"
            else -> throw IllegalArgumentException()
        }
    }

    fun download(): String {
        check(!sender && paired)
        socket.soTimeout = 12000
        val frame = receive(LIMIT)
        require(frame[0].toInt() == DATA && frame.size > 1)
        return frame.decodeToString(1, frame.size, throwOnInvalidSequence = true)
    }

    fun receipt(result: String) {
        check(!sender)
        send(when (result) { "saved" -> SAVED; "duplicate" -> DUPLICATE; else -> DECLINE })
    }
}
