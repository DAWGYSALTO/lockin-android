import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BreakInfo {
  final int round;
  final int maxRounds;
  final int roundMaxFails;
  final int failsRemaining;
  final int waitRemainingSeconds;
  final bool lockedOut;
  final int attempts;
  final int difficultyLevel;

  const BreakInfo({
    required this.round,
    required this.maxRounds,
    required this.roundMaxFails,
    required this.failsRemaining,
    required this.waitRemainingSeconds,
    required this.lockedOut,
    required this.attempts,
    required this.difficultyLevel,
  });

  factory BreakInfo.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return const BreakInfo(
        round: 1,
        maxRounds: 4,
        roundMaxFails: 10,
        failsRemaining: 10,
        waitRemainingSeconds: 0,
        lockedOut: false,
        attempts: 0,
        difficultyLevel: 0,
      );
    }
    return BreakInfo(
      round: (map['round'] as num?)?.toInt() ?? 1,
      maxRounds: (map['maxRounds'] as num?)?.toInt() ?? 4,
      roundMaxFails: (map['roundMaxFails'] as num?)?.toInt() ?? 10,
      failsRemaining: (map['failsRemaining'] as num?)?.toInt() ?? 10,
      waitRemainingSeconds: (map['waitRemainingSeconds'] as num?)?.toInt() ?? 0,
      lockedOut: map['lockedOut'] == true,
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      difficultyLevel: (map['difficultyLevel'] as num?)?.toInt() ?? 0,
    );
  }
}

class EmergencyEntry {
  final int id;
  final int usedAtMs;
  final int durationSeconds;
  final String mode;
  final List<String> appNames;

  const EmergencyEntry({
    required this.id,
    required this.usedAtMs,
    required this.durationSeconds,
    required this.mode,
    required this.appNames,
  });

  factory EmergencyEntry.fromMap(Map<dynamic, dynamic> map) {
    return EmergencyEntry(
      id: (map['id'] as num?)?.toInt() ?? 0,
      usedAtMs: (map['usedAtMs'] as num?)?.toInt() ?? 0,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      mode: (map['mode'] as String?) ?? 'full_phone',
      appNames: (map['appNames'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class EmergencyInfo {
  final int limit;
  final int baseLimit;
  final int earnedBonus;
  final int used;
  final int remaining;
  final int resetsAtMs;
  final int earnCooldownRemainingSeconds;
  final List<EmergencyEntry> history;

  const EmergencyInfo({
    required this.limit,
    required this.baseLimit,
    required this.earnedBonus,
    required this.used,
    required this.remaining,
    required this.resetsAtMs,
    required this.earnCooldownRemainingSeconds,
    required this.history,
  });

  factory EmergencyInfo.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return const EmergencyInfo(
        limit: 5,
        baseLimit: 5,
        earnedBonus: 0,
        used: 0,
        remaining: 5,
        resetsAtMs: 0,
        earnCooldownRemainingSeconds: 0,
        history: [],
      );
    }
    return EmergencyInfo(
      limit: (map['limit'] as num?)?.toInt() ?? 5,
      baseLimit: (map['baseLimit'] as num?)?.toInt() ?? 5,
      earnedBonus: (map['earnedBonus'] as num?)?.toInt() ?? 0,
      used: (map['used'] as num?)?.toInt() ?? 0,
      remaining: (map['remaining'] as num?)?.toInt() ?? 5,
      resetsAtMs: (map['resetsAtMs'] as num?)?.toInt() ?? 0,
      earnCooldownRemainingSeconds:
          (map['earnCooldownRemainingSeconds'] as num?)?.toInt() ?? 0,
      history: (map['history'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(EmergencyEntry.fromMap)
          .toList(),
    );
  }
}

class ReadOnlyNotificationItem {
  final String key;
  final String packageName;
  final String appName;
  final String title;
  final String text;
  final int postedAtMs;

  const ReadOnlyNotificationItem({
    required this.key,
    required this.packageName,
    required this.appName,
    required this.title,
    required this.text,
    required this.postedAtMs,
  });

  factory ReadOnlyNotificationItem.fromMap(Map<dynamic, dynamic> map) {
    return ReadOnlyNotificationItem(
      key: (map['key'] as String?) ?? '',
      packageName: (map['packageName'] as String?) ?? '',
      appName: (map['appName'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      postedAtMs: (map['postedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class SessionHistoryItem {
  final int id;
  final String status;
  final String mode;
  final int startedAtMs;
  final int endedAtMs;
  final int durationSeconds;
  final int breakAttempts;
  final List<String> appNames;

  const SessionHistoryItem({
    required this.id,
    required this.status,
    required this.mode,
    required this.startedAtMs,
    required this.endedAtMs,
    required this.durationSeconds,
    required this.breakAttempts,
    required this.appNames,
  });

  factory SessionHistoryItem.fromMap(Map<dynamic, dynamic> map) {
    return SessionHistoryItem(
      id: (map['id'] as num?)?.toInt() ?? 0,
      status: (map['status'] as String?) ?? 'completed',
      mode: (map['mode'] as String?) ?? 'full_phone',
      startedAtMs: (map['startedAtMs'] as num?)?.toInt() ?? 0,
      endedAtMs: (map['endedAtMs'] as num?)?.toInt() ?? 0,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      breakAttempts: (map['breakAttempts'] as num?)?.toInt() ?? 0,
      appNames: (map['appNames'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class FocusStats {
  final int streakDays;
  final int totalCompleted;
  final int totalBroken;
  final int totalEmergency;
  final int weeklyCompletedSeconds;

  const FocusStats({
    required this.streakDays,
    required this.totalCompleted,
    required this.totalBroken,
    required this.totalEmergency,
    required this.weeklyCompletedSeconds,
  });

  factory FocusStats.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return const FocusStats(
        streakDays: 0,
        totalCompleted: 0,
        totalBroken: 0,
        totalEmergency: 0,
        weeklyCompletedSeconds: 0,
      );
    }
    return FocusStats(
      streakDays: (map['streakDays'] as num?)?.toInt() ?? 0,
      totalCompleted: (map['totalCompleted'] as num?)?.toInt() ?? 0,
      totalBroken: (map['totalBroken'] as num?)?.toInt() ?? 0,
      totalEmergency: (map['totalEmergency'] as num?)?.toInt() ?? 0,
      weeklyCompletedSeconds: (map['weeklyCompletedSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}

class PermissionStatus {
  final bool notificationAccess;
  final bool notifications;
  final bool overlay;
  final bool accessibility;
  final bool deviceAdmin;
  final bool batteryUnrestricted;
  final bool usageAccess;
  final bool isInLockTask;

  const PermissionStatus({
    required this.notificationAccess,
    required this.notifications,
    required this.overlay,
    required this.accessibility,
    this.deviceAdmin = false,
    this.batteryUnrestricted = false,
    this.usageAccess = false,
    required this.isInLockTask,
  });

  // Full Phone lock requires Accessibility Focus Shield so it cannot be bypassed by unpinning.
  bool get isReadyForFullPhone => accessibility;
  bool get isReadyForApps => accessibility;

  factory PermissionStatus.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return const PermissionStatus(
        notificationAccess: false,
        notifications: true,
        overlay: false,
        accessibility: false,
        deviceAdmin: false,
        batteryUnrestricted: false,
        usageAccess: false,
        isInLockTask: false,
      );
    }
    return PermissionStatus(
      notificationAccess: map['notificationAccess'] == true,
      notifications: map['notifications'] != false,
      overlay: map['overlay'] == true,
      accessibility: map['accessibility'] == true,
      deviceAdmin: map['deviceAdmin'] == true,
      batteryUnrestricted: map['batteryUnrestricted'] == true,
      usageAccess: map['usageAccess'] == true,
      isInLockTask: map['isInLockTask'] == true,
    );
  }
}

class ScreenTimeDayPoint {
  final int dateMs;
  final String dayLabel;
  final String shortDate;
  final int screenTimeSeconds;

  const ScreenTimeDayPoint({
    required this.dateMs,
    required this.dayLabel,
    required this.shortDate,
    required this.screenTimeSeconds,
  });

  factory ScreenTimeDayPoint.fromMap(Map<dynamic, dynamic> map) {
    final seconds = (map['screenTimeSeconds'] as num?)?.toInt() ?? 0;
    return ScreenTimeDayPoint(
      dateMs: (map['dateMs'] as num?)?.toInt() ?? 0,
      dayLabel: (map['dayLabel'] as String?) ?? '',
      shortDate: (map['shortDate'] as String?) ?? '',
      screenTimeSeconds: seconds < 0 ? 0 : seconds,
    );
  }
}

class AppScreenTimeEntry {
  final String packageName;
  final String label;
  final int screenTimeSeconds;

  const AppScreenTimeEntry({
    required this.packageName,
    required this.label,
    required this.screenTimeSeconds,
  });

  factory AppScreenTimeEntry.fromMap(Map<dynamic, dynamic> map) {
    final seconds = (map['screenTimeSeconds'] as num?)?.toInt() ?? 0;
    final pkg = (map['packageName'] as String?) ?? '';
    final rawLabel = ((map['label'] as String?) ?? '').trim();
    return AppScreenTimeEntry(
      packageName: pkg,
      label: rawLabel.isEmpty ? pkg : rawLabel,
      screenTimeSeconds: seconds < 0 ? 0 : seconds,
    );
  }
}

class ScreenTimeReport {
  final bool hasPermission;
  final List<ScreenTimeDayPoint> days;
  final int todaySeconds;
  final int totalSeconds;
  final int averageSeconds;
  final int peakSeconds;
  final List<AppScreenTimeEntry> topApps;

  const ScreenTimeReport({
    required this.hasPermission,
    required this.days,
    required this.todaySeconds,
    required this.totalSeconds,
    required this.averageSeconds,
    required this.peakSeconds,
    required this.topApps,
  });

  factory ScreenTimeReport.empty() {
    return const ScreenTimeReport(
      hasPermission: false,
      days: [],
      todaySeconds: 0,
      totalSeconds: 0,
      averageSeconds: 0,
      peakSeconds: 0,
      topApps: [],
    );
  }

  factory ScreenTimeReport.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return ScreenTimeReport.empty();
    }
    int nonNeg(String key) {
      final v = (map[key] as num?)?.toInt() ?? 0;
      return v < 0 ? 0 : v;
    }

    return ScreenTimeReport(
      hasPermission: map['hasPermission'] == true,
      days: (map['days'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(ScreenTimeDayPoint.fromMap)
          .toList(),
      todaySeconds: nonNeg('todaySeconds'),
      totalSeconds: nonNeg('totalSeconds'),
      averageSeconds: nonNeg('averageSeconds'),
      peakSeconds: nonNeg('peakSeconds'),
      topApps: (map['topApps'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(AppScreenTimeEntry.fromMap)
          .toList(),
    );
  }
}

class InstalledAppInfo {
  final String packageName;
  final String label;

  const InstalledAppInfo({required this.packageName, required this.label});

  factory InstalledAppInfo.fromMap(Map<dynamic, dynamic> map) {
    return InstalledAppInfo(
      packageName: (map['packageName'] as String?) ?? '',
      label: (map['label'] as String?) ?? '',
    );
  }
}

class AutoLockSchedule {
  final String id;
  final String label;
  final bool enabled;
  final int startHour;
  final int startMinute;
  final int durationMinutes;
  final List<int> daysOfWeek;
  final String mode;
  final bool emergencyOnly;
  final int nextTriggerAtMs;

  const AutoLockSchedule({
    required this.id,
    required this.label,
    required this.enabled,
    required this.startHour,
    required this.startMinute,
    required this.durationMinutes,
    required this.daysOfWeek,
    required this.mode,
    this.emergencyOnly = false,
    required this.nextTriggerAtMs,
  });

  factory AutoLockSchedule.fromMap(Map<dynamic, dynamic> map) {
    final rawDays = (map['daysOfWeek'] as List<dynamic>? ?? const [])
        .whereType<num>()
        .map((e) => e.toInt())
        .where((d) => d >= 1 && d <= 7)
        .toList();
    return AutoLockSchedule(
      id: (map['id'] as String?) ?? '',
      label: ((map['label'] as String?) ?? '').trim().isEmpty
          ? 'Focus Schedule'
          : (map['label'] as String).trim(),
      enabled: map['enabled'] == true,
      startHour: ((map['startHour'] as num?)?.toInt() ?? 22).clamp(0, 23),
      startMinute: ((map['startMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      durationMinutes:
          ((map['durationMinutes'] as num?)?.toInt() ?? 60).clamp(1, 1440),
      daysOfWeek: rawDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : rawDays,
      mode: (map['mode'] as String?) == 'apps' ? 'apps' : 'full_phone',
      emergencyOnly: map['emergencyOnly'] == true,
      nextTriggerAtMs: (map['nextTriggerAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class PomodoroInfo {
  final bool active;
  final String phase; // none | focus | break
  final int focusMinutes;
  final int breakMinutes;
  final int totalRounds;
  final int currentRound;
  final int phaseEndsAtMs;
  final int phaseRemainingSeconds;
  final int phaseDurationSeconds;

  const PomodoroInfo({
    required this.active,
    required this.phase,
    required this.focusMinutes,
    required this.breakMinutes,
    required this.totalRounds,
    required this.currentRound,
    required this.phaseEndsAtMs,
    required this.phaseRemainingSeconds,
    required this.phaseDurationSeconds,
  });

  const PomodoroInfo.inactive()
      : active = false,
        phase = 'none',
        focusMinutes = 25,
        breakMinutes = 5,
        totalRounds = 4,
        currentRound = 0,
        phaseEndsAtMs = 0,
        phaseRemainingSeconds = 0,
        phaseDurationSeconds = 0;

  bool get isFocus => active && phase == 'focus';
  bool get isBreak => active && phase == 'break';

  factory PomodoroInfo.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const PomodoroInfo.inactive();
    final active = map['active'] == true;
    final phase = (map['phase'] as String?) ?? 'none';
    return PomodoroInfo(
      active: active,
      phase: active ? phase : 'none',
      focusMinutes: ((map['focusMinutes'] as num?)?.toInt() ?? 25).clamp(1, 360),
      breakMinutes: ((map['breakMinutes'] as num?)?.toInt() ?? 5).clamp(1, 60),
      totalRounds: ((map['totalRounds'] as num?)?.toInt() ?? 4).clamp(1, 12),
      currentRound: ((map['currentRound'] as num?)?.toInt() ?? 0).clamp(0, 12),
      phaseEndsAtMs: (map['phaseEndsAtMs'] as num?)?.toInt() ?? 0,
      phaseRemainingSeconds:
          ((map['phaseRemainingSeconds'] as num?)?.toInt() ?? 0)
              .clamp(0, 99999999),
      phaseDurationSeconds:
          ((map['phaseDurationSeconds'] as num?)?.toInt() ?? 0)
              .clamp(0, 99999999),
    );
  }
}

class LockStateSnapshot {
  final bool isLocked;
  final String mode;
  final bool emergencyOnly;
  final int startedAtMs;
  final int endsAtMs;
  final int durationSeconds;
  final int remainingSeconds;
  final List<String> blockedPackages;
  final List<String> blockedNames;
  final List<String> allowedNotificationPackages;
  final List<String> allowedNotificationNames;
  final List<ReadOnlyNotificationItem> readOnlyNotifications;
  final int difficultyLevel;
  final BreakInfo breakInfo;
  final EmergencyInfo emergency;
  final List<SessionHistoryItem> history;
  final FocusStats stats;
  final List<AutoLockSchedule> schedules;
  final PomodoroInfo pomodoro;
  final bool screenPinningEnabled;
  final String themeMode;
  final int serverNowMs;

  const LockStateSnapshot({
    required this.isLocked,
    required this.mode,
    this.emergencyOnly = false,
    required this.startedAtMs,
    required this.endsAtMs,
    required this.durationSeconds,
    required this.remainingSeconds,
    required this.blockedPackages,
    required this.blockedNames,
    required this.allowedNotificationPackages,
    required this.allowedNotificationNames,
    required this.readOnlyNotifications,
    required this.difficultyLevel,
    required this.breakInfo,
    required this.emergency,
    required this.history,
    required this.stats,
    this.schedules = const [],
    this.pomodoro = const PomodoroInfo.inactive(),
    required this.screenPinningEnabled,
    required this.themeMode,
    required this.serverNowMs,
  });

  factory LockStateSnapshot.empty() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return LockStateSnapshot(
      isLocked: false,
      mode: 'full_phone',
      emergencyOnly: false,
      startedAtMs: 0,
      endsAtMs: 0,
      durationSeconds: 0,
      remainingSeconds: 0,
      blockedPackages: const [],
      blockedNames: const [],
      allowedNotificationPackages: const [],
      allowedNotificationNames: const [],
      readOnlyNotifications: const [],
      difficultyLevel: 0,
      breakInfo: BreakInfo.fromMap(null),
      emergency: EmergencyInfo.fromMap(null),
      history: const [],
      stats: FocusStats.fromMap(null),
      schedules: const [],
      pomodoro: const PomodoroInfo.inactive(),
      screenPinningEnabled: false,
      themeMode: 'dark',
      serverNowMs: now,
    );
  }

  factory LockStateSnapshot.fromMap(Map<dynamic, dynamic> map) {
    final settings = map['settings'] as Map<dynamic, dynamic>?;
    return LockStateSnapshot(
      isLocked: map['isLocked'] == true,
      mode: (map['mode'] as String?) ?? 'full_phone',
      emergencyOnly: map['emergencyOnly'] == true,
      startedAtMs: (map['startedAtMs'] as num?)?.toInt() ?? 0,
      endsAtMs: (map['endsAtMs'] as num?)?.toInt() ?? 0,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      remainingSeconds: (map['remainingSeconds'] as num?)?.toInt() ?? 0,
      blockedPackages: (map['blockedPackages'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      blockedNames: (map['blockedNames'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      allowedNotificationPackages:
          (map['allowedNotificationPackages'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      allowedNotificationNames:
          (map['allowedNotificationNames'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      readOnlyNotifications:
          (map['readOnlyNotifications'] as List<dynamic>? ?? const [])
              .whereType<Map<dynamic, dynamic>>()
              .map(ReadOnlyNotificationItem.fromMap)
              .toList(),
      difficultyLevel: (map['difficultyLevel'] as num?)?.toInt() ?? 0,
      breakInfo: BreakInfo.fromMap(map['break'] as Map<dynamic, dynamic>?),
      emergency: EmergencyInfo.fromMap(map['emergency'] as Map<dynamic, dynamic>?),
      history: (map['history'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(SessionHistoryItem.fromMap)
          .toList(),
      stats: FocusStats.fromMap(map['stats'] as Map<dynamic, dynamic>?),
      schedules: (map['schedules'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(AutoLockSchedule.fromMap)
          .toList(),
      pomodoro: PomodoroInfo.fromMap(map['pomodoro'] as Map<dynamic, dynamic>?),
      screenPinningEnabled: settings?['screenPinningEnabled'] == true,
      themeMode: (settings?['themeMode'] as String?) ?? 'dark',
      serverNowMs: (map['serverNowMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }
}

class ActionResult {
  final bool ok;
  final String? error;
  final int? waitRemainingSeconds;
  final int? remaining;
  final bool? roundExhausted;
  final bool? lockedOut;
  final int? cooldownSeconds;

  const ActionResult({
    required this.ok,
    this.error,
    this.waitRemainingSeconds,
    this.remaining,
    this.roundExhausted,
    this.lockedOut,
    this.cooldownSeconds,
  });
}

class LockController extends ChangeNotifier {
  static const MethodChannel _channel = MethodChannel('com.lockin.app/lock');

  LockStateSnapshot _state = LockStateSnapshot.empty();
  PermissionStatus _permissions = PermissionStatus.fromMap(null);
  List<InstalledAppInfo> _installedApps = const [];
  ScreenTimeReport _screenTime = ScreenTimeReport.empty();
  int _screenTimeDays = 7;
  bool _screenTimeLoading = false;
  bool _loading = true;
  bool _refreshing = false;
  int _durationMinutes = 60;
  bool _pomodoroEnabled = false;
  int _pomodoroFocusMinutes = 25;
  int _pomodoroBreakMinutes = 5;
  int _pomodoroTotalRounds = 4;
  final Set<String> _selectedPackages = {};
  final Set<String> _allowedNotificationPackages = {};
  bool _allowedDirty = false;
  DateTime _lastSyncedAt = DateTime.now();

  LockStateSnapshot get state => _state;
  PermissionStatus get permissions => _permissions;
  List<InstalledAppInfo> get installedApps => _installedApps;
  ScreenTimeReport get screenTime => _screenTime;
  int get screenTimeDays => _screenTimeDays;
  bool get screenTimeLoading => _screenTimeLoading;
  bool get loading => _loading;
  String get selectedMode => _selectedPackages.isNotEmpty ? 'apps' : 'full_phone';
  int get durationMinutes => _durationMinutes;
  bool get pomodoroEnabled => _pomodoroEnabled;
  int get pomodoroFocusMinutes => _pomodoroFocusMinutes;
  int get pomodoroBreakMinutes => _pomodoroBreakMinutes;
  int get pomodoroTotalRounds => _pomodoroTotalRounds;
  int get pomodoroTotalMinutes =>
      (_pomodoroFocusMinutes * _pomodoroTotalRounds) +
      (_pomodoroBreakMinutes *
          (_pomodoroTotalRounds > 1 ? _pomodoroTotalRounds - 1 : 0));
  Set<String> get selectedPackages => _selectedPackages;
  Set<String> get allowedNotificationPackages => _allowedNotificationPackages;

  int get elapsedSinceSyncSec =>
      DateTime.now().difference(_lastSyncedAt).inSeconds.clamp(0, 86400);

  int get liveRemainingSeconds {
    if (!_state.isLocked) return 0;
    return (_state.remainingSeconds - elapsedSinceSyncSec).clamp(0, 99999999);
  }

  int get livePomodoroBreakRemainingSeconds {
    if (!state.pomodoro.isBreak) return 0;
    return (state.pomodoro.phaseRemainingSeconds - elapsedSinceSyncSec)
        .clamp(0, 99999999);
  }

  int get liveWaitRemainingSeconds {
    if (!_state.isLocked || _state.breakInfo.waitRemainingSeconds <= 0) return 0;
    return (_state.breakInfo.waitRemainingSeconds - elapsedSinceSyncSec)
        .clamp(0, 99999999);
  }

  int get liveEarnCooldownSeconds {
    if (_state.emergency.earnCooldownRemainingSeconds <= 0) return 0;
    return (_state.emergency.earnCooldownRemainingSeconds - elapsedSinceSyncSec)
        .clamp(0, 99999999);
  }

  void setSelectedMode(String mode) {
    notifyListeners();
  }

  void setDurationMinutes(int minutes) {
    _durationMinutes = minutes.clamp(1, 7 * 24 * 60);
    notifyListeners();
  }

  void setPomodoroEnabled(bool enabled) {
    _pomodoroEnabled = enabled;
    notifyListeners();
  }

  void setPomodoroFocusMinutes(int minutes) {
    _pomodoroFocusMinutes = minutes.clamp(1, 360);
    notifyListeners();
  }

  void setPomodoroBreakMinutes(int minutes) {
    _pomodoroBreakMinutes = minutes.clamp(1, 60);
    notifyListeners();
  }

  void setPomodoroTotalRounds(int rounds) {
    _pomodoroTotalRounds = rounds.clamp(1, 12);
    notifyListeners();
  }

  void togglePackage(String packageName) {
    if (_selectedPackages.contains(packageName)) {
      _selectedPackages.remove(packageName);
    } else {
      _selectedPackages.add(packageName);
    }
    notifyListeners();
  }

  void selectAllPackages() {
    _selectedPackages.addAll(_installedApps.map((e) => e.packageName));
    notifyListeners();
  }

  void clearSelectedPackages() {
    _selectedPackages.clear();
    notifyListeners();
  }

  void toggleAllowedNotificationPackage(String packageName) {
    _allowedDirty = true;
    if (_allowedNotificationPackages.contains(packageName)) {
      _allowedNotificationPackages.remove(packageName);
    } else {
      _allowedNotificationPackages.add(packageName);
    }
    notifyListeners();
  }

  void selectAllAllowedNotificationPackages() {
    _allowedDirty = true;
    _allowedNotificationPackages.addAll(_installedApps.map((e) => e.packageName));
    notifyListeners();
  }

  void clearAllowedNotificationPackages() {
    _allowedDirty = true;
    _allowedNotificationPackages.clear();
    notifyListeners();
  }

  List<String> _resolveAllowedNotificationNames() {
    final nameByPkg = <String, String>{};
    for (var i = 0; i < _state.allowedNotificationPackages.length; i++) {
      if (i < _state.allowedNotificationNames.length) {
        nameByPkg[_state.allowedNotificationPackages[i]] =
            _state.allowedNotificationNames[i];
      }
    }
    for (final app in _installedApps) {
      nameByPkg[app.packageName] = app.label;
    }
    return _allowedNotificationPackages
        .map((pkg) => nameByPkg[pkg] ?? pkg)
        .toList();
  }

  Future<void> saveAllowedNotificationPackages() async {
    final packages = _allowedNotificationPackages.toList();
    final names = _resolveAllowedNotificationNames();
    _allowedDirty = false;
    try {
      await _channel.invokeMethod('setAllowedNotificationPackages', {
        'packages': packages,
        'names': names,
      });
      await refresh();
    } on MissingPluginException {
      // Safe no-op in widget tests
    }
  }

  void tick() {
    if (state.isLocked) {
      if (liveRemainingSeconds == 0) {
        refresh();
        return;
      }
      if (state.breakInfo.waitRemainingSeconds > 0 &&
          liveWaitRemainingSeconds == 0) {
        refresh();
        return;
      }
    }
    if (state.pomodoro.isBreak && livePomodoroBreakRemainingSeconds == 0) {
      refresh();
      return;
    }
    if (state.emergency.earnCooldownRemainingSeconds > 0 &&
        liveEarnCooldownSeconds == 0) {
      refresh();
      return;
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final stateMap = await _channel.invokeMapMethod<dynamic, dynamic>('getState');
      final permMap = await _channel.invokeMapMethod<dynamic, dynamic>('getPermissions');
      if (stateMap != null) {
        _state = LockStateSnapshot.fromMap(stateMap);
        _lastSyncedAt = DateTime.now();
        if (_state.blockedPackages.isNotEmpty && _selectedPackages.isEmpty) {
          _selectedPackages.addAll(_state.blockedPackages);
        }
        if (!_allowedDirty) {
          _allowedNotificationPackages
            ..clear()
            ..addAll(_state.allowedNotificationPackages);
        }
      }
      if (permMap != null) {
        _permissions = PermissionStatus.fromMap(permMap);
      }
      if (!_state.isLocked) {
        await loadScreenTime();
      }
    } on MissingPluginException {
      // Safe no-op in widget tests
    } finally {
      _refreshing = false;
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadScreenTime({int? days}) async {
    if (days != null) {
      _screenTimeDays = days.clamp(7, 30);
    }
    _screenTimeLoading = true;
    try {
      final map = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getScreenTime',
        {'days': _screenTimeDays},
      );
      if (map != null) {
        _screenTime = ScreenTimeReport.fromMap(map);
      }
    } on MissingPluginException {
      // Safe no-op in widget tests
    } finally {
      _screenTimeLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadInstalledApps() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('getInstalledApps');
      if (raw != null) {
        _installedApps = raw
            .whereType<Map<dynamic, dynamic>>()
            .map(InstalledAppInfo.fromMap)
            .toList();
        notifyListeners();
      }
    } on MissingPluginException {
      // Safe no-op in widget tests
    }
  }

  Future<ActionResult> startLock() async {
    final blockedNames = _installedApps
        .where((a) => _selectedPackages.contains(a.packageName))
        .map((a) => a.label)
        .toList();

    try {
      final effectiveMode =
          _selectedPackages.isNotEmpty ? 'apps' : 'full_phone';
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('startLock', {
        'mode': effectiveMode,
        'durationMinutes': _durationMinutes,
        'blockedPackages': _selectedPackages.toList(),
        'blockedNames': blockedNames,
        'allowedNotificationPackages': _allowedNotificationPackages.toList(),
        'allowedNotificationNames': _resolveAllowedNotificationNames(),
        'pomodoroEnabled': _pomodoroEnabled,
        'pomodoroFocusMinutes': _pomodoroFocusMinutes,
        'pomodoroBreakMinutes': _pomodoroBreakMinutes,
        'pomodoroTotalRounds': _pomodoroTotalRounds,
      });
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Native lock unavailable in test');
    }
  }

  Future<ActionResult> skipPomodoroBreak() async {
    try {
      final res =
          await _channel.invokeMapMethod<dynamic, dynamic>('skipPomodoroBreak');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> stopPomodoroSession() async {
    try {
      final res =
          await _channel.invokeMapMethod<dynamic, dynamic>('stopPomodoroSession');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> recordBreakFail() async {
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('recordBreakFail');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
        roundExhausted: res?['roundExhausted'] == true,
        lockedOut: res?['lockedOut'] == true,
        waitRemainingSeconds: (res?['waitRemainingSeconds'] as num?)?.toInt(),
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> completeBreakLock() async {
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('completeBreakLock');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> useEmergencyOpen() async {
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('useEmergencyOpen');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
        remaining: (res?['remaining'] as num?)?.toInt(),
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> awardEmergencyOpen() async {
    if (_state.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Master Challenge is only available while unlocked',
      );
    }
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('awardEmergencyOpen');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
        remaining: (res?['remaining'] as num?)?.toInt(),
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> recordEarnChallengeFailed() async {
    if (_state.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Master Challenge is only available while unlocked',
      );
    }
    try {
      final res = await _channel
          .invokeMapMethod<dynamic, dynamic>('recordEarnChallengeFailed');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
        cooldownSeconds: (res?['cooldownSeconds'] as num?)?.toInt(),
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> saveSchedule({
    String? id,
    required String label,
    required bool enabled,
    required int startHour,
    required int startMinute,
    required int durationMinutes,
    required List<int> daysOfWeek,
    required String mode,
    bool emergencyOnly = false,
  }) async {
    if (_state.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Schedules cannot be changed while locked',
      );
    }
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('saveSchedule', {
        'id': id,
        'label': label.trim(),
        'enabled': enabled,
        'startHour': startHour.clamp(0, 23),
        'startMinute': startMinute.clamp(0, 59),
        'durationMinutes': durationMinutes.clamp(1, 1440),
        'daysOfWeek': daysOfWeek,
        'mode': mode == 'apps' ? 'apps' : 'full_phone',
        'emergencyOnly': emergencyOnly,
      });
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> toggleSchedule(String id, bool enabled) async {
    if (_state.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Schedules cannot be changed while locked',
      );
    }
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('toggleSchedule', {
        'id': id,
        'enabled': enabled,
      });
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<ActionResult> deleteSchedule(String id) async {
    if (_state.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Schedules cannot be changed while locked',
      );
    }
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('deleteSchedule', {
        'id': id,
      });
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<void> setScreenPinningEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod('setScreenPinningEnabled', {'enabled': enabled});
      await refresh();
    } on MissingPluginException {
      // no-op
    }
  }

  Future<void> setThemeMode(String mode) async {
    try {
      await _channel.invokeMethod('setThemeMode', {'mode': mode});
      await refresh();
    } on MissingPluginException {
      // no-op
    }
  }

  Future<void> openNotificationAccessSettings() async {
    await _invokeSafe('openNotificationAccessSettings');
  }

  Future<void> requestNotificationPermission() async {
    await _invokeSafe('requestNotificationPermission');
  }

  Future<void> requestOverlayPermission() async {
    await _invokeSafe('requestOverlayPermission');
  }

  Future<void> openAccessibilitySettings() async {
    await _invokeSafe('openAccessibilitySettings');
  }

  Future<void> openAppInfoSettings() async {
    await _invokeSafe('openAppInfoSettings');
  }

  Future<void> openUsageAccessSettings() async {
    await _invokeSafe('openUsageAccessSettings');
  }

  Future<void> requestDeviceAdmin() async {
    await _invokeSafe('requestDeviceAdmin');
  }

  Future<ActionResult> removeDeviceAdmin() async {
    try {
      final res =
          await _channel.invokeMapMethod<dynamic, dynamic>('removeDeviceAdmin');
      await refresh();
      return ActionResult(
        ok: res?['ok'] == true,
        error: res?['error'] as String?,
      );
    } on MissingPluginException {
      return const ActionResult(ok: false, error: 'Unavailable');
    }
  }

  Future<void> requestBatteryOptimizationExemption() async {
    await _invokeSafe('requestBatteryOptimizationExemption');
  }

  Future<void> startScreenPinning() async {
    await _invokeSafe('startScreenPinning');
  }

  Future<void> stopScreenPinning() async {
    await _invokeSafe('stopScreenPinning');
  }

  Future<void> openEmergencyDialer() async {
    await _invokeSafe('openEmergencyDialer');
  }

  Future<void> _invokeSafe(String method) async {
    try {
      await _channel.invokeMethod(method);
    } on MissingPluginException {
      // no-op
    }
  }
}
