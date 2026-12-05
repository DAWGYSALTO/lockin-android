package com.lockin.app

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import android.os.UserManager
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.max
import kotlin.math.min

object LockStateStore {
    private const val PREFS = "lockin_vault_state"
    private const val KEY_IS_LOCKED = "is_locked"
    private const val KEY_MODE = "mode" // full_phone | apps
    private const val KEY_IS_EMERGENCY_ONLY = "is_emergency_only"
    private const val KEY_STARTED_AT_MS = "started_at_ms"
    private const val KEY_ENDS_AT_MS = "ends_at_ms"
    private const val KEY_ENDS_AT_ELAPSED_MS = "ends_at_elapsed_ms"
    private const val KEY_DURATION_MS = "duration_ms"
    private const val KEY_BLOCKED_PACKAGES = "blocked_packages"
    private const val KEY_BLOCKED_NAMES = "blocked_names"
    private const val KEY_ALLOWED_NOTIF_PACKAGES = "allowed_notif_packages"
    private const val KEY_ALLOWED_NOTIF_NAMES = "allowed_notif_names"
    private const val KEY_READ_ONLY_NOTIFS = "read_only_notifications_json"

    private const val KEY_BREAK_ROUND = "break_round"
    private const val KEY_BREAK_ROUND_MAX_FAILS = "break_round_max_fails"
    private const val KEY_BREAK_FAILS_REMAINING = "break_fails_remaining"
    private const val KEY_BREAK_WAIT_UNTIL_ELAPSED_MS = "break_wait_until_elapsed_ms"
    private const val KEY_BREAK_WAIT_UNTIL_EPOCH_MS = "break_wait_until_epoch_ms"
    private const val KEY_BREAK_LOCKED_OUT = "break_locked_out"
    private const val KEY_BREAK_ATTEMPTS = "break_attempts"
    private const val KEY_BOOT_COUNT = "boot_count"

    private const val KEY_POMODORO_ENABLED = "pomodoro_enabled"
    private const val KEY_POMODORO_PHASE = "pomodoro_phase" // none | focus | break
    private const val KEY_POMODORO_FOCUS_MINUTES = "pomodoro_focus_minutes"
    private const val KEY_POMODORO_BREAK_MINUTES = "pomodoro_break_minutes"
    private const val KEY_POMODORO_TOTAL_ROUNDS = "pomodoro_total_rounds"
    private const val KEY_POMODORO_CURRENT_ROUND = "pomodoro_current_round"

    private const val KEY_DIFFICULTY_LEVEL = "difficulty_level"
    private const val KEY_EARNED_BONUS_COUNT = "earned_bonus_count"
    private const val KEY_EARNED_BONUS_WEEK_START = "earned_bonus_week_start"
    private const val KEY_EARN_COOLDOWN_UNTIL_ELAPSED_MS = "earn_cooldown_until_elapsed_ms"

    private const val KEY_HISTORY = "session_history_json"
    private const val KEY_EMERGENCY_LOG = "emergency_log_json"
    private const val KEY_SCREEN_PINNING_ENABLED = "screen_pinning_enabled"
    private const val KEY_THEME_MODE = "theme_mode"
    private const val KEY_SCHEDULES_JSON = "auto_lock_schedules_json"

    const val WEEKLY_EMERGENCY_LIMIT = 5
    const val MAX_EARNED_BONUS = 5
    const val MAX_DIFFICULTY_LEVEL = 5
    const val MAX_BREAK_ROUNDS = 4
    const val FAILS_PER_TRY = 10
    const val BASE_BREAK_COOLDOWN_SECONDS = 300L
    const val EARN_COOLDOWN_SECONDS = 120L
    private const val MAX_READ_ONLY_NOTIFICATIONS = 25
    private const val MAX_SCHEDULES = 40

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    enum class ReconcileResult {
        NONE,
        SESSION_COMPLETED,
        ENTERED_BREAK,
        ENTERED_FOCUS
    }

    data class OngoingBannerInfo(
        val isLocked: Boolean,
        val mode: String,
        val pomodoroActive: Boolean,
        val pomodoroPhase: String,
        val focusMinutes: Int,
        val breakMinutes: Int,
        val currentRound: Int,
        val totalRounds: Int
    )

    @Synchronized
    fun getOngoingBannerInfo(context: Context): OngoingBannerInfo {
        if (!isUserUnlocked(context)) {
            return OngoingBannerInfo(false, "full_phone", false, "none", 25, 5, 0, 4)
        }
        val p = prefs(context)
        val locked = p.getBoolean(KEY_IS_LOCKED, false)
        val pomoEnabled = p.getBoolean(KEY_POMODORO_ENABLED, false)
        val rawPhase = if (pomoEnabled) (p.getString(KEY_POMODORO_PHASE, "none") ?: "none") else "none"
        val pomoActive = pomoEnabled && (locked || rawPhase == "break")
        return OngoingBannerInfo(
            isLocked = locked,
            mode = p.getString(KEY_MODE, "full_phone") ?: "full_phone",
            pomodoroActive = pomoActive,
            pomodoroPhase = if (pomoActive) rawPhase else "none",
            focusMinutes = p.getInt(KEY_POMODORO_FOCUS_MINUTES, 25).coerceIn(1, 360),
            breakMinutes = p.getInt(KEY_POMODORO_BREAK_MINUTES, 5).coerceIn(1, 60),
            currentRound = p.getInt(KEY_POMODORO_CURRENT_ROUND, 1),
            totalRounds = p.getInt(KEY_POMODORO_TOTAL_ROUNDS, 4).coerceIn(1, 12)
        )
    }

    fun isUserUnlocked(context: Context): Boolean {
        val um = context.getSystemService(UserManager::class.java)
        return um == null || um.isUserUnlocked
    }

    private fun currentBootCount(context: Context): Int {
        return runCatching {
            Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, -1)
        }.getOrDefault(-1)
    }

    @Synchronized
    private fun syncBootCountIfNeeded(context: Context, p: SharedPreferences) {
        val currentBoot = currentBootCount(context)
        if (currentBoot < 0) return
        val storedBoot = p.getInt(KEY_BOOT_COUNT, -1)
        if (storedBoot != -1 && currentBoot != storedBoot) {
            reconcileTimersAcrossReboot(p, currentBoot)
        } else if (storedBoot == -1) {
            p.edit().putInt(KEY_BOOT_COUNT, currentBoot).apply()
        }
    }

    private fun reconcileTimersAcrossReboot(p: SharedPreferences, bootCount: Int) {
        val nowEpoch = System.currentTimeMillis()
        val nowElapsed = SystemClock.elapsedRealtime()
        val editor = p.edit()
            .putLong(KEY_EARN_COOLDOWN_UNTIL_ELAPSED_MS, 0L)
        if (bootCount >= 0) {
            editor.putInt(KEY_BOOT_COUNT, bootCount)
        }

        val activeSession = p.getBoolean(KEY_IS_LOCKED, false) ||
            (p.getBoolean(KEY_POMODORO_ENABLED, false) &&
                p.getString(KEY_POMODORO_PHASE, "none") == "break")
        if (activeSession) {
            val endsEpoch = p.getLong(KEY_ENDS_AT_MS, 0L)
            if (endsEpoch > 0L) {
                val delta = endsEpoch - nowEpoch
                editor.putLong(
                    KEY_ENDS_AT_ELAPSED_MS,
                    if (delta > 0L) nowElapsed + delta else 0L
                )
            }
        }

        val breakWaitEpoch = p.getLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, 0L)
        if (breakWaitEpoch > nowEpoch) {
            editor.putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, nowElapsed + (breakWaitEpoch - nowEpoch))
        } else {
            editor.putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
            editor.putLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, 0L)
        }
        editor.apply()
    }

    @Synchronized
    fun isLocked(context: Context): Boolean {
        if (!isUserUnlocked(context)) return false
        reconcileSession(context)
        return prefs(context).getBoolean(KEY_IS_LOCKED, false)
    }

    @Synchronized
    fun hasActiveSession(context: Context): Boolean {
        if (!isUserUnlocked(context)) return false
        reconcileSession(context)
        val p = prefs(context)
        if (p.getBoolean(KEY_IS_LOCKED, false)) return true
        return p.getBoolean(KEY_POMODORO_ENABLED, false) &&
            p.getString(KEY_POMODORO_PHASE, "none") == "break"
    }

    @Synchronized
    fun isPomodoroOnBreak(context: Context): Boolean {
        if (!isUserUnlocked(context)) return false
        reconcileSession(context)
        val p = prefs(context)
        return p.getBoolean(KEY_POMODORO_ENABLED, false) &&
            p.getString(KEY_POMODORO_PHASE, "none") == "break"
    }

    @Synchronized
    fun getMode(context: Context): String {
        if (!isUserUnlocked(context)) return "full_phone"
        return prefs(context).getString(KEY_MODE, "full_phone") ?: "full_phone"
    }

    @Synchronized
    fun getCurrentEndsAtMs(context: Context): Long {
        if (!isUserUnlocked(context)) return 0L
        return prefs(context).getLong(KEY_ENDS_AT_MS, 0L)
    }

    @Synchronized
    fun getBlockedPackages(context: Context): Set<String> {
        if (!isUserUnlocked(context)) return emptySet()
        return prefs(context).getStringSet(KEY_BLOCKED_PACKAGES, emptySet())?.toSet() ?: emptySet()
    }

    @Synchronized
    fun getBlockedNames(context: Context): List<String> {
        if (!isUserUnlocked(context)) return emptyList()
        return readStringList(prefs(context), KEY_BLOCKED_NAMES)
    }

    @Synchronized
    fun getAllowedNotificationPackages(context: Context): Set<String> {
        if (!isUserUnlocked(context)) return emptySet()
        return prefs(context).getStringSet(KEY_ALLOWED_NOTIF_PACKAGES, emptySet())?.toSet() ?: emptySet()
    }

    @Synchronized
    fun setAllowedNotificationPackages(
        context: Context,
        packages: List<String>,
        names: List<String>
    ) {
        prefs(context).edit()
            .putStringSet(KEY_ALLOWED_NOTIF_PACKAGES, packages.toSet())
            .putString(KEY_ALLOWED_NOTIF_NAMES, JSONArray(names).toString())
            .apply()
    }

    @Synchronized
    fun addReadOnlyNotification(
        context: Context,
        key: String,
        packageName: String,
        appName: String,
        title: String,
        text: String,
        postedAtMs: Long
    ) {
        val p = prefs(context)
        if (!p.getBoolean(KEY_IS_LOCKED, false)) return

        val current = readJsonArray(p, KEY_READ_ONLY_NOTIFS)
        val entry = JSONObject().apply {
            put("key", key)
            put("packageName", packageName)
            put("appName", appName)
            put("title", title)
            put("text", text)
            put("postedAtMs", postedAtMs)
        }
        val next = JSONArray().apply {
            put(entry)
            for (i in 0 until current.length()) {
                if (length() >= MAX_READ_ONLY_NOTIFICATIONS) break
                val existing = current.optJSONObject(i) ?: continue
                if (existing.optString("key", "") == key) continue
                put(existing)
            }
        }
        p.edit().putString(KEY_READ_ONLY_NOTIFS, next.toString()).apply()
    }

    @Synchronized
    fun clearReadOnlyNotifications(context: Context) {
        prefs(context).edit().remove(KEY_READ_ONLY_NOTIFS).apply()
    }

    @Synchronized
    fun getRemainingMs(context: Context): Long {
        if (!isUserUnlocked(context)) return 0L
        val p = prefs(context)
        syncBootCountIfNeeded(context, p)
        val isActive = p.getBoolean(KEY_IS_LOCKED, false) ||
            (p.getBoolean(KEY_POMODORO_ENABLED, false) &&
                p.getString(KEY_POMODORO_PHASE, "none") == "break")
        if (!isActive) return 0L
        val endsElapsed = p.getLong(KEY_ENDS_AT_ELAPSED_MS, 0L)
        if (endsElapsed > 0L) {
            return max(0L, endsElapsed - SystemClock.elapsedRealtime())
        }
        val endsEpoch = p.getLong(KEY_ENDS_AT_MS, 0L)
        return max(0L, endsEpoch - System.currentTimeMillis())
    }

    @Synchronized
    fun reconcileSession(context: Context): ReconcileResult {
        if (!isUserUnlocked(context)) return ReconcileResult.NONE
        val p = prefs(context)
        syncBootCountIfNeeded(context, p)

        val pomodoroEnabled = p.getBoolean(KEY_POMODORO_ENABLED, false)
        var phase = if (pomodoroEnabled) {
            p.getString(KEY_POMODORO_PHASE, "none") ?: "none"
        } else {
            "none"
        }
        val locked = p.getBoolean(KEY_IS_LOCKED, false)
        if (!locked && phase != "break") return ReconcileResult.NONE

        val nowElapsed = SystemClock.elapsedRealtime()
        val nowEpoch = System.currentTimeMillis()
        var endsElapsed = p.getLong(KEY_ENDS_AT_ELAPSED_MS, 0L)
        var endsEpoch = p.getLong(KEY_ENDS_AT_MS, 0L)

        fun isPhaseExpired(): Boolean {
            return if (endsElapsed > 0L) {
                nowElapsed >= endsElapsed
            } else {
                nowEpoch >= endsEpoch
            }
        }

        if (!isPhaseExpired()) return ReconcileResult.NONE

        if (!pomodoroEnabled) {
            val startedAt = p.getLong(KEY_STARTED_AT_MS, nowEpoch)
            val durationMs = p.getLong(KEY_DURATION_MS, max(60_000L, endsEpoch - startedAt))
            val mode = p.getString(KEY_MODE, "full_phone") ?: "full_phone"
            val breakAttempts = p.getInt(KEY_BREAK_ATTEMPTS, 0)
            val appNames = readStringList(p, KEY_BLOCKED_NAMES)

            appendHistory(
                p = p,
                status = "completed",
                mode = mode,
                startedAtMs = startedAt,
                endedAtMs = endsEpoch,
                durationMs = durationMs,
                breakAttempts = breakAttempts,
                appNames = appNames
            )
            val nextDifficulty = max(0, p.getInt(KEY_DIFFICULTY_LEVEL, 0) - 1)
            p.edit().putInt(KEY_DIFFICULTY_LEVEL, nextDifficulty).apply()
            clearActiveLock(p)
            LockNotificationListenerService.onLockEnded(context)
            return ReconcileResult.SESSION_COMPLETED
        }

        val focusMin = p.getInt(KEY_POMODORO_FOCUS_MINUTES, 25).coerceIn(1, 360)
        val breakMin = p.getInt(KEY_POMODORO_BREAK_MINUTES, 5).coerceIn(1, 60)
        val totalRounds = p.getInt(KEY_POMODORO_TOTAL_ROUNDS, 4).coerceIn(1, 12)
        var currentRound = p.getInt(KEY_POMODORO_CURRENT_ROUND, 1).coerceIn(1, totalRounds)
        var lastResult = ReconcileResult.NONE
        var guard = 0

        while (isPhaseExpired() && guard < 32) {
            guard++
            if (phase == "focus") {
                if (currentRound < totalRounds) {
                    val breakDurationMs = breakMin.toLong() * 60_000L
                    endsEpoch += breakDurationMs
                    endsElapsed = if (endsElapsed > 0L) {
                        endsElapsed + breakDurationMs
                    } else {
                        val rem = endsEpoch - nowEpoch
                        if (rem > 0L) nowElapsed + rem else 0L
                    }
                    phase = "break"
                    p.edit()
                        .putBoolean(KEY_IS_LOCKED, false)
                        .putString(KEY_POMODORO_PHASE, "break")
                        .putLong(KEY_ENDS_AT_MS, endsEpoch)
                        .putLong(KEY_ENDS_AT_ELAPSED_MS, endsElapsed)
                        .putLong(KEY_DURATION_MS, breakDurationMs)
                        .remove(KEY_READ_ONLY_NOTIFS)
                        .apply()
                    lastResult = ReconcileResult.ENTERED_BREAK
                } else {
                    val startedAt = p.getLong(KEY_STARTED_AT_MS, nowEpoch)
                    val totalFocusMs = totalRounds.toLong() * focusMin.toLong() * 60_000L
                    val mode = p.getString(KEY_MODE, "full_phone") ?: "full_phone"
                    val breakAttempts = p.getInt(KEY_BREAK_ATTEMPTS, 0)
                    val appNames = readStringList(p, KEY_BLOCKED_NAMES)

                    appendHistory(
                        p = p,
                        status = "completed",
                        mode = mode,
                        startedAtMs = startedAt,
                        endedAtMs = endsEpoch,
                        durationMs = totalFocusMs,
                        breakAttempts = breakAttempts,
                        appNames = appNames
                    )
                    val nextDifficulty = max(0, p.getInt(KEY_DIFFICULTY_LEVEL, 0) - 1)
                    p.edit().putInt(KEY_DIFFICULTY_LEVEL, nextDifficulty).apply()
                    clearActiveLock(p)
                    LockNotificationListenerService.onLockEnded(context)
                    return ReconcileResult.SESSION_COMPLETED
                }
            } else if (phase == "break") {
                currentRound += 1
                val focusDurationMs = focusMin.toLong() * 60_000L
                endsEpoch += focusDurationMs
                endsElapsed = if (endsElapsed > 0L) {
                    endsElapsed + focusDurationMs
                } else {
                    val rem = endsEpoch - nowEpoch
                    if (rem > 0L) nowElapsed + rem else 0L
                }
                phase = "focus"
                p.edit()
                    .putBoolean(KEY_IS_LOCKED, true)
                    .putString(KEY_POMODORO_PHASE, "focus")
                    .putInt(KEY_POMODORO_CURRENT_ROUND, currentRound)
                    .putLong(KEY_ENDS_AT_MS, endsEpoch)
                    .putLong(KEY_ENDS_AT_ELAPSED_MS, endsElapsed)
                    .putLong(KEY_DURATION_MS, focusDurationMs)
                    .putInt(KEY_BREAK_ROUND, 1)
                    .putInt(KEY_BREAK_ROUND_MAX_FAILS, FAILS_PER_TRY)
                    .putInt(KEY_BREAK_FAILS_REMAINING, FAILS_PER_TRY)
                    .putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
                    .putLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, 0L)
                    .putBoolean(KEY_BREAK_LOCKED_OUT, false)
                    .remove(KEY_READ_ONLY_NOTIFS)
                    .apply()
                lastResult = ReconcileResult.ENTERED_FOCUS
            } else {
                break
            }
        }

        when (lastResult) {
            ReconcileResult.ENTERED_BREAK -> LockNotificationListenerService.onLockEnded(context)
            ReconcileResult.ENTERED_FOCUS -> LockNotificationListenerService.onLockStarted(context)
            else -> Unit
        }
        return lastResult
    }

    @Synchronized
    fun reconcileExpiration(context: Context): Boolean =
        reconcileSession(context) == ReconcileResult.SESSION_COMPLETED

    @Synchronized
    fun onDeviceBoot(context: Context) {
        if (!isUserUnlocked(context)) return
        val p = prefs(context)
        reconcileTimersAcrossReboot(p, currentBootCount(context))
        reconcileSession(context)
    }

    @Synchronized
    fun startLock(
        context: Context,
        mode: String,
        durationMinutes: Int,
        blockedPackages: List<String>,
        blockedNames: List<String>,
        allowedNotificationPackages: List<String>? = null,
        allowedNotificationNames: List<String>? = null,
        emergencyOnly: Boolean = false,
        pomodoroEnabled: Boolean = false,
        pomodoroFocusMinutes: Int = 25,
        pomodoroBreakMinutes: Int = 5,
        pomodoroTotalRounds: Int = 4
    ): Map<String, Any?> {
        reconcileSession(context)
        val p = prefs(context)
        if (hasActiveSession(context)) {
            return mapOf("ok" to false, "error" to "A lock session is already active")
        }
        if (!pomodoroEnabled && (durationMinutes < 1 || durationMinutes > 7 * 24 * 60)) {
            return mapOf("ok" to false, "error" to "Duration must be between 1 minute and 7 days")
        }
        val cleanMode = if (mode == "apps") "apps" else "full_phone"
        if (cleanMode == "apps" && blockedPackages.isEmpty()) {
            return mapOf("ok" to false, "error" to "Pick at least one app to lock")
        }

        val cleanFocusMin = pomodoroFocusMinutes.coerceIn(1, 360)
        val cleanBreakMin = pomodoroBreakMinutes.coerceIn(1, 60)
        val cleanTotalRounds = pomodoroTotalRounds.coerceIn(1, 12)
        val activeMinutes = if (pomodoroEnabled) cleanFocusMin else durationMinutes
        val durationMs = activeMinutes.toLong() * 60_000L
        val nowEpoch = System.currentTimeMillis()
        val nowElapsed = SystemClock.elapsedRealtime()
        val bootCount = currentBootCount(context)

        val editor = p.edit()
            .putBoolean(KEY_IS_LOCKED, true)
            .putString(KEY_MODE, cleanMode)
            .putBoolean(KEY_IS_EMERGENCY_ONLY, emergencyOnly)
            .putLong(KEY_STARTED_AT_MS, nowEpoch)
            .putLong(KEY_ENDS_AT_MS, nowEpoch + durationMs)
            .putLong(KEY_ENDS_AT_ELAPSED_MS, nowElapsed + durationMs)
            .putLong(KEY_DURATION_MS, durationMs)
            .putStringSet(KEY_BLOCKED_PACKAGES, blockedPackages.toSet())
            .putString(KEY_BLOCKED_NAMES, JSONArray(blockedNames).toString())
            .putInt(KEY_BREAK_ROUND, 1)
            .putInt(KEY_BREAK_ROUND_MAX_FAILS, FAILS_PER_TRY)
            .putInt(KEY_BREAK_FAILS_REMAINING, FAILS_PER_TRY)
            .putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
            .putLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, 0L)
            .putBoolean(KEY_BREAK_LOCKED_OUT, false)
            .putInt(KEY_BREAK_ATTEMPTS, 0)
            .putBoolean(KEY_POMODORO_ENABLED, pomodoroEnabled)
            .putString(KEY_POMODORO_PHASE, if (pomodoroEnabled) "focus" else "none")
            .putInt(KEY_POMODORO_FOCUS_MINUTES, cleanFocusMin)
            .putInt(KEY_POMODORO_BREAK_MINUTES, cleanBreakMin)
            .putInt(KEY_POMODORO_TOTAL_ROUNDS, cleanTotalRounds)
            .putInt(KEY_POMODORO_CURRENT_ROUND, if (pomodoroEnabled) 1 else 0)
            .remove(KEY_READ_ONLY_NOTIFS)

        if (bootCount >= 0) {
            editor.putInt(KEY_BOOT_COUNT, bootCount)
        }
        if (allowedNotificationPackages != null) {
            editor.putStringSet(KEY_ALLOWED_NOTIF_PACKAGES, allowedNotificationPackages.toSet())
        }
        if (allowedNotificationNames != null) {
            editor.putString(KEY_ALLOWED_NOTIF_NAMES, JSONArray(allowedNotificationNames).toString())
        }
        editor.apply()

        return mapOf("ok" to true, "state" to getStateSnapshot(context))
    }

    @Synchronized
    fun skipPomodoroBreak(context: Context): Map<String, Any?> {
        reconcileSession(context)
        val p = prefs(context)
        val pomodoroEnabled = p.getBoolean(KEY_POMODORO_ENABLED, false)
        val phase = p.getString(KEY_POMODORO_PHASE, "none") ?: "none"
        if (!pomodoroEnabled || phase != "break") {
            return mapOf("ok" to false, "error" to "No active Pomodoro break")
        }

        val focusMin = p.getInt(KEY_POMODORO_FOCUS_MINUTES, 25).coerceIn(1, 360)
        val totalRounds = p.getInt(KEY_POMODORO_TOTAL_ROUNDS, 4).coerceIn(1, 12)
        val currentRound = p.getInt(KEY_POMODORO_CURRENT_ROUND, 1).coerceIn(1, totalRounds)
        val nextRound = min(totalRounds, currentRound + 1)

        val focusDurationMs = focusMin.toLong() * 60_000L
        val nowEpoch = System.currentTimeMillis()
        val nowElapsed = SystemClock.elapsedRealtime()

        p.edit()
            .putBoolean(KEY_IS_LOCKED, true)
            .putString(KEY_POMODORO_PHASE, "focus")
            .putInt(KEY_POMODORO_CURRENT_ROUND, nextRound)
            .putLong(KEY_ENDS_AT_MS, nowEpoch + focusDurationMs)
            .putLong(KEY_ENDS_AT_ELAPSED_MS, nowElapsed + focusDurationMs)
            .putLong(KEY_DURATION_MS, focusDurationMs)
            .putInt(KEY_BREAK_ROUND, 1)
            .putInt(KEY_BREAK_ROUND_MAX_FAILS, FAILS_PER_TRY)
            .putInt(KEY_BREAK_FAILS_REMAINING, FAILS_PER_TRY)
            .putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
            .putLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, 0L)
            .putBoolean(KEY_BREAK_LOCKED_OUT, false)
            .remove(KEY_READ_ONLY_NOTIFS)
            .apply()

        LockNotificationListenerService.onLockStarted(context)
        return mapOf("ok" to true, "state" to getStateSnapshot(context))
    }

    @Synchronized
    fun stopPomodoroSession(context: Context): Map<String, Any?> {
        reconcileSession(context)
        val p = prefs(context)
        val pomodoroEnabled = p.getBoolean(KEY_POMODORO_ENABLED, false)
        val phase = p.getString(KEY_POMODORO_PHASE, "none") ?: "none"
        if (p.getBoolean(KEY_IS_LOCKED, false) || !pomodoroEnabled || phase != "break") {
            return mapOf("ok" to false, "error" to "Finish the focus block or use Unlock Options first")
        }

        val nowEpoch = System.currentTimeMillis()
        val startedAt = p.getLong(KEY_STARTED_AT_MS, nowEpoch)
        val focusMin = p.getInt(KEY_POMODORO_FOCUS_MINUTES, 25).coerceIn(1, 360)
        val completedRounds = max(1, p.getInt(KEY_POMODORO_CURRENT_ROUND, 1))
        val durationMs = completedRounds.toLong() * focusMin.toLong() * 60_000L
        val mode = p.getString(KEY_MODE, "full_phone") ?: "full_phone"
        val breakAttempts = p.getInt(KEY_BREAK_ATTEMPTS, 0)
        val appNames = readStringList(p, KEY_BLOCKED_NAMES)

        appendHistory(
            p = p,
            status = "completed",
            mode = mode,
            startedAtMs = startedAt,
            endedAtMs = nowEpoch,
            durationMs = durationMs,
            breakAttempts = breakAttempts,
            appNames = appNames
        )
        val nextDifficulty = max(0, p.getInt(KEY_DIFFICULTY_LEVEL, 0) - 1)
        p.edit().putInt(KEY_DIFFICULTY_LEVEL, nextDifficulty).apply()
        clearActiveLock(p)
        LockNotificationListenerService.onLockEnded(context)
        return mapOf("ok" to true, "state" to getStateSnapshot(context))
    }

    @Synchronized
    fun recordBreakFail(context: Context): Map<String, Any?> {
        reconcileSession(context)
        val p = prefs(context)
        syncBootCountIfNeeded(context, p)
        if (!p.getBoolean(KEY_IS_LOCKED, false)) {
            return mapOf("ok" to false, "error" to "No active lock")
        }
        if (p.getBoolean(KEY_IS_EMERGENCY_ONLY, false)) {
            return mapOf("ok" to false, "error" to "Class lock can only be unlocked with Emergency Open")
        }
        if (p.getBoolean(KEY_BREAK_LOCKED_OUT, false)) {
            return mapOf("ok" to false, "error" to "Locked out from breaking this session")
        }
        val nowElapsed = SystemClock.elapsedRealtime()
        val waitUntil = p.getLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
        if (waitUntil > nowElapsed) {
            val waitRemSec = max(1L, (waitUntil - nowElapsed + 999L) / 1000L)
            return mapOf(
                "ok" to false,
                "error" to "Cooldown is still active",
                "waitRemainingSeconds" to waitRemSec
            )
        }

        val currentRound = p.getInt(KEY_BREAK_ROUND, 1)
        val currentRoundMaxFails = p.getInt(KEY_BREAK_ROUND_MAX_FAILS, FAILS_PER_TRY)
        val currentFailsRemaining = p.getInt(KEY_BREAK_FAILS_REMAINING, currentRoundMaxFails)
        val nextFailsRemaining = max(0, currentFailsRemaining - 1)
        val nextAttempts = p.getInt(KEY_BREAK_ATTEMPTS, 0) + 1
        val roundExhausted = nextFailsRemaining == 0

        var lockedOutNow = false
        var waitRemainingSecondsNow = 0L

        val editor = p.edit().putInt(KEY_BREAK_ATTEMPTS, nextAttempts)
        if (roundExhausted) {
            if (currentRound >= MAX_BREAK_ROUNDS) {
                lockedOutNow = true
                editor
                    .putBoolean(KEY_BREAK_LOCKED_OUT, true)
                    .putInt(KEY_BREAK_ROUND_MAX_FAILS, 0)
                    .putInt(KEY_BREAK_FAILS_REMAINING, 0)
                    .putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
                    .putLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, 0L)
            } else {
                val nextRound = currentRound + 1
                val waitSec = BASE_BREAK_COOLDOWN_SECONDS * (1L shl (currentRound - 1))
                waitRemainingSecondsNow = waitSec
                val waitEpoch = System.currentTimeMillis() + waitSec * 1000L
                val bootCount = currentBootCount(context)
                editor
                    .putInt(KEY_BREAK_ROUND, nextRound)
                    .putInt(KEY_BREAK_ROUND_MAX_FAILS, FAILS_PER_TRY)
                    .putInt(KEY_BREAK_FAILS_REMAINING, FAILS_PER_TRY)
                    .putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, nowElapsed + waitSec * 1000L)
                    .putLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, waitEpoch)
                if (bootCount >= 0) {
                    editor.putInt(KEY_BOOT_COUNT, bootCount)
                }
            }
        } else {
            editor.putInt(KEY_BREAK_FAILS_REMAINING, nextFailsRemaining)
        }
        editor.apply()

        return mapOf(
            "ok" to true,
            "roundExhausted" to roundExhausted,
            "lockedOut" to lockedOutNow,
            "waitRemainingSeconds" to waitRemainingSecondsNow,
            "state" to getStateSnapshot(context)
        )
    }

    @Synchronized
    fun completeBreakLock(context: Context): Map<String, Any?> {
        reconcileSession(context)
        val p = prefs(context)
        syncBootCountIfNeeded(context, p)
        if (!p.getBoolean(KEY_IS_LOCKED, false)) {
            return mapOf("ok" to false, "error" to "No active lock")
        }
        if (p.getBoolean(KEY_IS_EMERGENCY_ONLY, false)) {
            return mapOf("ok" to false, "error" to "Class lock can only be unlocked with Emergency Open")
        }
        if (p.getBoolean(KEY_BREAK_LOCKED_OUT, false)) {
            return mapOf("ok" to false, "error" to "Locked out from breaking this session")
        }
        val nowElapsed = SystemClock.elapsedRealtime()
        val waitUntil = p.getLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
        if (waitUntil > nowElapsed) {
            val waitRemSec = max(1L, (waitUntil - nowElapsed + 999L) / 1000L)
            return mapOf(
                "ok" to false,
                "error" to "Cooldown is still active",
                "waitRemainingSeconds" to waitRemSec
            )
        }
        val failsRemaining = p.getInt(KEY_BREAK_FAILS_REMAINING, 0)
        if (failsRemaining <= 0) {
            return mapOf("ok" to false, "error" to "No break attempts remaining")
        }

        val nowEpoch = System.currentTimeMillis()
        val startedAt = p.getLong(KEY_STARTED_AT_MS, nowEpoch)
        val durationMs = p.getLong(KEY_DURATION_MS, 60_000L)
        val mode = p.getString(KEY_MODE, "full_phone") ?: "full_phone"
        val attempts = p.getInt(KEY_BREAK_ATTEMPTS, 0)
        val appNames = readStringList(p, KEY_BLOCKED_NAMES)

        appendHistory(
            p = p,
            status = "broken",
            mode = mode,
            startedAtMs = startedAt,
            endedAtMs = nowEpoch,
            durationMs = durationMs,
            breakAttempts = attempts,
            appNames = appNames
        )
        clearActiveLock(p)
        return mapOf("ok" to true, "state" to getStateSnapshot(context))
    }

    @Synchronized
    fun useEmergencyOpen(context: Context): Map<String, Any?> {
        reconcileSession(context)
        val p = prefs(context)
        if (!p.getBoolean(KEY_IS_LOCKED, false)) {
            return mapOf("ok" to false, "error" to "No active lock")
        }

        val nowEpoch = System.currentTimeMillis()
        val weekStart = weekStartUtcMs(nowEpoch)
        val emergencyArray = readJsonArray(p, KEY_EMERGENCY_LOG)
        var usedThisWeek = 0
        for (i in 0 until emergencyArray.length()) {
            val obj = emergencyArray.optJSONObject(i) ?: continue
            if (obj.optLong("usedAtMs", 0L) >= weekStart) {
                usedThisWeek++
            }
        }
        val earnedBonus = getEffectiveEarnedBonus(p, nowEpoch)
        val effectiveLimit = WEEKLY_EMERGENCY_LIMIT + earnedBonus
        if (usedThisWeek >= effectiveLimit) {
            return mapOf(
                "ok" to false,
                "error" to "No emergency opens left this week",
                "remaining" to 0
            )
        }

        val startedAt = p.getLong(KEY_STARTED_AT_MS, nowEpoch)
        val durationMs = p.getLong(KEY_DURATION_MS, 60_000L)
        val mode = p.getString(KEY_MODE, "full_phone") ?: "full_phone"
        val attempts = p.getInt(KEY_BREAK_ATTEMPTS, 0)
        val appNames = readStringList(p, KEY_BLOCKED_NAMES)

        val logEntry = JSONObject().apply {
            put("id", nowEpoch)
            put("usedAtMs", nowEpoch)
            put("durationMs", durationMs)
            put("mode", mode)
            put("appNames", JSONArray(appNames))
        }
        val updatedEmergency = JSONArray().apply {
            put(logEntry)
            for (i in 0 until min(29, emergencyArray.length())) {
                put(emergencyArray.getJSONObject(i))
            }
        }
        val nextDifficulty = min(MAX_DIFFICULTY_LEVEL, p.getInt(KEY_DIFFICULTY_LEVEL, 0) + 1)
        p.edit()
            .putString(KEY_EMERGENCY_LOG, updatedEmergency.toString())
            .putInt(KEY_DIFFICULTY_LEVEL, nextDifficulty)
            .apply()

        appendHistory(
            p = p,
            status = "emergency_open",
            mode = mode,
            startedAtMs = startedAt,
            endedAtMs = nowEpoch,
            durationMs = durationMs,
            breakAttempts = attempts,
            appNames = appNames
        )
        clearActiveLock(p)

        return mapOf(
            "ok" to true,
            "remaining" to max(0, effectiveLimit - usedThisWeek - 1),
            "state" to getStateSnapshot(context)
        )
    }

    @Synchronized
    fun awardEmergencyOpen(context: Context): Map<String, Any?> {
        if (isLocked(context)) {
            return mapOf("ok" to false, "error" to "Master Challenge is only available while unlocked")
        }
        val p = prefs(context)
        val nowEpoch = System.currentTimeMillis()
        val weekStart = weekStartUtcMs(nowEpoch)
        val currentBonus = getEffectiveEarnedBonus(p, nowEpoch)
        val nextBonus = min(MAX_EARNED_BONUS, currentBonus + 1)

        p.edit()
            .putInt(KEY_EARNED_BONUS_COUNT, nextBonus)
            .putLong(KEY_EARNED_BONUS_WEEK_START, weekStart)
            .putLong(KEY_EARN_COOLDOWN_UNTIL_ELAPSED_MS, 0L)
            .apply()

        val emergencyArray = readJsonArray(p, KEY_EMERGENCY_LOG)
        var usedThisWeek = 0
        for (i in 0 until emergencyArray.length()) {
            val obj = emergencyArray.optJSONObject(i) ?: continue
            if (obj.optLong("usedAtMs", 0L) >= weekStart) {
                usedThisWeek++
            }
        }
        val effectiveLimit = WEEKLY_EMERGENCY_LIMIT + nextBonus
        val remaining = max(0, effectiveLimit - usedThisWeek)

        return mapOf(
            "ok" to true,
            "remaining" to remaining,
            "state" to getStateSnapshot(context)
        )
    }

    @Synchronized
    fun recordEarnChallengeFailed(context: Context): Map<String, Any?> {
        if (isLocked(context)) {
            return mapOf("ok" to false, "error" to "Master Challenge is only available while unlocked")
        }
        val p = prefs(context)
        val nowElapsed = SystemClock.elapsedRealtime()
        p.edit()
            .putLong(KEY_EARN_COOLDOWN_UNTIL_ELAPSED_MS, nowElapsed + EARN_COOLDOWN_SECONDS * 1000L)
            .apply()

        return mapOf(
            "ok" to true,
            "cooldownSeconds" to EARN_COOLDOWN_SECONDS,
            "state" to getStateSnapshot(context)
        )
    }

    @Synchronized
    fun setScreenPinningEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_SCREEN_PINNING_ENABLED, enabled).apply()
    }

    @Synchronized
    fun isScreenPinningEnabled(context: Context): Boolean {
        if (!isUserUnlocked(context)) return false
        return prefs(context).getBoolean(KEY_SCREEN_PINNING_ENABLED, false)
    }

    @Synchronized
    fun setThemeMode(context: Context, mode: String) {
        val clean = when (mode) {
            "light", "system" -> mode
            else -> "dark"
        }
        prefs(context).edit().putString(KEY_THEME_MODE, clean).apply()
    }

    fun computeNextTriggerAtMs(
        startHour: Int,
        startMinute: Int,
        daysOfWeek: List<Int>,
        nowMs: Long = System.currentTimeMillis()
    ): Long {
        val cleanDays = daysOfWeek
            .filter { it in 1..7 }
            .toSet()
            .ifEmpty { setOf(1, 2, 3, 4, 5, 6, 7) }
        val cleanHour = startHour.coerceIn(0, 23)
        val cleanMinute = startMinute.coerceIn(0, 59)

        for (offset in 0..7) {
            val cal = Calendar.getInstance().apply {
                timeInMillis = nowMs
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, cleanHour)
                set(Calendar.MINUTE, cleanMinute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val calDay = cal.get(Calendar.DAY_OF_WEEK)
            val isoDay = if (calDay == Calendar.SUNDAY) 7 else calDay - 1
            val candidateMs = cal.timeInMillis
            if (cleanDays.contains(isoDay) && candidateMs > nowMs + 1000L) {
                return candidateMs
            }
        }
        return 0L
    }

    @Synchronized
    fun getSchedules(context: Context): List<Map<String, Any?>> {
        if (!isUserUnlocked(context)) return emptyList()
        val p = prefs(context)
        val arr = readJsonArray(p, KEY_SCHEDULES_JSON)
        val nowMs = System.currentTimeMillis()
        val result = mutableListOf<Map<String, Any?>>()

        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val id = obj.optString("id", "").trim()
            if (id.isEmpty()) continue
            val label = obj.optString("label", "Focus Schedule").trim().ifEmpty { "Focus Schedule" }
            val enabled = obj.optBoolean("enabled", false)
            val startHour = obj.optInt("startHour", 22).coerceIn(0, 23)
            val startMinute = obj.optInt("startMinute", 0).coerceIn(0, 59)
            val durationMinutes = obj.optInt("durationMinutes", 60).coerceIn(1, 1440)
            val days = jsonArrayToIntList(obj.optJSONArray("daysOfWeek"))
                .filter { it in 1..7 }
                .distinct()
                .sorted()
                .ifEmpty { listOf(1, 2, 3, 4, 5, 6, 7) }
            val mode = if (obj.optString("mode", "full_phone") == "apps") "apps" else "full_phone"
            val emergencyOnly = obj.optBoolean("emergencyOnly", false)
            val nextTriggerAtMs = if (enabled) {
                computeNextTriggerAtMs(startHour, startMinute, days, nowMs)
            } else {
                0L
            }

            result.add(
                mapOf(
                    "id" to id,
                    "label" to label,
                    "enabled" to enabled,
                    "startHour" to startHour,
                    "startMinute" to startMinute,
                    "durationMinutes" to durationMinutes,
                    "daysOfWeek" to days,
                    "mode" to mode,
                    "emergencyOnly" to emergencyOnly,
                    "nextTriggerAtMs" to nextTriggerAtMs
                )
            )
        }
        return result
    }

    @Synchronized
    fun getScheduleById(context: Context, id: String): Map<String, Any?>? {
        if (id.isEmpty()) return null
        return getSchedules(context).firstOrNull { it["id"] == id }
    }

    @Synchronized
    fun saveSchedule(
        context: Context,
        id: String?,
        label: String,
        enabled: Boolean,
        startHour: Int,
        startMinute: Int,
        durationMinutes: Int,
        daysOfWeek: List<Int>,
        mode: String,
        emergencyOnly: Boolean = false
    ): Map<String, Any?> {
        if (isLocked(context)) {
            return mapOf("ok" to false, "error" to "Schedules cannot be changed while locked")
        }
        val p = prefs(context)
        val current = readJsonArray(p, KEY_SCHEDULES_JSON)
        val cleanId = id?.trim()?.takeIf { it.isNotEmpty() } ?: System.currentTimeMillis().toString()
        val cleanLabel = label.trim().ifEmpty { "Focus Schedule" }
        val cleanHour = startHour.coerceIn(0, 23)
        val cleanMinute = startMinute.coerceIn(0, 59)
        val cleanDuration = durationMinutes.coerceIn(1, 1440)
        val cleanDays = daysOfWeek
            .filter { it in 1..7 }
            .distinct()
            .sorted()
            .ifEmpty { listOf(1, 2, 3, 4, 5, 6, 7) }
        val cleanMode = if (mode == "apps") "apps" else "full_phone"

        val newEntry = JSONObject().apply {
            put("id", cleanId)
            put("label", cleanLabel)
            put("enabled", enabled)
            put("startHour", cleanHour)
            put("startMinute", cleanMinute)
            put("durationMinutes", cleanDuration)
            put("daysOfWeek", JSONArray(cleanDays))
            put("mode", cleanMode)
            put("emergencyOnly", emergencyOnly)
        }

        val updated = JSONArray()
        var replaced = false
        for (i in 0 until current.length()) {
            val obj = current.optJSONObject(i) ?: continue
            if (obj.optString("id", "") == cleanId) {
                updated.put(newEntry)
                replaced = true
            } else {
                updated.put(obj)
            }
        }
        if (!replaced) {
            if (updated.length() >= MAX_SCHEDULES) {
                return mapOf("ok" to false, "error" to "Maximum $MAX_SCHEDULES schedules allowed")
            }
            updated.put(newEntry)
        }

        p.edit().putString(KEY_SCHEDULES_JSON, updated.toString()).apply()
        return mapOf("ok" to true, "state" to getStateSnapshot(context))
    }

    @Synchronized
    fun toggleSchedule(context: Context, id: String, enabled: Boolean): Map<String, Any?> {
        if (isLocked(context)) {
            return mapOf("ok" to false, "error" to "Schedules cannot be changed while locked")
        }
        val p = prefs(context)
        val current = readJsonArray(p, KEY_SCHEDULES_JSON)
        val updated = JSONArray()
        var found = false
        for (i in 0 until current.length()) {
            val obj = current.optJSONObject(i) ?: continue
            if (obj.optString("id", "") == id) {
                val copy = JSONObject(obj.toString())
                copy.put("enabled", enabled)
                updated.put(copy)
                found = true
            } else {
                updated.put(obj)
            }
        }
        if (!found) {
            return mapOf("ok" to false, "error" to "Schedule not found")
        }
        p.edit().putString(KEY_SCHEDULES_JSON, updated.toString()).apply()
        return mapOf("ok" to true, "state" to getStateSnapshot(context))
    }

    @Synchronized
    fun deleteSchedule(context: Context, id: String): Map<String, Any?> {
        if (isLocked(context)) {
            return mapOf("ok" to false, "error" to "Schedules cannot be changed while locked")
        }
        val p = prefs(context)
        val current = readJsonArray(p, KEY_SCHEDULES_JSON)
        val updated = JSONArray()
        for (i in 0 until current.length()) {
            val obj = current.optJSONObject(i) ?: continue
            if (obj.optString("id", "") != id) {
                updated.put(obj)
            }
        }
        p.edit().putString(KEY_SCHEDULES_JSON, updated.toString()).apply()
        return mapOf("ok" to true, "state" to getStateSnapshot(context))
    }

    @Synchronized
    fun getStateSnapshot(context: Context): Map<String, Any?> {
        reconcileSession(context)
        val p = prefs(context)
        syncBootCountIfNeeded(context, p)
        val nowEpoch = System.currentTimeMillis()
        val nowElapsed = SystemClock.elapsedRealtime()
        val active = p.getBoolean(KEY_IS_LOCKED, false)
        val pomodoroEnabled = p.getBoolean(KEY_POMODORO_ENABLED, false)
        val rawPhase = if (pomodoroEnabled) (p.getString(KEY_POMODORO_PHASE, "none") ?: "none") else "none"
        val pomodoroActive = pomodoroEnabled && (active || rawPhase == "break")
        val pomodoroPhase = if (pomodoroActive) rawPhase else "none"

        val phaseRemainingMs = if (active || pomodoroPhase == "break") getRemainingMs(context) else 0L
        val remainingMs = if (active) phaseRemainingMs else 0L
        val endsAtMs = if (active) nowEpoch + remainingMs else 0L
        val durationMs = p.getLong(KEY_DURATION_MS, 0L)
        val pomodoroEndsAtMs = if (pomodoroActive) nowEpoch + phaseRemainingMs else 0L
        val pomodoroFocusMin = p.getInt(KEY_POMODORO_FOCUS_MINUTES, 25).coerceIn(1, 360)
        val pomodoroBreakMin = p.getInt(KEY_POMODORO_BREAK_MINUTES, 5).coerceIn(1, 60)
        val pomodoroTotalRounds = p.getInt(KEY_POMODORO_TOTAL_ROUNDS, 4).coerceIn(1, 12)
        val pomodoroCurrentRound = if (pomodoroActive) p.getInt(KEY_POMODORO_CURRENT_ROUND, 1) else 0

        val difficultyLevel = p.getInt(KEY_DIFFICULTY_LEVEL, 0).coerceIn(0, MAX_DIFFICULTY_LEVEL)
        val breakRound = if (active) p.getInt(KEY_BREAK_ROUND, 1) else 1
        val breakRoundMaxFails = if (active) p.getInt(KEY_BREAK_ROUND_MAX_FAILS, FAILS_PER_TRY) else FAILS_PER_TRY
        val breakFailsRemaining = if (active) p.getInt(KEY_BREAK_FAILS_REMAINING, FAILS_PER_TRY) else FAILS_PER_TRY
        val breakLockedOut = if (active) p.getBoolean(KEY_BREAK_LOCKED_OUT, false) else false
        val breakAttempts = if (active) p.getInt(KEY_BREAK_ATTEMPTS, 0) else 0
        val waitUntilElapsed = p.getLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
        val waitRemainingSec = if (active && waitUntilElapsed > nowElapsed) {
            max(0L, (waitUntilElapsed - nowElapsed + 999L) / 1000L)
        } else {
            0L
        }

        val weekStart = weekStartUtcMs(nowEpoch)
        val resetsAtMs = weekStart + 7 * 86_400_000L
        val earnedBonus = getEffectiveEarnedBonus(p, nowEpoch)
        val effectiveLimit = WEEKLY_EMERGENCY_LIMIT + earnedBonus

        val earnCooldownUntil = p.getLong(KEY_EARN_COOLDOWN_UNTIL_ELAPSED_MS, 0L)
        val earnCooldownRemainingSec = if (earnCooldownUntil > nowElapsed) {
            max(0L, (earnCooldownUntil - nowElapsed + 999L) / 1000L)
        } else {
            0L
        }

        val emergencyArr = readJsonArray(p, KEY_EMERGENCY_LOG)
        var usedThisWeek = 0
        val emergencyHistory = mutableListOf<Map<String, Any?>>()
        for (i in 0 until emergencyArr.length()) {
            val obj = emergencyArr.optJSONObject(i) ?: continue
            val usedAt = obj.optLong("usedAtMs", 0L)
            if (usedAt >= weekStart) usedThisWeek++
            emergencyHistory.add(
                mapOf(
                    "id" to obj.optLong("id", usedAt),
                    "usedAtMs" to usedAt,
                    "durationSeconds" to (obj.optLong("durationMs", 0L) / 1000L),
                    "mode" to obj.optString("mode", "full_phone"),
                    "appNames" to jsonArrayToList(obj.optJSONArray("appNames"))
                )
            )
        }

        val historyArr = readJsonArray(p, KEY_HISTORY)
        val sessions = mutableListOf<Map<String, Any?>>()
        var totalCompleted = 0
        var totalBroken = 0
        var totalEmergency = 0
        var weeklyCompletedSec = 0L
        val completedDays = mutableSetOf<String>()

        for (i in 0 until historyArr.length()) {
            val obj = historyArr.optJSONObject(i) ?: continue
            val status = obj.optString("status", "completed")
            val endedAt = obj.optLong("endedAtMs", 0L)
            val durSec = obj.optLong("durationMs", 0L) / 1000L
            when (status) {
                "completed" -> {
                    totalCompleted++
                    completedDays.add(utcDayKey(endedAt))
                    if (endedAt >= weekStart) weeklyCompletedSec += durSec
                }
                "broken" -> totalBroken++
                "emergency_open" -> totalEmergency++
            }
            sessions.add(
                mapOf(
                    "id" to obj.optLong("id", endedAt),
                    "status" to status,
                    "mode" to obj.optString("mode", "full_phone"),
                    "startedAtMs" to obj.optLong("startedAtMs", 0L),
                    "endedAtMs" to endedAt,
                    "durationSeconds" to durSec,
                    "breakAttempts" to obj.optInt("breakAttempts", 0),
                    "appNames" to jsonArrayToList(obj.optJSONArray("appNames"))
                )
            )
        }

        val streakDays = computeStreakDays(completedDays, nowEpoch)
        val readOnlyNotifications = if (active) getReadOnlyNotificationsList(p) else emptyList()

        return mapOf(
            "isLocked" to active,
            "mode" to (p.getString(KEY_MODE, "full_phone") ?: "full_phone"),
            "emergencyOnly" to (active && p.getBoolean(KEY_IS_EMERGENCY_ONLY, false)),
            "startedAtMs" to p.getLong(KEY_STARTED_AT_MS, 0L),
            "endsAtMs" to endsAtMs,
            "durationSeconds" to (durationMs / 1000L),
            "remainingSeconds" to ((remainingMs + 999L) / 1000L),
            "blockedPackages" to (p.getStringSet(KEY_BLOCKED_PACKAGES, emptySet())?.toList() ?: emptyList<String>()),
            "blockedNames" to readStringList(p, KEY_BLOCKED_NAMES),
            "allowedNotificationPackages" to (p.getStringSet(KEY_ALLOWED_NOTIF_PACKAGES, emptySet())?.toList() ?: emptyList<String>()),
            "allowedNotificationNames" to readStringList(p, KEY_ALLOWED_NOTIF_NAMES),
            "readOnlyNotifications" to readOnlyNotifications,
            "difficultyLevel" to difficultyLevel,
            "break" to mapOf(
                "round" to breakRound,
                "maxRounds" to MAX_BREAK_ROUNDS,
                "roundMaxFails" to breakRoundMaxFails,
                "failsRemaining" to breakFailsRemaining,
                "waitRemainingSeconds" to waitRemainingSec,
                "lockedOut" to breakLockedOut,
                "attempts" to breakAttempts,
                "difficultyLevel" to difficultyLevel
            ),
            "emergency" to mapOf(
                "limit" to effectiveLimit,
                "baseLimit" to WEEKLY_EMERGENCY_LIMIT,
                "earnedBonus" to earnedBonus,
                "used" to usedThisWeek,
                "remaining" to max(0, effectiveLimit - usedThisWeek),
                "resetsAtMs" to resetsAtMs,
                "earnCooldownRemainingSeconds" to earnCooldownRemainingSec,
                "history" to emergencyHistory
            ),
            "history" to sessions,
            "stats" to mapOf(
                "streakDays" to streakDays,
                "totalCompleted" to totalCompleted,
                "totalBroken" to totalBroken,
                "totalEmergency" to totalEmergency,
                "weeklyCompletedSeconds" to weeklyCompletedSec
            ),
            "settings" to mapOf(
                "screenPinningEnabled" to p.getBoolean(KEY_SCREEN_PINNING_ENABLED, false),
                "themeMode" to (p.getString(KEY_THEME_MODE, "dark") ?: "dark")
            ),
            "pomodoro" to mapOf(
                "active" to pomodoroActive,
                "phase" to pomodoroPhase,
                "focusMinutes" to pomodoroFocusMin,
                "breakMinutes" to pomodoroBreakMin,
                "totalRounds" to pomodoroTotalRounds,
                "currentRound" to pomodoroCurrentRound,
                "phaseEndsAtMs" to pomodoroEndsAtMs,
                "phaseRemainingSeconds" to if (pomodoroActive) ((phaseRemainingMs + 999L) / 1000L) else 0L,
                "phaseDurationSeconds" to if (pomodoroActive) (durationMs / 1000L) else 0L
            ),
            "schedules" to getSchedules(context),
            "serverNowMs" to nowEpoch
        )
    }

    private fun getEffectiveEarnedBonus(p: SharedPreferences, nowEpoch: Long): Int {
        val weekStart = weekStartUtcMs(nowEpoch)
        val storedWeekStart = p.getLong(KEY_EARNED_BONUS_WEEK_START, 0L)
        if (storedWeekStart != weekStart) {
            p.edit()
                .putLong(KEY_EARNED_BONUS_WEEK_START, weekStart)
                .putInt(KEY_EARNED_BONUS_COUNT, 0)
                .apply()
            return 0
        }
        return p.getInt(KEY_EARNED_BONUS_COUNT, 0).coerceIn(0, MAX_EARNED_BONUS)
    }

    private fun getReadOnlyNotificationsList(p: SharedPreferences): List<Map<String, Any?>> {
        val arr = readJsonArray(p, KEY_READ_ONLY_NOTIFS)
        val list = mutableListOf<Map<String, Any?>>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            list.add(
                mapOf(
                    "key" to obj.optString("key", ""),
                    "packageName" to obj.optString("packageName", ""),
                    "appName" to obj.optString("appName", ""),
                    "title" to obj.optString("title", ""),
                    "text" to obj.optString("text", ""),
                    "postedAtMs" to obj.optLong("postedAtMs", 0L)
                )
            )
        }
        return list
    }

    private fun clearActiveLock(p: SharedPreferences) {
        p.edit()
            .putBoolean(KEY_IS_LOCKED, false)
            .putBoolean(KEY_IS_EMERGENCY_ONLY, false)
            .putLong(KEY_ENDS_AT_MS, 0L)
            .putLong(KEY_ENDS_AT_ELAPSED_MS, 0L)
            .putInt(KEY_BREAK_ROUND, 1)
            .putInt(KEY_BREAK_ROUND_MAX_FAILS, FAILS_PER_TRY)
            .putInt(KEY_BREAK_FAILS_REMAINING, FAILS_PER_TRY)
            .putLong(KEY_BREAK_WAIT_UNTIL_ELAPSED_MS, 0L)
            .putLong(KEY_BREAK_WAIT_UNTIL_EPOCH_MS, 0L)
            .putBoolean(KEY_BREAK_LOCKED_OUT, false)
            .putInt(KEY_BREAK_ATTEMPTS, 0)
            .putBoolean(KEY_POMODORO_ENABLED, false)
            .putString(KEY_POMODORO_PHASE, "none")
            .putInt(KEY_POMODORO_CURRENT_ROUND, 0)
            .remove(KEY_READ_ONLY_NOTIFS)
            .apply()
    }

    private fun appendHistory(
        p: SharedPreferences,
        status: String,
        mode: String,
        startedAtMs: Long,
        endedAtMs: Long,
        durationMs: Long,
        breakAttempts: Int,
        appNames: List<String>
    ) {
        val current = readJsonArray(p, KEY_HISTORY)
        val entry = JSONObject().apply {
            put("id", endedAtMs)
            put("status", status)
            put("mode", mode)
            put("startedAtMs", startedAtMs)
            put("endedAtMs", endedAtMs)
            put("durationMs", durationMs)
            put("breakAttempts", breakAttempts)
            put("appNames", JSONArray(appNames))
        }
        val next = JSONArray().apply {
            put(entry)
            for (i in 0 until min(49, current.length())) {
                put(current.getJSONObject(i))
            }
        }
        p.edit().putString(KEY_HISTORY, next.toString()).apply()
    }

    private fun weekStartUtcMs(nowEpochMs: Long): Long {
        val cal = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            timeInMillis = nowEpochMs
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val dayOfWeek = cal.get(Calendar.DAY_OF_WEEK) // Sun=1, Mon=2
        val daysSinceMonday = (dayOfWeek + 5) % 7
        cal.add(Calendar.DAY_OF_MONTH, -daysSinceMonday)
        return cal.timeInMillis
    }

    private fun utcDayKey(epochMs: Long): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        return fmt.format(Date(epochMs))
    }

    private fun computeStreakDays(completedDays: Set<String>, nowEpochMs: Long): Int {
        if (completedDays.isEmpty()) return 0
        var cursorMs = nowEpochMs
        if (!completedDays.contains(utcDayKey(cursorMs))) {
            cursorMs -= 86_400_000L
            if (!completedDays.contains(utcDayKey(cursorMs))) {
                return 0
            }
        }
        var streak = 0
        while (completedDays.contains(utcDayKey(cursorMs))) {
            streak++
            cursorMs -= 86_400_000L
        }
        return streak
    }

    private fun readJsonArray(p: SharedPreferences, key: String): JSONArray {
        val raw = p.getString(key, null) ?: return JSONArray()
        return try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
    }

    private fun readStringList(p: SharedPreferences, key: String): List<String> =
        jsonArrayToList(readJsonArray(p, key))

    private fun jsonArrayToList(arr: JSONArray?): List<String> {
        if (arr == null) return emptyList()
        return List(arr.length()) { idx -> arr.optString(idx, "") }.filter { it.isNotEmpty() }
    }

    private fun jsonArrayToIntList(arr: JSONArray?): List<Int> {
        if (arr == null) return emptyList()
        val out = mutableListOf<Int>()
        for (i in 0 until arr.length()) {
            val v = arr.optInt(i, -1)
            if (v in 1..7) out.add(v)
        }
        return out
    }
}
