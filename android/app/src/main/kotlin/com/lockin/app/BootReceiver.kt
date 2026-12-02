package com.lockin.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (!LockStateStore.isUserUnlocked(context)) return

        if (
            action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_LOCKED_BOOT_COMPLETED ||
            action == Intent.ACTION_USER_UNLOCKED
        ) {
            LockStateStore.onDeviceBoot(context)
            if (LockStateStore.hasActiveSession(context)) {
                LockForegroundService.start(context)
                if (LockStateStore.isLocked(context) && LockStateStore.getMode(context) == "full_phone") {
                    LockForegroundService.showOverlay(context)
                    val launchMain = Intent(context, MainActivity::class.java).apply {
                        addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP
                        )
                    }
                    runCatching { context.startActivity(launchMain) }
                }
            }
            runCatching { ScheduleAlarmManager.syncAll(context) }
        } else if (
            action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            runCatching { ScheduleAlarmManager.syncAll(context) }
        }
    }
}
