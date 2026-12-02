import 'dart:math' as math;

const double _twoPi = 2.0 * math.pi;

double normalizeAngleRad(double angle) {
  var result = angle % _twoPi;
  if (result < 0) result += _twoPi;
  if (result >= _twoPi) result -= _twoPi;
  return result;
}

double shortestAngleDistanceRad(double a, double b) {
  final diff = (normalizeAngleRad(a) - normalizeAngleRad(b)).abs();
  return diff > math.pi ? (_twoPi - diff) : diff;
}

const int maxBreakTries = 4;
const int failsPerBreakTry = 10;

int? breakCooldownSecondsForFailedTry(int completedTry) {
  return switch (completedTry) {
    1 => 300,
    2 => 600,
    3 => 1200,
    _ => null,
  };
}

enum LockSlotColor { amber, cyan, rose }

extension LockSlotColorX on LockSlotColor {
  String get label => switch (this) {
        LockSlotColor.amber => 'AMBER',
        LockSlotColor.cyan => 'CYAN',
        LockSlotColor.rose => 'ROSE',
      };
}

enum CipherRuleKind { stroopInk, stroopWord, mentalMath, logicFilter }

enum SpinPhysicsMode { accelerate, decelerate, pulseWave, feintFlick }

extension SpinPhysicsModeX on SpinPhysicsMode {
  String get label => switch (this) {
        SpinPhysicsMode.accelerate => 'Surge',
        SpinPhysicsMode.decelerate => 'Slowdown',
        SpinPhysicsMode.pulseWave => 'Pulse',
        SpinPhysicsMode.feintFlick => 'Feint',
      };
}

class LockEdgeSlot {
  final LockSlotColor color;
  final double angleRad;
  final int numberValue;
  final bool isTarget;

  const LockEdgeSlot({
    required this.color,
    required this.angleRad,
    required this.numberValue,
    required this.isTarget,
  });
}

class LockDifficultyProfile {
  final int keysRequired;
  final int maxFails;
  final double baseSpeedRadPerSec;
  final double speedStepPerKey;
  final double slotArcDegrees;
  final int difficultyLevel;
  final bool isMasterChallenge;

  const LockDifficultyProfile({
    required this.keysRequired,
    required this.maxFails,
    required this.baseSpeedRadPerSec,
    required this.speedStepPerKey,
    required this.slotArcDegrees,
    this.difficultyLevel = 0,
    this.isMasterChallenge = false,
  });

  factory LockDifficultyProfile.breakLock(
    int difficultyLevel, {
    int maxFails = failsPerBreakTry,
  }) {
    final lvl = difficultyLevel.clamp(0, 5);
    return LockDifficultyProfile(
      keysRequired: 15,
      maxFails: maxFails,
      baseSpeedRadPerSec: 2.05 + lvl * 0.30,
      speedStepPerKey: 0.085 + lvl * 0.02,
      slotArcDegrees: (24.0 - lvl * 2.0).clamp(14.0, 24.0).toDouble(),
      difficultyLevel: lvl,
      isMasterChallenge: false,
    );
  }

  factory LockDifficultyProfile.earnSeal() {
    return const LockDifficultyProfile(
      keysRequired: 20,
      maxFails: 1,
      baseSpeedRadPerSec: 2.65,
      speedStepPerKey: 0.11,
      slotArcDegrees: 16.0,
      difficultyLevel: 0,
      isMasterChallenge: true,
    );
  }
}

double computeTimeBasedTargetAngle({
  required DateTime now,
  required double currentPickAngleRad,
  required int direction,
  required int stepIndex,
}) {
  final safeSec = now.second == 0 ? 1 : now.second;
  final timeValue = ((now.hour * 60.0) + now.minute) / safeSec;
  final mix = timeValue +
      (now.second * 13.37) +
      (now.millisecond * 0.6180339) +
      ((stepIndex + 1) * 73.13);
  final u = mix - mix.floorToDouble();
  final offsetRad = (85.0 + u * 170.0) * math.pi / 180.0;
  final dir = direction >= 0 ? 1 : -1;
  return normalizeAngleRad(currentPickAngleRad + dir * offsetRad);
}

enum LockTickResult { running, fullRotationFail }

enum LockTapResult { hit, miss, decoyMiss, won }

class RotatingLockEngine {
  final LockDifficultyProfile profile;
  double pickAngleRad;
  int direction;
  int streak = 0;
  double rotationAccumulatedRad = 0.0;
  double stepElapsedSec = 0.0;
  int stepIndex = 0;

  late List<LockEdgeSlot> slots;
  late CipherRuleKind ruleKind;
  late String ruleHeader;
  late String promptText;
  LockSlotColor? promptInkColor;
  late SpinPhysicsMode physicsMode;
  late bool isGhostStep;

  bool _feintTriggered = false;
  double _feintRemainingSec = 0.0;

  RotatingLockEngine({
    required this.profile,
    DateTime? initialTime,
    double initialPickAngleRad = 0.0,
    int initialDirection = 1,
  })  : pickAngleRad = normalizeAngleRad(initialPickAngleRad),
        direction = initialDirection >= 0 ? 1 : -1 {
    _generateStep(initialTime ?? DateTime.now());
  }

  LockEdgeSlot get targetSlot => slots.firstWhere((s) => s.isTarget);

  double get targetAngleRad => targetSlot.angleRad;

  bool get isFeintReversing => _feintRemainingSec > 0;

  double get slotVisibility {
    if (!isGhostStep) return 1.0;
    if (stepElapsedSec <= 1.15) return 1.0;
    final t = ((stepElapsedSec - 1.15) / 0.35).clamp(0.0, 1.0);
    return (1.0 - t * 0.92).clamp(0.08, 1.0);
  }

  double get baseStepSpeedRadPerSec =>
      profile.baseSpeedRadPerSec + streak * profile.speedStepPerKey;

  double get currentSpeedMultiplier {
    return switch (physicsMode) {
      SpinPhysicsMode.accelerate => 0.62 + 1.03 * rotationProgress,
      SpinPhysicsMode.decelerate => 1.55 - 0.97 * rotationProgress,
      SpinPhysicsMode.pulseWave =>
        (1.0 + 0.50 * math.sin(stepElapsedSec * 4.4)).clamp(0.35, 1.65),
      SpinPhysicsMode.feintFlick => _feintRemainingSec > 0 ? 0.85 : 1.08,
    };
  }

  double get currentSpeedRadPerSec =>
      baseStepSpeedRadPerSec * currentSpeedMultiplier;

  double get slotArcRad => profile.slotArcDegrees * math.pi / 180.0;

  double get rotationProgress =>
      (rotationAccumulatedRad / _twoPi).clamp(0.0, 1.0);

  LockTickResult advance(double dtSeconds, DateTime now) {
    if (dtSeconds <= 0) return LockTickResult.running;
    stepElapsedSec += dtSeconds;

    var remainingDt = dtSeconds;
    if (physicsMode == SpinPhysicsMode.feintFlick &&
        !_feintTriggered &&
        rotationProgress >= 0.28) {
      _feintTriggered = true;
      _feintRemainingSec = 0.16;
    }

    if (_feintRemainingSec > 0) {
      final feintDt = math.min(remainingDt, _feintRemainingSec);
      _feintRemainingSec -= feintDt;
      final revDelta = baseStepSpeedRadPerSec * 0.85 * feintDt;
      pickAngleRad = normalizeAngleRad(pickAngleRad - direction * revDelta);
      rotationAccumulatedRad = math.max(0.0, rotationAccumulatedRad - revDelta);
      remainingDt -= feintDt;
    }

    if (remainingDt > 0) {
      final delta = currentSpeedRadPerSec * remainingDt;
      pickAngleRad = normalizeAngleRad(pickAngleRad + direction * delta);
      rotationAccumulatedRad += delta;
    }

    if (rotationAccumulatedRad >= _twoPi) {
      streak = 0;
      rotationAccumulatedRad = 0.0;
      stepIndex += 1;
      _generateStep(now, prevRule: ruleKind, prevPhysics: physicsMode);
      return LockTickResult.fullRotationFail;
    }
    return LockTickResult.running;
  }

  LockTapResult tap(DateTime now) {
    final halfTolerance = (slotArcRad / 2.0) + (1.5 * math.pi / 180.0);
    final targetDistance =
        shortestAngleDistanceRad(pickAngleRad, targetSlot.angleRad);

    if (targetDistance <= halfTolerance) {
      streak += 1;
      direction = -direction;
      rotationAccumulatedRad = 0.0;
      stepIndex += 1;
      if (streak >= profile.keysRequired) {
        return LockTapResult.won;
      }
      _generateStep(now, prevRule: ruleKind, prevPhysics: physicsMode);
      return LockTapResult.hit;
    }

    final hitDecoy = slots
        .where((s) => !s.isTarget)
        .any((s) => shortestAngleDistanceRad(pickAngleRad, s.angleRad) <= halfTolerance);

    streak = 0;
    rotationAccumulatedRad = 0.0;
    stepIndex += 1;
    _generateStep(now, prevRule: ruleKind, prevPhysics: physicsMode);
    return hitDecoy ? LockTapResult.decoyMiss : LockTapResult.miss;
  }

  double _unitMix(DateTime now, int salt) {
    final safeSec = now.second == 0 ? 1 : now.second;
    final timeValue = ((now.hour * 60.0) + now.minute) / safeSec;
    final mix = timeValue * (1.0 + salt * 0.37) +
        (now.second * (13.37 + salt * 3.11)) +
        (now.millisecond * (0.6180339 + salt * 0.173)) +
        ((stepIndex + 1) * (73.13 + salt * 19.7)) +
        (streak * (11.17 + salt * 2.3));
    return (mix - mix.floorToDouble()).abs();
  }

  int _intMix(DateTime now, int salt, int min, int maxInclusive) {
    if (maxInclusive <= min) return min;
    final span = maxInclusive - min + 1;
    return min + (_unitMix(now, salt) * span).floor().clamp(0, span - 1);
  }

  void _generateStep(
    DateTime now, {
    CipherRuleKind? prevRule,
    SpinPhysicsMode? prevPhysics,
  }) {
    stepElapsedSec = 0.0;
    _feintTriggered = false;
    _feintRemainingSec = 0.0;

    // 1. Choose mutating rule (never repeats same category consecutively)
    final rulePool =
        CipherRuleKind.values.where((r) => r != prevRule).toList();
    ruleKind = rulePool[_intMix(now, 21, 0, rulePool.length - 1)];

    // 2. Choose variable spin physics (never repeats consecutively)
    final feintEligible = streak >= 5 || profile.difficultyLevel >= 1;
    final physicsPool = SpinPhysicsMode.values
        .where((m) =>
            m != prevPhysics &&
            (feintEligible || m != SpinPhysicsMode.feintFlick))
        .toList();
    physicsMode = physicsPool[_intMix(now, 22, 0, physicsPool.length - 1)];

    // 3. Ghost / vanishing memory step activation
    if (profile.isMasterChallenge) {
      isGhostStep =
          streak >= 3 && (streak.isOdd || stepIndex.isEven || streak >= 10);
    } else {
      isGhostStep =
          streak >= 6 && (streak.isEven || stepIndex % 3 == 0 || streak >= 12);
    }

    // 4. Target angle ahead in [85°, 255°] + 2 decoys spaced >= 72° (> 62°) apart
    final targetAngle = computeTimeBasedTargetAngle(
      now: now,
      currentPickAngleRad: pickAngleRad,
      direction: direction,
      stepIndex: stepIndex,
    );
    final off1Deg = 72.0 + _unitMix(now, 11) * 70.0;
    final maxOff2Span = 288.0 - (off1Deg + 72.0);
    final off2Deg = (off1Deg + 72.0) + _unitMix(now, 12) * maxOff2Span;
    final swapDecoyAngles = _intMix(now, 13, 0, 1) == 1;
    final decoyAngle1 =
        normalizeAngleRad(targetAngle + (swapDecoyAngles ? off2Deg : off1Deg) * math.pi / 180.0);
    final decoyAngle2 =
        normalizeAngleRad(targetAngle + (swapDecoyAngles ? off1Deg : off2Deg) * math.pi / 180.0);

    // 5. Assign the 3 distinct colors
    final targetColorIdx = _intMix(now, 31, 0, 2);
    final targetColor = LockSlotColor.values[targetColorIdx];
    final otherColors = LockSlotColor.values
        .where((c) => c != targetColor)
        .toList();
    if (_intMix(now, 32, 0, 1) == 1) {
      final tmp = otherColors[0];
      otherColors[0] = otherColors[1];
      otherColors[1] = tmp;
    }
    final decoyColor1 = otherColors[0];
    final decoyColor2 = otherColors[1];

    // 6. Generate rule prompt & slot numbers (all 10..99)
    late int targetNum;
    late int decoyNum1;
    late int decoyNum2;

    switch (ruleKind) {
      case CipherRuleKind.stroopInk:
        ruleHeader = 'TAP INK COLOR';
        final wordColor =
            _intMix(now, 40, 0, 1) == 0 ? decoyColor1 : decoyColor2;
        promptText = wordColor.label;
        promptInkColor = targetColor;
        (targetNum, decoyNum1, decoyNum2) = _distinctThreeNumbers(now);

      case CipherRuleKind.stroopWord:
        ruleHeader = 'TAP WORD MEANING';
        final inkColor =
            _intMix(now, 41, 0, 1) == 0 ? decoyColor1 : decoyColor2;
        promptText = targetColor.label;
        promptInkColor = inkColor;
        (targetNum, decoyNum1, decoyNum2) = _distinctThreeNumbers(now);

      case CipherRuleKind.mentalMath:
        ruleHeader = 'SOLVE & TAP';
        promptInkColor = null;
        final (expr, val) = _generateMathPuzzle(now);
        promptText = expr;
        targetNum = val;
        (decoyNum1, decoyNum2) = _nearMissDecoys(now, targetNum);

      case CipherRuleKind.logicFilter:
        ruleHeader = 'LOGIC FILTER';
        promptInkColor = null;
        final variant = _intMix(now, 45, 0, 4);
        switch (variant) {
          case 0:
            promptText = 'TAP LARGEST';
            targetNum = _intMix(now, 46, 58, 99);
            decoyNum1 =
                (targetNum - _intMix(now, 47, 5, 22)).clamp(10, targetNum - 2);
            decoyNum2 =
                (targetNum - _intMix(now, 48, 23, 44)).clamp(10, targetNum - 1);
            if (decoyNum2 == decoyNum1) {
              decoyNum2 = decoyNum1 > 11 ? decoyNum1 - 1 : decoyNum1 + 1;
            }
          case 1:
            promptText = 'TAP SMALLEST';
            targetNum = _intMix(now, 49, 10, 46);
            decoyNum1 =
                (targetNum + _intMix(now, 50, 5, 22)).clamp(targetNum + 2, 99);
            decoyNum2 =
                (targetNum + _intMix(now, 51, 23, 44)).clamp(targetNum + 1, 99);
            if (decoyNum2 == decoyNum1) {
              decoyNum2 = decoyNum1 < 98 ? decoyNum1 + 1 : decoyNum1 - 1;
            }
          case 2:
            promptText = 'TAP ONLY ODD';
            targetNum = _intMix(now, 52, 5, 49) * 2 + 1;
            decoyNum1 = _intMix(now, 53, 5, 49) * 2;
            var d2 = _intMix(now, 54, 5, 49) * 2;
            if (d2 == decoyNum1) {
              d2 = decoyNum1 <= 96 ? decoyNum1 + 2 : decoyNum1 - 2;
            }
            decoyNum2 = d2;
          case 3:
            promptText = 'TAP ONLY EVEN';
            targetNum = _intMix(now, 55, 5, 49) * 2;
            decoyNum1 = _intMix(now, 56, 5, 49) * 2 + 1;
            var d2 = _intMix(now, 57, 5, 49) * 2 + 1;
            if (d2 == decoyNum1) {
              d2 = decoyNum1 <= 97 ? decoyNum1 + 2 : decoyNum1 - 2;
            }
            decoyNum2 = d2;
          default:
            promptText = 'NOT ${decoyColor1.label} · NOT ${decoyColor2.label}';
            (targetNum, decoyNum1, decoyNum2) = _distinctThreeNumbers(now);
        }
    }

    slots = [
      LockEdgeSlot(
        color: targetColor,
        angleRad: targetAngle,
        numberValue: targetNum,
        isTarget: true,
      ),
      LockEdgeSlot(
        color: decoyColor1,
        angleRad: decoyAngle1,
        numberValue: decoyNum1,
        isTarget: false,
      ),
      LockEdgeSlot(
        color: decoyColor2,
        angleRad: decoyAngle2,
        numberValue: decoyNum2,
        isTarget: false,
      ),
    ];
  }

  (int, int, int) _distinctThreeNumbers(DateTime now) {
    final n1 = _intMix(now, 61, 10, 99);
    var n2 = _intMix(now, 62, 10, 99);
    if (n2 == n1) n2 = n1 < 98 ? n1 + 2 : n1 - 2;
    var n3 = _intMix(now, 63, 10, 99);
    while (n3 == n1 || n3 == n2) {
      n3 = n3 < 99 ? n3 + 1 : 10;
    }
    return (n1, n2, n3);
  }

  (String, int) _generateMathPuzzle(DateTime now) {
    if (streak <= 4) {
      final isAdd = _intMix(now, 70, 0, 1) == 0;
      if (isAdd) {
        final a = _intMix(now, 71, 13, 62);
        final b = _intMix(now, 72, 12, 99 - a);
        return ('$a + $b', a + b);
      }
      final a = _intMix(now, 73, 38, 98);
      final b = _intMix(now, 74, 13, a - 12);
      return ('$a - $b', a - b);
    }

    if (streak <= 9) {
      final m1 = _intMix(now, 75, 4, 9);
      final m2 = _intMix(now, 76, 4, 9);
      final prod = m1 * m2;
      final useAdd = prod <= 25 || (prod <= 78 && _intMix(now, 77, 0, 1) == 0);
      if (useAdd) {
        final maxC = math.min(21, 99 - prod);
        final c = _intMix(now, 78, 3, maxC);
        return ('$m1 × $m2 + $c', prod + c);
      } else {
        final maxC = math.min(18, prod - 10);
        final c = _intMix(now, 79, 3, maxC);
        return ('$m1 × $m2 - $c', prod - c);
      }
    }

    final m1 = _intMix(now, 80, 6, 12);
    final m2 = _intMix(now, 81, 5, 9);
    final prod = m1 * m2;
    if (prod >= 45 && (_intMix(now, 82, 0, 1) == 0 || prod > 78)) {
      final maxC = math.min(33, prod - 12);
      final c = _intMix(now, 83, 11, maxC);
      return ('$m1 × $m2 - $c', prod - c);
    } else {
      final maxC = math.min(29, 99 - prod);
      final c = _intMix(now, 84, 7, maxC);
      return ('$m1 × $m2 + $c', prod + c);
    }
  }

  (int, int) _nearMissDecoys(DateTime now, int targetVal) {
    final tenOffsets = [10, -10]
        .map((d) => targetVal + d)
        .where((v) => v >= 10 && v <= 99)
        .toList();
    final smallOffsets = [2, -2, 3, -3, 4, -4]
        .map((d) => targetVal + d)
        .where((v) => v >= 10 && v <= 99)
        .toList();

    final d1 = tenOffsets.isNotEmpty
        ? tenOffsets[_intMix(now, 91, 0, tenOffsets.length - 1)]
        : smallOffsets[0];
    final remainingSmall = smallOffsets.where((v) => v != d1).toList();
    final d2 = remainingSmall[_intMix(now, 92, 0, remainingSmall.length - 1)];
    return _intMix(now, 93, 0, 1) == 0 ? (d1, d2) : (d2, d1);
  }
}
