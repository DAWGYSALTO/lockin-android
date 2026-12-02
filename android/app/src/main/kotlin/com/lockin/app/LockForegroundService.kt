package com.lockin.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.max

class LockForegroundService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var overlayCountdownText: TextView? = null

    private val ticker = object : Runnable {
        override fun run() {
            if (LockStateStore.reconcileExpiration(this@LockForegroundService)) {
                removeOverlay()
                LockNotificationListenerService.onLockEnded(this@LockForegroundService)
                postCompletionNotification()
                stopSelf()
                return
            }

            if (!LockStateStore.isLocked(this@LockForegroundService)) {
                removeOverlay()
                stopSelf()
                return
            }

            val remainingSec = max(0L, (LockStateStore.getRemainingMs(this@LockForegroundService) + 999L) / 1000L)
            val formatted = formatDurationClock(remainingSec)
            overlayCountdownText?.text = formatted
            updateOngoingNotification(formatted)

            handler.postDelayed(this, 1000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        ensureNotificationChannels()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                removeOverlay()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_SHOW_OVERLAY -> {
                if (LockStateStore.isLocked(this) && LockStateStore.getMode(this) == "full_phone") {
                    showOverlayView()
                }
            }
            ACTION_HIDE_OVERLAY -> {
                removeOverlay()
            }
        }

        if (!LockStateStore.isLocked(this)) {
            removeOverlay()
            stopSelf()
            return START_NOT_STICKY
        }

        val remainingSec = max(0L, (LockStateStore.getRemainingMs(this) + 999L) / 1000L)
        val notification = buildOngoingNotification(formatDurationClock(remainingSec))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ONGOING_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ONGOING_ID, notification)
        }

        handler.removeCallbacks(ticker)
        handler.post(ticker)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(ticker)
        removeOverlay()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun showOverlayView() {
        if (overlayView != null) return
        if (!Settings.canDrawOverlays(this)) return

        val wm = windowManager ?: return
        val density = resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#F5050609"))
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
            val rem = max(0L, (LockStateStore.getRemainingMs(this@LockForegroundService) + 999L) / 1000L)
            text = formatDurationClock(rem)
            setTextColor(Color.parseColor("#F7F8FA"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 56f)
            typeface = Typeface.create("sans-serif-thin", Typeface.NORMAL)
            fontFeatureSettings = "tnum"
            gravity = Gravity.CENTER
            setPadding(0, dp(14), 0, dp(10))
        }
        overlayCountdownText = clock

        val subtitle = TextView(this).apply {
            text = "Your focus timer is still active."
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
                removeOverlay()
                val launch = Intent(this@LockForegroundService, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                }
                startActivity(launch)
            }
        }

        val emergencyBtn = TextView(this).apply {
            text = "Emergency Call"
            setTextColor(Color.parseColor("#A9B1C0"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            gravity = Gravity.CENTER
            setPadding(dp(20), dp(16), dp(20), dp(16))
            setOnClickListener {
                removeOverlay()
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
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            },
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
        }

        runCatching {
            wm.addView(root, params)
            overlayView = root
        }
    }

    private fun removeOverlay() {
        val view = overlayView ?: return
        runCatching { windowManager?.removeViewImmediate(view) }
        overlayView = null
        overlayCountdownText = null
    }

    private fun ensureNotificationChannels() {
        val nm = getSystemService(NotificationManager::class.java) ?: return
        if (nm.getNotificationChannel(CHANNEL_ONGOING) == null) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ONGOING,
                    "Active Focus Lock",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Ongoing timer while LockIn is sealed"
                    setShowBadge(false)
                }
            )
        }
        if (nm.getNotificationChannel(CHANNEL_COMPLETE) == null) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_COMPLETE,
                    "Lock Completed",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Alert when your phone focus lock finishes"
                }
            )
        }
    }

    private fun buildOngoingNotification(clockStr: String): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val modeLabel = if (LockStateStore.getMode(this) == "full_phone") {
            "Phone locked"
        } else {
            "Apps locked"
        }

        return Notification.Builder(this, CHANNEL_ONGOING)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("LockIn · $clockStr remaining")
            .setContentText(modeLabel)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openIntent)
            .build()
    }

    private fun updateOngoingNotification(clockStr: String) {
        val nm = getSystemService(NotificationManager::class.java) ?: return
        nm.notify(NOTIF_ONGOING_ID, buildOngoingNotification(clockStr))
    }

    private fun postCompletionNotification() {
        val nm = getSystemService(NotificationManager::class.java) ?: return
        val openIntent = PendingIntent.getActivity(
            this,
            1,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notif = Notification.Builder(this, CHANNEL_COMPLETE)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("Focus Lock Complete")
            .setContentText("Your phone is unlocked.")
            .setAutoCancel(true)
            .setContentIntent(openIntent)
            .build()
        nm.notify(NOTIF_COMPLETE_ID, notif)
    }

    private fun formatDurationClock(totalSec: Long): String {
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

    companion object {
        private const val CHANNEL_ONGOING = "lockin_timer"
        private const val CHANNEL_COMPLETE = "lockin_complete"
        private const val NOTIF_ONGOING_ID = 1001
        private const val NOTIF_COMPLETE_ID = 1002

        const val ACTION_START = "com.lockin.app.START"
        const val ACTION_STOP = "com.lockin.app.STOP"
        const val ACTION_SHOW_OVERLAY = "com.lockin.app.SHOW_OVERLAY"
        const val ACTION_HIDE_OVERLAY = "com.lockin.app.HIDE_OVERLAY"

        fun start(context: Context) {
            val intent = Intent(context, LockForegroundService::class.java).apply {
                action = ACTION_START
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            val intent = Intent(context, LockForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            runCatching { context.startService(intent) }
        }

        fun showOverlay(context: Context) {
            val intent = Intent(context, LockForegroundService::class.java).apply {
                action = ACTION_SHOW_OVERLAY
            }
            runCatching { context.startService(intent) }
        }

        fun hideOverlay(context: Context) {
            val intent = Intent(context, LockForegroundService::class.java).apply {
                action = ACTION_HIDE_OVERLAY
            }
            runCatching { context.startService(intent) }
        }
    }
}
