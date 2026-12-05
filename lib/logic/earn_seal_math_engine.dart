import 'dart:math' as math;

const int earnMathProblemsRequired = 6;
const int earnMathMaxMistakes = 3;
const int earnMathSecondsPerProblem = 30;

enum IntermediateMathCategory {
  algebra,
  orderOfOps,
  percentages,
  fractionsRatios,
  rootsSequences,
}

enum MathSubmitOutcome {
  correct,
  won,
  wrong,
  timedOut,
  failed,
}

class IntermediateMathProblem {
  final IntermediateMathCategory category;
  final String categoryLabel;
  final String instruction;
  final String expression;
  final int answer;
  final int timeLimitSeconds;

  const IntermediateMathProblem({
    required this.category,
    required this.categoryLabel,
    required this.instruction,
    required this.expression,
    required this.answer,
    this.timeLimitSeconds = earnMathSecondsPerProblem,
  });
}

/// Generates and scores a 6-problem intermediate math challenge with up to 3 mistakes.
class EarnSealMathEngine {
  final math.Random _random;
  final List<IntermediateMathCategory> _categoryQueue = [];
  IntermediateMathCategory? _lastCategory;

  int _solvedCount = 0;
  int _mistakesUsed = 0;
  late IntermediateMathProblem _currentProblem;

  EarnSealMathEngine({math.Random? random}) : _random = random ?? math.Random() {
    _currentProblem = _generateNextProblem();
  }

  int get solvedCount => _solvedCount;
  int get mistakesUsed => _mistakesUsed;
  int get mistakesRemaining =>
      (earnMathMaxMistakes - _mistakesUsed).clamp(0, earnMathMaxMistakes);
  IntermediateMathProblem get currentProblem => _currentProblem;
  int get currentProblemTimeLimitSeconds => _currentProblem.timeLimitSeconds;

  int? parseAnswer(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return int.tryParse(trimmed);
  }

  MathSubmitOutcome submitAnswer(int value) {
    if (_solvedCount >= earnMathProblemsRequired) {
      return MathSubmitOutcome.won;
    }
    if (_mistakesUsed >= earnMathMaxMistakes) {
      return MathSubmitOutcome.failed;
    }

    if (value == _currentProblem.answer) {
      _solvedCount++;
      if (_solvedCount >= earnMathProblemsRequired) {
        return MathSubmitOutcome.won;
      }
      _currentProblem = _generateNextProblem();
      return MathSubmitOutcome.correct;
    }

    _mistakesUsed++;
    if (_mistakesUsed >= earnMathMaxMistakes) {
      return MathSubmitOutcome.failed;
    }
    _currentProblem = _generateNextProblem();
    return MathSubmitOutcome.wrong;
  }

  /// Consumes one mistake when the active problem countdown reaches 0s.
  MathSubmitOutcome expireCurrentProblem() {
    if (_solvedCount >= earnMathProblemsRequired) {
      return MathSubmitOutcome.won;
    }
    if (_mistakesUsed >= earnMathMaxMistakes) {
      return MathSubmitOutcome.failed;
    }

    _mistakesUsed++;
    if (_mistakesUsed >= earnMathMaxMistakes) {
      return MathSubmitOutcome.failed;
    }
    _currentProblem = _generateNextProblem();
    return MathSubmitOutcome.timedOut;
  }

  int _nextInt(int min, int max) => min + _random.nextInt(max - min + 1);

  IntermediateMathCategory _nextCategory() {
    if (_categoryQueue.isEmpty) {
      _categoryQueue.addAll(IntermediateMathCategory.values);
      _categoryQueue.shuffle(_random);
      if (_lastCategory != null && _categoryQueue.first == _lastCategory) {
        final swapIndex = 1 + _random.nextInt(_categoryQueue.length - 1);
        final first = _categoryQueue.first;
        _categoryQueue[0] = _categoryQueue[swapIndex];
        _categoryQueue[swapIndex] = first;
      }
    }
    final next = _categoryQueue.removeAt(0);
    _lastCategory = next;
    return next;
  }

  IntermediateMathProblem _generateNextProblem() {
    switch (_nextCategory()) {
      case IntermediateMathCategory.algebra:
        return _buildAlgebra();
      case IntermediateMathCategory.orderOfOps:
        return _buildOrderOfOps();
      case IntermediateMathCategory.percentages:
        return _buildPercentages();
      case IntermediateMathCategory.fractionsRatios:
        return _buildFractionsRatios();
      case IntermediateMathCategory.rootsSequences:
        return _buildRootsSequences();
    }
  }

  IntermediateMathProblem _buildAlgebra() {
    final a = _nextInt(3, 9);
    final x = _nextInt(4, 16);
    final form = _random.nextInt(3);

    if (form == 0) {
      final b = _nextInt(5, 28);
      final c = a * x + b;
      return IntermediateMathProblem(
        category: IntermediateMathCategory.algebra,
        categoryLabel: 'Algebra',
        instruction: 'Solve for x',
        expression: '${a}x + $b = $c',
        answer: x,
        timeLimitSeconds: 25,
      );
    }

    if (form == 1) {
      final maxB = math.min(28, a * x - 3);
      final b = _nextInt(5, maxB);
      final c = a * x - b;
      return IntermediateMathProblem(
        category: IntermediateMathCategory.algebra,
        categoryLabel: 'Algebra',
        instruction: 'Solve for x',
        expression: '${a}x - $b = $c',
        answer: x,
        timeLimitSeconds: 25,
      );
    }

    // Form 2: a(x + b) = c or a(x - b) = c
    if (x >= 7 && _random.nextBool()) {
      final b = _nextInt(3, x - 2);
      final c = a * (x - b);
      return IntermediateMathProblem(
        category: IntermediateMathCategory.algebra,
        categoryLabel: 'Algebra',
        instruction: 'Solve for x',
        expression: '$a(x - $b) = $c',
        answer: x,
        timeLimitSeconds: 25,
      );
    }

    final b = _nextInt(5, 28);
    final c = a * (x + b);
    return IntermediateMathProblem(
      category: IntermediateMathCategory.algebra,
      categoryLabel: 'Algebra',
      instruction: 'Solve for x',
      expression: '$a(x + $b) = $c',
      answer: x,
      timeLimitSeconds: 25,
    );
  }

  IntermediateMathProblem _buildOrderOfOps() {
    final a = _nextInt(7, 15);
    final form = _random.nextInt(3);

    if (form == 0) {
      final b = _nextInt(4, 11);
      final c = _nextInt(4, 9);
      return IntermediateMathProblem(
        category: IntermediateMathCategory.orderOfOps,
        categoryLabel: 'Order of Ops',
        instruction: 'Evaluate',
        expression: '$a² - $b × $c',
        answer: a * a - b * c,
        timeLimitSeconds: 30,
      );
    }

    if (form == 1) {
      final b = _nextInt(4, 11);
      final c = _nextInt(4, 9);
      final d = _nextInt(8, 29);
      return IntermediateMathProblem(
        category: IntermediateMathCategory.orderOfOps,
        categoryLabel: 'Order of Ops',
        instruction: 'Evaluate',
        expression: '$a² + $b × $c - $d',
        answer: a * a + b * c - d,
        timeLimitSeconds: 30,
      );
    }

    final b = _nextInt(4, 12);
    final c = _nextInt(4, 9);
    final d = _nextInt(9, 35);
    return IntermediateMathProblem(
      category: IntermediateMathCategory.orderOfOps,
      categoryLabel: 'Order of Ops',
      instruction: 'Evaluate',
      expression: '($a + $b) × $c - $d',
      answer: (a + b) * c - d,
      timeLimitSeconds: 30,
    );
  }

  IntermediateMathProblem _buildPercentages() {
    const pcts = [15, 25, 35, 45, 65, 75, 85];
    const bases = [80, 120, 140, 160, 180, 220, 240, 280, 320, 360];

    final pct = pcts[_random.nextInt(pcts.length)];
    final validBases = bases.where((b) => (pct * b) % 100 == 0).toList();
    final base = validBases[_random.nextInt(validBases.length)];
    final baseResult = (pct * base) ~/ 100;

    if (_random.nextBool()) {
      return IntermediateMathProblem(
        category: IntermediateMathCategory.percentages,
        categoryLabel: 'Percentages',
        instruction: 'Calculate',
        expression: '$pct% of $base',
        answer: baseResult,
        timeLimitSeconds: 30,
      );
    }

    final offset = _nextInt(11, 34);
    final add = _random.nextBool() || baseResult <= offset + 5;
    final expr = add ? '$pct% of $base + $offset' : '$pct% of $base - $offset';
    final ans = add ? baseResult + offset : baseResult - offset;
    return IntermediateMathProblem(
      category: IntermediateMathCategory.percentages,
      categoryLabel: 'Percentages',
      instruction: 'Calculate',
      expression: expr,
      answer: ans,
      timeLimitSeconds: 30,
    );
  }

  IntermediateMathProblem _buildFractionsRatios() {
    if (_random.nextBool()) {
      const fractions = [
        (2, 3),
        (3, 4),
        (3, 5),
        (4, 5),
        (5, 6),
        (3, 8),
        (5, 8),
        (7, 8),
        (4, 7),
        (5, 9),
        (7, 9),
      ];
      final pair = fractions[_random.nextInt(fractions.length)];
      final num = pair.$1;
      final den = pair.$2;
      final multiplier = _nextInt(8, 22);
      final base = den * multiplier;
      final fracVal = num * multiplier;
      final offset = _nextInt(9, 29);
      final add = _random.nextBool() || fracVal <= offset + 5;

      return IntermediateMathProblem(
        category: IntermediateMathCategory.fractionsRatios,
        categoryLabel: 'Fractions & Ratios',
        instruction: 'Calculate',
        expression:
            '($num/$den) of $base ${add ? '+' : '-'} $offset',
        answer: add ? fracVal + offset : fracVal - offset,
        timeLimitSeconds: 30,
      );
    }

    final a = _nextInt(3, 9);
    var b = _nextInt(4, 13);
    if (b == a) b++;
    final k = _nextInt(3, 8);
    return IntermediateMathProblem(
      category: IntermediateMathCategory.fractionsRatios,
      categoryLabel: 'Fractions & Ratios',
      instruction: 'Find x',
      expression: '$a : $b = ${a * k} : x',
      answer: b * k,
      timeLimitSeconds: 30,
    );
  }

  IntermediateMathProblem _buildRootsSequences() {
    if (_random.nextBool()) {
      final root = _nextInt(8, 18);
      final square = root * root;
      final factor = _nextInt(3, 9);
      final offset = _nextInt(7, 29);
      final add = _random.nextBool() || (root * factor) <= offset + 5;
      return IntermediateMathProblem(
        category: IntermediateMathCategory.rootsSequences,
        categoryLabel: 'Roots & Sequences',
        instruction: 'Evaluate',
        expression: '√$square × $factor ${add ? '+' : '-'} $offset',
        answer: add ? root * factor + offset : root * factor - offset,
        timeLimitSeconds: 35,
      );
    }

    if (_random.nextBool()) {
      // Doubling + k sequence: x_{n+1} = 2 * x_n + k
      final x0 = _nextInt(2, 7);
      final k = _nextInt(1, 6);
      final terms = <int>[x0];
      for (var i = 0; i < 4; i++) {
        terms.add(terms.last * 2 + k);
      }
      final answer = terms.removeLast();
      return IntermediateMathProblem(
        category: IntermediateMathCategory.rootsSequences,
        categoryLabel: 'Roots & Sequences',
        instruction: 'Find the next number',
        expression: '${terms.join(', ')}, ?',
        answer: answer,
        timeLimitSeconds: 35,
      );
    }

    // 2nd-order arithmetic sequence: diffs grow by constant step
    var current = _nextInt(3, 12);
    var diff = _nextInt(3, 8);
    final step = _nextInt(3, 7);
    final terms = <int>[current];
    for (var i = 0; i < 5; i++) {
      current += diff;
      terms.add(current);
      diff += step;
    }
    final answer = terms.removeLast();
    return IntermediateMathProblem(
      category: IntermediateMathCategory.rootsSequences,
      categoryLabel: 'Roots & Sequences',
      instruction: 'Find the next number',
      expression: '${terms.join(', ')}, ?',
      answer: answer,
      timeLimitSeconds: 35,
    );
  }
}
