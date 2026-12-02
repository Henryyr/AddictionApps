package com.henryapps.addictionapps

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build

object ForegroundAppHelper {
    private val bankingPrefixes = listOf(
        "com.bca",
        "com.bcadigital",
        "com.bankmandiri",
        "id.co.bankmandiri",
        "id.co.bri",
        "com.bri",
        "src.com.bni",
        "id.co.bni",
        "com.bsm",
        "id.co.bankbsi",
        "id.co.cimbniaga",
        "com.cimb",
        "id.co.seabank",
        "com.jago.digitalbanking",
        "com.btpn.dc",
        "net.myinfosys.permatamobilex",
        "id.co.permatabank",
        "com.ocbcnisp",
        "id.co.danamon",
        "com.allobank",
        "id.co.superbank",
        "id.dana",
        "ovo.id",
        "com.gopay",
        "com.linkaja"
    )

    fun isBankingPackage(pkg: String): Boolean {
        val lower = pkg.lowercase()
        if (lower.contains("mybca")) return true
        return bankingPrefixes.any { lower.startsWith(it) }
    }

    fun isSystemOrAllowedPackage(context: Context, pkg: String): Boolean {
        if (pkg == context.applicationContext.packageName) return true
        if (pkg == "com.android.systemui") return true
        if (isBankingPackage(pkg)) return true
        return pkg.contains("dialer") ||
            pkg.contains("telecom") ||
            pkg.contains("inputmethod") ||
            pkg.contains("keyboard")
    }

    fun queryForegroundPackage(
        context: Context,
        lookbackMs: Long = 10_000L,
        reusableEvent: UsageEvents.Event? = null
    ): String? {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            ?: return null
        val nowMillis = System.currentTimeMillis()
        val events = usm.queryEvents(nowMillis - lookbackMs, nowMillis) ?: return null
        val event = reusableEvent ?: UsageEvents.Event()
        var latestPkg: String? = null

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val type = event.eventType
            @Suppress("DEPRECATION")
            val isForeground = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                type == UsageEvents.Event.ACTIVITY_RESUMED
            } else {
                type == UsageEvents.Event.MOVE_TO_FOREGROUND
            }
            if (isForeground) {
                latestPkg = event.packageName
            }
        }
        return latestPkg
    }

    fun saveDeferredAlert(context: Context, alertId: String, title: String) {
        val prefs = context.getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putString(NativeConstants.PREF_DEFERRED_ALERT_ID, alertId)
            .putString(NativeConstants.PREF_DEFERRED_ALERT_TITLE, title)
            .apply()
    }

    fun consumeDeferredAlert(prefs: SharedPreferences): Pair<String, String?>? {
        val alertId = prefs.getString(NativeConstants.PREF_DEFERRED_ALERT_ID, null) ?: return null
        val title = prefs.getString(NativeConstants.PREF_DEFERRED_ALERT_TITLE, null)
        prefs.edit()
            .remove(NativeConstants.PREF_DEFERRED_ALERT_ID)
            .remove(NativeConstants.PREF_DEFERRED_ALERT_TITLE)
            .apply()
        return alertId to title
    }
}
