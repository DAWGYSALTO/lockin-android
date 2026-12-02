package com.lockin.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ScheduleAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val scheduleId = intent?.getStringExtra(EXTRA_SCHEDULE_ID)
        val schedule = if (!scheduleId.isNullOrEmpty()) {
            LockStateStore.getScheduleById(context, scheduleId)
        } else {
            null
        }

        ScheduleAlarmManager.syncAll(context)

        if (schedule == null) return
        val enabled = schedule["enabled"] as? Boolean ?: false
        if (!enabled || LockStateStore.hasActiveSession(context)) return

        val mode = schedule["mode"] as? String ?: "full_phone"
        val durationMinutes = (schedule["durationMinutes"] as? Number)?.toInt() ?: 60
        val scheduleEmergencyOnly = schedule["emergencyOnly"] as? Boolean ?: false
        val blockedPackages = LockStateStore.getBlockedPackages(context).toList()
        val blockedNames = LockStateStore.getBlockedNames(context)
        val effectiveMode = if (mode == "apps" && blockedPackages.isNotEmpty()) {
            "apps"
        } else {
            "full_phone"
        }

        val res = LockStateStore.startLock(
            context = context,
            mode = effectiveMode,
            durationMinutes = durationMinutes,
            blockedPackages = blockedPackages,
            blockedNames = blockedNames,
            allowedNotificationPackages = null,
            allowedNotificationNames = null,
            emergencyOnly = scheduleEmergencyOnly
        )

        if (res["ok"] == true) {
            LockForegroundService.start(context)
            LockNotificationListenerService.onLockStarted(context)
            if (effectiveMode == "full_phone") {
                LockForegroundService.showOverlay(context)
                val launchMainActivityIntent = Intent(context, MainActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                    )
                }
                runCatching { context.startActivity(launchMainActivityIntent) }
            }
        }
    }

    companion object {
        const val EXTRA_SCHEDULE_ID = "schedule_id"
    }
}
