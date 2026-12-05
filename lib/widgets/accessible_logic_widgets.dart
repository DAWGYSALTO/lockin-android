import 'dart:async';
import 'dart:math' as math;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import '../logic/earn_seal_accessible_engine.dart';
import '../theme/glass_theme.dart';
import 'glass_surface.dart';

/// Vector glyph for geometric shapes with color-independent solid, outline,
/// or dotted interiors for high contrast in both light and dark themes.
class LogicShapeGlyph extends StatelessWidget {
  final LogicShape shape;
  final LogicFill fill;
  final Color color;
  final double size;

  const LogicShapeGlyph({
    super.key,
    required this.shape,
    this.fill = LogicFill.solid,
    required this.color,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LogicShapePainter(
        shape: shape,
        fill: fill,
        color: color,
      ),
    );
  }
}

class _LogicShapePainter extends CustomPainter {
  final LogicShape shape;
  final LogicFill fill;
  final Color color;

  const _LogicShapePainter({
    required this.shape,
    required this.fill,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final r = math.min(w, h) * 0.42;

    final path = _buildShapePath(cx, cy, r);
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, r * 0.22)
      ..strokeJoin = StrokeJoin.round;

    switch (fill) {
      case LogicFill.solid:
        final fillPaint = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        canvas.drawPath(path, fillPaint);
      case LogicFill.outline:
        canvas.drawPath(path, strokePaint);
      case LogicFill.dotted:
        canvas.drawPath(path, strokePaint);
        final dotPaint = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(cx, cy), math.max(2.0, r * 0.24), dotPaint);
    }
  }

  Path _buildShapePath(double cx, double cy, double r) {
    switch (shape) {
      case LogicShape.circle:
        return Path()
          ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
      case LogicShape.square:
        final side = r * 1.66;
        return Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(cx, cy), width: side, height: side),
              Radius.circular(r * 0.24),
            ),
          );
      case LogicShape.triangle:
        return _polygonPath(cx, cy, r * 1.06, 3, -math.pi / 2);
      case LogicShape.diamond:
        return Path()
          ..moveTo(cx, cy - r * 1.04)
          ..lineTo(cx + r * 0.96, cy)
          ..lineTo(cx, cy + r * 1.04)
          ..lineTo(cx - r * 0.96, cy)
          ..close();
      case LogicShape.star:
        return _starPath(cx, cy, r * 1.05, r * 0.46, 5);
      case LogicShape.hexagon:
        return _polygonPath(cx, cy, r * 1.02, 6, -math.pi / 2);
    }
  }

  Path _polygonPath(
    double cx,
    double cy,
    double radius,
    int sides,
    double startAngle,
  ) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final angle = startAngle + (2 * math.pi * i / sides);
      final x = cx + radius * math.cos(angle);
      final y = cy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  Path _starPath(
    double cx,
    double cy,
    double outerR,
    double innerR,
    int points,
  ) {
    final path = Path();
    const startAngle = -math.pi / 2;
    final total = points * 2;
    for (var i = 0; i < total; i++) {
      final radius = i.isEven ? outerR : innerR;
      final angle = startAngle + (math.pi * i / points);
      final x = cx + radius * math.cos(angle);
      final y = cy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _LogicShapePainter oldDelegate) {
    return oldDelegate.shape != shape ||
        oldDelegate.fill != fill ||
        oldDelegate.color != color;
  }
}

/// Renders 1, 2, or 3 identical vector shapes in a clear spatial arrangement.
class LogicTokenGlyph extends StatelessWidget {
  final LogicToken token;
  final Color color;
  final double glyphSize;

  const LogicTokenGlyph({
    super.key,
    required this.token,
    required this.color,
    this.glyphSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (token.count <= 1) {
      content = LogicShapeGlyph(
        shape: token.shape,
        fill: token.fill,
        color: color,
        size: glyphSize * 1.25,
      );
    } else if (token.count == 2) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LogicShapeGlyph(
            shape: token.shape,
            fill: token.fill,
            color: color,
            size: glyphSize,
          ),
          const SizedBox(width: 4),
          LogicShapeGlyph(
            shape: token.shape,
            fill: token.fill,
            color: color,
            size: glyphSize,
          ),
        ],
      );
    } else {
      final triSize = glyphSize * 0.88;
      content = Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LogicShapeGlyph(
            shape: token.shape,
            fill: token.fill,
            color: color,
            size: triSize,
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LogicShapeGlyph(
                shape: token.shape,
                fill: token.fill,
                color: color,
                size: triSize,
              ),
              const SizedBox(width: 4),
              LogicShapeGlyph(
                shape: token.shape,
                fill: token.fill,
                color: color,
                size: triSize,
              ),
            ],
          ),
        ],
      );
    }

    return Semantics(
      label: token.semanticLabel,
      child: Center(child: content),
    );
  }
}

/// 3x3 pattern matrix puzzle with safe select-then-confirm 4-option choices.
class MatrixLogicPuzzleView extends StatefulWidget {
  final MatrixLogicPuzzle puzzle;
  final ValueChanged<int> onSubmit;

  const MatrixLogicPuzzleView({
    super.key,
    required this.puzzle,
    required this.onSubmit,
  });

  @override
  State<MatrixLogicPuzzleView> createState() => _MatrixLogicPuzzleViewState();
}

class _MatrixLogicPuzzleViewState extends State<MatrixLogicPuzzleView> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant MatrixLogicPuzzleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.puzzle, widget.puzzle)) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final borderCol = p.isDark
        ? p.textTertiary.withValues(alpha: 0.45)
        : p.textSecondary.withValues(alpha: 0.42);
    const optionLetters = ['A', 'B', 'C', 'D'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          borderRadius: 20,
          elevated: true,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.puzzle.hintLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              for (var r = 0; r < 3; r++) ...[
                if (r > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    for (var c = 0; c < 3; c++) ...[
                      if (c > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final idx = r * 3 + c;
                            final cell = widget.puzzle.grid[idx];
                            final isMissing = cell == null;
                            return Semantics(
                              label: isMissing
                                  ? 'Row ${r + 1}, Column ${c + 1}: Missing tile'
                                  : 'Row ${r + 1}, Column ${c + 1}: ${cell.semanticLabel}',
                              child: Container(
                                height: 56,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: isMissing
                                      ? p.accent.withValues(alpha: 0.14)
                                      : p.glassFill,
                                  border: Border.all(
                                    color: isMissing ? p.accent : borderCol,
                                    width: isMissing ? 1.8 : 1.1,
                                  ),
                                ),
                                child: isMissing
                                    ? Center(
                                        child: Text(
                                          '?',
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                            color: p.accent,
                                          ),
                                        ),
                                      )
                                    : LogicTokenGlyph(
                                        token: cell,
                                        color: p.textPrimary,
                                        glyphSize: 16,
                                      ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var row = 0; row < 2; row++) ...[
          if (row > 0) const SizedBox(height: 10),
          Row(
            children: [
              for (var col = 0; col < 2; col++) ...[
                if (col > 0) const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final optIndex = row * 2 + col;
                      final opt = widget.puzzle.options[optIndex];
                      final selected = _selectedIndex == optIndex;
                      final letter = optionLetters[optIndex];
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: 'Option $letter: ${opt.semanticLabel}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedIndex = optIndex);
                          },
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 68),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: selected
                                  ? p.accent.withValues(alpha: 0.16)
                                  : p.glassFill,
                              border: Border.all(
                                color: selected ? p.accent : borderCol,
                                width: selected ? 2.0 : 1.1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: selected
                                        ? p.accent
                                        : p.glassElevated,
                                    border: Border.all(
                                      color: selected ? p.accent : borderCol,
                                    ),
                                  ),
                                  child: Text(
                                    letter,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? p.ctaInk
                                          : p.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: LogicTokenGlyph(
                                    token: opt,
                                    color: selected
                                        ? p.accent
                                        : p.textPrimary,
                                    glyphSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 14),
        GlassPillButton(
          primary: true,
          onTap: _selectedIndex == null
              ? null
              : () => widget.onSubmit(_selectedIndex!),
          child: const Text('Check Answer'),
        ),
      ],
    );
  }
}

/// Dual-rule 3x3 multi-select filter puzzle.
class RuleFilterPuzzleView extends StatefulWidget {
  final RuleFilterPuzzle puzzle;
  final ValueChanged<Set<int>> onSubmit;

  const RuleFilterPuzzleView({
    super.key,
    required this.puzzle,
    required this.onSubmit,
  });

  @override
  State<RuleFilterPuzzleView> createState() => _RuleFilterPuzzleViewState();
}

class _RuleFilterPuzzleViewState extends State<RuleFilterPuzzleView> {
  final Set<int> _selected = <int>{};

  @override
  void didUpdateWidget(covariant RuleFilterPuzzleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.puzzle, widget.puzzle)) {
      _selected.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final borderCol = p.isDark
        ? p.textTertiary.withValues(alpha: 0.45)
        : p.textSecondary.withValues(alpha: 0.42);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _RuleBadge(
              prefix: 'Rule 1',
              label: widget.puzzle.firstRuleLabel,
            ),
            _RuleBadge(
              prefix: 'Rule 2',
              label: widget.puzzle.secondRuleLabel,
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (var r = 0; r < 3; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var c = 0; c < 3; c++) ...[
                if (c > 0) const SizedBox(width: 8),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final idx = r * 3 + c;
                      final token = widget.puzzle.tiles[idx];
                      final isSelected = _selected.contains(idx);
                      return Semantics(
                        button: true,
                        selected: isSelected,
                        label: '${token.semanticLabel}${isSelected ? ', selected' : ''}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (isSelected) {
                                _selected.remove(idx);
                              } else {
                                _selected.add(idx);
                              }
                            });
                          },
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 64),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: isSelected
                                  ? p.accent.withValues(alpha: 0.16)
                                  : p.glassFill,
                              border: Border.all(
                                color: isSelected ? p.accent : borderCol,
                                width: isSelected ? 2.0 : 1.1,
                              ),
                            ),
                            child: Stack(
                              children: [
                                Center(
                                  child: LogicTokenGlyph(
                                    token: token,
                                    color: isSelected
                                        ? p.accent
                                        : p.textPrimary,
                                    glyphSize: 16,
                                  ),
                                ),
                                if (isSelected)
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Icon(
                                      CupertinoIcons.checkmark_circle_fill,
                                      size: 16,
                                      color: p.accent,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 14),
        GlassPillButton(
          primary: true,
          onTap: _selected.isEmpty
              ? null
              : () => widget.onSubmit(Set<int>.from(_selected)),
          child: Text(
            _selected.isEmpty
                ? 'Check Selection'
                : 'Check Selection (${_selected.length})',
          ),
        ),
      ],
    );
  }
}

class _RuleBadge extends StatelessWidget {
  final String prefix;
  final String label;

  const _RuleBadge({
    required this.prefix,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: p.accent.withValues(alpha: 0.13),
        border: Border.all(
          color: p.accent.withValues(alpha: 0.55),
          width: 1.1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CupertinoIcons.checkmark_shield, size: 14, color: p.accent),
          const SizedBox(width: 6),
          Text(
            '$prefix: $label',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Sequential symbol playback followed by reverse-order recall with 1 replay
/// and an undo control.
class ReverseMemoryPuzzleView extends StatefulWidget {
  final ReverseMemoryPuzzle puzzle;
  final ValueChanged<List<LogicShape>> onSubmit;

  const ReverseMemoryPuzzleView({
    super.key,
    required this.puzzle,
    required this.onSubmit,
  });

  @override
  State<ReverseMemoryPuzzleView> createState() =>
      _ReverseMemoryPuzzleViewState();
}

class _ReverseMemoryPuzzleViewState extends State<ReverseMemoryPuzzleView> {
  Timer? _playbackTimer;
  int _playbackStep = 0;
  bool _isPlaying = true;
  int _replaysRemaining = 1;
  final List<LogicShape> _input = <LogicShape>[];

  @override
  void initState() {
    super.initState();
    _startPlayback(resetInputs: true);
  }

  @override
  void didUpdateWidget(covariant ReverseMemoryPuzzleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.puzzle, widget.puzzle)) {
      _replaysRemaining = 1;
      _startPlayback(resetInputs: true);
    }
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }

  void _startPlayback({required bool resetInputs}) {
    _playbackTimer?.cancel();
    if (resetInputs) {
      _input.clear();
    }
    setState(() {
      _playbackStep = 0;
      _isPlaying = true;
    });

    _playbackTimer = Timer.periodic(const Duration(milliseconds: 900), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nextStep = _playbackStep + 1;
      if (nextStep >= widget.puzzle.sequence.length) {
        timer.cancel();
        setState(() {
          _isPlaying = false;
        });
      } else {
        setState(() {
          _playbackStep = nextStep;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final borderCol = p.isDark
        ? p.textTertiary.withValues(alpha: 0.45)
        : p.textSecondary.withValues(alpha: 0.42);
    final seqLen = widget.puzzle.sequence.length;

    if (_isPlaying) {
      final activeShape = widget.puzzle.sequence[_playbackStep];
      return GlassSurface(
        borderRadius: 20,
        elevated: true,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
        child: Column(
          children: [
            Text(
              'Step ${_playbackStep + 1} of $seqLen',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration:
                  disableAnimations ? Duration.zero : const Duration(milliseconds: 180),
              child: Container(
                key: ValueKey<String>('step_${_playbackStep}_${activeShape.name}'),
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.accent.withValues(alpha: 0.14),
                  border: Border.all(color: p.accent, width: 1.8),
                ),
                alignment: Alignment.center,
                child: LogicShapeGlyph(
                  shape: activeShape,
                  fill: LogicFill.solid,
                  color: p.accent,
                  size: 46,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              activeShape.label,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Memorize the sequence order',
              style: TextStyle(fontSize: 12, color: p.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          borderRadius: 18,
          elevated: true,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tap in REVERSE order (${_input.length}/$seqLen)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_replaysRemaining > 0)
                        _SmallActionButton(
                          icon: CupertinoIcons.arrow_counterclockwise,
                          label: 'Replay Once',
                          onTap: () {
                            setState(() {
                              _replaysRemaining = 0;
                            });
                            _startPlayback(resetInputs: true);
                          },
                        ),
                      if (_input.isNotEmpty) ...[
                        if (_replaysRemaining > 0) const SizedBox(width: 6),
                        _SmallActionButton(
                          icon: CupertinoIcons.delete_left,
                          label: 'Undo',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _input.removeLast());
                          },
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < seqLen; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: i < _input.length
                              ? p.accent.withValues(alpha: 0.14)
                              : p.glassFill,
                          border: Border.all(
                            color: i < _input.length ? p.accent : borderCol,
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: i < _input.length
                            ? LogicShapeGlyph(
                                shape: _input[i],
                                fill: LogicFill.solid,
                                color: p.accent,
                                size: 22,
                              )
                            : Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.textTertiary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var c = 0; c < 3; c++) ...[
                if (c > 0) const SizedBox(width: 8),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final shape = widget.puzzle.palette[r * 3 + c];
                      final canTap = _input.length < seqLen;
                      return Semantics(
                        button: true,
                        label: shape.label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: !canTap
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _input.add(shape));
                                },
                          child: Opacity(
                            opacity: canTap ? 1.0 : 0.5,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 58),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: p.glassFill,
                                border: Border.all(color: borderCol, width: 1.1),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  LogicShapeGlyph(
                                    shape: shape,
                                    fill: LogicFill.solid,
                                    color: p.textPrimary,
                                    size: 20,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    shape.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 14),
        GlassPillButton(
          primary: true,
          onTap: _input.length == seqLen
              ? () => widget.onSubmit(List<LogicShape>.from(_input))
              : null,
          child: const Text('Check Sequence'),
        ),
      ],
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SmallActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.2 : 0.7),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: p.textPrimary),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
