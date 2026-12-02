import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import 'glass_surface.dart';

/// Computes a clean rounded Y-axis ceiling in hours (`>= 2.0`), rounded up to
/// the next `1.0` when `<= 6h` or the next `2.0` above `6h`.
double computeScreenTimeYAxisMaxHours(List<ScreenTimeDayPoint> days) {
  var maxSeconds = 0;
  for (final day in days) {
    if (day.screenTimeSeconds > maxSeconds) {
      maxSeconds = day.screenTimeSeconds;
    }
  }
  final maxHours = maxSeconds / 3600.0;
  if (maxHours <= 2.0) return 2.0;
  if (maxHours <= 6.0) {
    return maxHours.ceilToDouble();
  }
  return (maxHours / 2.0).ceilToDouble() * 2.0;
}

/// Maps a local horizontal coordinate inside the chart plot area to the nearest
/// point index clamped to `[0, count - 1]`.
int nearestChartIndex(
  double localX,
  double chartLeft,
  double chartWidth,
  int count,
) {
  if (count <= 1 || chartWidth <= 0) return 0;
  final t = ((localX - chartLeft) / chartWidth).clamp(0.0, 1.0);
  return (t * (count - 1)).round().clamp(0, count - 1);
}

class ScreenTimeChartCard extends StatefulWidget {
  final LockController controller;

  const ScreenTimeChartCard({super.key, required this.controller});

  @override
  State<ScreenTimeChartCard> createState() => _ScreenTimeChartCardState();
}

class _ScreenTimeChartCardState extends State<ScreenTimeChartCard> {
  static const double _chartLeftPadding = 34.0;
  static const double _chartRightPadding = 10.0;

  int? _selectedIndex;
  int _lastReportedDaysLength = 0;

  void _selectRange(int days) {
    if (widget.controller.screenTimeDays == days) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = null);
    widget.controller.loadScreenTime(days: days);
  }

  void _updateScrub(
    double localX,
    double chartLeft,
    double chartWidth,
    int count,
  ) {
    if (count <= 0) return;
    final idx = nearestChartIndex(localX, chartLeft, chartWidth, count);
    if (_selectedIndex != idx) {
      HapticFeedback.selectionClick();
      setState(() => _selectedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final report = widget.controller.screenTime;
        final activeDaysRange = widget.controller.screenTimeDays;

        if (_lastReportedDaysLength != report.days.length) {
          _lastReportedDaysLength = report.days.length;
          if (_selectedIndex != null &&
              (report.days.isEmpty || _selectedIndex! >= report.days.length)) {
            _selectedIndex = null;
          }
        }

        return GlassSurface(
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Screen Time',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: p.textPrimary,
                    ),
                  ),
                  _RangeSwitcher(
                    selectedDays: activeDaysRange,
                    onSelect: _selectRange,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (!report.hasPermission)
                _buildOnboarding(p)
              else
                _buildChartContent(p, report),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOnboarding(GlassPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 82,
          child: CustomPaint(
            painter: _DecorativeWavePainter(palette: p),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Connect Phone Screen Time',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Allow Usage Access to graph your daily phone screen time locally. Runs 100% offline.',
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        GlassPillButton(
          primary: true,
          onTap: widget.controller.openUsageAccessSettings,
          child: const Text('Enable Usage Access'),
        ),
      ],
    );
  }

  Widget _buildChartContent(GlassPalette p, ScreenTimeReport report) {
    final days = report.days;
    final hasDays = days.isNotEmpty;
    final activeIndex = hasDays
        ? (_selectedIndex ?? (days.length - 1)).clamp(0, days.length - 1)
        : 0;
    final activePoint = hasDays ? days[activeIndex] : null;
    final activeSeconds =
        activePoint?.screenTimeSeconds ?? report.todaySeconds;
    final isTodaySelected = !hasDays || activeIndex == days.length - 1;
    final caption = activePoint == null
        ? 'Today'
        : isTodaySelected
            ? 'Today · ${activePoint.shortDate}'
            : '${activePoint.dayLabel}, ${activePoint.shortDate}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatDurationLabel(activeSeconds),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.8,
                      height: 1.08,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  _MiniStatPill(
                    label: 'Avg ${formatDurationLabel(report.averageSeconds)}',
                  ),
                  _MiniStatPill(
                    label: 'Peak ${formatDurationLabel(report.peakSeconds)}',
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 188,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final chartLeft = _chartLeftPadding;
              final chartRight = math.max(chartLeft + 1.0, width - _chartRightPadding);
              final chartWidth = chartRight - chartLeft;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => _updateScrub(
                  details.localPosition.dx,
                  chartLeft,
                  chartWidth,
                  days.length,
                ),
                onHorizontalDragStart: (details) => _updateScrub(
                  details.localPosition.dx,
                  chartLeft,
                  chartWidth,
                  days.length,
                ),
                onHorizontalDragUpdate: (details) => _updateScrub(
                  details.localPosition.dx,
                  chartLeft,
                  chartWidth,
                  days.length,
                ),
                child: CustomPaint(
                  size: Size(width, 188),
                  painter: _ScreenTimeLinePainter(
                    days: days,
                    activeIndex: activeIndex,
                    averageSeconds: report.averageSeconds,
                    palette: p,
                    chartLeft: _chartLeftPadding,
                    chartRightPadding: _chartRightPadding,
                  ),
                ),
              );
            },
          ),
        ),
        if (report.topApps.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            height: 1,
            color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.10 : 0.55),
          ),
          const SizedBox(height: 12),
          Text(
            'Most Used',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          ..._buildTopAppRows(p, report.topApps),
        ],
      ],
    );
  }

  List<Widget> _buildTopAppRows(
    GlassPalette p,
    List<AppScreenTimeEntry> apps,
  ) {
    final visible = apps.take(3).toList();
    var maxAppSeconds = 0;
    for (final app in visible) {
      if (app.screenTimeSeconds > maxAppSeconds) {
        maxAppSeconds = app.screenTimeSeconds;
      }
    }

    return List.generate(visible.length, (index) {
      final app = visible[index];
      final ratio = maxAppSeconds > 0
          ? (app.screenTimeSeconds / maxAppSeconds).clamp(0.05, 1.0)
          : 0.0;
      return Padding(
        padding: EdgeInsets.only(bottom: index == visible.length - 1 ? 0 : 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    app.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  formatDurationLabel(app.screenTimeSeconds),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            LayoutBuilder(
              builder: (context, constraints) {
                return Container(
                  height: 5,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: p.textTertiary.withValues(alpha: p.isDark ? 0.16 : 0.14),
                  ),
                  alignment: Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    height: 5,
                    width: constraints.maxWidth * ratio,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        colors: [
                          p.accent.withValues(alpha: 0.92),
                          Color.lerp(p.accent, Colors.white, p.isDark ? 0.35 : 0.15)!
                              .withValues(alpha: 0.85),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
    });
  }
}

class _RangeSwitcher extends StatelessWidget {
  final int selectedDays;
  final ValueChanged<int> onSelect;

  const _RangeSwitcher({
    required this.selectedDays,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: p.isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05),
        border: Border.all(
          color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.75),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _RangeChip(
            label: '7D',
            selected: selectedDays == 7,
            onTap: () => onSelect(7),
          ),
          const SizedBox(width: 2),
          _RangeChip(
            label: '30D',
            selected: selectedDays == 30,
            onTap: () => onSelect(30),
          ),
        ],
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RangeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 30),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: selected
              ? (p.isDark ? Colors.white.withValues(alpha: 0.16) : Colors.white)
              : Colors.transparent,
          boxShadow: selected && !p.isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? p.textPrimary : p.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  final String label;

  const _MiniStatPill({required this.label});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: p.isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.045),
        border: Border.all(
          color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.12 : 0.7),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: p.textSecondary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _DecorativeWavePainter extends CustomPainter {
  final GlassPalette palette;

  const _DecorativeWavePainter({required this.palette});

  @override
  void paint(Canvas canvas, Size size) {
    const samples = [0.28, 0.56, 0.42, 0.74, 0.48, 0.84, 0.62];
    const topPad = 10.0;
    const bottomPad = 10.0;
    final chartHeight = (size.height - topPad - bottomPad).clamp(1.0, double.infinity);

    final gridPaint = Paint()
      ..color = palette.textTertiary.withValues(alpha: palette.isDark ? 0.14 : 0.16)
      ..strokeWidth = 1.0;

    for (final t in [0.0, 0.5, 1.0]) {
      final y = topPad + chartHeight * t;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final points = List<Offset>.generate(samples.length, (i) {
      final x = size.width * (i / (samples.length - 1));
      final y = topPad + chartHeight * (1.0 - samples[i]);
      return Offset(x, y);
    });

    final curvePath = _buildMonotonePath(points, topPad, topPad + chartHeight);
    final areaPath = Path.from(curvePath)
      ..lineTo(points.last.dx, topPad + chartHeight)
      ..lineTo(points.first.dx, topPad + chartHeight)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          palette.accent.withValues(alpha: palette.isDark ? 0.18 : 0.14),
          palette.accent.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, chartHeight));
    canvas.drawPath(areaPath, areaPaint);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = palette.accent.withValues(alpha: palette.isDark ? 0.45 : 0.42);
    canvas.drawPath(curvePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _DecorativeWavePainter oldDelegate) {
    return oldDelegate.palette.isDark != palette.isDark ||
        oldDelegate.palette.accent != palette.accent;
  }
}

class _ScreenTimeLinePainter extends CustomPainter {
  final List<ScreenTimeDayPoint> days;
  final int activeIndex;
  final int averageSeconds;
  final GlassPalette palette;
  final double chartLeft;
  final double chartRightPadding;

  const _ScreenTimeLinePainter({
    required this.days,
    required this.activeIndex,
    required this.averageSeconds,
    required this.palette,
    required this.chartLeft,
    required this.chartRightPadding,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const chartTop = 12.0;
    final chartBottom = size.height - 24.0;
    final chartHeight = (chartBottom - chartTop).clamp(1.0, double.infinity);
    final chartRight = math.max(chartLeft + 1.0, size.width - chartRightPadding);
    final chartWidth = chartRight - chartLeft;

    final maxHours = computeScreenTimeYAxisMaxHours(days);
    final maxSeconds = maxHours * 3600.0;

    // 1. Horizontal gridlines & Y-axis labels (max, mid, 0h)
    final gridPaint = Paint()
      ..color = palette.textTertiary.withValues(alpha: palette.isDark ? 0.16 : 0.18)
      ..strokeWidth = 1.0;

    final yTicks = <({double ratio, String label})>[
      (ratio: 1.0, label: _formatAxisHours(maxHours)),
      (ratio: 0.5, label: _formatAxisHours(maxHours / 2.0)),
      (ratio: 0.0, label: '0h'),
    ];

    for (final tick in yTicks) {
      final y = chartBottom - tick.ratio * chartHeight;
      canvas.drawLine(Offset(chartLeft, y), Offset(chartRight, y), gridPaint);
      _paintText(
        canvas,
        tick.label,
        Offset(0, y),
        maxWidth: chartLeft - 8,
        align: TextAlign.right,
        verticalCenter: true,
        color: palette.textTertiary,
        fontSize: 10,
        fontWeight: FontWeight.w500,
      );
    }

    // 2. Dashed average reference line
    if (averageSeconds > 0 && maxSeconds > 0) {
      final avgRatio = (averageSeconds / maxSeconds).clamp(0.0, 1.0);
      final avgY = chartBottom - avgRatio * chartHeight;
      final dashPaint = Paint()
        ..color = palette.textSecondary.withValues(alpha: palette.isDark ? 0.30 : 0.34)
        ..strokeWidth = 1.0;
      const dashWidth = 4.0;
      const dashSpace = 4.0;
      var x = chartLeft;
      while (x < chartRight) {
        final nextX = math.min(x + dashWidth, chartRight);
        canvas.drawLine(Offset(x, avgY), Offset(nextX, avgY), dashPaint);
        x += dashWidth + dashSpace;
      }
    }

    if (days.isEmpty) return;

    final points = List<Offset>.generate(days.length, (i) {
      final x = days.length == 1
          ? chartLeft + chartWidth / 2.0
          : chartLeft + (i / (days.length - 1)) * chartWidth;
      final ratio = maxSeconds > 0
          ? (days[i].screenTimeSeconds / maxSeconds).clamp(0.0, 1.0)
          : 0.0;
      final y = chartBottom - ratio * chartHeight;
      return Offset(x, y);
    });

    // 3. Monotone cubic Bezier curve + translucent area gradient
    if (points.length >= 2) {
      final linePath = _buildMonotonePath(points, chartTop, chartBottom);
      final areaPath = Path.from(linePath)
        ..lineTo(points.last.dx, chartBottom)
        ..lineTo(points.first.dx, chartBottom)
        ..close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.accent.withValues(alpha: palette.isDark ? 0.28 : 0.20),
            palette.accent.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromLTWH(chartLeft, chartTop, chartWidth, chartHeight),
        );
      canvas.drawPath(areaPath, areaPaint);

      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.accent.withValues(alpha: palette.isDark ? 0.16 : 0.12);
      canvas.drawPath(linePath, glowPaint);

      final highlight =
          Color.lerp(palette.accent, Colors.white, palette.isDark ? 0.48 : 0.24)!;
      final linePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            palette.accent,
            highlight,
            palette.accent,
          ],
        ).createShader(
          Rect.fromLTWH(chartLeft, chartTop, chartWidth, chartHeight),
        );
      canvas.drawPath(linePath, linePaint);
    }

    // 4. Crosshair + data point nodes
    final safeActive = activeIndex.clamp(0, points.length - 1);
    final activePt = points[safeActive];

    final crosshairPaint = Paint()
      ..color = (palette.isDark ? Colors.white : palette.accent)
          .withValues(alpha: palette.isDark ? 0.26 : 0.30)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(activePt.dx, chartTop),
      Offset(activePt.dx, chartBottom),
      crosshairPaint,
    );

    if (days.length <= 10) {
      final dotFill = Paint()
        ..color = palette.isDark ? palette.canvas : Colors.white
        ..style = PaintingStyle.fill;
      final dotStroke = Paint()
        ..color = palette.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      for (var i = 0; i < points.length; i++) {
        if (i == safeActive) continue;
        canvas.drawCircle(points[i], 3.0, dotFill);
        canvas.drawCircle(points[i], 3.0, dotStroke);
      }
    }

    // Active node highlight
    canvas.drawCircle(
      activePt,
      8.0,
      Paint()..color = palette.accent.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      activePt,
      4.5,
      Paint()..color = palette.isDark ? Colors.white : palette.accent,
    );
    canvas.drawCircle(
      activePt,
      4.5,
      Paint()
        ..color = palette.isDark ? palette.accent : Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // 5. Bottom X-axis labels
    final labelY = chartBottom + 7.0;
    if (days.length <= 7) {
      for (var i = 0; i < days.length; i++) {
        final isActive = i == safeActive;
        _paintCenteredXLabel(
          canvas,
          days[i].dayLabel,
          points[i].dx,
          labelY,
          chartLeft,
          chartRight,
          color: isActive ? palette.textPrimary : palette.textTertiary,
          fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
        );
      }
    } else {
      final n = days.length;
      final indices = <int>{
        0,
        (n - 1) ~/ 4,
        (n - 1) ~/ 2,
        (3 * (n - 1)) ~/ 4,
        n - 1,
      }.toList()
        ..sort();
      for (final idx in indices) {
        final isActive = idx == safeActive;
        _paintCenteredXLabel(
          canvas,
          days[idx].shortDate,
          points[idx].dx,
          labelY,
          chartLeft,
          chartRight,
          color: isActive ? palette.textPrimary : palette.textTertiary,
          fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
        );
      }
    }
  }

  String _formatAxisHours(double hours) {
    if ((hours - hours.roundToDouble()).abs() < 0.05) {
      return '${hours.round()}h';
    }
    return '${hours.toStringAsFixed(1)}h';
  }

  void _paintCenteredXLabel(
    Canvas canvas,
    String text,
    double centerX,
    double topY,
    double minLeft,
    double maxRight, {
    required Color color,
    required FontWeight fontWeight,
  }) {
    if (text.isEmpty) return;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: fontWeight,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final x = (centerX - tp.width / 2.0)
        .clamp(
          minLeft - 4.0,
          math.max(minLeft - 4.0, maxRight - tp.width),
        )
        .toDouble();
    tp.paint(canvas, Offset(x, topY));
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset origin, {
    required double maxWidth,
    required TextAlign align,
    required bool verticalCenter,
    required Color color,
    required double fontSize,
    required FontWeight fontWeight,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(minWidth: maxWidth, maxWidth: maxWidth);
    final dy = verticalCenter ? origin.dy - tp.height / 2.0 : origin.dy;
    tp.paint(canvas, Offset(origin.dx, dy));
  }

  @override
  bool shouldRepaint(covariant _ScreenTimeLinePainter oldDelegate) {
    return oldDelegate.days != days ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.averageSeconds != averageSeconds ||
        oldDelegate.palette.isDark != palette.isDark ||
        oldDelegate.palette.accent != palette.accent;
  }
}

/// Builds a Fritsch-Carlson monotone cubic Bezier path across [points],
/// clamping control points within [minY, maxY] so the curve never overshoots.
Path _buildMonotonePath(List<Offset> points, double minY, double maxY) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  final n = points.length;
  if (n < 2) return path;

  final dx = List<double>.filled(n - 1, 0.0);
  final m = List<double>.filled(n - 1, 0.0);
  for (var i = 0; i < n - 1; i++) {
    final deltaX = points[i + 1].dx - points[i].dx;
    dx[i] = deltaX;
    m[i] = deltaX.abs() < 1e-9 ? 0.0 : (points[i + 1].dy - points[i].dy) / deltaX;
  }

  final d = List<double>.filled(n, 0.0);
  d[0] = m[0];
  d[n - 1] = m[n - 2];
  for (var i = 1; i < n - 1; i++) {
    if (m[i - 1] * m[i] <= 0.0) {
      d[i] = 0.0;
    } else {
      d[i] = (m[i - 1] + m[i]) * 0.5;
    }
  }

  for (var i = 0; i < n - 1; i++) {
    if (m[i].abs() < 1e-9) {
      d[i] = 0.0;
      d[i + 1] = 0.0;
    } else {
      final alpha = d[i] / m[i];
      final beta = d[i + 1] / m[i];
      final sq = alpha * alpha + beta * beta;
      if (sq > 9.0) {
        final tau = 3.0 / math.sqrt(sq);
        d[i] = tau * alpha * m[i];
        d[i + 1] = tau * beta * m[i];
      }
    }
  }

  for (var i = 0; i < n - 1; i++) {
    final segmentDx = dx[i];
    final c1x = points[i].dx + segmentDx / 3.0;
    final c1y = (points[i].dy + d[i] * segmentDx / 3.0).clamp(minY, maxY);
    final c2x = points[i + 1].dx - segmentDx / 3.0;
    final c2y = (points[i + 1].dy - d[i + 1] * segmentDx / 3.0).clamp(minY, maxY);
    path.cubicTo(c1x, c1y, c2x, c2y, points[i + 1].dx, points[i + 1].dy);
  }

  return path;
}
