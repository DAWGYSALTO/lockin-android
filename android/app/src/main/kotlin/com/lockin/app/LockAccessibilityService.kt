package com.lockin.app

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

class LockAccessibilityService : AccessibilityService() {

    private var lastRedirectElapsedMs = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!LockStateStore.isLocked(this)) return

        val pkg = event.packageName?.toString() ?: return
        if (SAFE_PACKAGES.contains(pkg)) return

        val mode = LockStateStore.getMode(this)
        if (mode == "full_phone") {
            enforceLockScreen()
            return
        }

        // Selected Apps mode: block listed packages and guard Settings against force-stop / uninstall
        val blocked = LockStateStore.getBlockedPackages(this)
        if (blocked.contains(pkg)) {
            enforceLockScreen()
            return
        }

        if (SETTINGS_PACKAGES.contains(pkg) && isTamperingWithLockIn(rootInActiveWindow, event)) {
            performGlobalAction(GLOBAL_ACTION_BACK)
            enforceLockScreen()
        }
    }

    override fun onInterrupt() {
        // Required override
    }

    private fun enforceLockScreen() {
        val now = SystemClock.elapsedRealtime()
        if (now - lastRedirectElapsedMs < 350L) return
        lastRedirectElapsedMs = now

        if (LockStateStore.getMode(this) == "full_phone") {
            LockForegroundService.showOverlay(this)
        } else {
            performGlobalAction(GLOBAL_ACTION_HOME)
        }

        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        }
        runCatching { startActivity(intent) }
    }

    private fun isTamperingWithLockIn(root: AccessibilityNodeInfo?, event: AccessibilityEvent): Boolean {
        val eventText = event.text.joinToString(" ").lowercase()
        if (eventText.contains("lockin")) return true
        if (root == null) return false
        return containsLockInText(root, 0)
    }

    private fun containsLockInText(node: AccessibilityNodeInfo, depth: Int): Boolean {
        if (depth > 8) return false
        val txt = node.text?.toString()?.lowercase()
        if (txt != null && (txt.contains("lockin") || txt.contains("com.lockin.app"))) {
            return true
        }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            if (containsLockInText(child, depth + 1)) return true
        }
        return false
    }

    companion object {
        private val SAFE_PACKAGES = setOf(
            "com.lockin.app",
            "com.android.phone",
            "com.android.server.telecom",
            "com.android.dialer",
            "com.google.android.dialer",
            "com.samsung.android.dialer",
            "com.samsung.android.incallui",
            "com.android.incallui",
            "com.android.emergency",
            "com.android.systemui"
        )

        private val SETTINGS_PACKAGES = setOf(
            "com.android.settings",
            "com.miui.securitycenter",
            "com.samsung.android.lool"
        )
    }
}
