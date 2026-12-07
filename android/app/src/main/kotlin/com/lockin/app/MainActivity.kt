package com.lockin.app

import android.Manifest
import android.app.ActivityManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Point
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.widget.Toast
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
import java.lang.ref.WeakReference

class MainActivity : FlutterFragmentActivity() {

    private val channelName = "com.lockin.app/lock"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val focusVerifyRunnable = Runnable { verifyFocusAndFullscreen() }
    private var pinnedForEndsAtMs: Long = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        activeInstance = WeakReference(this)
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

        if (LockStateStore.hasActiveSession(this)) {
            LockForegroundService.start(this)
            if (LockStateStore.isLocked(this)) {
                LockNotificationListenerService.onLockStarted(this)
            }
        }
        applyLockWindowMode()
        ScheduleAlarmManager.syncAll(this)
    }

    override fun onDestroy() {
        cancelFocusVerify()
        if (activeInstance?.get() === this) {
            activeInstance = null
        }
        LockForegroundService.isMainActivityResumed = false
        LockForegroundService.isMainActivityFocused = false
        LockForegroundService.isMainActivityFullscreen = false
        LockForegroundService.isMainActivityInFreeformOrSplit = false
        super.onDestroy()
    }

    override fun onResume() {
        super.onResume()
        activeInstance = WeakReference(this)
        val full = isWindowFullscreen()
        LockForegroundService.isMainActivityResumed = true
        LockForegroundService.isMainActivityFullscreen = full
        LockForegroundService.isMainActivityFocused = hasWindowFocus()
        LockForegroundService.isMainActivityInFreeformOrSplit = !full

        when (LockStateStore.reconcileSession(this)) {
            LockStateStore.ReconcileResult.SESSION_COMPLETED,
            LockStateStore.ReconcileResult.ENTERED_BREAK -> {
                LockNotificationListenerService.onLockEnded(this)
                LockAccessibilityService.onLockEnded()
            }
            LockStateStore.ReconcileResult.ENTERED_FOCUS -> {
                LockNotificationListenerService.onLockStarted(this)
                LockAccessibilityService.onLockStarted()
                LockForegroundService.start(this)
            }
            LockStateStore.ReconcileResult.NONE -> {
                if (LockStateStore.isLocked(this)) {
                    LockAccessibilityService.onLockStarted()
                }
            }
        }

        if (LockStateStore.isLocked(this) && LockStateStore.getMode(this) == "full_phone") {
            handleFullPhoneResumeOrFocusCheck()
        } else {
            cancelFocusVerify()
            LockForegroundService.hideOverlay(this)
        }
        applyLockWindowMode()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (LockStateStore.isLocked(this) && LockStateStore.getMode(this) == "full_phone") {
            handleFullPhoneResumeOrFocusCheck()
            applyLockWindowMode()
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        LockForegroundService.isMainActivityFocused = hasFocus
        val full = isWindowFullscreen()
        LockForegroundService.isMainActivityFullscreen = full
        LockForegroundService.isMainActivityInFreeformOrSplit = !full

        if (hasFocus) {
            cancelFocusVerify()
            if (LockStateStore.isLocked(this) &&
                LockStateStore.getMode(this) == "full_phone" &&
                !full
            ) {
                if (LockAccessibilityService.isServiceRunning) {
                    LockAccessibilityService.onFreeformDetected()
                } else {
                    LockForegroundService.showOverlay(this)
                }
            } else {
                applyLockWindowMode()
                if (LockStateStore.isLocked(this) && LockStateStore.getMode(this) == "full_phone") {
                    LockAccessibilityService.onMainActivityResumed()
                }
            }
        } else if (LockStateStore.isLocked(this) && LockStateStore.getMode(this) == "full_phone") {
            if (LockAccessibilityService.isShieldShowing ||
                LockForegroundService.isOverlayShowing ||
                LockForegroundService.isWithinEmergencyDialerGrace()
            ) {
                return
            }
            if (!full) {
                cancelFocusVerify()
                if (LockAccessibilityService.isServiceRunning) {
                    LockAccessibilityService.onFreeformDetected()
                } else {
                    LockForegroundService.showOverlay(this)
                }
            } else {
                scheduleFocusVerify(450L)
            }
        }
    }

    override fun onMultiWindowModeChanged(isInMultiWindowMode: Boolean, newConfig: Configuration) {
        super.onMultiWindowModeChanged(isInMultiWindowMode, newConfig)
        val full = !isInMultiWindowMode && isWindowFullscreen()
        LockForegroundService.isMainActivityFullscreen = full
        LockForegroundService.isMainActivityInFreeformOrSplit = isInMultiWindowMode || !full
        if ((isInMultiWindowMode || !full) &&
            LockStateStore.isLocked(this) &&
            LockStateStore.getMode(this) == "full_phone"
        ) {
            cancelFocusVerify()
            if (LockAccessibilityService.isServiceRunning) {
                LockAccessibilityService.onFreeformDetected()
            } else {
                LockForegroundService.showOverlay(this)
            }
        }
    }

    override fun onPause() {
        super.onPause()
        LockForegroundService.isMainActivityResumed = false
        LockForegroundService.isMainActivityFocused = false
        cancelFocusVerify()
        if (LockStateStore.isLocked(this) &&
            LockStateStore.getMode(this) == "full_phone" &&
            !LockForegroundService.isWithinEmergencyDialerGrace()
        ) {
            if (LockAccessibilityService.isServiceRunning) {
                LockAccessibilityService.showShieldOnly()
            } else if (Settings.canDrawOverlays(this)) {
                LockForegroundService.showOverlay(this)
            }
        }
    }

    private fun isWindowFullscreen(): Boolean {
        if (isInMultiWindowMode || isInPictureInPictureMode) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val cur = windowManager.currentWindowMetrics.bounds
            val max = windowManager.maximumWindowMetrics.bounds
            if (max.width() <= 0 || max.height() <= 0) return true
            return cur.width() >= (max.width() * 0.85f).toInt() &&
                cur.height() >= (max.height() * 0.80f).toInt()
        }
        val decor = window.decorView
        if (decor.width <= 0 || decor.height <= 0) return true
        val size = Point()
        @Suppress("DEPRECATION")
        windowManager.defaultDisplay.getRealSize(size)
        if (size.x <= 0 || size.y <= 0) return true
        return decor.width >= (size.x * 0.85f).toInt() &&
            decor.height >= (size.y * 0.80f).toInt()
    }

    private fun scheduleFocusVerify(delayMs: Long = 350L) {
        mainHandler.removeCallbacks(focusVerifyRunnable)
        mainHandler.postDelayed(focusVerifyRunnable, delayMs)
    }

    private fun cancelFocusVerify() {
        mainHandler.removeCallbacks(focusVerifyRunnable)
    }

    private fun handleFullPhoneResumeOrFocusCheck() {
        val full = isWindowFullscreen()
        LockForegroundService.isMainActivityFullscreen = full
        LockForegroundService.isMainActivityInFreeformOrSplit = !full
        if (full) {
            LockForegroundService.hideOverlay(this)
            LockAccessibilityService.onMainActivityResumed()
            scheduleFocusVerify(450L)
        } else {
            cancelFocusVerify()
            if (LockAccessibilityService.isServiceRunning) {
                LockAccessibilityService.onFreeformDetected()
            } else {
                LockForegroundService.showOverlay(this)
            }
        }
    }

    private fun verifyFocusAndFullscreen() {
        if (!LockStateStore.isLocked(this) || LockStateStore.getMode(this) != "full_phone") {
            return
        }
        if (LockAccessibilityService.isShieldShowing ||
            LockForegroundService.isOverlayShowing ||
            LockForegroundService.isWithinEmergencyDialerGrace()
        ) {
            return
        }
        val full = isWindowFullscreen()
        LockForegroundService.isMainActivityFullscreen = full
        LockForegroundService.isMainActivityInFreeformOrSplit = !full
        if (!full) {
            if (LockAccessibilityService.isServiceRunning) {
                LockAccessibilityService.onFreeformDetected()
            } else {
                LockForegroundService.showOverlay(this)
            }
        } else if (!hasWindowFocus() && LockAccessibilityService.hasDisallowedAppWindow) {
            if (LockAccessibilityService.isServiceRunning) {
                LockAccessibilityService.showShieldOnly()
            } else {
                LockForegroundService.showOverlay(this)
            }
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

            val endsAtMs = LockStateStore.getCurrentEndsAtMs(this)
            if (LockStateStore.isScreenPinningEnabled(this) &&
                am != null &&
                am.lockTaskModeState == ActivityManager.LOCK_TASK_MODE_NONE &&
                endsAtMs > 0L &&
                pinnedForEndsAtMs != endsAtMs
            ) {
                pinnedForEndsAtMs = endsAtMs
                runCatching { startLockTask() }
            }
        } else {
            pinnedForEndsAtMs = 0L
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
                        openAccessibilitySettings()
                        result.success(true)
                    }
                    "openAppInfoSettings" -> {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")
                        )
                        if (runCatching { startActivity(intent) }.isSuccess) {
                            Toast.makeText(
                                this,
                                "Tap ⋮ (top right) → Allow restricted settings",
                                Toast.LENGTH_LONG
                            ).show()
                        }
                        result.success(true)
                    }
                    "openUsageAccessSettings" -> {
                        runCatching { startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)) }
                        result.success(true)
                    }
                    "requestDeviceAdmin" -> {
                        LockDeviceAdminReceiver.requestEnable(this)
                        result.success(true)
                    }
                    "removeDeviceAdmin" -> {
                        result.success(LockDeviceAdminReceiver.removeActiveAdmin(this))
                    }
                    "requestBatteryOptimizationExemption" -> {
                        val directIntent = Intent(
                            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                            Uri.parse("package:$packageName")
                        )
                        val started = runCatching { startActivity(directIntent) }.isSuccess
                        if (!started) {
                            runCatching {
                                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            }
                        }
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
                        LockForegroundService.markEmergencyDialerGrace(4500L)
                        val dial = Intent(Intent.ACTION_DIAL)
                        runCatching { startActivity(dial) }
                        result.success(true)
                    }
                    "getInstalledApps" -> {
                        result.success(queryInstalledApps())
                    }
                    "getState" -> {
                        when (LockStateStore.reconcileSession(this)) {
                            LockStateStore.ReconcileResult.SESSION_COMPLETED,
                            LockStateStore.ReconcileResult.ENTERED_BREAK -> {
                                LockNotificationListenerService.onLockEnded(this)
                                LockAccessibilityService.onLockEnded()
                                applyLockWindowMode()
                            }
                            LockStateStore.ReconcileResult.ENTERED_FOCUS -> {
                                LockNotificationListenerService.onLockStarted(this)
                                LockAccessibilityService.onLockStarted()
                                LockForegroundService.start(this)
                                applyLockWindowMode()
                            }
                            LockStateStore.ReconcileResult.NONE -> Unit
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
                        val pomodoroEnabled = call.argument<Boolean>("pomodoroEnabled") ?: false
                        val pomodoroFocusMinutes =
                            call.argument<Number>("pomodoroFocusMinutes")?.toInt() ?: 25
                        val pomodoroBreakMinutes =
                            call.argument<Number>("pomodoroBreakMinutes")?.toInt() ?: 5
                        val pomodoroTotalRounds =
                            call.argument<Number>("pomodoroTotalRounds")?.toInt() ?: 4

                        val res = LockStateStore.startLock(
                            context = this,
                            mode = mode,
                            durationMinutes = durationMinutes,
                            blockedPackages = blockedPackages,
                            blockedNames = blockedNames,
                            allowedNotificationPackages = allowedNotificationPackages,
                            allowedNotificationNames = allowedNotificationNames,
                            emergencyOnly = emergencyOnly,
                            pomodoroEnabled = pomodoroEnabled,
                            pomodoroFocusMinutes = pomodoroFocusMinutes,
                            pomodoroBreakMinutes = pomodoroBreakMinutes,
                            pomodoroTotalRounds = pomodoroTotalRounds
                        )
                        if (res["ok"] == true) {
                            LockForegroundService.start(this)
                            LockNotificationListenerService.onLockStarted(this)
                            LockAccessibilityService.onLockStarted()
                            applyLockWindowMode()
                        }
                        result.success(res)
                    }
                    "skipPomodoroBreak" -> {
                        val res = LockStateStore.skipPomodoroBreak(this)
                        if (res["ok"] == true) {
                            LockForegroundService.start(this)
                            LockNotificationListenerService.onLockStarted(this)
                            LockAccessibilityService.onLockStarted()
                            applyLockWindowMode()
                        }
                        result.success(res)
                    }
                    "stopPomodoroSession" -> {
                        val res = LockStateStore.stopPomodoroSession(this)
                        if (res["ok"] == true) {
                            LockForegroundService.stop(this)
                            LockNotificationListenerService.onLockEnded(this)
                            LockAccessibilityService.onLockEnded()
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
                            LockAccessibilityService.onLockEnded()
                            applyLockWindowMode()
                        }
                        result.success(res)
                    }
                    "useEmergencyOpen" -> {
                        val res = LockStateStore.useEmergencyOpen(this)
                        if (res["ok"] == true) {
                            LockForegroundService.stop(this)
                            LockNotificationListenerService.onLockEnded(this)
                            LockAccessibilityService.onLockEnded()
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

    private fun openAccessibilitySettings() {
        val componentName = ComponentName(
            packageName,
            LockAccessibilityService::class.java.name
        ).flattenToString()
        val showArgs = Bundle().apply {
            putString(":settings:fragment_args_key", componentName)
        }

        val candidates = listOf(
            // 1. Samsung One UI versions that expose the Installed apps list directly.
            Intent("com.samsung.accessibility.installed_service").apply {
                putExtra(":settings:fragment_args_key", componentName)
                putExtra(":settings:show_fragment_args", showArgs)
            },
            // 2. Standard Android Accessibility settings targeting/highlighting LockIn.
            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                putExtra(":settings:fragment_args_key", componentName)
                putExtra(":settings:show_fragment_args", showArgs)
            },
            // 3. Plain fallback if the OEM Settings app rejects fragment extras.
            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
        )

        for (intent in candidates) {
            if (runCatching { startActivity(intent) }.isSuccess) {
                val isSamsung = Build.MANUFACTURER.equals("samsung", ignoreCase = true)
                val hint = if (isSamsung) {
                    "Tap Installed apps → LockIn Focus Shield → Turn on"
                } else {
                    "Tap LockIn Focus Shield (under Downloaded apps) → Turn on"
                }
                Toast.makeText(this, hint, Toast.LENGTH_LONG).show()
                return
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
        val deviceAdmin = LockDeviceAdminReceiver.isActive(this)
        val pm = getSystemService(POWER_SERVICE) as? PowerManager
        val batteryUnrestricted = pm?.isIgnoringBatteryOptimizations(packageName) == true

        return mapOf(
            "notificationAccess" to notificationAccess,
            "notifications" to notifications,
            "overlay" to overlay,
            "accessibility" to accessibility,
            "deviceAdmin" to deviceAdmin,
            "batteryUnrestricted" to batteryUnrestricted,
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

    companion object {
        @Volatile
        private var activeInstance: WeakReference<MainActivity>? = null

        fun onLockStateUpdatedFromService() {
            val activity = activeInstance?.get() ?: return
            activity.runOnUiThread {
                if (!activity.isFinishing && !activity.isDestroyed) {
                    activity.applyLockWindowMode()
                    if (LockStateStore.isLocked(activity) &&
                        LockStateStore.getMode(activity) == "full_phone"
                    ) {
                        activity.handleFullPhoneResumeOrFocusCheck()
                    } else {
                        LockForegroundService.hideOverlay(activity)
                    }
                }
            }
        }
    }
}
