package com.henryapps.addictionapps

import android.app.Activity
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQUEST_DEVICE_AUTH = 9001
        private const val REQUEST_VPN_PERMISSION = 9002
    }

    private var initialAlertId: String? = null
    private var initialAlertTitle: String? = null
    private var methodChannel: MethodChannel? = null
    private var pendingAuthResult: MethodChannel.Result? = null
    private var pendingVpnResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        initialAlertId = intent?.getStringExtra(NativeConstants.EXTRA_ALERT_ID)
        initialAlertTitle = intent?.getStringExtra(NativeConstants.EXTRA_NOTIF_TITLE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NativeConstants.CHANNEL)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "openUsageStatsSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                }
                "openOverlaySettings" -> {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:$packageName")
                    )
                    startActivity(intent)
                    result.success(null)
                }
                "openExactAlarmSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val intent = Intent(
                            Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                    }
                    result.success(null)
                }
                "openBatteryOptimizationSettings" -> {
                    val intent = if (!isBatteryUnrestricted() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Intent(
                            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                            Uri.parse("package:$packageName")
                        )
                    } else {
                        Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                    }
                    startActivity(intent)
                    result.success(null)
                }
                "openAppDetailsSettings" -> {
                    val intent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName")
                    )
                    startActivity(intent)
                    result.success(null)
                }
                "startUrlVpn" -> {
                    requestAndStartVpn(result)
                }
                "stopUrlVpn" -> {
                    LocalDnsVpnService.stop(this)
                    result.success(true)
                }
                "setLockMonitorEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (enabled && isUsageStatsGranted()) {
                        LockMonitorService.start(this)
                    } else if (!enabled) {
                        LockMonitorService.stop(this)
                    }
                    result.success(LockMonitorService.isRunning)
                }
                "showSystemOverlay" -> {
                    val shown = SystemLockOverlay.show(
                        context = this,
                        alertId = call.argument<String>("alertId") ?: "phoneLock",
                        title = call.argument<String>("title"),
                        message = call.argument<String>("message"),
                        requiredPhrase = call.argument<String>("requiredPhrase"),
                        hasTimer = call.argument<Boolean>("hasTimer")
                    )
                    result.success(shown)
                }
                "getPermissionStatus" -> {
                    val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                    val exactAlarmGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        alarmManager.canScheduleExactAlarms()
                    } else {
                        true
                    }
                    result.success(
                        mapOf(
                            "usageStats" to isUsageStatsGranted(),
                            "overlay" to Settings.canDrawOverlays(this),
                            "vpnActive" to LocalDnsVpnService.isRunning,
                            "exactAlarm" to exactAlarmGranted,
                            "batteryUnrestricted" to isBatteryUnrestricted()
                        )
                    )
                }
                "getInitialAlertId" -> {
                    val payload = initialAlertId?.let { id ->
                        mapOf("alertId" to id, "title" to initialAlertTitle)
                    }
                    result.success(payload)
                    initialAlertId = null
                    initialAlertTitle = null
                }
                "scheduleExtremeAlarm" -> {
                    AlarmScheduler.schedule(
                        context = this,
                        requestCode = call.argument<Int>("requestCode") ?: 100,
                        triggerAtMillis = call.argument<Long>("triggerAtMillis") ?: 0L,
                        alertId = call.argument<String>("alertId") ?: "urlBlock",
                        notifTitle = call.argument<String>("notifTitle") ?: "REMINDER",
                        lockMinutes = call.argument<Int>("lockDurationMinutes") ?: 0,
                        repeatDaily = call.argument<Boolean>("repeatDaily") ?: false,
                        onlyWhenScreenOn = call.argument<Boolean>("onlyWhenScreenOn") ?: false,
                        respectSleepHours = call.argument<Boolean>("respectSleepHours") ?: false,
                        randomMinMinutes = call.argument<Int>("randomMinMinutes") ?: 0,
                        randomMaxMinutes = call.argument<Int>("randomMaxMinutes") ?: 0
                    )
                    result.success(true)
                }
                "cancelAlarm" -> {
                    AlarmScheduler.cancel(this, call.argument<Int>("requestCode") ?: 100)
                    result.success(true)
                }
                "moveToBackground" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                "authenticateDevice" -> {
                    authenticateWithDeviceCredential(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val alertId = intent.getStringExtra(NativeConstants.EXTRA_ALERT_ID) ?: return
        val alertTitle = intent.getStringExtra(NativeConstants.EXTRA_NOTIF_TITLE)
        methodChannel?.invokeMethod(
            "triggerAlert",
            mapOf("alertId" to alertId, "title" to alertTitle)
        )
    }

    private fun requestAndStartVpn(result: MethodChannel.Result) {
        val prepareIntent = VpnService.prepare(this)
        if (prepareIntent == null) {
            LocalDnsVpnService.start(this)
            result.success(true)
            return
        }
        pendingVpnResult?.success(false)
        pendingVpnResult = result
        @Suppress("DEPRECATION")
        startActivityForResult(prepareIntent, REQUEST_VPN_PERMISSION)
    }

    @Suppress("DEPRECATION")
    private fun authenticateWithDeviceCredential(result: MethodChannel.Result) {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!km.isDeviceSecure) {
            result.success(true)
            return
        }
        val intent = km.createConfirmDeviceCredentialIntent(
            "Verifikasi Sandi HP",
            "Masukkan PIN, pola, atau sandi HP untuk melihat & mengubah daftar URL."
        )
        if (intent == null) {
            result.success(true)
            return
        }
        pendingAuthResult?.success(false)
        pendingAuthResult = result
        startActivityForResult(intent, REQUEST_DEVICE_AUTH)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        when (requestCode) {
            REQUEST_DEVICE_AUTH -> {
                pendingAuthResult?.success(resultCode == Activity.RESULT_OK)
                pendingAuthResult = null
                return
            }
            REQUEST_VPN_PERMISSION -> {
                val granted = resultCode == Activity.RESULT_OK
                if (granted) {
                    LocalDnsVpnService.start(this)
                }
                pendingVpnResult?.success(granted)
                pendingVpnResult = null
                return
            }
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pendingAuthResult = null
        pendingVpnResult = null
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun isUsageStatsGranted(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun isBatteryUnrestricted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return true
        return pm.isIgnoringBatteryOptimizations(packageName)
    }
}
