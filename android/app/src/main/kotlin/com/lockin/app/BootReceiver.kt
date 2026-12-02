package com.lockin.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED || action == Intent.ACTION_LOCKED_BOOT_COMPLETED) {
            LockStateStore.onDeviceBoot(context)
            if (LockStateStore.isLocked(context)) {
                LockForegroundService.start(context)
                if (LockStateStore.getMode(context) == "full_phone") {
                    LockForegroundService.showOverlay(context)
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
