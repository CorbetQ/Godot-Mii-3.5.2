package fr.corbetq.plaza

import java.io.DataOutputStream
import java.net.Inet4Address
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import javax.crypto.AEADBadTagException
import org.junit.Assert.*
import org.junit.Test

class NearbyWireTest {
    private val id = "Plaza-923A40"
    private val ip = InetAddress.getByName("127.0.0.1")
    private fun connected(test: (NearbyWire, NearbyWire, Socket) -> Unit) {
        ServerSocket(0, 1, ip).use { server ->
            Socket(ip, server.localPort).use { tx ->
                server.accept().use { rx ->
                    val a = NearbyWire(tx, true, id)
                    val b = NearbyWire(rx, false, id)
                    val code = CompletableFuture.supplyAsync { b.pair() }
                    val digits = a.pair()
                    assertEquals(digits, code.get(5, TimeUnit.SECONDS))
                    assertTrue(digits.matches(Regex("[0-9]{6}")))
                    test(a, b, tx)
                }
            }
        }
    }

    private fun approve(a: NearbyWire, b: NearbyWire) {
        a.confirm(true)
        b.confirm(true)
        a.waitForBoth()
        b.waitForBoth()
    }

    @Test fun encryptedBatchAndSaveReceipt() = connected { a, b, _ ->
        val text = "Étoiles ★".repeat(14500)
        assertThrows(IllegalStateException::class.java) { a.transmit(text) }
        approve(a, b)
        val pending = CompletableFuture.supplyAsync { a.transmit(text) }
        assertEquals(text, b.download())
        assertFalse(pending.isDone)
        b.receipt("saved")
        assertEquals("saved", pending.get(3, TimeUnit.SECONDS))
    }

    @Test fun refusedBeforeExchange() = connected { a, b, _ ->
        b.confirm(false)
        assertThrows(NearbyWire.Refused::class.java) { a.waitForBoth() }
        assertThrows(IllegalStateException::class.java) { a.transmit("name") }
    }

    @Test fun noReceiptOnDisconnect() = connected { a, b, socket ->
        approve(a, b)
        val pending = CompletableFuture.supplyAsync { runCatching { a.transmit("hello") }.isFailure }
        assertEquals("hello", b.download())
        socket.close()
        assertTrue(pending.get(4, TimeUnit.SECONDS))
    }

    @Test fun duplicateOrDiscard() {
        for (response in listOf("duplicate", "refused")) connected { a, b, _ ->
            approve(a, b)
            val state = CompletableFuture.supplyAsync {
                try { a.transmit("a") } catch (_: NearbyWire.Refused) { "refused" }
            }
            assertEquals("a", b.download())
            b.receipt(response)
            assertEquals(response, state.get(2, TimeUnit.SECONDS))
        }
    }

    @Test fun malformedOrOversized() = connected { a, b, socket ->
        approve(a, b)
        assertThrows(IllegalArgumentException::class.java) { a.transmit("a".repeat(NearbyWire.LIMIT + 1)) }
        val outbound = DataOutputStream(socket.getOutputStream())
        outbound.writeInt(Int.MAX_VALUE)
        assertThrows(IllegalArgumentException::class.java) { b.download() }
        outbound.writeInt(40)
        outbound.write(ByteArray(40))
        assertThrows(AEADBadTagException::class.java) { b.download() }
    }

    @Test fun onlyLocalPeers() {
        val link = InetAddress.getByName("192.168.3.8") as Inet4Address
        for (invalid in listOf("8.8.8.8", "127.0.0.1", "localhost", "300.1.1.1", "0.0.0.0")) {
            assertThrows(IllegalArgumentException::class.java) { LocalPeer.parse("LOCAL1:$invalid:54401:$id") }
        }
        val local = LocalPeer.parse("LOCAL1:192.168.3.11:54401:$id")
        assertTrue(local.onLan(link, 24))
        assertFalse(local.onLan(link, 31))
        for (addr in listOf("192.168.3.8","192.168.3.255","192.168.3.0","10.0.0.10","192.168.4.10")) {
            assertFalse(LocalPeer.parse("LOCAL1:$addr:54401:$id").onLan(link, 24))
        }
        assertThrows(IllegalArgumentException::class.java) { LocalPeer.parse("LOCAL1:10.0.0.1:99:$id") }
    }
}
