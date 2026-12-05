import 'dart:math' as math;

const int earnAccessibleProblemsRequired = 6;
const int earnAccessibleMaxMistakes = 3;

enum AccessibleChallengeCategory {
  matrixLogic,
  ruleFilter,
  reverseMemory,
}

enum AccessibleSubmitOutcome {
  correct,
  won,
  wrong,
  failed,
}

enum LogicShape {
  circle('Circle'),
  square('Square'),
  triangle('Triangle'),
  diamond('Diamond'),
  star('Star'),
  hexagon('Hexagon');

  final String label;
  const LogicShape(this.label);
}

enum LogicFill {
  solid('Solid'),
  outline('Outline'),
  dotted('Dotted');

  final String label;
  const LogicFill(this.label);
}

class LogicToken {
  final LogicShape shape;
  final LogicFill fill;
  final int count;

  const LogicToken({
    required this.shape,
    required this.fill,
    required this.count,
  });

  String get semanticLabel {
    final shapeName = count == 1 ? shape.label : '${shape.label}s';
    return '$count ${fill.label} $shapeName';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LogicToken &&
            other.shape == shape &&
            other.fill == fill &&
            other.count == count);
  }

  @override
  int get hashCode => Object.hash(shape, fill, count);
}

class MatrixLogicPuzzle {
  final List<LogicToken?> grid;
  final List<LogicToken> options;
  final int correctOptionIndex;
  final String hintLabel;

  const MatrixLogicPuzzle({
    required this.grid,
    required this.options,
    required this.correctOptionIndex,
    required this.hintLabel,
  });
}

class RuleFilterPuzzle {
  final List<LogicToken> tiles;
  final String firstRuleLabel;
  final String secondRuleLabel;
  final Set<int> matchingIndices;

  const RuleFilterPuzzle({
    required this.tiles,
    required this.firstRuleLabel,
    required this.secondRuleLabel,
    required this.matchingIndices,
  });
}

class ReverseMemoryPuzzle {
  final List<LogicShape> sequence;
  final List<LogicShape> palette;

  const ReverseMemoryPuzzle({
    required this.sequence,
    required this.palette,
  });

  List<LogicShape> get expectedReversed =>
      sequence.reversed.toList(growable: false);
}

class AccessiblePuzzle {
  final AccessibleChallengeCategory category;
  final String categoryLabel;
  final String instruction;
  final MatrixLogicPuzzle? matrix;
  final RuleFilterPuzzle? filter;
  final ReverseMemoryPuzzle? memory;

  const AccessiblePuzzle({
    required this.category,
    required this.categoryLabel,
    required this.instruction,
    this.matrix,
    this.filter,
    this.memory,
  });
}

typedef _TokenRule = ({String label, bool Function(LogicToken) test});

/// Disability-inclusive logic challenge with pattern matrix, dual-rule match,
/// and reverse symbol recall puzzles (untimed, color-independent, zero math).
class EarnSealAccessibleEngine {
  final math.Random _random;
  final List<AccessibleChallengeCategory> _categoryQueue = [];
  AccessibleChallengeCategory? _lastCategory;

  int _solvedCount = 0;
  int _mistakesUsed = 0;
  late AccessiblePuzzle _currentPuzzle;

  static const List<LogicShape> _matrixShapes = [
    LogicShape.circle,
    LogicShape.square,
    LogicShape.triangle,
    LogicShape.diamond,
  ];

  EarnSealAccessibleEngine({math.Random? random})
      : _random = random ?? math.Random() {
    _currentPuzzle = _generateNextPuzzle();
  }

  int get solvedCount => _solvedCount;
  int get mistakesUsed => _mistakesUsed;
  int get mistakesRemaining =>
      (earnAccessibleMaxMistakes - _mistakesUsed)
          .clamp(0, earnAccessibleMaxMistakes);
  AccessiblePuzzle get currentPuzzle => _currentPuzzle;

  AccessibleSubmitOutcome submitMatrixOption(int optionIndex) {
    final matrix = _currentPuzzle.matrix;
    if (matrix == null) return AccessibleSubmitOutcome.wrong;
    final isCorrect = optionIndex >= 0 &&
        optionIndex < matrix.options.length &&
        optionIndex == matrix.correctOptionIndex;
    return _recordOutcome(isCorrect);
  }

  AccessibleSubmitOutcome submitRuleFilter(Set<int> selectedIndices) {
    final filter = _currentPuzzle.filter;
    if (filter == null) return AccessibleSubmitOutcome.wrong;
    final target = filter.matchingIndices;
    final isCorrect = selectedIndices.length == target.length &&
        selectedIndices.containsAll(target);
    return _recordOutcome(isCorrect);
  }

  AccessibleSubmitOutcome submitReverseSequence(List<LogicShape> input) {
    final memory = _currentPuzzle.memory;
    if (memory == null) return AccessibleSubmitOutcome.wrong;
    final expected = memory.expectedReversed;
    var isCorrect = input.length == expected.length;
    if (isCorrect) {
      for (var i = 0; i < expected.length; i++) {
        if (input[i] != expected[i]) {
          isCorrect = false;
          break;
        }
      }
    }
    return _recordOutcome(isCorrect);
  }

  AccessibleSubmitOutcome _recordOutcome(bool isCorrect) {
    if (_solvedCount >= earnAccessibleProblemsRequired) {
      return AccessibleSubmitOutcome.won;
    }
    if (_mistakesUsed >= earnAccessibleMaxMistakes) {
      return AccessibleSubmitOutcome.failed;
    }

    if (isCorrect) {
      _solvedCount++;
      if (_solvedCount >= earnAccessibleProblemsRequired) {
        return AccessibleSubmitOutcome.won;
      }
      _currentPuzzle = _generateNextPuzzle();
      return AccessibleSubmitOutcome.correct;
    }

    _mistakesUsed++;
    if (_mistakesUsed >= earnAccessibleMaxMistakes) {
      return AccessibleSubmitOutcome.failed;
    }
    _currentPuzzle = _generateNextPuzzle();
    return AccessibleSubmitOutcome.wrong;
  }

  int _nextInt(int min, int max) => min + _random.nextInt(max - min + 1);

  AccessibleChallengeCategory _nextCategory() {
    if (_categoryQueue.isEmpty) {
      _categoryQueue.addAll(AccessibleChallengeCategory.values);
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

  AccessiblePuzzle _generateNextPuzzle() {
    switch (_nextCategory()) {
      case AccessibleChallengeCategory.matrixLogic:
        return _buildMatrixLogic();
      case AccessibleChallengeCategory.ruleFilter:
        return _buildRuleFilter();
      case AccessibleChallengeCategory.reverseMemory:
        return _buildReverseMemory();
    }
  }

  AccessiblePuzzle _buildMatrixLogic() {
    final shapePool = List<LogicShape>.from(_matrixShapes)..shuffle(_random);
    final shapes = shapePool.take(3).toList(growable: false);
    final fills = List<LogicFill>.from(LogicFill.values)..shuffle(_random);
    final counts = <int>[1, 2, 3]..shuffle(_random);

    // Choose 2 traits to vary via orthogonal Latin squares; hold the 3rd constant.
    final dims = <int>[0, 1, 2]..shuffle(_random);
    final dimA = dims[0];
    final dimB = dims[1];

    int indexForTrait(int dim, int r, int c) {
      if (dim == dimA) return (r + c) % 3;
      if (dim == dimB) return (r + 2 * c) % 3;
      return 0;
    }

    LogicToken buildCell(int r, int c) => LogicToken(
          shape: shapes[indexForTrait(0, r, c)],
          fill: fills[indexForTrait(1, r, c)],
          count: counts[indexForTrait(2, r, c)],
        );

    final grid = <LogicToken?>[];
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        if (r == 2 && c == 2) {
          grid.add(null);
        } else {
          grid.add(buildCell(r, c));
        }
      }
    }

    final sAns = indexForTrait(0, 2, 2);
    final fAns = indexForTrait(1, 2, 2);
    final cAns = indexForTrait(2, 2, 2);
    final answer = LogicToken(
      shape: shapes[sAns],
      fill: fills[fAns],
      count: counts[cAns],
    );

    // Build 3 single-trait near-miss distractors (each differs in 1 coordinate).
    final wrongShape = shapes[(sAns + _nextInt(1, 2)) % 3];
    final wrongFill = fills[(fAns + _nextInt(1, 2)) % 3];
    final wrongCount = counts[(cAns + _nextInt(1, 2)) % 3];

    final options = <LogicToken>[
      answer,
      LogicToken(shape: wrongShape, fill: fills[fAns], count: counts[cAns]),
      LogicToken(shape: shapes[sAns], fill: wrongFill, count: counts[cAns]),
      LogicToken(shape: shapes[sAns], fill: fills[fAns], count: wrongCount),
    ]..shuffle(_random);

    final correctIdx = options.indexOf(answer);

    return AccessiblePuzzle(
      category: AccessibleChallengeCategory.matrixLogic,
      categoryLabel: 'Pattern Matrix',
      instruction: 'Choose the tile that completes the 3x3 pattern',
      matrix: MatrixLogicPuzzle(
        grid: grid,
        options: options,
        correctOptionIndex: correctIdx,
        hintLabel: 'Each row and column follows two visual rules',
      ),
    );
  }

  _TokenRule _pickShapeRule() {
    final pool = List<LogicShape>.from(_matrixShapes)..shuffle(_random);
    if (_random.nextBool()) {
      final a = pool[0];
      final b = pool[1];
      return (
        label: '${a.label} or ${b.label}',
        test: (t) => t.shape == a || t.shape == b,
      );
    }
    final excluded = pool[0];
    return (
      label: 'Not ${excluded.label}',
      test: (t) => t.shape != excluded,
    );
  }

  _TokenRule _pickFillRule() {
    final fills = List<LogicFill>.from(LogicFill.values)..shuffle(_random);
    final roll = _random.nextInt(3);
    if (roll == 0) {
      final a = fills[0];
      final b = fills[1];
      return (
        label: '${a.label} or ${b.label}',
        test: (t) => t.fill == a || t.fill == b,
      );
    }
    if (roll == 1) {
      final excluded = fills[0];
      return (
        label: 'Not ${excluded.label}',
        test: (t) => t.fill != excluded,
      );
    }
    final only = fills[0];
    return (
      label: 'Only ${only.label}',
      test: (t) => t.fill == only,
    );
  }

  _TokenRule _pickCountRule() {
    final counts = <int>[1, 2, 3]..shuffle(_random);
    final roll = _random.nextInt(3);
    if (roll == 0) {
      final a = counts[0];
      final b = counts[1];
      return (
        label: 'Count is $a or $b',
        test: (t) => t.count == a || t.count == b,
      );
    }
    if (roll == 1) {
      final excluded = counts[0];
      return (
        label: 'Count not $excluded',
        test: (t) => t.count != excluded,
      );
    }
    final only = counts[0];
    return (
      label: 'Count is $only',
      test: (t) => t.count == only,
    );
  }

  AccessiblePuzzle _buildRuleFilter() {
    final dims = <int>[0, 1, 2]..shuffle(_random);
    _TokenRule buildRuleForDim(int d) {
      switch (d) {
        case 0:
          return _pickShapeRule();
        case 1:
          return _pickFillRule();
        default:
          return _pickCountRule();
      }
    }

    final rule1 = buildRuleForDim(dims[0]);
    final rule2 = buildRuleForDim(dims[1]);

    final both = <LogicToken>[];
    final only1 = <LogicToken>[];
    final only2 = <LogicToken>[];
    final neither = <LogicToken>[];

    for (final shape in _matrixShapes) {
      for (final fill in LogicFill.values) {
        for (var count = 1; count <= 3; count++) {
          final token = LogicToken(shape: shape, fill: fill, count: count);
          final p1 = rule1.test(token);
          final p2 = rule2.test(token);
          if (p1 && p2) {
            both.add(token);
          } else if (p1) {
            only1.add(token);
          } else if (p2) {
            only2.add(token);
          } else {
            neither.add(token);
          }
        }
      }
    }

    both.shuffle(_random);
    only1.shuffle(_random);
    only2.shuffle(_random);
    neither.shuffle(_random);

    final matchTarget = _nextInt(3, math.min(5, both.length));
    final selected = <LogicToken>[
      ...both.take(matchTarget),
      ...only1.take(2),
      ...only2.take(2),
    ];

    final remainingDistractors = <LogicToken>[
      ...only1.skip(2),
      ...only2.skip(2),
      ...neither,
    ]..shuffle(_random);

    for (final extra in remainingDistractors) {
      if (selected.length >= 9) break;
      selected.add(extra);
    }

    selected.shuffle(_random);

    final matchingIndices = <int>{};
    for (var i = 0; i < selected.length; i++) {
      final token = selected[i];
      if (rule1.test(token) && rule2.test(token)) {
        matchingIndices.add(i);
      }
    }

    return AccessiblePuzzle(
      category: AccessibleChallengeCategory.ruleFilter,
      categoryLabel: 'Rule Match',
      instruction: 'Select every tile matching BOTH rules',
      filter: RuleFilterPuzzle(
        tiles: selected,
        firstRuleLabel: rule1.label,
        secondRuleLabel: rule2.label,
        matchingIndices: matchingIndices,
      ),
    );
  }

  AccessiblePuzzle _buildReverseMemory() {
    final length = _solvedCount < 3 ? 5 : 6;
    const palette = LogicShape.values;
    final sequence = <LogicShape>[];
    LogicShape? previous;

    for (var i = 0; i < length; i++) {
      final candidates =
          palette.where((s) => s != previous).toList(growable: false);
      final picked = candidates[_random.nextInt(candidates.length)];
      sequence.add(picked);
      previous = picked;
    }

    return AccessiblePuzzle(
      category: AccessibleChallengeCategory.reverseMemory,
      categoryLabel: 'Reverse Recall',
      instruction: 'Watch all $length symbols, then tap them in REVERSE order',
      memory: ReverseMemoryPuzzle(
        sequence: sequence,
        palette: palette,
      ),
    );
  }
}
