package com.lockin.app

import android.Manifest
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

object ScreenTimeStatsProvider {

    private const val EVENT_ACTIVITY_RESUMED = 1
    private const val EVENT_ACTIVITY_PAUSED = 2
    private const val EVENT_SCREEN_NON_INTERACTIVE = 16
    private const val EVENT_KEYGUARD_SHOWN = 17
    private const val EVENT_ACTIVITY_STOPPED = 23
    private const val EVENT_DEVICE_SHUTDOWN = 26

    private const val MAX_SINGLE_INTERVAL_MS = 6 * 3600_000L
    private const val MAX_OPEN_TAIL_MS = 2 * 3600_000L
    private const val ONE_DAY_MS = 24 * 3600_000L
    private const val MIN_TOP_APP_MS = 10_000L

    fun hasUsageAccess(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        @Suppress("DEPRECATION")
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
        return if (mode == AppOpsManager.MODE_DEFAULT) {
            context.checkCallingOrSelfPermission(Manifest.permission.PACKAGE_USAGE_STATS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            mode == AppOpsManager.MODE_ALLOWED
        }
    }

    fun getScreenTimeHistory(context: Context, requestedDays: Int): Map<String, Any?> {
        val days = requestedDays.coerceIn(7, 30)
        if (!hasUsageAccess(context)) {
            return mapOf(
                "hasPermission" to false,
                "days" to emptyList<Any>(),
                "topApps" to emptyList<Any>(),
                "todaySeconds" to 0L,
                "totalSeconds" to 0L,
                "averageSeconds" to 0L,
                "peakSeconds" to 0L
            )
        }

        val nowMs = System.currentTimeMillis()
        val todayCal = Calendar.getInstance().apply {
            timeInMillis = nowMs
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val todayStartMs = todayCal.timeInMillis

        val dayStarts = LongArray(days)
        val dayEnds = LongArray(days)
        for (i in 0 until days) {
            val offsetFromToday = (days - 1) - i
            val dayCal = Calendar.getInstance().apply {
                timeInMillis = todayStartMs
                add(Calendar.DAY_OF_YEAR, -offsetFromToday)
            }
            dayStarts[i] = dayCal.timeInMillis
            if (i == days - 1) {
                dayEnds[i] = maxOf(nowMs, dayStarts[i])
            } else {
                val nextCal = Calendar.getInstance().apply {
                    timeInMillis = dayCal.timeInMillis
                    add(Calendar.DAY_OF_YEAR, 1)
                }
                dayEnds[i] = nextCal.timeInMillis
            }
        }

        val pm = context.packageManager
        val excludedPackages = mutableSetOf("com.android.systemui")
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val homeResolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(homeIntent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(homeIntent, 0)
        }
        for (info in homeResolved) {
            val pkg = info.activityInfo?.packageName
            if (!pkg.isNullOrBlank()) {
                excludedPackages.add(pkg)
            }
        }

        val dailyTotalsMs = LongArray(days)
        val appTotalsMs = LinkedHashMap<String, Long>()

        fun creditInterval(pkg: String, startMs: Long, endMs: Long) {
            if (excludedPackages.contains(pkg)) return
            if (endMs <= startMs) return
            if ((endMs - startMs) > MAX_SINGLE_INTERVAL_MS) return

            for (i in 0 until days) {
                val overlapStart = maxOf(startMs, dayStarts[i])
                val overlapEnd = minOf(endMs, dayEnds[i])
                if (overlapEnd > overlapStart) {
                    val overlapMs = overlapEnd - overlapStart
                    dailyTotalsMs[i] += overlapMs
                    appTotalsMs[pkg] = (appTotalsMs[pkg] ?: 0L) + overlapMs
                }
            }
        }

        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
        if (usm != null) {
            val events = usm.queryEvents(dayStarts[0], nowMs)
            val event = UsageEvents.Event()
            var activePkg: String? = null
            var activeStartMs = 0L

            while (events != null && events.hasNextEvent()) {
                events.getNextEvent(event)
                val ts = event.timeStamp
                val pkg = event.packageName
                when (event.eventType) {
                    EVENT_ACTIVITY_RESUMED -> {
                        if (!pkg.isNullOrBlank()) {
                            val currentPkg = activePkg
                            if (currentPkg == null) {
                                activePkg = pkg
                                activeStartMs = ts
                            } else if (currentPkg != pkg) {
                                creditInterval(currentPkg, activeStartMs, ts)
                                activePkg = pkg
                                activeStartMs = ts
                            }
                        }
                    }
                    EVENT_ACTIVITY_PAUSED,
                    EVENT_ACTIVITY_STOPPED -> {
                        val currentPkg = activePkg
                        if (currentPkg != null && currentPkg == pkg) {
                            creditInterval(currentPkg, activeStartMs, ts)
                            activePkg = null
                        }
                    }
                    EVENT_SCREEN_NON_INTERACTIVE,
                    EVENT_KEYGUARD_SHOWN,
                    EVENT_DEVICE_SHUTDOWN -> {
                        val currentPkg = activePkg
                        if (currentPkg != null) {
                            creditInterval(currentPkg, activeStartMs, ts)
                            activePkg = null
                        }
                    }
                }
            }

            val remainingPkg = activePkg
            if (remainingPkg != null) {
                creditInterval(
                    remainingPkg,
                    activeStartMs,
                    minOf(nowMs, activeStartMs + MAX_OPEN_TAIL_MS)
                )
            }

            // Graceful OEM fallback for older days where raw events were pruned.
            val appTotalsWereEmpty = appTotalsMs.isEmpty()
            for (i in 0 until days) {
                if (dailyTotalsMs[i] == 0L) {
                    val stats = usm.queryUsageStats(
                        UsageStatsManager.INTERVAL_DAILY,
                        dayStarts[i],
                        dayEnds[i]
                    ) ?: continue
                    var daySumMs = 0L
                    for (stat in stats) {
                        val pkg = stat.packageName ?: continue
                        if (excludedPackages.contains(pkg)) continue
                        val lastUsed = stat.lastTimeUsed
                        if (lastUsed < dayStarts[i] || lastUsed > dayEnds[i]) continue
                        val fgMs = stat.totalTimeInForeground.coerceIn(0L, ONE_DAY_MS)
                        if (fgMs > 0L) {
                            daySumMs += fgMs
                            if (appTotalsWereEmpty) {
                                appTotalsMs[pkg] = (appTotalsMs[pkg] ?: 0L) + fgMs
                            }
                        }
                    }
                    dailyTotalsMs[i] = daySumMs.coerceAtMost(ONE_DAY_MS)
                }
            }
        }

        val dayFormat = SimpleDateFormat("EEE", Locale.getDefault())
        val shortDateFormat = SimpleDateFormat("MMM d", Locale.getDefault())
        val daysList = ArrayList<Map<String, Any>>(days)
        var totalSeconds = 0L
        var peakSeconds = 0L

        for (i in 0 until days) {
            val date = Date(dayStarts[i])
            val seconds = (dailyTotalsMs[i] / 1000L).coerceIn(0L, 86400L)
            totalSeconds += seconds
            if (seconds > peakSeconds) {
                peakSeconds = seconds
            }
            daysList.add(
                mapOf(
                    "dateMs" to dayStarts[i],
                    "dayLabel" to dayFormat.format(date),
                    "shortDate" to shortDateFormat.format(date),
                    "screenTimeSeconds" to seconds
                )
            )
        }

        val todaySeconds = (dailyTotalsMs[days - 1] / 1000L).coerceIn(0L, 86400L)
        val averageSeconds = totalSeconds / days

        val topApps = appTotalsMs.entries
            .filter { it.value >= MIN_TOP_APP_MS }
            .sortedByDescending { it.value }
            .take(4)
            .map { (pkg, ms) ->
                val label = runCatching {
                    val appInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        pm.getApplicationInfo(pkg, PackageManager.ApplicationInfoFlags.of(0))
                    } else {
                        @Suppress("DEPRECATION")
                        pm.getApplicationInfo(pkg, 0)
                    }
                    pm.getApplicationLabel(appInfo).toString().trim().ifEmpty { pkg }
                }.getOrDefault(pkg)
                mapOf(
                    "packageName" to pkg,
                    "label" to label,
                    "screenTimeSeconds" to (ms / 1000L)
                )
            }

        return mapOf(
            "hasPermission" to true,
            "days" to daysList,
            "todaySeconds" to todaySeconds,
            "totalSeconds" to totalSeconds,
            "averageSeconds" to averageSeconds,
            "peakSeconds" to peakSeconds,
            "topApps" to topApps
        )
    }
}
