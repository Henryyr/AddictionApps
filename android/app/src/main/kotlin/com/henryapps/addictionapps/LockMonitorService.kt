package com.henryapps.addictionapps

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import java.util.Calendar

class LockMonitorService : Service(), SharedPreferences.OnSharedPreferenceChangeListener {

    companion object {
        private const val CHANNEL_ID = "lock_monitor_channel"
        private const val NOTIFICATION_ID = 4001
        private const val POLL_INTERVAL_MS = 350L

        @Volatile
        var isRunning: Boolean = false
            private set

        fun start(context: Context) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, LockMonitorService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                appCtx.startForegroundService(intent)
            } else {
                appCtx.startService(intent)
            }
        }

        fun stop(context: Context) {
            val appCtx = context.applicationContext
            appCtx.stopService(Intent(appCtx, LockMonitorService::class.java))
        }
    }

    private data class LockWindow(val startMin: Int, val durationMinutes: Int)

    private val handler = Handler(Looper.getMainLooper())
    private val reusableEvent = UsageEvents.Event()

    private var prefs: SharedPreferences? = null
    private var powerManager: PowerManager? = null

    private var lastLockLaunchMs = 0L
    private var cachedLockUntilMillis = 0L
    private var cachedDebugBypassUntilMillis = 0L
    private var cachedSchedules: List<LockWindow> = emptyList()

    private val pollRunnable = object : Runnable {
        override fun run() {
            checkForegroundApp()
            handler.postDelayed(this, POLL_INTERVAL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager

        val p = getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs = p
        p.registerOnSharedPreferenceChangeListener(this)
        reloadPrefsCache(p)

        startForeground(NOTIFICATION_ID, buildNotification())
        handler.post(pollRunnable)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacksAndMessages(null)
        prefs?.unregisterOnSharedPreferenceChangeListener(this)
        prefs = null
        powerManager = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        super.onDestroy()
    }

    override fun onSharedPreferenceChanged(sharedPreferences: SharedPreferences?, key: String?) {
        val p = sharedPreferences ?: return
        when (key) {
            "flutter.lock_until_millis" ->
                cachedLockUntilMillis = p.getLong("flutter.lock_until_millis", 0L)
            "flutter.debug_bypass_until_millis" ->
                cachedDebugBypassUntilMillis = p.getLong("flutter.debug_bypass_until_millis", 0L)
            "flutter.lock_schedules" ->
                cachedSchedules = parseSchedules(p.getString("flutter.lock_schedules", "[]") ?: "[]")
        }
    }

    private fun reloadPrefsCache(p: SharedPreferences) {
        cachedLockUntilMillis = p.getLong("flutter.lock_until_millis", 0L)
        cachedDebugBypassUntilMillis = p.getLong("flutter.debug_bypass_until_millis", 0L)
        cachedSchedules = parseSchedules(p.getString("flutter.lock_schedules", "[]") ?: "[]")
    }

    private fun checkForegroundApp() {
        if (powerManager?.isInteractive == false) return
        if (SystemLockOverlay.isShowing) return

        val nowMillis = System.currentTimeMillis()
        if (nowMillis < cachedDebugBypassUntilMillis) return

        val p = prefs
        val isPhoneLocked = (nowMillis < cachedLockUntilMillis) || isWithinScheduledLock()
        val hasDeferred = p?.contains(NativeConstants.PREF_DEFERRED_ALERT_ID) == true
        if (!isPhoneLocked && !hasDeferred) return

        val fgPackage = ForegroundAppHelper.queryForegroundPackage(
            context = this,
            reusableEvent = reusableEvent
        ) ?: return
        if (ForegroundAppHelper.isSystemOrAllowedPackage(this, fgPackage)) return

        if (nowMillis - lastLockLaunchMs <= 1500L) return

        val deferred = if (hasDeferred && p != null) {
            ForegroundAppHelper.consumeDeferredAlert(p)
        } else {
            null
        }

        if (deferred != null) {
            lastLockLaunchMs = nowMillis
            launchMainOverlay(deferred.first, deferred.second)
            return
        }

        if (isPhoneLocked) {
            lastLockLaunchMs = nowMillis
            launchMainOverlay("phoneLock", null)
        }
    }

    private fun launchMainOverlay(alertId: String, title: String?) {
        if (SystemLockOverlay.show(this, alertId = alertId, title = title)) {
            return
        }
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(NativeConstants.EXTRA_ALERT_ID, alertId)
            if (title != null) {
                putExtra(NativeConstants.EXTRA_NOTIF_TITLE, title)
            }
        }
        startActivity(launchIntent)
    }

    private fun isWithinScheduledLock(): Boolean {
        if (cachedSchedules.isEmpty()) return false
        val cal = Calendar.getInstance()
        val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        for (w in cachedSchedules) {
            val end = w.startMin + w.durationMinutes
            if (end <= 1440) {
                if (nowMin in w.startMin until end) return true
            } else {
                if (nowMin >= w.startMin || nowMin < (end % 1440)) return true
            }
        }
        return false
    }

    private fun parseSchedules(raw: String): List<LockWindow> {
        return try {
            val arr = JSONArray(raw)
            List(arr.length()) { i ->
                val obj = arr.getJSONObject(i)
                val h = obj.getInt("hour")
                val m = obj.getInt("minute")
                val d = obj.getInt("durationMinutes")
                LockWindow(h * 60 + m, d)
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun buildNotification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Focus Lock Monitor",
                NotificationManager.IMPORTANCE_LOW
            )
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }

        val pi = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Addiction Control Aktif")
            .setContentText("Memantau jadwal kunci HP harian")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(pi)
            .setOngoing(true)
            .build()
    }
}
