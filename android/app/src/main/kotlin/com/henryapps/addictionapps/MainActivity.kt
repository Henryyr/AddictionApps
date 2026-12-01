package com.henryapps.addictionapps

import android.app.Activity
import android.app.AlarmManager
import android.app.KeyguardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQUEST_DEVICE_AUTH = 9001
    }

    private var initialAlertId: String? = null
    private var initialAlertTitle: String? = null
    private var methodChannel: MethodChannel? = null
    private var pendingAuthResult: MethodChannel.Result? = null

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
                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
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
                    "getPermissionStatus" -> {
                        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                        val exactAlarmGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            alarmManager.canScheduleExactAlarms()
                        } else {
                            true
                        }
                        result.success(
                            mapOf(
                                "accessibility" to isAccessibilityEnabled(),
                                "overlay" to Settings.canDrawOverlays(this),
                                "exactAlarm" to exactAlarmGranted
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
        if (requestCode == REQUEST_DEVICE_AUTH) {
            pendingAuthResult?.success(resultCode == Activity.RESULT_OK)
            pendingAuthResult = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pendingAuthResult = null
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun isAccessibilityEnabled(): Boolean {
        val expected = ComponentName(this, BlockerAccessibilityService::class.java).flattenToString()
        val enabledServices = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabledServices)
        while (splitter.hasNext()) {
            if (splitter.next().equals(expected, ignoreCase = true)) {
                return true
            }
        }
        return false
    }
}
