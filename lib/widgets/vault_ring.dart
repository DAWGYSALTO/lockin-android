import 'dart:math' as math;
import 'dart:ui';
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

    return Container(
      width: 288,
      height: 288,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: p.isDark ? const Color(0x7A040302) : const Color(0x38281A0D),
            blurRadius: 36,
            spreadRadius: 2,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Circular frosted focal plate isolates the countdown cleanly over the sharp photo
          ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                width: 288,
                height: 288,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.15),
                    radius: 0.92,
                    colors: p.isDark
                        ? const [
                            Color(0xC714100C),
                            Color(0xAD110D09),
                            Color(0x9E0D0A07),
                          ]
                        : const [
                            Color(0xD6EDE3D2),
                            Color(0xC4E8DDC9),
                            Color(0xB8E0D2BC),
                          ],
                  ),
                  border: Border.all(
                    color: p.isDark
                        ? const Color(0x47FFF5E0)
                        : const Color(0xBAFFF1D7),
                    width: 0.65,
                  ),
                ),
              ),
            ),
          ),
          CustomPaint(
            size: const Size(276, 276),
            painter: _VaultRingPainter(
              progress: progress,
              accent: p.accent,
              track: p.isDark
                  ? const Color(0x2EFFF4E7)
                  : const Color(0x242A1E12),
              tickColor: p.isDark
                  ? const Color(0x66E8DDC9)
                  : const Color(0x595F5143),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: p.accent.withValues(alpha: 0.16),
                    border: Border.all(
                      color: p.accent.withValues(alpha: 0.34),
                      width: 0.65,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.lock_fill, size: 11, color: p.accent),
                      const SizedBox(width: 5),
                      Text(
                        modeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    clockText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compact ? 40 : 58,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1.4,
                      height: 1.04,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      shadows: p.isDark
                          ? const [
                              Shadow(
                                color: Color(0x88000000),
                                blurRadius: 14,
                                offset: Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Unlocks $unlockTime',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: p.textSecondary,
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
      tickPaint.strokeWidth = isMajor ? 1.5 : 0.9;
      tickPaint.color = isMajor
          ? accent.withValues(alpha: 0.72)
          : tickColor;
      final r1 = outerR - (isMajor ? 7.5 : 4.0);
      final p1 = Offset(center.dx + math.cos(angle) * r1, center.dy + math.sin(angle) * r1);
      final p2 = Offset(center.dx + math.cos(angle) * outerR, center.dy + math.sin(angle) * outerR);
      canvas.drawLine(p1, p2, tickPaint);
    }

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = track;
    canvas.drawCircle(center, ringR, trackPaint);

    if (progress > 0) {
      final sweep = 2 * math.pi * progress;
      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..color = accent.withValues(alpha: 0.34);

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringR),
        -math.pi / 2,
        sweep,
        false,
        glowPaint,
      );

      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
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
