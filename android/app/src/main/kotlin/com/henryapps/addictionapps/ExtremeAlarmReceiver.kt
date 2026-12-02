package com.henryapps.addictionapps

import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import java.util.Calendar
import kotlin.random.Random

class ExtremeAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val alertId = intent.getStringExtra(NativeConstants.EXTRA_ALERT_ID) ?: return
        val title = intent.getStringExtra(NativeConstants.EXTRA_NOTIF_TITLE) ?: "EXTREME REMINDER"
        val lockMinutes = intent.getIntExtra(NativeConstants.EXTRA_LOCK_MINUTES, 0)
        val repeatDaily = intent.getBooleanExtra(NativeConstants.EXTRA_REPEAT_DAILY, false)
        val requestCode = intent.getIntExtra(NativeConstants.EXTRA_REQUEST_CODE, 100)
        val triggerMillis = intent.getLongExtra(NativeConstants.EXTRA_TRIGGER_MILLIS, System.currentTimeMillis())
        val onlyWhenScreenOn = intent.getBooleanExtra(NativeConstants.EXTRA_ONLY_WHEN_SCREEN_ON, false)
        val respectSleepHours = intent.getBooleanExtra(NativeConstants.EXTRA_RESPECT_SLEEP_HOURS, false)
        val randomMin = intent.getIntExtra(NativeConstants.EXTRA_RANDOM_MIN_MINUTES, 0)
        val randomMax = intent.getIntExtra(NativeConstants.EXTRA_RANDOM_MAX_MINUTES, 0)

        if (repeatDaily) {
            AlarmScheduler.schedule(
                context = context,
                requestCode = requestCode,
                triggerAtMillis = triggerMillis + 86_400_000L,
                alertId = alertId,
                notifTitle = title,
                lockMinutes = lockMinutes,
                repeatDaily = true
            )
        } else if (randomMax > 0 && randomMax >= randomMin) {
            val nextDelayMin = if (randomMin == randomMax) {
                randomMin
            } else {
                Random.nextInt(randomMin, randomMax + 1)
            }
            val nextTrigger = if (respectSleepHours && isWithinSleepHours(context)) {
                nextSleepEndMillis(context) + (nextDelayMin * 60_000L)
            } else {
                System.currentTimeMillis() + (nextDelayMin * 60_000L)
            }
            AlarmScheduler.schedule(
                context = context,
                requestCode = requestCode,
                triggerAtMillis = nextTrigger,
                alertId = alertId,
                notifTitle = title,
                lockMinutes = lockMinutes,
                onlyWhenScreenOn = onlyWhenScreenOn,
                respectSleepHours = respectSleepHours,
                randomMinMinutes = randomMin,
                randomMaxMinutes = randomMax
            )
        }

        if (respectSleepHours && isWithinSleepHours(context)) {
            return
        }

        if (onlyWhenScreenOn && !isPhoneInUse(context)) {
            return
        }

        if (lockMinutes > 0) {
            val newLockUntil = System.currentTimeMillis() + (lockMinutes * 60_000L)
            val prefs = context.getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
            val existingLockUntil = prefs.getLong("flutter.lock_until_millis", 0L)
            val mergedLockUntil = maxOf(existingLockUntil, newLockUntil)
            prefs.edit().putLong("flutter.lock_until_millis", mergedLockUntil).apply()
            LockMonitorService.start(context)
        }

        val fgPackage = ForegroundAppHelper.queryForegroundPackage(context)
        if (fgPackage != null && ForegroundAppHelper.isBankingPackage(fgPackage)) {
            ForegroundAppHelper.saveDeferredAlert(context, alertId, title)
            LockMonitorService.start(context)
            return
        }

        SystemLockOverlay.show(context, alertId = alertId, title = title)

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(NativeConstants.EXTRA_ALERT_ID, alertId)
            putExtra(NativeConstants.EXTRA_NOTIF_TITLE, title)
        }

        val fullScreenPi = PendingIntent.getActivity(
            context,
            alertId.hashCode(),
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val channelId = "extreme_alerts"
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val alarmSound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val audioAttrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val ch = NotificationChannel(
                channelId,
                "Extreme Alerts",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                enableVibration(true)
                setSound(alarmSound, audioAttrs)
            }
            nm.createNotificationChannel(ch)
        }

        val notif = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText("Buka layar sekarang.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setSound(alarmSound)
            .setFullScreenIntent(fullScreenPi, true)
            .setAutoCancel(true)
            .build()

        nm.notify(alertId.hashCode(), notif)
        context.startActivity(launchIntent)
    }

    private fun isPhoneInUse(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val km = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        return pm.isInteractive && !km.isKeyguardLocked
    }

    private fun isWithinSleepHours(context: Context): Boolean {
        val prefs = context.getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        val startMin = prefs.getLong("flutter.sleep_start_min", 22L * 60L).toInt()
        val endMin = prefs.getLong("flutter.sleep_end_min", 5L * 60L).toInt()

        val cal = Calendar.getInstance()
        val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        return if (startMin < endMin) {
            nowMin in startMin until endMin
        } else {
            nowMin >= startMin || nowMin < endMin
        }
    }

    private fun nextSleepEndMillis(context: Context): Long {
        val prefs = context.getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        val endMin = prefs.getLong("flutter.sleep_end_min", 5L * 60L).toInt()
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, endMin / 60)
            set(Calendar.MINUTE, endMin % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (cal.timeInMillis <= System.currentTimeMillis()) {
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        return cal.timeInMillis
    }
}
