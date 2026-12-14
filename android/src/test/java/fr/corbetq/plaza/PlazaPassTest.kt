package fr.corbetq.plaza

import java.net.Inet4Address
import java.net.NetworkInterface
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class PlazaPassTest {
    @Test fun exchange() {
        val ip=NetworkInterface.getNetworkInterfaces().toList().flatMap { it.inetAddresses.toList() }
            .filterIsInstance<Inet4Address>().firstOrNull { it.isSiteLocalAddress }
        assumeTrue(ip != null)
        val code=CompletableFuture<String>()
        PlazaPass().use { host ->
            val got=CompletableFuture.supplyAsync { host.host(ip!!,"hello") { code.complete(it) } }
            val invitation=code.get(4,TimeUnit.SECONDS)
            assertFalse(invitation.contains("hello"))
            assertEquals("hello",PlazaPass().join(invitation,"été"))
            assertEquals("été",got.get(4,TimeUnit.SECONDS))
        }
    }

    @Test fun rejectOtherAddresses() {
        for (ip in listOf("127.0.0.1","example.org","8.8.8.8","169.254.1.1","224.0.0.1")) {
            assertThrows(IllegalArgumentException::class.java) {
                PlazaPass().join("PASS1:"+ip+":38000:"+"A".repeat(43),"text")
            }
        }
    }
}
