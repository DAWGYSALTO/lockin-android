package com.lockin.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

object ScheduleAlarmManager {

    private const val ACTION_TRIGGER_SCHEDULE = "com.lockin.app.ACTION_TRIGGER_SCHEDULE"

    fun syncAll(context: Context) {
        val appCtx = context.applicationContext
        val am = appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val schedules = LockStateStore.getSchedules(appCtx)
        val nowMs = System.currentTimeMillis()

        for (schedule in schedules) {
            val id = schedule["id"] as? String ?: continue
            if (id.isEmpty()) continue
            val enabled = schedule["enabled"] as? Boolean ?: false
            val pi = buildPendingIntent(appCtx, id)

            am.cancel(pi)
            if (!enabled) continue

            val startHour = (schedule["startHour"] as? Number)?.toInt() ?: 22
            val startMinute = (schedule["startMinute"] as? Number)?.toInt() ?: 0
            val rawDays = (schedule["daysOfWeek"] as? List<*>)
                ?.mapNotNull { (it as? Number)?.toInt() }
                ?: listOf(1, 2, 3, 4, 5, 6, 7)

            val triggerAtMs = LockStateStore.computeNextTriggerAtMs(
                startHour = startHour,
                startMinute = startMinute,
                daysOfWeek = rawDays,
                nowMs = nowMs
            )
            if (triggerAtMs <= 0L) continue

            armAlarm(am, triggerAtMs, pi)
        }
    }

    fun cancelSchedule(context: Context, id: String) {
        if (id.isEmpty()) return
        val appCtx = context.applicationContext
        val am = appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val pi = buildPendingIntent(appCtx, id)
        am.cancel(pi)
        pi.cancel()
    }

    private fun armAlarm(am: AlarmManager, triggerAtMs: Long, pi: PendingIntent) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (am.canScheduleExactAlarms()) {
                runCatching {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }.onFailure {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
        } else {
            am.setExact(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
        }
    }

    private fun buildPendingIntent(context: Context, id: String): PendingIntent {
        val requestCode = 30000 + (id.hashCode() and 0x3FFF)
        val intent = Intent(context, ScheduleAlarmReceiver::class.java).apply {
            action = ACTION_TRIGGER_SCHEDULE
            putExtra(ScheduleAlarmReceiver.EXTRA_SCHEDULE_ID, id)
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
