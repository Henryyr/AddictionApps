package com.henryapps.addictionapps

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.util.concurrent.atomic.AtomicBoolean

class LocalDnsVpnService : VpnService(), SharedPreferences.OnSharedPreferenceChangeListener {

    companion object {
        const val ACTION_START = "com.henryapps.addictionapps.VPN_START"
        const val ACTION_STOP = "com.henryapps.addictionapps.VPN_STOP"

        private const val CHANNEL_ID = "vpn_filter_channel"
        private const val NOTIFICATION_ID = 4002
        private const val VPN_ADDRESS = "10.0.0.2"
        private const val VPN_DNS = "10.0.0.1"
        private const val VPN_IPV6_ADDRESS = "fd00:1::2"
        private const val VPN_IPV6_DNS = "fd00:1::1"
        private const val UPSTREAM_DNS = "1.1.1.1"
        private const val DNS_PORT = 53
        private const val MAX_PACKET_SIZE = 32767

        @Volatile
        var isRunning: Boolean = false
            private set

        fun start(context: Context) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, LocalDnsVpnService::class.java).apply {
                action = ACTION_START
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                appCtx.startForegroundService(intent)
            } else {
                appCtx.startService(intent)
            }
        }

        fun stop(context: Context) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, LocalDnsVpnService::class.java).apply {
                action = ACTION_STOP
            }
            appCtx.startService(intent)
        }
    }

    private val running = AtomicBoolean(false)
    private var vpnInterface: ParcelFileDescriptor? = null
    private var vpnThread: Thread? = null
    private var prefs: SharedPreferences? = null

    @Volatile
    private var cachedBlockedDomains: List<String> = emptyList()

    @Volatile
    private var lastOverlayMs = 0L

    override fun onCreate() {
        super.onCreate()
        val p = getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs = p
        p.registerOnSharedPreferenceChangeListener(this)
        cachedBlockedDomains = parseDomains(p.getString("flutter.blocked_urls", "[]") ?: "[]")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopVpn()
            stopSelf()
            return START_NOT_STICKY
        }

        startForeground(NOTIFICATION_ID, buildNotification())
        if (!running.get()) {
            startVpn()
        }
        return START_STICKY
    }

    override fun onRevoke() {
        stopVpn()
        stopSelf()
        super.onRevoke()
    }

    override fun onDestroy() {
        stopVpn()
        prefs?.unregisterOnSharedPreferenceChangeListener(this)
        prefs = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        super.onDestroy()
    }

    override fun onSharedPreferenceChanged(sharedPreferences: SharedPreferences?, key: String?) {
        if (key == "flutter.blocked_urls") {
            val raw = sharedPreferences?.getString("flutter.blocked_urls", "[]") ?: "[]"
            cachedBlockedDomains = parseDomains(raw)
        }
    }

    private fun startVpn() {
        val builder = Builder()
            .setSession("AddictionControl DNS")
            .setMtu(1500)
            .addAddress(VPN_ADDRESS, 32)
            .addDnsServer(VPN_DNS)
            .addRoute(VPN_DNS, 32)
            .addAddress(VPN_IPV6_ADDRESS, 128)
            .addDnsServer(VPN_IPV6_DNS)
            .addRoute(VPN_IPV6_DNS, 128)

        val tun = builder.establish() ?: return
        vpnInterface = tun
        running.set(true)
        isRunning = true

        vpnThread = Thread({
            runDnsLoop(tun)
        }, "LocalDnsVpnThread").apply {
            isDaemon = true
            start()
        }
    }

    private fun stopVpn() {
        running.set(false)
        isRunning = false
        vpnThread?.interrupt()
        vpnThread = null
        try {
            vpnInterface?.close()
        } catch (_: Exception) {
        } finally {
            vpnInterface = null
        }
    }

    private fun runDnsLoop(tun: ParcelFileDescriptor) {
        val packet = ByteArray(MAX_PACKET_SIZE)
        val dnsReplyBuf = ByteArray(4096)
        val upstreamAddr = InetAddress.getByName(UPSTREAM_DNS)

        try {
            FileInputStream(tun.fileDescriptor).use { input ->
                FileOutputStream(tun.fileDescriptor).use { output ->
                    while (running.get() && !Thread.currentThread().isInterrupted) {
                        val length = input.read(packet)
                        if (length <= 0) {
                            if (length < 0) break
                            continue
                        }
                        handlePacket(packet, length, dnsReplyBuf, upstreamAddr, output)
                    }
                }
            }
        } catch (_: Exception) {
            // Expected when TUN is closed during stopVpn()
        } finally {
            running.set(false)
            isRunning = false
        }
    }

    private fun handlePacket(
        packet: ByteArray,
        length: Int,
        dnsReplyBuf: ByteArray,
        upstreamAddr: InetAddress,
        output: FileOutputStream
    ) {
        if (length < 28) return
        val version = (packet[0].toInt() ushr 4) and 0xF
        if (version != 4) return

        val ihl = (packet[0].toInt() and 0xF) * 4
        if (ihl < 20 || length < ihl + 8) return
        val protocol = packet[9].toInt() and 0xFF
        if (protocol != 17) return // UDP only

        val dstPort = ((packet[ihl + 2].toInt() and 0xFF) shl 8) or (packet[ihl + 3].toInt() and 0xFF)
        if (dstPort != DNS_PORT) return

        val dnsOffset = ihl + 8
        val dnsLength = length - dnsOffset
        if (dnsLength < 12) return

        val qname = extractDnsQName(packet, dnsOffset, length)
        val blocked = qname != null && isDomainBlocked(qname)

        if (blocked) {
            val nxLength = buildNxDomainPayload(packet, dnsOffset, dnsLength, dnsReplyBuf)
            if (nxLength > 0) {
                writeUdpReply(packet, ihl, dnsReplyBuf, nxLength, output)
            }
            triggerUrlBlockOverlay()
            return
        }

        val replyLength = forwardDnsQuery(packet, dnsOffset, dnsLength, upstreamAddr, dnsReplyBuf)
        if (replyLength > 0) {
            writeUdpReply(packet, ihl, dnsReplyBuf, replyLength, output)
        }
    }

    private fun triggerUrlBlockOverlay() {
        val now = System.currentTimeMillis()
        if (SystemLockOverlay.isShowing) return
        if (now - lastOverlayMs < 15_000L) return
        if (now - SystemLockOverlay.lastUrlBlockDismissedMs < 15_000L) return
        val fg = ForegroundAppHelper.queryForegroundPackage(this)
        if (fg != null && ForegroundAppHelper.isBankingPackage(fg)) return
        lastOverlayMs = now
        SystemLockOverlay.show(this, alertId = "urlBlock")
    }

    private fun forwardDnsQuery(
        packet: ByteArray,
        dnsOffset: Int,
        dnsLength: Int,
        upstreamAddr: InetAddress,
        replyBuf: ByteArray
    ): Int {
        return try {
            DatagramSocket().use { socket ->
                if (!protect(socket)) return -1
                socket.soTimeout = 2000
                val outPacket = DatagramPacket(packet, dnsOffset, dnsLength, upstreamAddr, DNS_PORT)
                socket.send(outPacket)
                val inPacket = DatagramPacket(replyBuf, replyBuf.size)
                socket.receive(inPacket)
                inPacket.length
            }
        } catch (_: Exception) {
            -1
        }
    }

    private fun buildNxDomainPayload(
        packet: ByteArray,
        dnsOffset: Int,
        dnsLength: Int,
        replyBuf: ByteArray
    ): Int {
        if (dnsLength > replyBuf.size) return -1
        System.arraycopy(packet, dnsOffset, replyBuf, 0, dnsLength)
        // Set QR = 1 (response), preserve RD bit, set RCODE = 3 (NXDOMAIN)
        replyBuf[2] = (replyBuf[2].toInt() or 0x80).toByte()
        replyBuf[3] = ((replyBuf[3].toInt() and 0x70) or 0x83).toByte()
        // Zero answer/authority/additional counts
        replyBuf[6] = 0; replyBuf[7] = 0
        replyBuf[8] = 0; replyBuf[9] = 0
        replyBuf[10] = 0; replyBuf[11] = 0
        return dnsLength
    }

    private fun writeUdpReply(
        reqPacket: ByteArray,
        reqIhl: Int,
        dnsPayload: ByteArray,
        dnsLen: Int,
        output: FileOutputStream
    ) {
        val totalLen = 20 + 8 + dnsLen
        val reply = ByteArray(totalLen)

        // IPv4 header (20 bytes)
        reply[0] = 0x45.toByte()
        reply[1] = 0
        reply[2] = (totalLen ushr 8).toByte()
        reply[3] = (totalLen and 0xFF).toByte()
        reply[4] = 0; reply[5] = 0
        reply[6] = 0x40.toByte(); reply[7] = 0
        reply[8] = 64
        reply[9] = 17 // UDP
        // Swap src and dst IP
        System.arraycopy(reqPacket, 16, reply, 12, 4)
        System.arraycopy(reqPacket, 12, reply, 16, 4)

        val ipChecksum = computeChecksum(reply, 0, 20)
        reply[10] = (ipChecksum ushr 8).toByte()
        reply[11] = (ipChecksum and 0xFF).toByte()

        // UDP header (swap src and dst ports)
        reply[20] = reqPacket[reqIhl + 2]
        reply[21] = reqPacket[reqIhl + 3]
        reply[22] = reqPacket[reqIhl]
        reply[23] = reqPacket[reqIhl + 1]
        val udpLen = 8 + dnsLen
        reply[24] = (udpLen ushr 8).toByte()
        reply[25] = (udpLen and 0xFF).toByte()
        reply[26] = 0; reply[27] = 0 // UDP checksum 0 (valid in IPv4)

        System.arraycopy(dnsPayload, 0, reply, 28, dnsLen)
        output.write(reply)
    }

    private fun computeChecksum(buf: ByteArray, offset: Int, len: Int): Int {
        var sum = 0
        var i = offset
        while (i < offset + len) {
            val hi = buf[i].toInt() and 0xFF
            val lo = if (i + 1 < offset + len) buf[i + 1].toInt() and 0xFF else 0
            sum += (hi shl 8) or lo
            i += 2
        }
        while ((sum ushr 16) != 0) {
            sum = (sum and 0xFFFF) + (sum ushr 16)
        }
        return sum.inv() and 0xFFFF
    }

    private fun extractDnsQName(packet: ByteArray, dnsOffset: Int, packetEnd: Int): String? {
        var pos = dnsOffset + 12
        if (pos >= packetEnd) return null
        val sb = StringBuilder()
        while (pos < packetEnd) {
            val labelLen = packet[pos].toInt() and 0xFF
            if (labelLen == 0) break
            if ((labelLen and 0xC0) != 0) break // Compression pointer not expected in question
            pos++
            if (pos + labelLen > packetEnd) return null
            if (sb.isNotEmpty()) sb.append('.')
            for (i in 0 until labelLen) {
                sb.append((packet[pos + i].toInt() and 0xFF).toChar())
            }
            pos += labelLen
        }
        return if (sb.isEmpty()) null else sb.toString().lowercase()
    }

    private fun isDomainBlocked(qname: String): Boolean {
        val domains = cachedBlockedDomains
        for (domain in domains) {
            if (qname == domain || qname.endsWith(".$domain") || qname.contains(domain)) {
                return true
            }
        }
        return false
    }

    private fun parseDomains(raw: String): List<String> {
        return try {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val cleaned = arr.getString(i)
                        .trim()
                        .lowercase()
                        .removePrefix("https://")
                        .removePrefix("http://")
                        .removePrefix("www.")
                        .substringBefore('/')
                        .trim()
                    if (cleaned.isNotEmpty()) add(cleaned)
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun buildNotification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "DNS URL Blocker",
                NotificationManager.IMPORTANCE_LOW
            )
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }

        val pi = PendingIntent.getActivity(
            this,
            1,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("URL Blocker Aktif")
            .setContentText("Memfilter domain terblokir secara lokal")
            .setSmallIcon(android.R.drawable.ic_secure)
            .setContentIntent(pi)
            .setOngoing(true)
            .build()
    }
}
