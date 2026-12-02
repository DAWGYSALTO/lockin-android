import 'dart:math' as math;
import 'package:cupertino_ui/cupertino_ui.dart';
import '../theme/glass_theme.dart';

class VaultRing extends StatelessWidget {
  final int remainingSeconds;
  final int totalDurationSeconds;
  final int endsAtMs;
  final int serverNowMs;
  final String modeLabel;

  const VaultRing({
    super.key,
    required this.remainingSeconds,
    required this.totalDurationSeconds,
    required this.endsAtMs,
    required this.serverNowMs,
    required this.modeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: true);
    final safeTotal = math.max(1, totalDurationSeconds);
    final progress = (remainingSeconds / safeTotal).clamp(0.0, 1.0);
    final clockText = formatClock(remainingSeconds);
    final compact = clockText.length > 8;
    final unlockTime = formatUnlockTarget(
      DateTime.fromMillisecondsSinceEpoch(endsAtMs),
      DateTime.fromMillisecondsSinceEpoch(serverNowMs),
    );

    return SizedBox(
      width: 276,
      height: 276,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(276, 276),
            painter: _VaultRingPainter(
              progress: progress,
              accent: p.accent,
              track: p.glassBorderTop.withValues(alpha: p.isDark ? 0.16 : 0.45),
              tickColor: p.textTertiary.withValues(alpha: p.isDark ? 0.35 : 0.4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 34),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  clockText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: compact ? 36 : 52,
                    fontWeight: FontWeight.w200,
                    letterSpacing: -1.4,
                    height: 1.05,
                    color: p.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Unlocks $unlockTime',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: p.accent.withValues(alpha: 0.13),
                    border: Border.all(
                      color: p.accent.withValues(alpha: 0.28),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.lock_fill, size: 12, color: p.accent),
                      const SizedBox(width: 6),
                      Text(
                        modeLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VaultRingPainter extends CustomPainter {
  final double progress;
  final Color accent;
  final Color track;
  final Color tickColor;

  _VaultRingPainter({
    required this.progress,
    required this.accent,
    required this.track,
    required this.tickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 4;
    final ringR = outerR - 14;

    final tickPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..color = tickColor;

    for (var i = 0; i < 60; i++) {
      final angle = -math.pi / 2 + (i * 2 * math.pi / 60);
      final isMajor = i % 5 == 0;
      tickPaint.strokeWidth = isMajor ? 1.4 : 0.9;
      final r1 = outerR - (isMajor ? 7.0 : 4.0);
      final p1 = Offset(center.dx + math.cos(angle) * r1, center.dy + math.sin(angle) * r1);
      final p2 = Offset(center.dx + math.cos(angle) * outerR, center.dy + math.sin(angle) * outerR);
      canvas.drawLine(p1, p2, tickPaint);
    }

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = track;
    canvas.drawCircle(center, ringR, trackPaint);

    if (progress > 0) {
      final sweep = 2 * math.pi * progress;
      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
        ..color = accent.withValues(alpha: 0.25);

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringR),
        -math.pi / 2,
        sweep,
        false,
        glowPaint,
      );

      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..color = accent;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringR),
        -math.pi / 2,
        sweep,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VaultRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accent != accent ||
        oldDelegate.track != track;
  }
}
