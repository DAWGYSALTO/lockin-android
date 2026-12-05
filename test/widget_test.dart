import 'dart:math' as math;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_android/logic/earn_seal_accessible_engine.dart';
import 'package:lockin_android/logic/earn_seal_math_engine.dart';
import 'package:lockin_android/logic/rotating_lock_engine.dart';
import 'package:lockin_android/main.dart';
import 'package:lockin_android/services/lock_channel.dart';
import 'package:lockin_android/sheets/schedules_sheet.dart';
import 'package:lockin_android/widgets/rotating_lock_game.dart';
import 'package:lockin_android/widgets/screen_time_chart.dart';

class _TestLockController extends LockController {
  LockStateSnapshot _customState;
  final PermissionStatus _customPermissions;
  ScreenTimeReport _customScreenTime;
  int _customScreenTimeDays = 7;
  final ScreenTimeReport Function(int days)? screenTimeBuilder;
  final List<int> loadScreenTimeCalls = [];
  bool openUsageAccessSettingsCalled = false;
  bool recordBreakFailCalled = false;
  bool exhaustOnNextBreakFail = false;
  bool completeBreakLockCalled = false;
  bool useEmergencyOpenCalled = false;
  bool awardEmergencyOpenCalled = false;
  bool recordEarnFailedCalled = false;
  bool skipPomodoroBreakCalled = false;
  bool stopPomodoroSessionCalled = false;

  _TestLockController(
    this._customState, {
    PermissionStatus? permissions,
    ScreenTimeReport? screenTime,
    this.screenTimeBuilder,
  })  : _customPermissions = permissions ?? PermissionStatus.fromMap(null),
        _customScreenTime = screenTime ?? ScreenTimeReport.empty();

  @override
  LockStateSnapshot get state => _customState;

  @override
  PermissionStatus get permissions => _customPermissions;

  @override
  ScreenTimeReport get screenTime => _customScreenTime;

  @override
  int get screenTimeDays => _customScreenTimeDays;

  @override
  Future<void> loadScreenTime({int? days}) async {
    if (days != null) {
      _customScreenTimeDays = days;
    }
    loadScreenTimeCalls.add(_customScreenTimeDays);
    if (screenTimeBuilder != null) {
      _customScreenTime = screenTimeBuilder!(_customScreenTimeDays);
      await Future<void>.value();
      notifyListeners();
    }
  }

  @override
  Future<void> openUsageAccessSettings() async {
    openUsageAccessSettingsCalled = true;
  }

  @override
  Future<void> refresh() async {}

  @override
  int get liveRemainingSeconds =>
      _customState.isLocked ? _customState.remainingSeconds : 0;

  @override
  int get liveWaitRemainingSeconds =>
      _customState.isLocked ? _customState.breakInfo.waitRemainingSeconds : 0;

  @override
  int get liveEarnCooldownSeconds =>
      _customState.emergency.earnCooldownRemainingSeconds;

  void setLocked(
    bool locked, {
    bool emergencyOnly = false,
    List<ReadOnlyNotificationItem> notifications = const [],
    BreakInfo? breakInfo,
    EmergencyInfo? emergency,
    List<AutoLockSchedule>? schedules,
    PomodoroInfo? pomodoro,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _customState = LockStateSnapshot(
      isLocked: locked,
      mode: 'full_phone',
      emergencyOnly: emergencyOnly,
      startedAtMs: now - 60000,
      endsAtMs: now + 900000,
      durationSeconds: 960,
      remainingSeconds: 900,
      blockedPackages: const [],
      blockedNames: const [],
      allowedNotificationPackages: const [],
      allowedNotificationNames: const [],
      readOnlyNotifications: notifications,
      difficultyLevel: _customState.difficultyLevel,
      breakInfo: breakInfo ?? _customState.breakInfo,
      emergency: emergency ?? _customState.emergency,
      history: const [],
      stats: FocusStats.fromMap(null),
      schedules: schedules ?? _customState.schedules,
      pomodoro: pomodoro ?? _customState.pomodoro,
      screenPinningEnabled: true,
      themeMode: 'dark',
      serverNowMs: now,
    );
    notifyListeners();
  }

  @override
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
    if (_customState.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Schedules cannot be changed while locked',
      );
    }
    final list = List<AutoLockSchedule>.from(_customState.schedules);
    final newId = id ?? 'sched_${list.length + 1}';
    final item = AutoLockSchedule(
      id: newId,
      label: label.trim().isEmpty ? 'Focus Schedule' : label.trim(),
      enabled: enabled,
      startHour: startHour,
      startMinute: startMinute,
      durationMinutes: durationMinutes,
      daysOfWeek: daysOfWeek,
      mode: mode,
      emergencyOnly: emergencyOnly,
      nextTriggerAtMs: enabled ? DateTime.now().millisecondsSinceEpoch + 3600000 : 0,
    );
    final idx = list.indexWhere((s) => s.id == newId);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    setLocked(false, schedules: list);
    return const ActionResult(ok: true);
  }

  @override
  Future<ActionResult> toggleSchedule(String id, bool enabled) async {
    if (_customState.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Schedules cannot be changed while locked',
      );
    }
    final list = _customState.schedules
        .map((s) => s.id == id
            ? AutoLockSchedule(
                id: s.id,
                label: s.label,
                enabled: enabled,
                startHour: s.startHour,
                startMinute: s.startMinute,
                durationMinutes: s.durationMinutes,
                daysOfWeek: s.daysOfWeek,
                mode: s.mode,
                emergencyOnly: s.emergencyOnly,
                nextTriggerAtMs: enabled ? 123456 : 0,
              )
            : s)
        .toList();
    setLocked(false, schedules: list);
    return const ActionResult(ok: true);
  }

  @override
  Future<ActionResult> deleteSchedule(String id) async {
    if (_customState.isLocked) {
      return const ActionResult(
        ok: false,
        error: 'Schedules cannot be changed while locked',
      );
    }
    final list = _customState.schedules.where((s) => s.id != id).toList();
    setLocked(false, schedules: list);
    return const ActionResult(ok: true);
  }

  @override
  Future<ActionResult> recordBreakFail() async {
    recordBreakFailCalled = true;
    if (exhaustOnNextBreakFail) {
      final nextRound = _customState.breakInfo.round + 1;
      final cooldown =
          breakCooldownSecondsForFailedTry(_customState.breakInfo.round);
      final lockedOut = cooldown == null;
      setLocked(
        true,
        notifications: _customState.readOnlyNotifications,
        breakInfo: BreakInfo(
          round: lockedOut ? _customState.breakInfo.round : nextRound,
          maxRounds: 4,
          roundMaxFails: lockedOut ? 0 : 10,
          failsRemaining: lockedOut ? 0 : 10,
          waitRemainingSeconds: cooldown ?? 0,
          lockedOut: lockedOut,
          attempts: _customState.breakInfo.attempts + 1,
          difficultyLevel: _customState.difficultyLevel,
        ),
      );
      return ActionResult(
        ok: true,
        roundExhausted: true,
        lockedOut: lockedOut,
        waitRemainingSeconds: cooldown ?? 0,
      );
    }
    return const ActionResult(ok: true, roundExhausted: false, lockedOut: false);
  }

  @override
  Future<ActionResult> completeBreakLock() async {
    completeBreakLockCalled = true;
    setLocked(false);
    return const ActionResult(ok: true);
  }

  @override
  Future<ActionResult> useEmergencyOpen() async {
    useEmergencyOpenCalled = true;
    setLocked(false);
    return const ActionResult(ok: true, remaining: 4);
  }

  @override
  Future<ActionResult> awardEmergencyOpen() async {
    awardEmergencyOpenCalled = true;
    return const ActionResult(ok: true, remaining: 6);
  }

  @override
  Future<ActionResult> recordEarnChallengeFailed() async {
    recordEarnFailedCalled = true;
    return const ActionResult(ok: true, cooldownSeconds: 120);
  }

  @override
  Future<ActionResult> skipPomodoroBreak() async {
    skipPomodoroBreakCalled = true;
    final nextRound = (_customState.pomodoro.currentRound + 1)
        .clamp(1, _customState.pomodoro.totalRounds);
    final now = DateTime.now().millisecondsSinceEpoch;
    final focusSec = _customState.pomodoro.focusMinutes * 60;
    setLocked(
      true,
      pomodoro: PomodoroInfo(
        active: true,
        phase: 'focus',
        focusMinutes: _customState.pomodoro.focusMinutes,
        breakMinutes: _customState.pomodoro.breakMinutes,
        totalRounds: _customState.pomodoro.totalRounds,
        currentRound: nextRound,
        phaseEndsAtMs: now + focusSec * 1000,
        phaseRemainingSeconds: focusSec,
        phaseDurationSeconds: focusSec,
      ),
    );
    return const ActionResult(ok: true);
  }

  @override
  Future<ActionResult> stopPomodoroSession() async {
    stopPomodoroSessionCalled = true;
    setLocked(false, pomodoro: const PomodoroInfo.inactive());
    return const ActionResult(ok: true);
  }
}

int _evalMathExpr(String expr) {
  if (expr.contains('×')) {
    final mulParts = expr.split('×');
    final left = int.parse(mulParts[0].trim());
    final rest = mulParts[1].trim();
    if (rest.contains('+')) {
      final addParts = rest.split('+');
      return left * int.parse(addParts[0].trim()) + int.parse(addParts[1].trim());
    }
    final subParts = rest.split('-');
    return left * int.parse(subParts[0].trim()) - int.parse(subParts[1].trim());
  }
  if (expr.contains('+')) {
    final parts = expr.split('+');
    return int.parse(parts[0].trim()) + int.parse(parts[1].trim());
  }
  final parts = expr.split('-');
  return int.parse(parts[0].trim()) - int.parse(parts[1].trim());
}

void main() {
  group('RotatingLockEngine v3 Chameleon Cipher tests', () {
    test('computeTimeBasedTargetAngle uses time, handles second==0, stays in [85°, 255°] ahead', () {
      final tZeroSec = DateTime(2026, 11, 25, 14, 30, 0, 250);
      final tOtherSec = DateTime(2026, 11, 25, 14, 30, 17, 250);
      final tDiffHour = DateTime(2026, 11, 25, 9, 30, 17, 250);

      final aZero = computeTimeBasedTargetAngle(
        now: tZeroSec,
        currentPickAngleRad: 1.0,
        direction: 1,
        stepIndex: 0,
      );
      final aOther = computeTimeBasedTargetAngle(
        now: tOtherSec,
        currentPickAngleRad: 1.0,
        direction: 1,
        stepIndex: 0,
      );
      final aHour = computeTimeBasedTargetAngle(
        now: tDiffHour,
        currentPickAngleRad: 1.0,
        direction: 1,
        stepIndex: 0,
      );

      expect(aZero.isFinite, isTrue);
      expect(aZero, inInclusiveRange(0.0, 2 * math.pi));
      expect(aOther, isNot(equals(aZero)));
      expect(aHour, isNot(equals(aOther)));

      for (final dir in [1, -1]) {
        for (var step = 0; step < 30; step++) {
          final pick = (step * 0.43) % (2 * math.pi);
          final target = computeTimeBasedTargetAngle(
            now: DateTime(
              2026,
              11,
              25,
              step % 24,
              (step * 7) % 60,
              step % 60,
              (step * 131) % 1000,
            ),
            currentPickAngleRad: pick,
            direction: dir,
            stepIndex: step,
          );
          expect(target >= 0 && target < 2 * math.pi, isTrue);
          final aheadDeg =
              normalizeAngleRad((target - pick) * dir) * 180.0 / math.pi;
          expect(aheadDeg, greaterThanOrEqualTo(84.99));
          expect(aheadDeg, lessThanOrEqualTo(255.01));
        }
      }
    });

    test('always spawns 3 non-overlapping colored arcs (>= 62 deg), 1 target, rule never repeats', () {
      final engine = RotatingLockEngine(
        profile: LockDifficultyProfile.breakLock(0),
        initialTime: DateTime(2026, 11, 25, 10, 15, 20, 100),
      );

      CipherRuleKind? prevRule;
      final seenRules = <CipherRuleKind>{};
      final seenPhysics = <SpinPhysicsMode>{};

      for (var step = 0; step < 40; step++) {
        expect(engine.slots.length, 3);
        expect(
          engine.slots.map((s) => s.color).toSet(),
          equals({LockSlotColor.amber, LockSlotColor.cyan, LockSlotColor.rose}),
        );
        expect(engine.slots.where((s) => s.isTarget).length, 1);

        for (final s in engine.slots) {
          expect(s.numberValue, inInclusiveRange(10, 99));
        }

        // Pairwise spacing >= 62 deg
        for (var i = 0; i < 3; i++) {
          for (var j = i + 1; j < 3; j++) {
            final deg = shortestAngleDistanceRad(
                  engine.slots[i].angleRad,
                  engine.slots[j].angleRad,
                ) *
                180.0 /
                math.pi;
            expect(deg, greaterThanOrEqualTo(62.0));
          }
        }

        // Target ahead in [85, 255]
        final aheadDeg = normalizeAngleRad(
              (engine.targetSlot.angleRad - engine.pickAngleRad) *
                  engine.direction,
            ) *
            180.0 /
            math.pi;
        expect(aheadDeg, greaterThanOrEqualTo(84.99));
        expect(aheadDeg, lessThanOrEqualTo(255.01));

        // Rule never repeats consecutively
        if (prevRule != null) {
          expect(engine.ruleKind, isNot(equals(prevRule)));
        }
        prevRule = engine.ruleKind;
        seenRules.add(engine.ruleKind);
        seenPhysics.add(engine.physicsMode);

        // Validate current rule invariants
        final target = engine.targetSlot;
        final decoys = engine.slots.where((s) => !s.isTarget).toList();
        switch (engine.ruleKind) {
          case CipherRuleKind.stroopInk:
            expect(engine.ruleHeader, 'TAP INK COLOR');
            expect(engine.promptInkColor, target.color);
            expect(engine.promptText, isNot(equals(target.color.label)));
          case CipherRuleKind.stroopWord:
            expect(engine.ruleHeader, 'TAP WORD MEANING');
            expect(engine.promptText, target.color.label);
            expect(engine.promptInkColor, isNot(equals(target.color)));
          case CipherRuleKind.mentalMath:
            expect(engine.ruleHeader, 'SOLVE & TAP');
            expect(_evalMathExpr(engine.promptText), target.numberValue);
            for (final d in decoys) {
              expect(d.numberValue, isNot(equals(target.numberValue)));
            }
          case CipherRuleKind.logicFilter:
            expect(engine.ruleHeader, 'LOGIC FILTER');
            if (engine.promptText == 'TAP LARGEST') {
              expect(target.numberValue, greaterThan(decoys[0].numberValue));
              expect(target.numberValue, greaterThan(decoys[1].numberValue));
            } else if (engine.promptText == 'TAP SMALLEST') {
              expect(target.numberValue, lessThan(decoys[0].numberValue));
              expect(target.numberValue, lessThan(decoys[1].numberValue));
            } else if (engine.promptText == 'TAP ONLY ODD') {
              expect(target.numberValue.isOdd, isTrue);
              expect(decoys[0].numberValue.isEven, isTrue);
              expect(decoys[1].numberValue.isEven, isTrue);
            } else if (engine.promptText == 'TAP ONLY EVEN') {
              expect(target.numberValue.isEven, isTrue);
              expect(decoys[0].numberValue.isOdd, isTrue);
              expect(decoys[1].numberValue.isOdd, isTrue);
            } else {
              expect(engine.promptText, startsWith('NOT '));
              expect(
                engine.promptText,
                isNot(contains(target.color.label)),
              );
              expect(engine.promptText, contains(decoys[0].color.label));
              expect(engine.promptText, contains(decoys[1].color.label));
            }
        }

        // Advance with a hit (reset to a fresh engine after winning 15 in a row)
        engine.pickAngleRad = engine.targetAngleRad;
        final res = engine.tap(
          DateTime(2026, 11, 25, 10, (15 + step) % 60, (20 + step * 3) % 60,
              (100 + step * 97) % 1000),
        );
        if (res == LockTapResult.won) {
          // Verify all 4 rules & physics continue cleanly on a new game
          break;
        }
      }

      // Run another 14 hits from a fresh engine with different initial time to cover all rules
      final engine2 = RotatingLockEngine(
        profile: LockDifficultyProfile.breakLock(2),
        initialTime: DateTime(2026, 11, 25, 21, 47, 13, 333),
      );
      for (var step = 0; step < 14; step++) {
        seenRules.add(engine2.ruleKind);
        seenPhysics.add(engine2.physicsMode);
        engine2.pickAngleRad = engine2.targetAngleRad;
        engine2.tap(
          DateTime(2026, 11, 25, 21, (47 + step) % 60, (13 + step * 5) % 60,
              (333 + step * 111) % 1000),
        );
      }

      expect(seenRules.length, 4);
      expect(seenPhysics.length, greaterThanOrEqualTo(3));
    });

    test('hit increments streak, reverses direction, increases base speed, and wins at 15', () {
      final profile = LockDifficultyProfile.breakLock(0);
      expect(profile.maxFails, 10);
      final engine = RotatingLockEngine(
        profile: profile,
        initialTime: DateTime(2026, 11, 25, 10, 15, 20, 100),
      );

      expect(engine.streak, 0);
      final initialBaseSpeed = engine.baseStepSpeedRadPerSec;
      final initialDir = engine.direction;

      for (var i = 0; i < 14; i++) {
        engine.pickAngleRad = engine.targetAngleRad;
        final res = engine.tap(DateTime(2026, 11, 25, 10, 15, 21 + i, 200));
        expect(res, LockTapResult.hit);
        expect(engine.streak, i + 1);
        expect(engine.direction, i.isEven ? -initialDir : initialDir);
        expect(engine.baseStepSpeedRadPerSec, greaterThan(initialBaseSpeed));
      }

      engine.pickAngleRad = engine.targetAngleRad;
      final winRes = engine.tap(DateTime(2026, 11, 25, 10, 15, 40, 300));
      expect(winRes, LockTapResult.won);
      expect(engine.streak, 15);
    });

    test('earnSeal requires 20 hits', () {
      final engine = RotatingLockEngine(
        profile: LockDifficultyProfile.earnSeal(),
        initialTime: DateTime(2026, 11, 25, 12, 0, 5, 50),
      );

      for (var i = 0; i < 19; i++) {
        engine.pickAngleRad = engine.targetAngleRad;
        expect(
          engine.tap(DateTime(2026, 11, 25, 12, 0, 6 + i, 50)),
          LockTapResult.hit,
        );
      }

      engine.pickAngleRad = engine.targetAngleRad;
      expect(
        engine.tap(DateTime(2026, 11, 25, 12, 0, 30, 50)),
        LockTapResult.won,
      );
      expect(engine.streak, 20);
    });

    test('decoyMiss triggers on decoy arc, miss on empty track, and 360 full turn resets streak', () {
      final engine = RotatingLockEngine(
        profile: LockDifficultyProfile.breakLock(1),
        initialTime: DateTime(2026, 11, 25, 8, 12, 33, 400),
      );

      engine.pickAngleRad = engine.targetAngleRad;
      expect(
        engine.tap(DateTime(2026, 11, 25, 8, 12, 34, 400)),
        LockTapResult.hit,
      );
      expect(engine.streak, 1);

      // Tap a decoy slot -> decoyMiss and streak reset
      final decoy = engine.slots.firstWhere((s) => !s.isTarget);
      engine.pickAngleRad = decoy.angleRad;
      expect(
        engine.tap(DateTime(2026, 11, 25, 8, 12, 35, 400)),
        LockTapResult.decoyMiss,
      );
      expect(engine.streak, 0);

      // Build streak to 2, then miss empty track
      engine.pickAngleRad = engine.targetAngleRad;
      engine.tap(DateTime(2026, 11, 25, 8, 12, 36, 400));
      engine.pickAngleRad = engine.targetAngleRad;
      engine.tap(DateTime(2026, 11, 25, 8, 12, 37, 400));
      expect(engine.streak, 2);

      // Find an angle at least 35 deg away from all 3 slots
      double emptyAngle = 0.0;
      for (var deg = 0; deg < 360; deg += 5) {
        final cand = deg * math.pi / 180.0;
        final nearAny = engine.slots.any(
          (s) => shortestAngleDistanceRad(cand, s.angleRad) < 0.6,
        );
        if (!nearAny) {
          emptyAngle = cand;
          break;
        }
      }
      engine.pickAngleRad = emptyAngle;
      expect(
        engine.tap(DateTime(2026, 11, 25, 8, 12, 38, 400)),
        LockTapResult.miss,
      );
      expect(engine.streak, 0);

      // Build streak and let full 360 rotation expire
      engine.pickAngleRad = engine.targetAngleRad;
      engine.tap(DateTime(2026, 11, 25, 8, 12, 39, 400));
      expect(engine.streak, 1);

      LockTickResult tickRes = LockTickResult.running;
      for (var t = 0; t < 200; t++) {
        tickRes = engine.advance(
          0.04,
          DateTime(2026, 11, 25, 8, 12, 40, 400),
        );
        if (tickRes == LockTickResult.fullRotationFail) break;
      }
      expect(tickRes, LockTickResult.fullRotationFail);
      expect(engine.streak, 0);
    });

    test('ghost visibility stays 1.0 until 1.15s then fades to 0.08', () {
      final engine = RotatingLockEngine(
        profile: LockDifficultyProfile.breakLock(0),
        initialTime: DateTime(2026, 11, 25, 11, 10, 15, 120),
      );
      expect(engine.isGhostStep, isFalse);
      expect(engine.slotVisibility, 1.0);

      // Advance to streak == 6 (Ghost activates on Break Lock at streak >= 6)
      for (var i = 0; i < 6; i++) {
        engine.pickAngleRad = engine.targetAngleRad;
        engine.tap(DateTime(2026, 11, 25, 11, 10, 16 + i, 120 + i * 37));
      }
      expect(engine.streak, 6);
      expect(engine.isGhostStep, isTrue);
      expect(engine.slotVisibility, 1.0);

      engine.advance(1.10, DateTime(2026, 11, 25, 11, 10, 23, 0));
      expect(engine.slotVisibility, 1.0);

      engine.advance(0.20, DateTime(2026, 11, 25, 11, 10, 23, 200));
      expect(engine.slotVisibility, lessThan(1.0));
      expect(engine.slotVisibility, greaterThan(0.08));

      engine.advance(0.25, DateTime(2026, 11, 25, 11, 10, 23, 450));
      expect(engine.slotVisibility, closeTo(0.08, 0.001));
    });

    test('difficulty scaling and 4-try 10-fail 5/10/20m cooldown schedule', () {
      final lvl0 = LockDifficultyProfile.breakLock(0);
      final lvl3 = LockDifficultyProfile.breakLock(3);
      final lvl5 = LockDifficultyProfile.breakLock(5);
      final seal = LockDifficultyProfile.earnSeal();

      expect(lvl0.baseSpeedRadPerSec, closeTo(2.05, 0.001));
      expect(lvl0.slotArcDegrees, equals(24.0));
      expect(lvl3.baseSpeedRadPerSec, greaterThan(lvl0.baseSpeedRadPerSec));
      expect(lvl5.baseSpeedRadPerSec, greaterThan(lvl3.baseSpeedRadPerSec));
      expect(lvl3.slotArcDegrees, lessThan(lvl0.slotArcDegrees));
      expect(lvl5.slotArcDegrees, equals(14.0));

      expect(seal.keysRequired, 20);
      expect(seal.baseSpeedRadPerSec, closeTo(2.65, 0.001));
      expect(seal.slotArcDegrees, equals(16.0));

      expect(maxBreakTries, 4);
      expect(failsPerBreakTry, 10);
      expect(breakCooldownSecondsForFailedTry(1), 300);
      expect(breakCooldownSecondsForFailedTry(2), 600);
      expect(breakCooldownSecondsForFailedTry(3), 1200);
      expect(breakCooldownSecondsForFailedTry(4), isNull);
    });
  });

  group('EarnSealMathEngine intermediate math tests', () {
    test('covers all 5 categories across 6 problems and never repeats back-to-back', () {
      for (var seed = 0; seed < 12; seed++) {
        final engine = EarnSealMathEngine(random: math.Random(seed));
        final seenCategories = <IntermediateMathCategory>{};
        IntermediateMathCategory? prevCategory;

        for (var i = 0; i < earnMathProblemsRequired; i++) {
          final problem = engine.currentProblem;
          expect(problem.categoryLabel.isNotEmpty, isTrue);
          expect(problem.instruction.isNotEmpty, isTrue);
          expect(problem.expression.isNotEmpty, isTrue);
          expect(problem.answer, isA<int>());
          if (prevCategory != null) {
            expect(problem.category, isNot(equals(prevCategory)));
          }
          prevCategory = problem.category;
          seenCategories.add(problem.category);

          final outcome = engine.submitAnswer(problem.answer);
          final expectedSec = switch (problem.category) {
            IntermediateMathCategory.algebra => 25,
            IntermediateMathCategory.rootsSequences => 35,
            _ => 30,
          };
          expect(problem.timeLimitSeconds, expectedSec);
          expect(engine.currentProblemTimeLimitSeconds, isPositive);
          expect(
            outcome,
            i == earnMathProblemsRequired - 1
                ? MathSubmitOutcome.won
                : MathSubmitOutcome.correct,
          );
        }

        expect(seenCategories.length, IntermediateMathCategory.values.length);
        expect(engine.solvedCount, earnMathProblemsRequired);
        expect(engine.mistakesUsed, 0);
      }
    });

    test('wrong answer keeps solvedCount, loads fresh problem, and 3rd wrong returns failed', () {
      final engine = EarnSealMathEngine(random: math.Random(42));

      // Solve 2 problems first
      expect(engine.submitAnswer(engine.currentProblem.answer),
          MathSubmitOutcome.correct);
      expect(engine.submitAnswer(engine.currentProblem.answer),
          MathSubmitOutcome.correct);
      expect(engine.solvedCount, 2);
      expect(engine.mistakesUsed, 0);

      // 1st wrong answer keeps solvedCount == 2 and generates a new problem
      final beforeFirstWrong = engine.currentProblem;
      expect(
        engine.submitAnswer(beforeFirstWrong.answer + 1),
        MathSubmitOutcome.wrong,
      );
      expect(engine.solvedCount, 2);
      expect(engine.mistakesUsed, 1);
      expect(engine.mistakesRemaining, 2);
      expect(engine.currentProblem.category,
          isNot(equals(beforeFirstWrong.category)));

      // 2nd wrong answer keeps solvedCount == 2
      final beforeSecondWrong = engine.currentProblem;
      expect(
        engine.submitAnswer(beforeSecondWrong.answer - 3),
        MathSubmitOutcome.wrong,
      );
      expect(engine.solvedCount, 2);
      expect(engine.mistakesUsed, 2);
      expect(engine.mistakesRemaining, 1);

      // 3rd wrong answer returns failed
      expect(
        engine.submitAnswer(engine.currentProblem.answer + 9),
        MathSubmitOutcome.failed,
      );
      expect(engine.solvedCount, 2);
      expect(engine.mistakesUsed, earnMathMaxMistakes);
      expect(engine.mistakesRemaining, 0);
    });

    test('parseAnswer trims whitespace and rejects non-integers', () {
      final engine = EarnSealMathEngine(random: math.Random(7));
      expect(engine.parseAnswer('  42  '), 42);
      expect(engine.parseAnswer(' -19 '), -19);
      expect(engine.parseAnswer(''), isNull);
      expect(engine.parseAnswer('   '), isNull);
      expect(engine.parseAnswer('12.5'), isNull);
      expect(engine.parseAnswer('abc'), isNull);
    });

    test('expireCurrentProblem consumes try, loads new problem, and fails on 3rd timeout', () {
      final engine = EarnSealMathEngine(random: math.Random(19));

      // Solve 1 first so solvedCount stays intact across timeouts.
      expect(
        engine.submitAnswer(engine.currentProblem.answer),
        MathSubmitOutcome.correct,
      );
      expect(engine.solvedCount, 1);

      final p1 = engine.currentProblem;
      expect(engine.expireCurrentProblem(), MathSubmitOutcome.timedOut);
      expect(engine.solvedCount, 1);
      expect(engine.mistakesUsed, 1);
      expect(engine.mistakesRemaining, 2);
      expect(engine.currentProblem.category, isNot(equals(p1.category)));

      expect(engine.expireCurrentProblem(), MathSubmitOutcome.timedOut);
      expect(engine.mistakesUsed, 2);
      expect(engine.mistakesRemaining, 1);

      expect(engine.expireCurrentProblem(), MathSubmitOutcome.failed);
      expect(engine.mistakesUsed, earnMathMaxMistakes);
      expect(engine.mistakesRemaining, 0);
    });
  });

  group('EarnSealAccessibleEngine pattern & disability-inclusive logic tests', () {
    AccessibleSubmitOutcome solveCurrentPuzzle(
      EarnSealAccessibleEngine engine,
    ) {
      final puzzle = engine.currentPuzzle;
      switch (puzzle.category) {
        case AccessibleChallengeCategory.matrixLogic:
          final matrix = puzzle.matrix!;
          expect(matrix.grid.length, 9);
          expect(matrix.grid[8], isNull);
          expect(matrix.options.toSet().length, 4);
          expect(
            matrix.correctOptionIndex,
            inInclusiveRange(0, matrix.options.length - 1),
          );
          return engine.submitMatrixOption(matrix.correctOptionIndex);
        case AccessibleChallengeCategory.ruleFilter:
          final filter = puzzle.filter!;
          expect(filter.tiles.length, 9);
          expect(filter.tiles.toSet().length, 9);
          expect(filter.matchingIndices.length, inInclusiveRange(3, 5));
          return engine.submitRuleFilter(filter.matchingIndices);
        case AccessibleChallengeCategory.reverseMemory:
          final memory = puzzle.memory!;
          final expectedLen = engine.solvedCount < 3 ? 5 : 6;
          expect(memory.sequence.length, expectedLen);
          for (var j = 1; j < memory.sequence.length; j++) {
            expect(memory.sequence[j], isNot(equals(memory.sequence[j - 1])));
          }
          return engine.submitReverseSequence(memory.expectedReversed);
      }
    }

    test('covers all 3 categories without back-to-back repeats and wins at 6', () {
      for (var seed = 1; seed <= 8; seed++) {
        final engine = EarnSealAccessibleEngine(random: math.Random(seed));
        final seenCategories = <AccessibleChallengeCategory>{};
        AccessibleChallengeCategory? prevCategory;

        for (var i = 0; i < earnAccessibleProblemsRequired; i++) {
          final puzzle = engine.currentPuzzle;
          if (prevCategory != null) {
            expect(puzzle.category, isNot(equals(prevCategory)));
          }
          prevCategory = puzzle.category;
          seenCategories.add(puzzle.category);

          final outcome = solveCurrentPuzzle(engine);
          expect(
            outcome,
            i == earnAccessibleProblemsRequired - 1
                ? AccessibleSubmitOutcome.won
                : AccessibleSubmitOutcome.correct,
          );
        }

        expect(seenCategories.length, AccessibleChallengeCategory.values.length);
        expect(engine.solvedCount, earnAccessibleProblemsRequired);
        expect(engine.mistakesUsed, 0);
      }
    });

    test('wrong answers across puzzle types cost mistakes and 3rd fails', () {
      final engine = EarnSealAccessibleEngine(random: math.Random(12));

      AccessibleSubmitOutcome failCurrentPuzzle() {
        final puzzle = engine.currentPuzzle;
        switch (puzzle.category) {
          case AccessibleChallengeCategory.matrixLogic:
            final wrongIdx = (puzzle.matrix!.correctOptionIndex + 1) % 4;
            return engine.submitMatrixOption(wrongIdx);
          case AccessibleChallengeCategory.ruleFilter:
            final filter = puzzle.filter!;
            final nonMatching = <int>{};
            for (var i = 0; i < filter.tiles.length; i++) {
              if (!filter.matchingIndices.contains(i)) {
                nonMatching.add(i);
                break;
              }
            }
            return engine.submitRuleFilter(nonMatching);
          case AccessibleChallengeCategory.reverseMemory:
            return engine.submitReverseSequence(puzzle.memory!.sequence);
        }
      }

      expect(solveCurrentPuzzle(engine), AccessibleSubmitOutcome.correct);
      expect(engine.solvedCount, 1);

      expect(failCurrentPuzzle(), AccessibleSubmitOutcome.wrong);
      expect(engine.mistakesUsed, 1);
      expect(engine.mistakesRemaining, 2);

      expect(failCurrentPuzzle(), AccessibleSubmitOutcome.wrong);
      expect(engine.mistakesUsed, 2);
      expect(engine.mistakesRemaining, 1);

      expect(failCurrentPuzzle(), AccessibleSubmitOutcome.failed);
      expect(engine.solvedCount, 1);
      expect(engine.mistakesUsed, earnAccessibleMaxMistakes);
      expect(engine.mistakesRemaining, 0);
    });
  });

  group('AutoLockSchedule model & controller guards', () {
    test('LockStateSnapshot and AutoLockSchedule parse emergencyOnly cleanly', () {
      final defaultSnap = LockStateSnapshot.fromMap({
        'isLocked': true,
        'schedules': [
          {
            'id': 's_sleep',
            'label': 'Sleep',
            'enabled': true,
            'startHour': 23,
            'startMinute': 0,
            'durationMinutes': 480,
            'daysOfWeek': [1, 2, 3, 4, 5, 6, 7],
            'mode': 'full_phone',
          }
        ],
      });
      expect(defaultSnap.emergencyOnly, isFalse);
      expect(defaultSnap.schedules.first.emergencyOnly, isFalse);

      final strictSnap = LockStateSnapshot.fromMap({
        'isLocked': true,
        'emergencyOnly': true,
        'schedules': [
          {
            'id': 's_class',
            'label': 'Class',
            'enabled': true,
            'startHour': 8,
            'startMinute': 30,
            'durationMinutes': 90,
            'daysOfWeek': [1, 2, 3, 4, 5],
            'mode': 'full_phone',
            'emergencyOnly': true,
          }
        ],
      });
      expect(strictSnap.emergencyOnly, isTrue);
      expect(strictSnap.schedules.first.emergencyOnly, isTrue);
    });

    test('LockStateSnapshot parses schedules and controller guards when locked', () async {
      final snap = LockStateSnapshot.fromMap({
        'isLocked': false,
        'schedules': [
          {
            'id': 's1',
            'label': 'Sleep',
            'enabled': true,
            'startHour': 22,
            'startMinute': 30,
            'durationMinutes': 480,
            'daysOfWeek': [1, 2, 3, 4, 5],
            'mode': 'full_phone',
            'nextTriggerAtMs': 9999999,
          }
        ],
      });
      expect(snap.schedules.length, 1);
      expect(snap.schedules.first.label, 'Sleep');
      expect(snap.schedules.first.startHour, 22);
      expect(snap.schedules.first.startMinute, 30);
      expect(snap.schedules.first.durationMinutes, 480);
      expect(snap.schedules.first.daysOfWeek, [1, 2, 3, 4, 5]);
      expect(snap.schedules.first.mode, 'full_phone');

      final ctrl = _TestLockController(LockStateSnapshot.empty());
      ctrl.setLocked(true);
      final saveRes = await ctrl.saveSchedule(
        label: 'Test',
        enabled: true,
        startHour: 9,
        startMinute: 0,
        durationMinutes: 60,
        daysOfWeek: const [1, 2],
        mode: 'full_phone',
      );
      expect(saveRes.ok, isFalse);
      expect(saveRes.error, contains('locked'));

      final toggleRes = await ctrl.toggleSchedule('s1', false);
      expect(toggleRes.ok, isFalse);
      final delRes = await ctrl.deleteSchedule('s1');
      expect(delRes.ok, isFalse);
    });

    test('computeScheduleDurationMinutes and computeScheduleEndTime handle class blocks and overnight wrap', () {
      // Class block 08:30 -> 10:15 = 105m (1h 45m)
      expect(
        computeScheduleDurationMinutes(
          startHour: 8,
          startMinute: 30,
          endHour: 10,
          endMinute: 15,
        ),
        105,
      );
      expect(computeScheduleEndTime(8, 30, 105), (10, 15));

      // Short class 10:05 -> 10:55 = 50m
      expect(
        computeScheduleDurationMinutes(
          startHour: 10,
          startMinute: 5,
          endHour: 10,
          endMinute: 55,
        ),
        50,
      );
      expect(computeScheduleEndTime(10, 5, 50), (10, 55));

      // Overnight 23:15 -> 07:00 = 465m (7h 45m)
      expect(
        computeScheduleDurationMinutes(
          startHour: 23,
          startMinute: 15,
          endHour: 7,
          endMinute: 0,
        ),
        465,
      );
      expect(computeScheduleEndTime(23, 15, 465), (7, 0));

      // Same start/end time wraps to 24h (1440m)
      expect(
        computeScheduleDurationMinutes(
          startHour: 9,
          startMinute: 0,
          endHour: 9,
          endMinute: 0,
        ),
        1440,
      );
      expect(computeScheduleEndTime(9, 0, 1440), (9, 0));
    });
  });

  group('LockIn UI widget tests', () {
    testWidgets('Idle screen shows Auto-lock schedule row and opens SchedulesSheet cleanly', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('LockIn'), findsOneWidget);
      expect(find.text('Full Phone'), findsOneWidget);
      expect(find.text('Selected Apps'), findsOneWidget);
      expect(find.text('Allowed notifications'), findsOneWidget);
      expect(find.text('Calls & alarms only'), findsOneWidget);
      expect(find.text('Auto-lock schedule'), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('Enable filter'), findsOneWidget);
      expect(find.text('Enable Phone Lock Permissions'), findsNothing);
      expect(find.text('Lock Phone · 1h'), findsOneWidget);

      // Scroll down slightly so Auto-lock schedule is clear of the floating bottom dock
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -180));
      await tester.pumpAndSettle();

      // Open SchedulesSheet from Home row
      await tester.tap(find.text('Auto-lock schedule'));
      await tester.pumpAndSettle();

      expect(find.text('Auto-Lock Schedules'), findsOneWidget);
      expect(find.text('Class · 08:30 to 10:00 · 1h 30m'), findsOneWidget);
      expect(find.text('Sleep · 23:00 to 07:00 · 8h'), findsOneWidget);
      expect(find.text('Deep Work · 09:00 to 11:00 · 2h'), findsOneWidget);
      expect(find.text('+ Add Schedule'), findsOneWidget);

      // One-tap quick template creates schedule and updates Home status
      await tester.tap(find.text('Sleep · 23:00 to 07:00 · 8h'));
      await tester.pumpAndSettle();

      expect(find.text('23:00 to 07:00 · 8h'), findsOneWidget);
      expect(find.text('Sleep'), findsOneWidget);

      // Toggle off via CupertinoSwitch
      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pumpAndSettle();
      expect(controller.state.schedules.first.enabled, isFalse);

      // Toggle back on
      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pumpAndSettle();
      expect(controller.state.schedules.first.enabled, isTrue);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('1 active · 23:00'), findsOneWidget);

      // Scroll back up to tap Selected Apps
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 180));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Selected Apps'));
      await tester.pumpAndSettle();

      expect(find.text('Blocked apps'), findsOneWidget);
      expect(find.text('Enable Accessibility for Selected Apps'), findsOneWidget);
    });

    testWidgets('SchedulesSheet editor renders Starts and Ends pills, switches to Ends, and saves custom class schedule', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      // Open Settings via top-right slider icon
      await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
      await tester.pumpAndSettle();

      expect(find.text('Auto-Lock Schedules'), findsOneWidget);
      await tester.tap(find.text('Auto-Lock Schedules'));
      await tester.pumpAndSettle();

      // Verify custom Class starter template is present before opening editor
      expect(find.text('Class · 08:30 to 10:00 · 1h 30m'), findsOneWidget);

      await tester.tap(find.text('+ Add Schedule'));
      await tester.pumpAndSettle();

      expect(find.text('New Schedule'), findsOneWidget);
      expect(find.text('Starts'), findsOneWidget);
      expect(find.text('Ends'), findsOneWidget);
      expect(find.text('22:00'), findsOneWidget);
      expect(find.text('23:00'), findsOneWidget);
      expect(find.text('Locks for 1h'), findsOneWidget);

      await tester.enterText(find.byType(CupertinoTextField), 'Math 101');

      // Switch active picker field to Ends
      await tester.tap(find.text('Ends'));
      await tester.pump();
      expect(find.byType(CupertinoDatePicker), findsOneWidget);

      final ninetyMinChip = find.descendant(
        of: find.byType(SchedulesSheet),
        matching: find.text('1h 30m'),
      );
      await tester.ensureVisible(ninetyMinChip);
      await tester.pumpAndSettle();
      await tester.tap(ninetyMinChip);
      await tester.pump();

      expect(find.text('23:30'), findsOneWidget);
      expect(find.text('Locks for 1h 30m'), findsOneWidget);

      await tester.ensureVisible(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(controller.state.schedules.length, 1);
      expect(controller.state.schedules.first.label, 'Math 101');
      expect(controller.state.schedules.first.durationMinutes, 90);
      expect(find.text('22:00 to 23:30 · 1h 30m'), findsOneWidget);
    });

    testWidgets('LockedScreen renders read-only notification cards with zero reply button', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      final now = DateTime.now().millisecondsSinceEpoch;
      controller.setLocked(
        true,
        notifications: [
          ReadOnlyNotificationItem(
            key: 'k1',
            packageName: 'com.whatsapp',
            appName: 'WhatsApp',
            title: 'Alex',
            text: 'Running 5 minutes late',
            postedAtMs: now - 120000,
          ),
        ],
      );

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('Phone Locked'), findsOneWidget);
      expect(find.text('Allowed Notifications'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Alex'), findsOneWidget);
      expect(find.text('Running 5 minutes late'), findsOneWidget);
      expect(find.textContaining('Read-only'), findsOneWidget);
      expect(find.text('Reply'), findsNothing);
      expect(find.text('Unlock Options'), findsOneWidget);
      expect(find.text('Emergency Call'), findsOneWidget);
      expect(find.text('Activity'), findsNothing);
      expect(find.text('Seals'), findsNothing);
      expect(find.text('Lock'), findsNothing);
      expect(find.text('Start Master Challenge'), findsNothing);
      expect(find.text('Auto-lock schedule'), findsNothing);
    });

    testWidgets('RotatingLockGame renders Cipher Rule Banner and handles hit and decoy miss', (tester) async {
      final engine = RotatingLockEngine(
        profile: LockDifficultyProfile.breakLock(0),
        initialTime: DateTime(2026, 11, 25, 14, 22, 10, 100),
      );
      var failCount = 0;

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: RotatingLockGame(
              profile: LockDifficultyProfile.breakLock(0),
              failsRemaining: 10,
              maxFails: 10,
              roundLabel: 'Try 1 of 4',
              difficultyLevel: 0,
              engineOverride: engine,
              onFail: () => failCount++,
              onWin: () {},
            ),
          ),
        ),
      );

      expect(find.text(engine.ruleHeader), findsOneWidget);
      expect(find.text(engine.promptText), findsOneWidget);
      expect(find.text(engine.physicsMode.label), findsOneWidget);

      // Align pick to target and tap dial
      engine.pickAngleRad = engine.targetAngleRad;
      await tester.tap(find.text('Tap when needle hits matching arc'));
      await tester.pump();

      expect(engine.streak, 1);
      expect(failCount, 0);
      expect(find.text('1/15'), findsOneWidget);

      // Align pick to decoy and tap dial
      final decoy = engine.slots.firstWhere((s) => !s.isTarget);
      engine.pickAngleRad = decoy.angleRad;
      await tester.tap(find.text('Tap when needle hits matching arc'));
      await tester.pump();

      expect(engine.streak, 0);
      expect(failCount, 1);
      expect(find.text('Decoy trap · Streak reset'), findsOneWidget);
    });

    testWidgets('UnlockOptionsSheet auto-closes when 10th fail exhausts try and shows cooldown pill', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      controller.setLocked(
        true,
        breakInfo: const BreakInfo(
          round: 1,
          maxRounds: 4,
          roundMaxFails: 10,
          failsRemaining: 1,
          waitRemainingSeconds: 0,
          lockedOut: false,
          attempts: 9,
          difficultyLevel: 0,
        ),
      );
      controller.exhaustOnNextBreakFail = true;

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.tap(find.text('Unlock Options'));
      await tester.pumpAndSettle();

      expect(find.text('Pick the Lock'), findsOneWidget);
      expect(find.text('Emergency Open'), findsOneWidget);
      expect(
        find.textContaining('Next lock becomes harder to break'),
        findsOneWidget,
      );

      await tester.tap(find.text('Pick the Lock'));
      await tester.pump();

      // Opt-in confirmation step must appear first
      expect(find.byType(RotatingLockGame), findsNothing);
      expect(find.text('Start Try 1 of 4'), findsOneWidget);
      expect(find.textContaining('5m, 10m, 20m, then lockout'), findsOneWidget);

      await tester.tap(find.text('Start Try 1 of 4'));
      await tester.pump();

      expect(find.text('Try 1 of 4'), findsOneWidget);
      expect(find.text('0/15'), findsOneWidget);
      expect(find.text('1/10 fails left'), findsOneWidget);

      // Trigger the 10th fail via the dial's RotatingLockGame onFail callback
      final game =
          tester.widget<RotatingLockGame>(find.byType(RotatingLockGame));
      game.onFail();
      await tester.pumpAndSettle();

      expect(controller.recordBreakFailCalled, isTrue);
      // Sheet auto-closed back to LockedScreen with 5m cooldown pill
      expect(find.byType(RotatingLockGame), findsNothing);
      expect(find.text('Next lock pick in 05:00'), findsOneWidget);

      // Re-open Unlock Options during cooldown: Pick the Lock must be blocked
      await tester.tap(find.text('Unlock Options'));
      await tester.pumpAndSettle();
      expect(find.text('05:00'), findsOneWidget);
      await tester.tap(find.text('Pick the Lock'));
      await tester.pump();
      expect(find.byType(RotatingLockGame), findsNothing);
      expect(find.text('Start Try 2 of 4'), findsNothing);
    });

    testWidgets('Locked-out state displays lockout pill, blocks Pick the Lock, and allows Emergency Open', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      controller.setLocked(
        true,
        breakInfo: const BreakInfo(
          round: 4,
          maxRounds: 4,
          roundMaxFails: 0,
          failsRemaining: 0,
          waitRemainingSeconds: 0,
          lockedOut: true,
          attempts: 40,
          difficultyLevel: 0,
        ),
      );

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('Lock pick locked out until timer ends'), findsOneWidget);

      await tester.tap(find.text('Unlock Options'));
      await tester.pumpAndSettle();

      expect(find.text('Locked out'), findsOneWidget);
      await tester.tap(find.text('Pick the Lock'));
      await tester.pump();
      expect(find.byType(RotatingLockGame), findsNothing);

      await tester.tap(find.text('Emergency Open'));
      await tester.pump();

      expect(find.text('Use Emergency Open'), findsOneWidget);
    });

    testWidgets('Seals screen shows Earn +1 Emergency Seal challenge and opens Timed Math Challenge', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.tap(find.text('Seals'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly Emergency Seals'), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();

      expect(find.text('Earn +1 Emergency Seal'), findsOneWidget);
      expect(find.text('Timed Math'), findsOneWidget);
      expect(find.text('Accessible Logic'), findsOneWidget);
      expect(
        find.text('Solve 6 timed math problems · 25-35s each · 3 mistakes allowed'),
        findsOneWidget,
      );

      await tester.tap(find.text('Start Math Challenge'));
      await tester.pumpAndSettle();

      expect(find.text('Problem 1 of 6'), findsOneWidget);
      expect(find.text('3/3 tries'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\d+s$')), findsOneWidget);
      expect(find.text('Check Answer'), findsOneWidget);

      await tester.ensureVisible(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('Math challenge timer expires, consumes a try, and fails after 3 timeouts', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.tap(find.text('Seals'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly Emergency Seals'), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Math Challenge'));
      await tester.pumpAndSettle();

      // Pump 1s at a time until 1st timeout fires (25-35s depending on category).
      for (var i = 0; i < 36; i++) {
        await tester.pump(const Duration(seconds: 1));
        if (find.text('2/3 tries').evaluate().isNotEmpty) break;
      }
      expect(find.text('2/3 tries'), findsOneWidget);
      expect(find.text("Time's up · New problem loaded"), findsOneWidget);

      // Pump through 2nd timeout.
      for (var i = 0; i < 36; i++) {
        await tester.pump(const Duration(seconds: 1));
        if (find.text('1/3 tries').evaluate().isNotEmpty) break;
      }
      expect(find.text('1/3 tries'), findsOneWidget);

      // Pump through 3rd timeout -> Challenge Failed.
      for (var i = 0; i < 36; i++) {
        await tester.pump(const Duration(seconds: 1));
        if (find.text('Challenge Failed').evaluate().isNotEmpty) break;
      }
      expect(find.text('Challenge Failed'), findsOneWidget);
      expect(controller.recordEarnFailedCalled, isTrue);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets('Seals screen switches to Accessible Logic challenge and renders untimed puzzle', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.tap(find.text('Seals'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly Emergency Seals'), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Accessible Logic'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Solve 6 untimed pattern & logic puzzles · No math or reading load · 3 mistakes',
        ),
        findsOneWidget,
      );
      expect(find.text('Start Accessible Challenge'), findsOneWidget);

      await tester.tap(find.text('Start Accessible Challenge'));
      await tester.pumpAndSettle();

      expect(find.text('Puzzle 1 of 6'), findsOneWidget);
      expect(find.text('Untimed'), findsOneWidget);
      expect(find.text('3/3 tries'), findsOneWidget);

      await tester.ensureVisible(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('PermissionsSheet renders About Android System Warnings privacy notice', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.tap(find.text('Selected Apps'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enable Accessibility for Selected Apps'));
      await tester.pumpAndSettle();

      expect(find.text('About Android System Warnings'), findsOneWidget);
      expect(find.textContaining('100% offline'), findsOneWidget);
    });

    testWidgets('SchedulesSheet supports Strict Class Lock switch, tile delete, and editor Delete Schedule', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -180));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Auto-lock schedule'));
      await tester.pumpAndSettle();

      // Class preset indicates Emergency only and creates an emergencyOnly schedule
      expect(find.text('Mon-Fri · Full Phone · Emergency only'), findsOneWidget);
      await tester.tap(find.text('Class · 08:30 to 10:00 · 1h 30m'));
      await tester.pumpAndSettle();

      expect(controller.state.schedules.length, 1);
      expect(controller.state.schedules.first.emergencyOnly, isTrue);
      expect(find.text('Emergency only'), findsOneWidget);

      // Delete directly from tile trash icon
      await tester.tap(find.byIcon(CupertinoIcons.trash));
      await tester.pumpAndSettle();
      expect(controller.state.schedules, isEmpty);
      expect(find.text('No schedules yet'), findsOneWidget);

      // Create a custom schedule with Strict Class Lock enabled
      await tester.tap(find.text('+ Add Schedule'));
      await tester.pumpAndSettle();

      expect(find.text('Strict Class Lock'), findsOneWidget);
      expect(find.text('Delete Schedule'), findsNothing);

      await tester.enterText(find.byType(CupertinoTextField), 'Physics Lab');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Strict Class Lock'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Strict Class Lock'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(controller.state.schedules.length, 1);
      expect(controller.state.schedules.first.label, 'Physics Lab');
      expect(controller.state.schedules.first.emergencyOnly, isTrue);
      expect(find.text('Emergency only'), findsOneWidget);

      // Tap tile to edit -> verify Delete Schedule button appears and deletes cleanly
      await tester.tap(find.text('Physics Lab'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Schedule'), findsOneWidget);
      expect(find.text('Delete Schedule'), findsOneWidget);

      await tester.ensureVisible(find.text('Delete Schedule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Schedule'));
      await tester.pumpAndSettle();

      expect(controller.state.schedules, isEmpty);
      expect(find.text('No schedules yet'), findsOneWidget);
    });

    testWidgets('Strict Class Lock (emergencyOnly) shows pill on LockedScreen and blocks Pick the Lock while keeping Emergency Open', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      controller.setLocked(true, emergencyOnly: true);

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('Class Lock · Emergency open only'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.lock_shield_fill), findsOneWidget);

      await tester.tap(find.text('Unlock Options'));
      await tester.pumpAndSettle();

      expect(find.text('Pick the Lock'), findsOneWidget);
      expect(find.text('Emergency only'), findsOneWidget);
      expect(
        find.text('Strict Class Lock active · Only Emergency Open can unlock early.'),
        findsOneWidget,
      );

      // Tapping Pick the Lock does nothing (never opens confirm or game)
      await tester.tap(find.text('Pick the Lock'));
      await tester.pump();
      expect(find.byType(RotatingLockGame), findsNothing);
      expect(find.textContaining('Start Try'), findsNothing);

      // Emergency Open remains fully usable
      await tester.tap(find.text('Emergency Open'));
      await tester.pumpAndSettle();
      expect(find.text('Use Emergency Open'), findsOneWidget);

      await tester.tap(find.text('Use 1 Emergency Open'));
      await tester.pumpAndSettle();
      expect(controller.useEmergencyOpenCalled, isTrue);
      expect(controller.state.isLocked, isFalse);
    });
  });

  group('ScreenTime models, helpers, and chart widget tests', () {
    test('ScreenTimeReport.fromMap and PermissionStatus.fromMap parse cleanly', () {
      final empty = ScreenTimeReport.fromMap(null);
      expect(empty.hasPermission, isFalse);
      expect(empty.days, isEmpty);
      expect(empty.topApps, isEmpty);
      expect(empty.todaySeconds, 0);
      expect(empty.totalSeconds, 0);
      expect(empty.averageSeconds, 0);
      expect(empty.peakSeconds, 0);

      final parsed = ScreenTimeReport.fromMap({
        'hasPermission': true,
        'todaySeconds': 7500,
        'totalSeconds': 42000,
        'averageSeconds': 6000,
        'peakSeconds': 10800,
        'days': [
          {
            'dateMs': 1700000000000,
            'dayLabel': 'Mon',
            'shortDate': 'Nov 25',
            'screenTimeSeconds': 5400,
          },
          {
            'dateMs': 1700086400000,
            'dayLabel': 'Tue',
            'shortDate': 'Nov 26',
            'screenTimeSeconds': 7500,
          },
        ],
        'topApps': [
          {
            'packageName': 'com.example.reader',
            'label': 'Reader',
            'screenTimeSeconds': 3600,
          },
        ],
      });

      expect(parsed.hasPermission, isTrue);
      expect(parsed.todaySeconds, 7500);
      expect(parsed.totalSeconds, 42000);
      expect(parsed.averageSeconds, 6000);
      expect(parsed.peakSeconds, 10800);
      expect(parsed.days.length, 2);
      expect(parsed.days.first.dayLabel, 'Mon');
      expect(parsed.days.first.shortDate, 'Nov 25');
      expect(parsed.days.first.screenTimeSeconds, 5400);
      expect(parsed.topApps.length, 1);
      expect(parsed.topApps.first.packageName, 'com.example.reader');
      expect(parsed.topApps.first.label, 'Reader');
      expect(parsed.topApps.first.screenTimeSeconds, 3600);

      expect(PermissionStatus.fromMap(null).usageAccess, isFalse);
      expect(PermissionStatus.fromMap({'usageAccess': true}).usageAccess, isTrue);
      expect(PermissionStatus.fromMap({'usageAccess': false}).usageAccess, isFalse);
    });

    test('computeScreenTimeYAxisMaxHours rounds cleanly above 2h', () {
      ScreenTimeDayPoint pt(int seconds) => ScreenTimeDayPoint(
            dateMs: 0,
            dayLabel: 'Mon',
            shortDate: 'Nov 25',
            screenTimeSeconds: seconds,
          );

      expect(computeScreenTimeYAxisMaxHours(const []), 2.0);
      expect(computeScreenTimeYAxisMaxHours([pt(3600)]), 2.0);
      expect(computeScreenTimeYAxisMaxHours([pt(7200)]), 2.0);
      expect(computeScreenTimeYAxisMaxHours([pt(9000)]), 3.0);
      expect(computeScreenTimeYAxisMaxHours([pt(21600)]), 6.0);
      expect(computeScreenTimeYAxisMaxHours([pt(22000)]), 8.0);
      expect(computeScreenTimeYAxisMaxHours([pt(30600)]), 10.0);
    });

    test('nearestChartIndex maps coordinates and clamps safely', () {
      expect(nearestChartIndex(-50, 34, 300, 7), 0);
      expect(nearestChartIndex(34, 34, 300, 7), 0);
      expect(nearestChartIndex(184, 34, 300, 7), 3);
      expect(nearestChartIndex(334, 34, 300, 7), 6);
      expect(nearestChartIndex(500, 34, 300, 7), 6);
      expect(nearestChartIndex(100, 34, 300, 1), 0);
      expect(nearestChartIndex(100, 34, 300, 0), 0);
      expect(nearestChartIndex(100, 34, 0, 7), 0);
    });

    testWidgets('ActivityScreen shows Enable Usage Access onboarding when usage permission is missing', (tester) async {
      final controller = _TestLockController(
        LockStateSnapshot.empty(),
        screenTime: ScreenTimeReport.empty(),
      );

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();

      expect(find.text('Screen Time'), findsOneWidget);
      expect(find.text('Connect Phone Screen Time'), findsOneWidget);
      expect(find.textContaining('100% offline'), findsOneWidget);
      expect(find.text('Enable Usage Access'), findsOneWidget);

      await tester.tap(find.text('Enable Usage Access'));
      await tester.pump();
      expect(controller.openUsageAccessSettingsCalled, isTrue);
    });

    testWidgets('ActivityScreen renders interactive ScreenTimeChartCard and switches 7D to 30D', (tester) async {
      ScreenTimeReport buildReport(int rangeDays) {
        final days = List.generate(rangeDays, (i) {
          return ScreenTimeDayPoint(
            dateMs: 1700000000000 + i * 86400000,
            dayLabel: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i % 7],
            shortDate: 'Nov ${i + 1}',
            screenTimeSeconds: i == rangeDays - 1 ? 8100 : 3600 + (i % 4) * 900,
          );
        });
        return ScreenTimeReport(
          hasPermission: true,
          days: days,
          todaySeconds: 8100,
          totalSeconds: rangeDays * 5400,
          averageSeconds: 5400,
          peakSeconds: 10800,
          topApps: const [
            AppScreenTimeEntry(
              packageName: 'com.example.chat',
              label: 'Messages',
              screenTimeSeconds: 4200,
            ),
            AppScreenTimeEntry(
              packageName: 'com.example.notes',
              label: 'Notes',
              screenTimeSeconds: 2100,
            ),
          ],
        );
      }

      final controller = _TestLockController(
        LockStateSnapshot.empty(),
        screenTime: buildReport(7),
        screenTimeBuilder: buildReport,
      );

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();

      expect(find.text('Screen Time'), findsOneWidget);
      expect(find.text('7D'), findsOneWidget);
      expect(find.text('30D'), findsOneWidget);
      expect(find.text('2h 15m'), findsOneWidget);
      expect(find.text('Today · Nov 7'), findsOneWidget);
      expect(find.text('Avg 1h 30m'), findsOneWidget);
      expect(find.text('Peak 3h'), findsOneWidget);
      expect(find.text('Most Used'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);

      await tester.tap(find.text('30D'));
      await tester.pumpAndSettle();

      expect(controller.screenTimeDays, 30);
      expect(controller.loadScreenTimeCalls, contains(30));
      expect(controller.screenTime.days.length, 30);
      expect(find.text('Today · Nov 30'), findsOneWidget);
    });
  });

  group('Pomodoro mode model, security perms & widget tests', () {
    test('PomodoroInfo, PermissionStatus, and controller total time compute cleanly', () {
      const inactive = PomodoroInfo.inactive();
      expect(inactive.active, isFalse);
      expect(inactive.phase, 'none');
      expect(inactive.isFocus, isFalse);
      expect(inactive.isBreak, isFalse);

      final emptySnap = LockStateSnapshot.fromMap({'isLocked': false});
      expect(emptySnap.screenPinningEnabled, isFalse);

      final defaultPerm = PermissionStatus.fromMap(null);
      expect(defaultPerm.deviceAdmin, isFalse);
      expect(defaultPerm.batteryUnrestricted, isFalse);
      expect(defaultPerm.isReadyForFullPhone, isFalse);
      expect(defaultPerm.isReadyForApps, isFalse);

      final readyPerm = PermissionStatus.fromMap({
        'accessibility': true,
        'deviceAdmin': true,
        'batteryUnrestricted': true,
      });
      expect(readyPerm.deviceAdmin, isTrue);
      expect(readyPerm.batteryUnrestricted, isTrue);
      expect(readyPerm.isReadyForFullPhone, isTrue);
      expect(readyPerm.isReadyForApps, isTrue);

      final focusSnap = LockStateSnapshot.fromMap({
        'isLocked': true,
        'pomodoro': {
          'active': true,
          'phase': 'focus',
          'focusMinutes': 240,
          'breakMinutes': 10,
          'totalRounds': 3,
          'currentRound': 2,
          'phaseEndsAtMs': 1700000000000,
          'phaseRemainingSeconds': 1800,
          'phaseDurationSeconds': 14400,
        },
      });
      expect(focusSnap.pomodoro.active, isTrue);
      expect(focusSnap.pomodoro.isFocus, isTrue);
      expect(focusSnap.pomodoro.isBreak, isFalse);
      expect(focusSnap.pomodoro.focusMinutes, 240);
      expect(focusSnap.pomodoro.breakMinutes, 10);
      expect(focusSnap.pomodoro.totalRounds, 3);
      expect(focusSnap.pomodoro.currentRound, 2);
      expect(focusSnap.pomodoro.phaseRemainingSeconds, 1800);

      final ctrl = LockController();
      expect(ctrl.pomodoroEnabled, isFalse);
      expect(ctrl.pomodoroTotalMinutes, 115); // 4*25 + 3*5
      ctrl.setPomodoroFocusMinutes(45);
      ctrl.setPomodoroBreakMinutes(15);
      ctrl.setPomodoroTotalRounds(3);
      expect(ctrl.pomodoroTotalMinutes, 165); // 3*45 + 2*15
    });

    testWidgets('Full Phone lock gates on Accessibility Lock Shield and shows hardening tiles', (tester) async {
      final controller = _TestLockController(
        LockStateSnapshot.empty(),
        permissions: PermissionStatus.fromMap({'accessibility': false}),
      );
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('Enable Lock Shield for Full Phone'), findsOneWidget);

      await tester.ensureVisible(find.text('Lock Phone · 1h'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lock Phone · 1h'));
      await tester.pumpAndSettle();

      expect(find.text('Required Lock Core'), findsOneWidget);
      expect(find.text('Accessibility Lock Shield'), findsOneWidget);
      expect(find.text('Anti-Bypass Hardening'), findsOneWidget);
      expect(find.text('Uninstall Protection'), findsOneWidget);
      expect(find.text('Unrestricted Battery'), findsOneWidget);
    });

    testWidgets('HomeScreen switches Timer and Pomodoro tabs with separate Focus/Break scrollable sheets and Rounds stepper', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('Timer'), findsOneWidget);
      expect(find.text('Pomodoro'), findsOneWidget);
      expect(find.byType(CupertinoTimerPicker), findsOneWidget);
      expect(find.text('Lock Phone · 1h'), findsOneWidget);

      await tester.tap(find.text('Pomodoro'));
      await tester.pumpAndSettle();

      expect(controller.pomodoroEnabled, isTrue);
      expect(find.byType(CupertinoTimerPicker), findsNothing);
      expect(find.text('Focus Timer'), findsOneWidget);
      expect(find.text('Break Timer'), findsOneWidget);
      expect(find.text('Rounds'), findsOneWidget);
      expect(find.text('4 focus · 3 breaks'), findsOneWidget);
      expect(find.text('Start Pomodoro · 4×25m'), findsOneWidget);

      // Configure Focus Timer in its dedicated scrollable picker sheet
      await tester.tap(find.text('Focus Timer'));
      await tester.pumpAndSettle();

      expect(find.byType(CupertinoTimerPicker), findsOneWidget);
      expect(find.text('Selected: 25m per round'), findsOneWidget);
      await tester.tap(find.text('45m'));
      await tester.pump();
      expect(find.text('Selected: 45m per round'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Configure Break Timer in its own dedicated scrollable picker sheet
      await tester.ensureVisible(find.text('Break Timer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Break Timer'));
      await tester.pumpAndSettle();

      expect(find.byType(CupertinoPicker), findsOneWidget);
      expect(find.text('Selected: 5m unlocked break'), findsOneWidget);
      await tester.tap(find.text('10m'));
      await tester.pumpAndSettle();
      expect(find.text('Selected: 10m unlocked break'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Increment Rounds via dedicated '+' stepper button
      await tester.ensureVisible(find.byIcon(CupertinoIcons.plus));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(CupertinoIcons.plus));
      await tester.pump();

      expect(controller.pomodoroTotalRounds, 5);
      expect(find.text('5 focus · 4 breaks'), findsOneWidget);
      expect(find.text('Start Pomodoro · 5×45m'), findsOneWidget);

      // Switch back to Timer tab: independent duration wheel is preserved
      await tester.ensureVisible(find.text('Timer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Timer'));
      await tester.pumpAndSettle();

      expect(controller.pomodoroEnabled, isFalse);
      expect(find.byType(CupertinoTimerPicker), findsOneWidget);
      expect(find.text('Lock Phone · 1h'), findsOneWidget);
    });

    testWidgets('LockedScreen shows Pomodoro round pill during focus phase without changing unlock options', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      final now = DateTime.now().millisecondsSinceEpoch;
      controller.setLocked(
        true,
        pomodoro: PomodoroInfo(
          active: true,
          phase: 'focus',
          focusMinutes: 25,
          breakMinutes: 5,
          totalRounds: 4,
          currentRound: 2,
          phaseEndsAtMs: now + 900000,
          phaseRemainingSeconds: 900,
          phaseDurationSeconds: 1500,
        ),
      );

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('Pomodoro · Round 2 of 4 · 5m break next'), findsOneWidget);
      expect(find.text('Unlock Options'), findsOneWidget);
      expect(find.text('Emergency Call'), findsOneWidget);
    });

    testWidgets('HomeScreen shows Pomodoro Break view during break and wires Start Next / End actions', (tester) async {
      final controller = _TestLockController(LockStateSnapshot.empty());
      final now = DateTime.now().millisecondsSinceEpoch;
      controller.setLocked(
        false,
        pomodoro: PomodoroInfo(
          active: true,
          phase: 'break',
          focusMinutes: 25,
          breakMinutes: 5,
          totalRounds: 4,
          currentRound: 1,
          phaseEndsAtMs: now + 300000,
          phaseRemainingSeconds: 300,
          phaseDurationSeconds: 300,
        ),
      );

      await tester.pumpWidget(LockInApp(controller: controller));
      await tester.pump();

      expect(find.text('Break · Round 1 of 4 done'), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget);
      expect(find.text('Start Round 2 Now'), findsOneWidget);
      expect(find.text('End Pomodoro'), findsOneWidget);

      await tester.tap(find.text('Start Round 2 Now'));
      await tester.pumpAndSettle();

      expect(controller.skipPomodoroBreakCalled, isTrue);
      expect(controller.state.isLocked, isTrue);
      expect(find.text('Pomodoro · Round 2 of 4 · 5m break next'), findsOneWidget);

      // Simulate Break Round 2 -> test End Pomodoro
      controller.setLocked(
        false,
        pomodoro: PomodoroInfo(
          active: true,
          phase: 'break',
          focusMinutes: 25,
          breakMinutes: 5,
          totalRounds: 4,
          currentRound: 2,
          phaseEndsAtMs: now + 300000,
          phaseRemainingSeconds: 300,
          phaseDurationSeconds: 300,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Break · Round 2 of 4 done'), findsOneWidget);
      await tester.tap(find.text('End Pomodoro'));
      await tester.pumpAndSettle();

      expect(controller.stopPomodoroSessionCalled, isTrue);
      expect(controller.state.isLocked, isFalse);
      expect(controller.state.pomodoro.active, isFalse);
      expect(find.text('Pomodoro'), findsOneWidget);
    });
  });
}
