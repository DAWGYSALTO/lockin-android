package com.lockin.app

import android.app.Activity
import android.app.admin.DeviceAdminReceiver
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent

class LockDeviceAdminReceiver : DeviceAdminReceiver() {

    override fun onDisableRequested(context: Context, intent: Intent): CharSequence {
        if (LockStateStore.isLocked(context)) {
            LockAccessibilityService.enforceNow()
            LockForegroundService.showOverlay(context)
            return "LockIn focus timer is still active. Finish your session before disabling Uninstall Protection."
        }
        return "Disabling LockIn Uninstall Protection allows the app to be uninstalled."
    }

    companion object {
        fun componentName(context: Context): ComponentName =
            ComponentName(context.applicationContext, LockDeviceAdminReceiver::class.java)

        fun isActive(context: Context): Boolean {
            return runCatching {
                val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
                dpm?.isAdminActive(componentName(context)) == true
            }.getOrDefault(false)
        }

        fun requestEnable(activity: Activity) {
            val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, componentName(activity))
                putExtra(
                    DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                    "Prevents LockIn from being uninstalled while a focus timer is running."
                )
            }
            runCatching { activity.startActivity(intent) }
        }

        fun removeActiveAdmin(context: Context): Map<String, Any?> {
            if (LockStateStore.isLocked(context)) {
                return mapOf(
                    "ok" to false,
                    "error" to "Uninstall Protection cannot be turned off while locked."
                )
            }
            val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            val cn = componentName(context)
            if (dpm != null && dpm.isAdminActive(cn)) {
                val res = runCatching { dpm.removeActiveAdmin(cn) }
                if (res.isFailure) {
                    return mapOf(
                        "ok" to false,
                        "error" to "Could not disable Uninstall Protection right now."
                    )
                }
            }
            return mapOf("ok" to true)
        }
    }
}
