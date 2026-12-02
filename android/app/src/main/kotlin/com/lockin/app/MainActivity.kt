package com.lockin.app

import android.Manifest
import android.app.ActivityManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.activity.OnBackPressedCallback
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    private val channelName = "com.lockin.app/lock"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (LockStateStore.isLocked(this@MainActivity) &&
                    LockStateStore.getMode(this@MainActivity) == "full_phone"
                ) {
                    return
                }
                isEnabled = false
                onBackPressedDispatcher.onBackPressed()
                isEnabled = true
            }
        })

        if (LockStateStore.isLocked(this)) {
            LockForegroundService.start(this)
            LockNotificationListenerService.onLockStarted(this)
        }
        applyLockWindowMode()
        ScheduleAlarmManager.syncAll(this)
    }

    override fun onResume() {
        super.onResume()
        LockForegroundService.hideOverlay(this)
        if (LockStateStore.reconcileExpiration(this)) {
            LockNotificationListenerService.onLockEnded(this)
        }
        applyLockWindowMode()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            applyLockWindowMode()
        }
    }

    override fun onPause() {
        super.onPause()
        if (LockStateStore.isLocked(this) &&
            LockStateStore.getMode(this) == "full_phone" &&
            Settings.canDrawOverlays(this)
        ) {
            LockForegroundService.showOverlay(this)
        }
    }

    private fun applyLockWindowMode() {
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        val am = getSystemService(ACTIVITY_SERVICE) as? ActivityManager
        val lockedFullPhone = LockStateStore.isLocked(this) &&
            LockStateStore.getMode(this) == "full_phone"

        if (lockedFullPhone) {
            controller.systemBarsBehavior =
                WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            controller.hide(WindowInsetsCompat.Type.systemBars())

            if (LockStateStore.isScreenPinningEnabled(this) &&
                am != null &&
                am.lockTaskModeState == ActivityManager.LOCK_TASK_MODE_NONE
            ) {
                runCatching { startLockTask() }
            }
        } else {
            if (am != null && am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE) {
                runCatching { stopLockTask() }
            }
            controller.show(WindowInsetsCompat.Type.systemBars())
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPermissions" -> result.success(getPermissionStatus())
                    "openNotificationAccessSettings" -> {
                        runCatching {
                            startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        }
                        result.success(true)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                2001
                            )
                        }
                        result.success(true)
                    }
                    "requestOverlayPermission" -> {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        runCatching { startActivity(intent) }
                        result.success(true)
                    }
                    "openAccessibilitySettings" -> {
                        runCatching { startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)) }
                        result.success(true)
                    }
                    "openUsageAccessSettings" -> {
                        runCatching { startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)) }
                        result.success(true)
                    }
                    "getScreenTime" -> {
                        val days = call.argument<Number>("days")?.toInt() ?: 7
                        Thread {
                            val data = runCatching {
                                ScreenTimeStatsProvider.getScreenTimeHistory(this, days)
                            }.getOrElse {
                                mapOf(
                                    "hasPermission" to ScreenTimeStatsProvider.hasUsageAccess(this),
                                    "days" to emptyList<Any>(),
                                    "topApps" to emptyList<Any>(),
                                    "todaySeconds" to 0L,
                                    "totalSeconds" to 0L,
                                    "averageSeconds" to 0L,
                                    "peakSeconds" to 0L
                                )
                            }
                            runOnUiThread {
                                result.success(data)
                            }
                        }.start()
                    }
                    "startScreenPinning" -> {
                        val am = getSystemService(ACTIVITY_SERVICE) as? ActivityManager
                        if (am != null && am.lockTaskModeState == ActivityManager.LOCK_TASK_MODE_NONE) {
                            runCatching { startLockTask() }
                        }
                        result.success(true)
                    }
                    "stopScreenPinning" -> {
                        val am = getSystemService(ACTIVITY_SERVICE) as? ActivityManager
                        if (am != null && am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE) {
                            runCatching { stopLockTask() }
                        }
                        result.success(true)
                    }
                    "openEmergencyDialer" -> {
                        val dial = Intent(Intent.ACTION_DIAL)
                        runCatching { startActivity(dial) }
                        result.success(true)
                    }
                    "getInstalledApps" -> {
                        result.success(queryInstalledApps())
                    }
                    "getState" -> {
                        val justExpired = LockStateStore.reconcileExpiration(this)
                        if (justExpired) {
                            LockNotificationListenerService.onLockEnded(this)
                            applyLockWindowMode()
                        }
                        result.success(LockStateStore.getStateSnapshot(this))
                    }
                    "startLock" -> {
                        val mode = call.argument<String>("mode") ?: "full_phone"
                        val durationMinutes = call.argument<Int>("durationMinutes") ?: 60
                        val blockedPackages = call.argument<List<String>>("blockedPackages") ?: emptyList()
                        val blockedNames = call.argument<List<String>>("blockedNames") ?: emptyList()
                        val allowedNotificationPackages =
                            call.argument<List<String>>("allowedNotificationPackages")
                        val allowedNotificationNames =
                            call.argument<List<String>>("allowedNotificationNames")
                        val emergencyOnly = call.argument<Boolean>("emergencyOnly") ?: false

                        val res = LockStateStore.startLock(
                            context = this,
                            mode = mode,
                            durationMinutes = durationMinutes,
                            blockedPackages = blockedPackages,
                            blockedNames = blockedNames,
                            allowedNotificationPackages = allowedNotificationPackages,
                            allowedNotificationNames = allowedNotificationNames,
                            emergencyOnly = emergencyOnly
                        )
                        if (res["ok"] == true) {
                            LockForegroundService.start(this)
                            LockNotificationListenerService.onLockStarted(this)
                            applyLockWindowMode()
                        }
                        result.success(res)
                    }
                    "setAllowedNotificationPackages" -> {
                        val packages = call.argument<List<String>>("packages") ?: emptyList()
                        val names = call.argument<List<String>>("names") ?: emptyList()
                        LockStateStore.setAllowedNotificationPackages(this, packages, names)
                        result.success(true)
                    }
                    "recordBreakFail" -> {
                        result.success(LockStateStore.recordBreakFail(this))
                    }
                    "completeBreakLock" -> {
                        val res = LockStateStore.completeBreakLock(this)
                        if (res["ok"] == true) {
                            LockForegroundService.stop(this)
                            LockNotificationListenerService.onLockEnded(this)
                            applyLockWindowMode()
                        }
                        result.success(res)
                    }
                    "useEmergencyOpen" -> {
                        val res = LockStateStore.useEmergencyOpen(this)
                        if (res["ok"] == true) {
                            LockForegroundService.stop(this)
                            LockNotificationListenerService.onLockEnded(this)
                            applyLockWindowMode()
                        }
                        result.success(res)
                    }
                    "awardEmergencyOpen" -> {
                        result.success(LockStateStore.awardEmergencyOpen(this))
                    }
                    "recordEarnChallengeFailed" -> {
                        result.success(LockStateStore.recordEarnChallengeFailed(this))
                    }
                    "setScreenPinningEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        LockStateStore.setScreenPinningEnabled(this, enabled)
                        applyLockWindowMode()
                        result.success(true)
                    }
                    "setThemeMode" -> {
                        val mode = call.argument<String>("mode") ?: "dark"
                        LockStateStore.setThemeMode(this, mode)
                        result.success(true)
                    }
                    "saveSchedule" -> {
                        val id = call.argument<String>("id")
                        val label = call.argument<String>("label") ?: ""
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        val startHour = call.argument<Number>("startHour")?.toInt() ?: 22
                        val startMinute = call.argument<Number>("startMinute")?.toInt() ?: 0
                        val durationMinutes = call.argument<Number>("durationMinutes")?.toInt() ?: 60
                        val daysOfWeek = call.argument<List<Number>>("daysOfWeek")
                            ?.map { it.toInt() }
                            ?: listOf(1, 2, 3, 4, 5, 6, 7)
                        val mode = call.argument<String>("mode") ?: "full_phone"
                        val emergencyOnly = call.argument<Boolean>("emergencyOnly") ?: false
                        val res = LockStateStore.saveSchedule(
                            context = this,
                            id = id,
                            label = label,
                            enabled = enabled,
                            startHour = startHour,
                            startMinute = startMinute,
                            durationMinutes = durationMinutes,
                            daysOfWeek = daysOfWeek,
                            mode = mode,
                            emergencyOnly = emergencyOnly
                        )
                        if (res["ok"] == true) {
                            ScheduleAlarmManager.syncAll(this)
                        }
                        result.success(res)
                    }
                    "toggleSchedule" -> {
                        val id = call.argument<String>("id") ?: ""
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val res = LockStateStore.toggleSchedule(this, id, enabled)
                        if (res["ok"] == true) {
                            ScheduleAlarmManager.syncAll(this)
                        }
                        result.success(res)
                    }
                    "deleteSchedule" -> {
                        val id = call.argument<String>("id") ?: ""
                        if (!LockStateStore.isLocked(this) && id.isNotEmpty()) {
                            ScheduleAlarmManager.cancelSchedule(this, id)
                        }
                        val res = LockStateStore.deleteSchedule(this, id)
                        if (res["ok"] == true) {
                            ScheduleAlarmManager.syncAll(this)
                        }
                        result.success(res)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getPermissionStatus(): Map<String, Boolean> {
        val notificationAccess = NotificationManagerCompat
            .getEnabledListenerPackages(this)
            .contains(packageName)

        val notifications = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

        val overlay = Settings.canDrawOverlays(this)

        val enabledServices = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: ""
        val accessibility = enabledServices.contains("$packageName/") ||
            enabledServices.contains(LockAccessibilityService::class.java.name)

        val am = getSystemService(ACTIVITY_SERVICE) as? ActivityManager
        val isInLockTask = am != null && am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
        val usageAccess = ScreenTimeStatsProvider.hasUsageAccess(this)

        return mapOf(
            "notificationAccess" to notificationAccess,
            "notifications" to notifications,
            "overlay" to overlay,
            "accessibility" to accessibility,
            "isInLockTask" to isInLockTask,
            "usageAccess" to usageAccess
        )
    }

    private fun queryInstalledApps(): List<Map<String, String>> {
        val pm = packageManager
        val intent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, 0)
        }
        val excluded = setOf(
            packageName,
            "com.android.phone",
            "com.android.dialer",
            "com.google.android.dialer",
            "com.samsung.android.dialer",
            "com.android.settings"
        )
        val seen = LinkedHashMap<String, String>()
        for (info in resolved) {
            val pkg = info.activityInfo?.packageName ?: continue
            if (excluded.contains(pkg) || seen.containsKey(pkg)) continue
            val label = info.loadLabel(pm).toString().trim()
            if (label.isNotEmpty()) {
                seen[pkg] = label
            }
        }
        return seen.entries
            .sortedBy { it.value.lowercase() }
            .map { mapOf("packageName" to it.key, "label" to it.value) }
    }
}
