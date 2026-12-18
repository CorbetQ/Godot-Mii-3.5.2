package fr.corbetq.plaza

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import java.net.Inet4Address
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.SocketTimeoutException
import java.security.SecureRandom
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/** Advertise only while Receive is visible. No persistent service, multicast
 * lock, contact book, GPS, device name or server outside this Wi-Fi network. */
@Suppress("DEPRECATION")
internal class NearbySession(
    context: Context,
    private val payload: String,
    private val event: (String, String) -> Unit
) : AutoCloseable {
    private val cm = context.getSystemService(ConnectivityManager::class.java)
    private val nsd = context.getSystemService(NsdManager::class.java)
    private val timer = Executors.newSingleThreadScheduledExecutor()
    private var alarm: ScheduledFuture<*>? = null
    private val stopped = AtomicBoolean()
    private val chosen = AtomicBoolean()
    private val decision = ArrayBlockingQueue<String>(1)
    private val found = mutableMapOf<String, NsdServiceInfo>()
    private lateinit var network: Network
    private lateinit var ip: Inet4Address
    private var prefix = 0
    private var browsing = false
    private var published = false
    private val type = "_miiplaza._tcp."
    @Volatile private var listener: ServerSocket? = null
    @Volatile private var channel: Socket? = null
    @Volatile private var wire: NearbyWire? = null

    @Synchronized private fun deadline(seconds: Long) {
        if (stopped.get()) return
        alarm?.cancel(false)
        alarm = timer.schedule({ finish("timeout") }, seconds, TimeUnit.SECONDS)
    }

    private fun work(block: () -> Unit) {
        Thread({
            if (!stopped.get()) try {
                block()
            } catch (_: NearbyWire.Refused) {
                finish("refused")
            } catch (_: SocketTimeoutException) {
                finish("timeout")
            } catch (_: Exception) {
                finish("lost")
            }
        }, "PlazaLocal").start()
    }

    fun start(invitation: String) = work {
        val wifi = cm.allNetworks.firstOrNull {
            cm.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true &&
                cm.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == false
        } ?: return@work finish("wifi")
        val link = cm.getLinkProperties(wifi)?.linkAddresses?.firstOrNull {
            it.address is Inet4Address && it.address.isSiteLocalAddress
        } ?: return@work finish("wifi")
        ip = link.address as Inet4Address
        network = wifi
        prefix = link.prefixLength
        deadline(120)
        when {
            payload.isEmpty() -> listen()
            invitation.isNotEmpty() -> connect(LocalPeer.parse(invitation))
            else -> discover()
        }
    }

    private val registration = object : NsdManager.RegistrationListener {
        override fun onRegistrationFailed(info: NsdServiceInfo, error: Int) = fallback()
        override fun onServiceRegistered(info: NsdServiceInfo) {
            if (stopped.get() || chosen.get()) runCatching { nsd.unregisterService(this) }
            else if (!LocalPeer.valid(info.serviceName)) fallback()
        }
        override fun onServiceUnregistered(info: NsdServiceInfo) {}
        override fun onUnregistrationFailed(info: NsdServiceInfo, error: Int) {}
    }

    private fun fallback() {
        if (!stopped.get() && !chosen.get()) event("qr_only", "")
    }

    @Synchronized private fun advertise(peer: LocalPeer) {
        if (stopped.get()) return
        val info = NsdServiceInfo().apply {
            serviceName = peer.alias
            serviceType = type
            port = peer.port
            if (android.os.Build.VERSION.SDK_INT >= 33) network = this@NearbySession.network
        }
        try {
            nsd.registerService(info, NsdManager.PROTOCOL_DNS_SD, registration)
            published = true
        } catch (_: Exception) { fallback() }
    }

    private fun listen() {
        val id = "Plaza-" + SecureRandom().let { rng ->
            CharArray(6) { "0123456789ABCDEF"[rng.nextInt(16)] }.concatToString()
        }
        ServerSocket(0, 2, ip).use { server ->
            listener = server
            if (stopped.get()) return
            val self = LocalPeer(ip, server.localPort, id)
            event("visible", self.invitation)
            advertise(self)
            while (!stopped.get()) {
                val socket = server.accept()
                val address = socket.inetAddress as? Inet4Address
                if (address == null || !address.isSiteLocalAddress || !LocalPeer(address, self.port, id).onLan(ip, prefix)) {
                    socket.close()
                    continue
                }
                chosen.set(true)
                unpublish()
                server.close()
                socket.use { transfer(it, id) }
                return
            }
        }
    }

    private val discovery = object : NsdManager.DiscoveryListener {
        override fun onDiscoveryStarted(type: String) {}
        override fun onDiscoveryStopped(type: String) {}
        override fun onStartDiscoveryFailed(type: String, error: Int) = fallback()
        override fun onStopDiscoveryFailed(type: String, error: Int) {}
        override fun onServiceFound(info: NsdServiceInfo) {
            val name = info.serviceName
            if (!LocalPeer.valid(name) || info.serviceType.trim('.') != type.trim('.')) return
            synchronized(found) {
                if (found.size >= 24 || chosen.get() || stopped.get()) return
                if (found.put(name, info) == null) event("found", name)
            }
        }
        override fun onServiceLost(info: NsdServiceInfo) {
            synchronized(found) {
                if (found.remove(info.serviceName) != null && !chosen.get()) event("gone", info.serviceName)
            }
        }
    }

    @Synchronized private fun discover() {
        if (stopped.get()) return
        try {
            nsd.discoverServices(type, NsdManager.PROTOCOL_DNS_SD, discovery)
            browsing = true
        } catch (_: Exception) { fallback() }
    }

    fun choose(name: String) {
        if (!chosen.compareAndSet(false, true) || stopped.get()) return
        val info = synchronized(found) { found[name] } ?: return finish("lost")
        unpublish()
        deadline(12)
        work {
            nsd.resolveService(info, object : NsdManager.ResolveListener {
                override fun onResolveFailed(info: NsdServiceInfo, error: Int) = finish("lost")
                override fun onServiceResolved(resolved: NsdServiceInfo) = work {
                    val hosts = if (android.os.Build.VERSION.SDK_INT >= 34)
                        resolved.hostAddresses else listOfNotNull(resolved.host)
                    val peer = hosts.filterIsInstance<Inet4Address>()
                        .filter { it.isSiteLocalAddress }
                        .map { LocalPeer(it, resolved.port, name) }
                        .firstOrNull { it.onLan(ip, prefix) }
                    if (peer != null) connect(peer) else finish("wifi")
                }
            })
        }
    }

    private fun connect(peer: LocalPeer) {
        if (!peer.onLan(ip, prefix)) return finish("wifi")
        Socket().use { socket ->
            channel = socket
            if (stopped.get()) return
            network.bindSocket(socket)
            socket.connect(InetSocketAddress(peer.address, peer.port), 6000)
            transfer(socket, peer.alias)
        }
    }

    private fun transfer(socket: Socket, alias: String) {
        channel = socket
        if (stopped.get()) return
        deadline(10)
        val session = NearbyWire(socket, payload.isNotEmpty(), alias)
        wire = session
        val digits = session.pair()
        if (stopped.get()) return
        deadline(65)
        event("pair", digits)
        session.waitForBoth()
        deadline(100)
        event("moving", "")
        if (payload.isNotEmpty()) {
            finish(session.transmit(payload))
        } else {
            val data = session.download()
            deadline(95)
            event("preview", data)
            val reply = decision.poll(90, TimeUnit.SECONDS) ?: "refused"
            session.receipt(reply)
            finish(reply)
        }
    }

    fun reply(value: String) {
        when (value) {
            "approve", "deny" -> work {
                wire?.confirm(value == "approve")
                if (value == "deny") finish("refused")
            }
            "saved", "refused", "duplicate" -> decision.offer(value)
        }
    }

    @Synchronized private fun unpublish() {
        if (published) runCatching { nsd.unregisterService(registration) }
        if (browsing) runCatching { nsd.stopServiceDiscovery(discovery) }
        published = false
        browsing = false
    }

    private fun finish(result: String) {
        if (!stopped.compareAndSet(false, true)) return
        if (result.isNotEmpty()) event(result, "")
        wire?.release()
        decision.offer("refused")
        runCatching { listener?.close() }
        runCatching { channel?.close() }
        unpublish()
        timer.shutdownNow()
    }

    override fun close() = finish("")
}
