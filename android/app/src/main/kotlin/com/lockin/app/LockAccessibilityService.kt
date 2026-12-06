package com.lockin.app

import android.accessibilityservice.AccessibilityService
import android.app.KeyguardManager
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.max

class LockAccessibilityService : AccessibilityService() {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var shieldView: View? = null
    private var shieldClockText: TextView? = null
    private var lastRedirectElapsedMs = 0L
    private var lastActionElapsedMs = 0L
    private var lastReturnTapElapsedMs = 0L
    private var transientShieldUntilElapsedMs = 0L
    private var watchdogRunning = false

    private val delayedLaunchRunnable = Runnable {
        if (LockStateStore.isLocked(this@LockAccessibilityService) &&
            LockStateStore.getMode(this@LockAccessibilityService) == "full_phone" &&
            !LockForegroundService.isMainActivityResumed &&
            isDeviceAwakeAndUnlocked()
        ) {
            launchMainActivity()
        }
    }

    private fun isDeviceAwakeAndUnlocked(): Boolean {
        val pm = getSystemService(POWER_SERVICE) as? PowerManager
        if (pm != null && !pm.isInteractive) return false
        val km = getSystemService(KEYGUARD_SERVICE) as? KeyguardManager
        if (km != null && km.isKeyguardLocked) return false
        return true
    }

    private val watchdogRunnable = object : Runnable {
        override fun run() {
            if (!watchdogRunning) return
            if (!LockStateStore.isUserUnlocked(this@LockAccessibilityService)) {
                mainHandler.postDelayed(this, WATCHDOG_INTERVAL_MS)
                return
            }
            if (!LockStateStore.isLocked(this@LockAccessibilityService)) {
                isSafeCallPackageInForeground = false
                hasDisallowedAppWindow = false
                hideAccessibilityShield()
                watchdogRunning = false
                return
            }

            updateShieldClock()
            val mode = LockStateStore.getMode(this@LockAccessibilityService)
            if (mode == "full_phone") {
                evaluateFullPhoneState()
            } else {
                if (shieldView != null && SystemClock.elapsedRealtime() >= transientShieldUntilElapsedMs) {
                    hideAccessibilityShield()
                }
                val activeRoot = runCatching { rootInActiveWindow }.getOrNull()
                val activePkg = activeRoot?.packageName?.toString()
                if (activePkg != null && !SAFE_PACKAGES.contains(activePkg)) {
                    val blocked = LockStateStore.getBlockedPackages(this@LockAccessibilityService)
                    if (blocked.contains(activePkg)) {
                        enforceAppsMode(isSettingsOrInstaller = false)
                    } else if (
                        SETTINGS_AND_INSTALLER_PACKAGES.contains(activePkg) &&
                        containsLockInText(activeRoot, 0)
                    ) {
                        enforceAppsMode(isSettingsOrInstaller = true)
                    }
                }
            }

            mainHandler.postDelayed(this, WATCHDOG_INTERVAL_MS)
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        isServiceRunning = true
        instance = this

        if (LockStateStore.isUserUnlocked(this) && LockStateStore.hasActiveSession(this)) {
            LockForegroundService.start(this)
            if (LockStateStore.isLocked(this)) {
                startWatchdog()
                if (LockStateStore.getMode(this) == "full_phone" && isDeviceAwakeAndUnlocked()) {
                    showAccessibilityShield()
                    launchMainActivity()
                }
            }
        }
    }

    override fun onUnbind(intent: Intent?): Boolean {
        stopWatchdog()
        mainHandler.removeCallbacks(delayedLaunchRunnable)
        hideAccessibilityShield()
        isSafeCallPackageInForeground = false
        hasDisallowedAppWindow = false
        isShieldShowing = false
        isServiceRunning = false
        if (instance === this) instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        stopWatchdog()
        mainHandler.removeCallbacks(delayedLaunchRunnable)
        hideAccessibilityShield()
        isSafeCallPackageInForeground = false
        hasDisallowedAppWindow = false
        isShieldShowing = false
        isServiceRunning = false
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!LockStateStore.isLocked(this)) {
            isSafeCallPackageInForeground = false
            hasDisallowedAppWindow = false
            stopWatchdog()
            hideAccessibilityShield()
            return
        }

        startWatchdog()
        val pkg = event.packageName?.toString() ?: return
        val isCallSafe = CALL_SAFE_PACKAGES.contains(pkg)
        isSafeCallPackageInForeground = isCallSafe
        if (!isCallSafe && pkg != "com.lockin.app") {
            LockForegroundService.clearEmergencyDialerGrace()
        }

        val mode = LockStateStore.getMode(this)
        if (mode == "full_phone") {
            if (isCallSafe) {
                hasDisallowedAppWindow = false
                hideAccessibilityShield()
                return
            }
            evaluateFullPhoneState(eventPackage = pkg)
            return
        }

        hasDisallowedAppWindow = false
        if (SAFE_PACKAGES.contains(pkg)) return

        // Selected Apps mode: block listed packages and guard Settings/Installer against tampering.
        val blocked = LockStateStore.getBlockedPackages(this)
        if (blocked.contains(pkg)) {
            enforceAppsMode(isSettingsOrInstaller = false)
            return
        }

        if (SETTINGS_AND_INSTALLER_PACKAGES.contains(pkg) &&
            isTamperingWithLockIn(runCatching { rootInActiveWindow }.getOrNull(), event)
        ) {
            enforceAppsMode(isSettingsOrInstaller = true)
        }
    }

    override fun onInterrupt() {
        // Required override
    }

    private fun startWatchdog() {
        if (watchdogRunning) return
        watchdogRunning = true
        mainHandler.removeCallbacks(watchdogRunnable)
        mainHandler.postDelayed(watchdogRunnable, WATCHDOG_INTERVAL_MS)
    }

    private fun stopWatchdog() {
        watchdogRunning = false
        mainHandler.removeCallbacks(watchdogRunnable)
        mainHandler.removeCallbacks(delayedLaunchRunnable)
    }

    private fun evaluateFullPhoneState(eventPackage: String? = null) {
        if (!isDeviceAwakeAndUnlocked()) {
            mainHandler.removeCallbacks(delayedLaunchRunnable)
            return
        }

        val disallowedPkg = hasDisallowedApplicationWindow() ?: run {
            if (!LockForegroundService.isMainActivityResumed &&
                eventPackage != null &&
                !SAFE_PACKAGES.contains(eventPackage)
            ) {
                eventPackage
            } else {
                null
            }
        }
        val inDialer = isSafeCallPackageInForeground ||
            LockForegroundService.isWithinEmergencyDialerGrace()
        hasDisallowedAppWindow = !inDialer && disallowedPkg != null
        val lockInIsSoleFullscreen = LockForegroundService.isMainActivityResumed &&
            LockForegroundService.isMainActivityFullscreen &&
            !LockForegroundService.isMainActivityInFreeformOrSplit &&
            disallowedPkg == null

        if (inDialer || lockInIsSoleFullscreen) {
            mainHandler.removeCallbacks(delayedLaunchRunnable)
            hideAccessibilityShield()
            return
        }

        // TYPE_ACCESSIBILITY_OVERLAY renders above Settings, OEM sidebars, and floating windows.
        showAccessibilityShield()
        val now = SystemClock.elapsedRealtime()
        val isSensitive = disallowedPkg != null &&
            SETTINGS_AND_INSTALLER_PACKAGES.contains(disallowedPkg)
        val isOverlayOrSplitIntrusion = disallowedPkg == "split_screen" ||
            LockForegroundService.isMainActivityInFreeformOrSplit ||
            (LockForegroundService.isMainActivityResumed && disallowedPkg != null)

        if ((isSensitive || isOverlayOrSplitIntrusion) &&
            now - lastActionElapsedMs >= ACTION_THROTTLE_MS
        ) {
            lastActionElapsedMs = now
            lastRedirectElapsedMs = now
            if (isSensitive) {
                performGlobalAction(GLOBAL_ACTION_BACK)
            }
            performGlobalAction(GLOBAL_ACTION_HOME)
            mainHandler.removeCallbacks(delayedLaunchRunnable)
            mainHandler.postDelayed(delayedLaunchRunnable, LAUNCH_AFTER_HOME_DELAY_MS)
        } else if (!LockForegroundService.isMainActivityResumed &&
            now - lastRedirectElapsedMs >= REDIRECT_THROTTLE_MS
        ) {
            lastRedirectElapsedMs = now
            launchMainActivity()
        }
    }

    private fun enforceAppsMode(isSettingsOrInstaller: Boolean) {
        val now = SystemClock.elapsedRealtime()
        if (isSettingsOrInstaller) {
            transientShieldUntilElapsedMs = now + 900L
            showAccessibilityShield()
        }
        if (now - lastActionElapsedMs >= ACTION_THROTTLE_MS) {
            lastActionElapsedMs = now
            if (isSettingsOrInstaller) {
                performGlobalAction(GLOBAL_ACTION_BACK)
            }
            performGlobalAction(GLOBAL_ACTION_HOME)
        }
        if (now - lastRedirectElapsedMs >= REDIRECT_THROTTLE_MS) {
            lastRedirectElapsedMs = now
            launchMainActivity()
        }
    }

    private fun hasDisallowedApplicationWindow(): String? {
        val winList = runCatching { windows }.getOrNull() ?: emptyList()
        val dm = resources.displayMetrics
        val screenW = dm.widthPixels
        val screenH = dm.heightPixels
        var lockInWin: AccessibilityWindowInfo? = null

        for (win in winList) {
            if (win.type == AccessibilityWindowInfo.TYPE_SPLIT_SCREEN_DIVIDER) {
                return "split_screen"
            }
            if (win.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
            val rootPkg = runCatching { win.root?.packageName?.toString() }.getOrNull() ?: continue
            if (rootPkg == packageName) {
                if (lockInWin == null || win.layer > lockInWin.layer) {
                    lockInWin = win
                }
            }
        }

        val rect = Rect()
        for (win in winList) {
            if (win.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
            val rootPkg = runCatching { win.root?.packageName?.toString() }.getOrNull() ?: continue
            if (SAFE_PACKAGES.contains(rootPkg)) continue

            win.getBoundsInScreen(rect)
            if (screenW > 0 && screenH > 0 &&
                (rect.width() < (screenW * 0.20f).toInt() ||
                    rect.height() < (screenH * 0.12f).toInt())
            ) {
                continue
            }

            if (lockInWin != null) {
                if (win.layer > lockInWin.layer || win.isFocused || win.isActive) {
                    return rootPkg
                }
            } else {
                return rootPkg
            }
        }

        if (lockInWin == null) {
            val activeRootPkg = runCatching { rootInActiveWindow?.packageName?.toString() }.getOrNull()
            if (activeRootPkg != null && !SAFE_PACKAGES.contains(activeRootPkg)) {
                return activeRootPkg
            }
        }
        return null
    }

    private fun launchMainActivity() {
        val intent = Intent(this, MainActivity::class.java).apply {
            if (LockStateStore.getMode(this@LockAccessibilityService) == "full_phone" &&
                LockForegroundService.isMainActivityInFreeformOrSplit
            ) {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TASK
                )
            } else {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
        }
        runCatching { startActivity(intent) }
    }

    private fun showAccessibilityShield() {
        if (shieldView != null) {
            updateShieldClock()
            return
        }
        val wm = windowManager ?: (getSystemService(WINDOW_SERVICE) as? WindowManager) ?: return
        windowManager = wm
        val density = resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        val root = object : LinearLayout(this) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK ||
                    event.keyCode == KeyEvent.KEYCODE_APP_SWITCH
                ) {
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            isFocusable = true
            isFocusableInTouchMode = true
            isClickable = true
            setBackgroundColor(Color.parseColor("#FF050609"))
            setPadding(dp(28), dp(48), dp(28), dp(48))
        }

        val badge = TextView(this).apply {
            text = "PHONE LOCKED"
            setTextColor(Color.parseColor("#F2B44B"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            letterSpacing = 0.14f
            gravity = Gravity.CENTER
        }

        val clock = TextView(this).apply {
            text = formatRemainingClock()
            setTextColor(Color.parseColor("#F7F8FA"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 56f)
            typeface = Typeface.create("sans-serif-thin", Typeface.NORMAL)
            fontFeatureSettings = "tnum"
            gravity = Gravity.CENTER
            setPadding(0, dp(14), 0, dp(10))
        }
        shieldClockText = clock

        val subtitle = TextView(this).apply {
            text = "Focus Shield active. Other apps are blocked until the timer finishes."
            setTextColor(Color.parseColor("#A9B1C0"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(36))
        }

        val returnBtn = TextView(this).apply {
            text = "Return to LockIn"
            setTextColor(Color.parseColor("#090A0D"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            gravity = Gravity.CENTER
            setPadding(dp(28), dp(14), dp(28), dp(14))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#F5F6F8"))
                cornerRadius = dp(999).toFloat()
            }
            setOnClickListener {
                val now = SystemClock.elapsedRealtime()
                if (now - lastReturnTapElapsedMs < 600L) return@setOnClickListener
                lastReturnTapElapsedMs = now
                LockForegroundService.clearEmergencyDialerGrace()
                // Never remove the shield here; watchdog drops it only once MainActivity is sole fullscreen.
                launchMainActivity()
            }
        }

        val emergencyBtn = TextView(this).apply {
            text = "Emergency Call"
            setTextColor(Color.parseColor("#A9B1C0"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            gravity = Gravity.CENTER
            setPadding(dp(20), dp(16), dp(20), dp(16))
            setOnClickListener {
                LockForegroundService.markEmergencyDialerGrace(4500L)
                hideAccessibilityShield()
                val dial = Intent(Intent.ACTION_DIAL).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                runCatching { startActivity(dial) }
            }
        }

        root.addView(badge)
        root.addView(clock)
        root.addView(subtitle)
        root.addView(returnBtn)
        root.addView(emergencyBtn)

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }

        runCatching {
            wm.addView(root, params)
            shieldView = root
            isShieldShowing = true
        }
    }

    private fun hideAccessibilityShield() {
        mainHandler.removeCallbacks(delayedLaunchRunnable)
        isShieldShowing = false
        val view = shieldView ?: return
        runCatching { windowManager?.removeViewImmediate(view) }
        shieldView = null
        shieldClockText = null
    }

    private fun updateShieldClock() {
        shieldClockText?.text = formatRemainingClock()
    }

    private fun formatRemainingClock(): String {
        val totalSec = max(0L, (LockStateStore.getRemainingMs(this) + 999L) / 1000L)
        val d = totalSec / 86400
        val h = (totalSec % 86400) / 3600
        val m = (totalSec % 3600) / 60
        val s = totalSec % 60
        return when {
            d > 0 -> String.format("%dd %02dh %02dm", d, h, m)
            h > 0 -> String.format("%02d:%02d:%02d", h, m, s)
            else -> String.format("%02d:%02d", m, s)
        }
    }

    private fun isTamperingWithLockIn(root: AccessibilityNodeInfo?, event: AccessibilityEvent): Boolean {
        val eventText = buildString {
            append(event.text.joinToString(" "))
            event.contentDescription?.let { append(' ').append(it) }
        }.lowercase()
        if (LOCKIN_TAMPER_TERMS.any { eventText.contains(it) }) return true
        return containsLockInText(root, 0)
    }

    private fun containsLockInText(node: AccessibilityNodeInfo?, depth: Int): Boolean {
        if (node == null || depth > 10) return false
        val txt = node.text?.toString()?.lowercase()
        val desc = node.contentDescription?.toString()?.lowercase()
        if ((txt != null && LOCKIN_TAMPER_TERMS.any { txt.contains(it) }) ||
            (desc != null && LOCKIN_TAMPER_TERMS.any { desc.contains(it) })
        ) {
            return true
        }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            if (containsLockInText(child, depth + 1)) return true
        }
        return false
    }

    companion object {
        private const val WATCHDOG_INTERVAL_MS = 500L
        private const val ACTION_THROTTLE_MS = 1500L
        private const val REDIRECT_THROTTLE_MS = 2500L
        private const val LAUNCH_AFTER_HOME_DELAY_MS = 350L

        @Volatile
        var isSafeCallPackageInForeground: Boolean = false

        @Volatile
        var hasDisallowedAppWindow: Boolean = false

        @Volatile
        var isShieldShowing: Boolean = false

        @Volatile
        var isServiceRunning: Boolean = false

        @Volatile
        private var instance: LockAccessibilityService? = null

        fun onLockStarted() {
            val svc = instance ?: return
            svc.mainHandler.post {
                if (LockStateStore.isLocked(svc)) {
                    svc.startWatchdog()
                    if (LockStateStore.getMode(svc) == "full_phone") {
                        svc.evaluateFullPhoneState()
                    }
                }
            }
        }

        fun onLockEnded() {
            isSafeCallPackageInForeground = false
            hasDisallowedAppWindow = false
            isShieldShowing = false
            val svc = instance ?: return
            svc.mainHandler.post {
                svc.stopWatchdog()
                svc.hideAccessibilityShield()
            }
        }

        fun showShieldOnly() {
            val svc = instance ?: return
            svc.mainHandler.post {
                if (!LockStateStore.isLocked(svc) ||
                    LockStateStore.getMode(svc) != "full_phone" ||
                    !svc.isDeviceAwakeAndUnlocked()
                ) {
                    return@post
                }
                svc.startWatchdog()
                svc.showAccessibilityShield()
            }
        }

        fun onMainActivityResumed() {
            val svc = instance ?: return
            svc.mainHandler.post {
                if (!LockStateStore.isLocked(svc)) return@post
                svc.startWatchdog()
                if (LockStateStore.getMode(svc) == "full_phone") {
                    svc.evaluateFullPhoneState()
                }
            }
        }

        fun onFreeformDetected() {
            val svc = instance ?: return
            svc.mainHandler.post {
                if (!LockStateStore.isLocked(svc) ||
                    LockStateStore.getMode(svc) != "full_phone" ||
                    !svc.isDeviceAwakeAndUnlocked()
                ) {
                    return@post
                }
                svc.startWatchdog()
                svc.showAccessibilityShield()
                val now = SystemClock.elapsedRealtime()
                if (now - svc.lastActionElapsedMs >= ACTION_THROTTLE_MS) {
                    svc.lastActionElapsedMs = now
                    svc.lastRedirectElapsedMs = now
                    svc.performGlobalAction(GLOBAL_ACTION_HOME)
                    svc.mainHandler.removeCallbacks(svc.delayedLaunchRunnable)
                    svc.mainHandler.postDelayed(svc.delayedLaunchRunnable, LAUNCH_AFTER_HOME_DELAY_MS)
                }
            }
        }

        fun enforceNow() {
            onFreeformDetected()
        }

        private val LOCKIN_TAMPER_TERMS = listOf(
            "lockin",
            "com.lockin.app",
            "lockin focus shield",
            "lockin uninstall protection"
        )

        private val CALL_SAFE_PACKAGES = setOf(
            "com.android.phone",
            "com.android.server.telecom",
            "com.android.dialer",
            "com.google.android.dialer",
            "com.samsung.android.dialer",
            "com.samsung.android.incallui",
            "com.android.incallui",
            "com.android.emergency"
        )

        private val SAFE_PACKAGES = CALL_SAFE_PACKAGES + setOf(
            "com.lockin.app",
            "com.android.systemui"
        )

        private val SETTINGS_AND_INSTALLER_PACKAGES = setOf(
            "com.android.settings",
            "com.android.packageinstaller",
            "com.google.android.packageinstaller",
            "com.samsung.android.packageinstaller",
            "com.miui.packageinstaller",
            "com.oplus.appdetail",
            "com.coloros.appdetail",
            "com.miui.securitycenter",
            "com.samsung.android.lool",
            "com.coloros.safecenter",
            "com.oplus.safecenter",
            "com.iqoo.secure",
            "com.vivo.permissionmanager",
            "com.huawei.systemmanager"
        )
    }
}
