package com.lockin.app

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo

class LockAccessibilityService : AccessibilityService() {

    private var lastRedirectElapsedMs = 0L
    private var lastActionElapsedMs = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        if (LockStateStore.isUserUnlocked(this) && LockStateStore.hasActiveSession(this)) {
            LockForegroundService.start(this)
            if (LockStateStore.isLocked(this) && LockStateStore.getMode(this) == "full_phone") {
                LockForegroundService.showOverlay(this)
            }
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!LockStateStore.isLocked(this)) {
            isSafeCallPackageInForeground = false
            hasDisallowedAppWindow = false
            return
        }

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
                return
            }

            val disallowedWindowPkg = hasDisallowedApplicationWindow()
            if (pkg == "com.lockin.app" || pkg == "com.android.systemui") {
                hasDisallowedAppWindow = disallowedWindowPkg != null
                if (disallowedWindowPkg == null) return
                LockForegroundService.clearLockTaskPromptGrace()
                LockForegroundService.clearEmergencyDialerGrace()
                enforceLockScreen(
                    isSettingsOrInstaller = SETTINGS_AND_INSTALLER_PACKAGES.contains(disallowedWindowPkg)
                )
                return
            }

            hasDisallowedAppWindow = true
            LockForegroundService.clearLockTaskPromptGrace()
            LockForegroundService.clearEmergencyDialerGrace()
            enforceLockScreen(
                isSettingsOrInstaller = SETTINGS_AND_INSTALLER_PACKAGES.contains(pkg) ||
                    (disallowedWindowPkg != null && SETTINGS_AND_INSTALLER_PACKAGES.contains(disallowedWindowPkg))
            )
            return
        }

        hasDisallowedAppWindow = false
        if (SAFE_PACKAGES.contains(pkg)) return

        // Selected Apps mode: block listed packages and guard Settings/Installer against tampering.
        val blocked = LockStateStore.getBlockedPackages(this)
        if (blocked.contains(pkg)) {
            enforceLockScreen(isSettingsOrInstaller = false)
            return
        }

        if (SETTINGS_AND_INSTALLER_PACKAGES.contains(pkg) && isTamperingWithLockIn(rootInActiveWindow, event)) {
            enforceLockScreen(isSettingsOrInstaller = true)
        }
    }

    override fun onInterrupt() {
        // Required override
    }

    override fun onDestroy() {
        isSafeCallPackageInForeground = false
        hasDisallowedAppWindow = false
        super.onDestroy()
    }

    private fun hasDisallowedApplicationWindow(): String? {
        val winList = runCatching { windows }.getOrNull() ?: return null
        for (win in winList) {
            if (win.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
            val rootPkg = runCatching { win.root?.packageName?.toString() }.getOrNull() ?: continue
            if (!SAFE_PACKAGES.contains(rootPkg)) {
                return rootPkg
            }
        }
        return null
    }

    private fun enforceLockScreen(isSettingsOrInstaller: Boolean = false) {
        val now = SystemClock.elapsedRealtime()
        val fullPhone = LockStateStore.getMode(this) == "full_phone"

        if (fullPhone) {
            // Raise the overlay without throttling so rapid window switches cannot open a 1-tap gap.
            if (!LockForegroundService.isOverlayShowing) {
                LockForegroundService.showOverlay(this)
            }
            if (isSettingsOrInstaller) {
                if (now - lastActionElapsedMs >= 150L) {
                    lastActionElapsedMs = now
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    performGlobalAction(GLOBAL_ACTION_HOME)
                }
            } else if (now - lastActionElapsedMs >= 250L) {
                lastActionElapsedMs = now
                performGlobalAction(GLOBAL_ACTION_HOME)
            }
        } else if (now - lastActionElapsedMs >= 180L) {
            lastActionElapsedMs = now
            if (isSettingsOrInstaller) {
                performGlobalAction(GLOBAL_ACTION_BACK)
            }
            performGlobalAction(GLOBAL_ACTION_HOME)
        }

        if (now - lastRedirectElapsedMs < 450L) return
        lastRedirectElapsedMs = now

        val intent = Intent(this, MainActivity::class.java).apply {
            if (fullPhone && !LockForegroundService.isMainActivityFullscreen) {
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

    private fun isTamperingWithLockIn(root: AccessibilityNodeInfo?, event: AccessibilityEvent): Boolean {
        val eventText = buildString {
            append(event.text.joinToString(" "))
            event.contentDescription?.let { append(' ').append(it) }
        }.lowercase()
        if (eventText.contains("lockin") || eventText.contains("com.lockin.app")) return true
        if (root == null) return false
        return containsLockInText(root, 0)
    }

    private fun containsLockInText(node: AccessibilityNodeInfo, depth: Int): Boolean {
        if (depth > 10) return false
        val txt = node.text?.toString()?.lowercase()
        val desc = node.contentDescription?.toString()?.lowercase()
        if ((txt != null && (txt.contains("lockin") || txt.contains("com.lockin.app"))) ||
            (desc != null && (desc.contains("lockin") || desc.contains("com.lockin.app")))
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
        @Volatile
        var isSafeCallPackageInForeground: Boolean = false

        @Volatile
        var hasDisallowedAppWindow: Boolean = false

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
