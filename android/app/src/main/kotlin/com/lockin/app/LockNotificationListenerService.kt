package com.lockin.app

import android.app.Notification
import android.content.Context
import android.os.Build
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.util.Collections
import kotlin.math.max

class LockNotificationListenerService : NotificationListenerService() {

    private val snoozedKeys: MutableSet<String> = Collections.synchronizedSet(mutableSetOf<String>())

    override fun onListenerConnected() {
        super.onListenerConnected()
        instance = this
        if (LockStateStore.isLocked(this)) {
            hideCurrentNotifications()
        } else {
            restoreSnoozedNotifications()
        }
    }

    override fun onListenerDisconnected() {
        if (instance === this) {
            instance = null
        }
        super.onListenerDisconnected()
    }

    override fun onDestroy() {
        if (instance === this) {
            instance = null
        }
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null || !LockStateStore.isLocked(this)) return
        if (isExempt(sbn)) return
        if ((sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val allowedPackages = LockStateStore.getAllowedNotificationPackages(this)
        if (allowedPackages.contains(sbn.packageName)) {
            saveReadOnlyCard(sbn)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val remainingMs = max(10_000L, LockStateStore.getRemainingMs(this))
            runCatching { snoozeNotification(sbn.key, remainingMs) }
            snoozedKeys.add(sbn.key)
        }
    }

    fun hideCurrentNotifications() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !LockStateStore.isLocked(this)) {
            return
        }
        val remainingMs = max(10_000L, LockStateStore.getRemainingMs(this))
        val allowedPackages = LockStateStore.getAllowedNotificationPackages(this)
        val active = runCatching { activeNotifications }.getOrNull() ?: emptyArray()

        for (sbn in active) {
            if (isExempt(sbn)) continue
            val isGroupSummary = (sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0
            if (!isGroupSummary && allowedPackages.contains(sbn.packageName)) {
                saveReadOnlyCard(sbn)
            }
            runCatching { snoozeNotification(sbn.key, remainingMs) }
            snoozedKeys.add(sbn.key)
        }
    }

    fun restoreSnoozedNotifications() {
        LockStateStore.clearReadOnlyNotifications(this)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            snoozedKeys.clear()
            return
        }

        val keysToRestore = LinkedHashSet<String>()
        synchronized(snoozedKeys) {
            keysToRestore.addAll(snoozedKeys)
        }
        runCatching { snoozedNotifications }.getOrNull()?.forEach { sbn ->
            keysToRestore.add(sbn.key)
        }

        for (key in keysToRestore) {
            runCatching { snoozeNotification(key, 1L) }
        }
        snoozedKeys.clear()
    }

    private fun saveReadOnlyCard(sbn: StatusBarNotification) {
        val appName = runCatching {
            val appInfo = packageManager.getApplicationInfo(sbn.packageName, 0)
            packageManager.getApplicationLabel(appInfo).toString().trim()
        }.getOrDefault(sbn.packageName).ifEmpty { sbn.packageName }

        val extras = sbn.notification.extras
        val title = extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val bigText = extras?.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
        val normalText = extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
        val text = (if (!bigText.isNullOrEmpty()) bigText else normalText).orEmpty()

        if (title.isEmpty() && text.isEmpty()) return

        LockStateStore.addReadOnlyNotification(
            context = this,
            key = sbn.key,
            packageName = sbn.packageName,
            appName = appName,
            title = title,
            text = text,
            postedAtMs = sbn.postTime
        )
    }

    private fun isExempt(sbn: StatusBarNotification): Boolean {
        if (EXEMPT_PACKAGES.contains(sbn.packageName)) return true
        if (sbn.isOngoing) return true
        val category = sbn.notification?.category
        return category == Notification.CATEGORY_CALL || category == Notification.CATEGORY_ALARM
    }

    companion object {
        @Volatile
        private var instance: LockNotificationListenerService? = null

        private val EXEMPT_PACKAGES = setOf(
            "com.lockin.app",
            "com.android.phone",
            "com.android.server.telecom",
            "com.android.dialer",
            "com.google.android.dialer",
            "com.samsung.android.dialer",
            "com.samsung.android.incallui",
            "com.android.incallui",
            "com.android.emergency",
            "com.google.android.deskclock",
            "com.android.deskclock",
            "com.sec.android.app.clockpackage",
            "com.oneplus.deskclock",
            "com.miui.clock"
        )

        fun onLockStarted(context: Context) {
            if (LockStateStore.isLocked(context)) {
                instance?.hideCurrentNotifications()
            }
        }

        fun onLockEnded(context: Context) {
            LockStateStore.clearReadOnlyNotifications(context)
            instance?.restoreSnoozedNotifications()
        }
    }
}
