package com.henryapps.addictionapps

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

object AlarmScheduler {
    fun schedule(
        context: Context,
        requestCode: Int,
        triggerAtMillis: Long,
        alertId: String,
        notifTitle: String,
        lockMinutes: Int,
        repeatDaily: Boolean = false,
        onlyWhenScreenOn: Boolean = false,
        respectSleepHours: Boolean = false,
        randomMinMinutes: Int = 0,
        randomMaxMinutes: Int = 0
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ExtremeAlarmReceiver::class.java).apply {
            putExtra(NativeConstants.EXTRA_ALERT_ID, alertId)
            putExtra(NativeConstants.EXTRA_NOTIF_TITLE, notifTitle)
            putExtra(NativeConstants.EXTRA_LOCK_MINUTES, lockMinutes)
            putExtra(NativeConstants.EXTRA_REPEAT_DAILY, repeatDaily)
            putExtra(NativeConstants.EXTRA_REQUEST_CODE, requestCode)
            putExtra(NativeConstants.EXTRA_TRIGGER_MILLIS, triggerAtMillis)
            putExtra(NativeConstants.EXTRA_ONLY_WHEN_SCREEN_ON, onlyWhenScreenOn)
            putExtra(NativeConstants.EXTRA_RESPECT_SLEEP_HOURS, respectSleepHours)
            putExtra(NativeConstants.EXTRA_RANDOM_MIN_MINUTES, randomMinMinutes)
            putExtra(NativeConstants.EXTRA_RANDOM_MAX_MINUTES, randomMaxMinutes)
        }

        val pi = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (onlyWhenScreenOn) {
                // Avoid persistent status-bar alarm icon and heavy Doze wakeups for screen-on-only checks
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } else {
                alarmManager.setAlarmClock(AlarmManager.AlarmClockInfo(triggerAtMillis, pi), pi)
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }

    fun cancel(context: Context, requestCode: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode,
            Intent(context, ExtremeAlarmReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(pi)
    }
}
