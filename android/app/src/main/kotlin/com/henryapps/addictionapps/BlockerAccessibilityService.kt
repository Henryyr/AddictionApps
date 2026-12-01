package com.henryapps.addictionapps

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast
import org.json.JSONArray
import java.util.Calendar

class BlockerAccessibilityService : AccessibilityService(),
    SharedPreferences.OnSharedPreferenceChangeListener {

    private var prefs: SharedPreferences? = null
    private var lastLockLaunchMs = 0L
    private var lastUrlLaunchMs = 0L
    private var lastUrlCheckMs = 0L

    // In-memory cache to avoid disk/JSON parsing on every accessibility event
    private var cachedLockUntilMillis = 0L
    private var cachedDebugBypassUntilMillis = 0L
    private var cachedBlockedUrls: List<String> = emptyList()
    private var cachedSchedules: List<LockWindow> = emptyList()

    private data class LockWindow(val startMin: Int, val durationMinutes: Int)

    private val browserPackages = setOf(
        "com.android.chrome",
        "org.mozilla.firefox",
        "com.sec.android.app.sbrowser",
        "com.brave.browser",
        "com.microsoft.emmx"
    )

    override fun onServiceConnected() {
        super.onServiceConnected()
        val p = getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs = p
        p.registerOnSharedPreferenceChangeListener(this)
        reloadPrefsCache(p)
    }

    override fun onSharedPreferenceChanged(sharedPreferences: SharedPreferences?, key: String?) {
        val p = sharedPreferences ?: return
        when (key) {
            "flutter.lock_until_millis" ->
                cachedLockUntilMillis = p.getLong("flutter.lock_until_millis", 0L)
            "flutter.debug_bypass_until_millis" ->
                cachedDebugBypassUntilMillis = p.getLong("flutter.debug_bypass_until_millis", 0L)
            "flutter.blocked_urls" ->
                cachedBlockedUrls = parseJsonList(p.getString("flutter.blocked_urls", "[]") ?: "[]")
            "flutter.lock_schedules" ->
                cachedSchedules = parseSchedules(p.getString("flutter.lock_schedules", "[]") ?: "[]")
        }
    }

    private fun reloadPrefsCache(p: SharedPreferences) {
        cachedLockUntilMillis = p.getLong("flutter.lock_until_millis", 0L)
        cachedDebugBypassUntilMillis = p.getLong("flutter.debug_bypass_until_millis", 0L)
        cachedBlockedUrls = parseJsonList(p.getString("flutter.blocked_urls", "[]") ?: "[]")
        cachedSchedules = parseSchedules(p.getString("flutter.lock_schedules", "[]") ?: "[]")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val packageName = event.packageName?.toString() ?: return
        if (isSystemOrAllowedPackage(packageName)) return

        val nowMillis = System.currentTimeMillis()
        if (nowMillis < cachedDebugBypassUntilMillis) return

        // 1. PHONE LOCK (Timer / Shalat Lock / Multi-Jadwal Harian)
        val isPhoneLocked = (nowMillis < cachedLockUntilMillis) || isWithinScheduledLock()
        if (isPhoneLocked) {
            if (nowMillis - lastLockLaunchMs > 1500L) {
                lastLockLaunchMs = nowMillis
                launchAlert("phoneLock")
            }
            return
        }

        // 2. DYNAMIC URL BLOCKER (skip immediately if not a browser or no URLs configured)
        if (cachedBlockedUrls.isEmpty() || !browserPackages.contains(packageName)) return

        // Throttle rapid content-changed events during scrolling/typing
        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED &&
            nowMillis - lastUrlCheckMs < 300L
        ) {
            return
        }
        lastUrlCheckMs = nowMillis

        val rootNode = rootInActiveWindow ?: return
        val currentUrl = extractUrlFromBrowser(rootNode, packageName) ?: return
        val matched = cachedBlockedUrls.any { currentUrl.contains(it, ignoreCase = true) }

        if (matched && nowMillis - lastUrlLaunchMs > 1500L) {
            lastUrlLaunchMs = nowMillis
            launchAlert("urlBlock")
            performGlobalAction(GLOBAL_ACTION_BACK)
            Toast.makeText(
                applicationContext,
                "URL diblokir: $currentUrl",
                Toast.LENGTH_SHORT
            ).show()
        }
    }

    private fun isSystemOrAllowedPackage(pkg: String): Boolean {
        if (pkg == applicationContext.packageName) return true
        if (pkg == "com.android.systemui") return true
        return pkg.contains("dialer") ||
            pkg.contains("telecom") ||
            pkg.contains("inputmethod") ||
            pkg.contains("keyboard")
    }

    private fun isWithinScheduledLock(): Boolean {
        if (cachedSchedules.isEmpty()) return false
        val now = Calendar.getInstance()
        val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        for (window in cachedSchedules) {
            val endMin = window.startMin + window.durationMinutes
            if (endMin <= 1440) {
                if (nowMin in window.startMin until endMin) return true
            } else {
                val wrappedEnd = endMin % 1440
                if (nowMin >= window.startMin || nowMin < wrappedEnd) return true
            }
        }
        return false
    }

    private fun parseSchedules(raw: String): List<LockWindow> {
        val list = mutableListOf<LockWindow>()
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                val startMin = obj.optInt("hour", -1) * 60 + obj.optInt("minute", -1)
                val duration = obj.optInt("durationMinutes", 0)
                if (startMin >= 0 && duration > 0) {
                    list.add(LockWindow(startMin, duration))
                }
            }
        } catch (_: Exception) {}
        return list
    }

    private fun extractUrlFromBrowser(root: AccessibilityNodeInfo, pkg: String): String? {
        val urlBarIds = listOf(
            "$pkg:id/url_bar",
            "$pkg:id/mozac_browser_toolbar_url_view",
            "$pkg:id/location_bar_edit_text"
        )
        for (id in urlBarIds) {
            val nodes = root.findAccessibilityNodeInfosByViewId(id)
            if (!nodes.isNullOrEmpty()) return nodes[0].text?.toString()
        }
        return null
    }

    private fun launchAlert(alertId: String) {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
            putExtra(NativeConstants.EXTRA_ALERT_ID, alertId)
        }
        startActivity(intent)
    }

    private fun parseJsonList(jsonStr: String): List<String> {
        val list = mutableListOf<String>()
        try {
            val array = JSONArray(jsonStr)
            for (i in 0 until array.length()) {
                val item = array.getString(i)
                if (item.isNotBlank()) list.add(item)
            }
        } catch (_: Exception) {}
        return list
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        prefs?.unregisterOnSharedPreferenceChangeListener(this)
        prefs = null
        super.onDestroy()
    }
}
