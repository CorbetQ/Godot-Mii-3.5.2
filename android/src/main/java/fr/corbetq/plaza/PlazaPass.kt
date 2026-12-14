package fr.corbetq.plaza

import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.net.ServerSocket
import java.security.SecureRandom
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/** One invitation, one explicitly selected card. No discovery or background service. */
internal class PlazaPass : AutoCloseable {
    private val random = SecureRandom()
    @Volatile private var closed = false
    @Volatile private var server: ServerSocket? = null
    @Volatile private var channel: Socket? = null

    override fun close() {
        closed = true
        runCatching { server?.close() }
        runCatching { channel?.close() }
    }

    private fun randomBytes(n: Int) = ByteArray(n).also { random.nextBytes(it) }

    fun host(address: Inet4Address, card: String, ready: (String) -> Unit): String {
        require(address.isSiteLocalAddress)
        val key = randomBytes(32)
        ServerSocket(0, 1, address).use { listener ->
            server = listener
            listener.soTimeout = 90000
            check(!closed)
            ready("PASS1:" + address.hostAddress + ":" + listener.localPort + ":" +
                Base64.getUrlEncoder().withoutPadding().encodeToString(key))
            listener.accept().use { socket ->
                channel = socket
                check(!closed && socket.inetAddress.isSiteLocalAddress)
                socket.soTimeout = 6000
                val challenge = randomBytes(16)
                socket.getOutputStream().write(challenge)
                val incoming = read(socket, key, challenge, 1)
                write(socket, card, key, challenge, 2)
                return incoming
            }
        }
    }

    fun join(code: String, card: String): String {
        val fields = code.split(':')
        require(fields.size == 4 && fields[0] == "PASS1")
        val ip = fields[1]
        require(ip.matches(Regex("[0-9]{1,3}([.][0-9]{1,3}){3}")) && ip.split('.').all { it.toInt() in 0..255 })
        val address = InetAddress.getByAddress(ip.split('.').map { it.toInt().toByte() }.toByteArray())
        val port = fields[2].toInt()
        val key = Base64.getUrlDecoder().decode(fields[3])
        require(address.isSiteLocalAddress && port in 1024..65535 && key.size == 32)
        Socket().use { socket ->
            channel = socket
            check(!closed)
            socket.connect(InetSocketAddress(address, port), 6000)
            socket.soTimeout = 6000
            val challenge = ByteArray(16)
            DataInputStream(socket.getInputStream()).readFully(challenge)
            write(socket, card, key, challenge, 1)
            return read(socket, key, challenge, 2)
        }
    }

    private fun cipher(mode: Int, key: ByteArray, nonce: ByteArray, challenge: ByteArray, direction: Int): Cipher {
        return Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(mode, SecretKeySpec(key, "AES"), GCMParameterSpec(128, nonce))
            updateAAD(challenge + direction.toByte())
        }
    }

    private fun write(socket: Socket, text: String, key: ByteArray, challenge: ByteArray, direction: Int) {
        val nonce = randomBytes(12)
        val payload = cipher(Cipher.ENCRYPT_MODE, key, nonce, challenge, direction).doFinal(text.toByteArray())
        require(payload.size in 17..131072)
        DataOutputStream(socket.getOutputStream()).apply {
            write(nonce)
            writeInt(payload.size)
            write(payload)
            flush()
        }
    }

    private fun read(socket: Socket, key: ByteArray, challenge: ByteArray, direction: Int): String {
        val input = DataInputStream(socket.getInputStream())
        val nonce = ByteArray(12)
        input.readFully(nonce)
        val size = input.readInt()
        require(size in 17..131072)
        val payload = ByteArray(size)
        input.readFully(payload)
        return cipher(Cipher.DECRYPT_MODE, key, nonce, challenge, direction).doFinal(payload).decodeToString()
    }
}
