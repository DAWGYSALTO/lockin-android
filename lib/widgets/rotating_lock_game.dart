import 'dart:math' as math;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../logic/rotating_lock_engine.dart';
import '../theme/glass_theme.dart';
import 'glass_surface.dart';

Color slotDisplayColor(LockSlotColor color, {required bool isDark}) {
  return switch (color) {
    LockSlotColor.amber =>
      isDark ? const Color(0xFFF2B44B) : const Color(0xFFD97706),
    LockSlotColor.cyan =>
      isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
    LockSlotColor.rose =>
      isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48),
  };
}

class RotatingLockGame extends StatefulWidget {
  final LockDifficultyProfile profile;
  final int failsRemaining;
  final int maxFails;
  final String roundLabel;
  final int difficultyLevel;
  final VoidCallback onFail;
  final VoidCallback onWin;
  final RotatingLockEngine? engineOverride;

  const RotatingLockGame({
    super.key,
    required this.profile,
    required this.failsRemaining,
    required this.maxFails,
    required this.roundLabel,
    required this.difficultyLevel,
    required this.onFail,
    required this.onWin,
    this.engineOverride,
  });

  @override
  State<RotatingLockGame> createState() => _RotatingLockGameState();
}

class _RotatingLockGameState extends State<RotatingLockGame>
    with SingleTickerProviderStateMixin {
  late RotatingLockEngine _engine;
  late final Ticker _ticker;
  Duration? _lastElapsed;
  bool _won = false;
  double _errorFlash = 0.0;
  double _hitFlash = 0.0;
  String _feedbackText = 'Match rule';

  @override
  void initState() {
    super.initState();
    _engine =
        widget.engineOverride ?? RotatingLockEngine(profile: widget.profile);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(covariant RotatingLockGame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.engineOverride != null &&
        widget.engineOverride != oldWidget.engineOverride) {
      _engine = widget.engineOverride!;
      _won = false;
      _feedbackText = 'Match rule';
    } else if (widget.engineOverride == null &&
        (oldWidget.profile.keysRequired != widget.profile.keysRequired ||
            oldWidget.profile.slotArcDegrees != widget.profile.slotArcDegrees ||
            oldWidget.profile.baseSpeedRadPerSec !=
                widget.profile.baseSpeedRadPerSec)) {
      _engine = RotatingLockEngine(profile: widget.profile);
      _won = false;
      _feedbackText = 'Match rule';
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (!mounted || _won) return;
    if (_lastElapsed == null) {
      _lastElapsed = elapsed;
      return;
    }
    final rawDt = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    final dt = rawDt.clamp(0.0, 0.05);

    if (_errorFlash > 0) {
      _errorFlash = (_errorFlash - dt * 2.6).clamp(0.0, 1.0);
    }
    if (_hitFlash > 0) {
      _hitFlash = (_hitFlash - dt * 3.4).clamp(0.0, 1.0);
    }

    if (widget.failsRemaining <= 0) {
      setState(() {});
      return;
    }

    final tickResult = _engine.advance(dt, DateTime.now());
    if (tickResult == LockTickResult.fullRotationFail) {
      _triggerFail('Missed full turn');
    } else {
      setState(() {});
    }
  }

  void _handleTapDown() {
    if (_won || widget.failsRemaining <= 0) return;
    final res = _engine.tap(DateTime.now());
    switch (res) {
      case LockTapResult.hit:
        HapticFeedback.lightImpact();
        setState(() {
          _hitFlash = 1.0;
          _feedbackText = 'Nice · Reversed';
        });
      case LockTapResult.won:
        HapticFeedback.mediumImpact();
        setState(() {
          _won = true;
          _hitFlash = 1.0;
          _feedbackText = 'Lock picked';
        });
        _ticker.stop();
        widget.onWin();
      case LockTapResult.decoyMiss:
        _triggerFail('Decoy trap');
      case LockTapResult.miss:
        _triggerFail('Missed slot');
    }
  }

  void _triggerFail(String reason) {
    HapticFeedback.heavyImpact();
    setState(() {
      _errorFlash = 1.0;
      _feedbackText = '$reason · Streak reset';
    });
    widget.onFail();
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: true);
    final totalFails = math.max(1, widget.maxFails);
    final failsLeft = widget.failsRemaining.clamp(0, totalFails);
    final promptColor = _engine.promptInkColor != null
        ? slotDisplayColor(_engine.promptInkColor!, isDark: p.isDark)
        : p.textPrimary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact single-line status bar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.roundLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
                if (widget.difficultyLevel > 0) ...[
                  const SizedBox(width: 6),
                  _BannerChip(
                    label: 'Lv.${widget.difficultyLevel}',
                    color: p.accent,
                    bg: p.accent.withValues(alpha: 0.14),
                    border: p.accent.withValues(alpha: 0.35),
                  ),
                ],
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: failsLeft <= 2 ? p.danger : p.accent,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$failsLeft/$totalFails fails left',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: failsLeft <= 2 ? p.danger : p.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Prominent, easy-to-scan rule prompt card
        GlassSurface(
          locked: true,
          elevated: true,
          borderRadius: 22,
          tintOverride: _errorFlash > 0.25
              ? p.danger.withValues(alpha: 0.16)
              : null,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _engine.ruleHeader,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: p.textSecondary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _BannerChip(
                        label: _engine.physicsMode.label,
                        color: p.textSecondary,
                        bg: p.glassFill,
                        border: p.glassBorderTop.withValues(
                          alpha: p.isDark ? 0.14 : 0.6,
                        ),
                      ),
                      if (_engine.isGhostStep) ...[
                        const SizedBox(width: 5),
                        _BannerChip(
                          label: 'Ghost',
                          color: p.accent,
                          bg: p.accent.withValues(alpha: 0.16),
                          border: p.accent.withValues(alpha: 0.45),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: _engine.promptInkColor != null
                          ? const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 3,
                            )
                          : EdgeInsets.zero,
                      decoration: _engine.promptInkColor != null
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: p.isDark
                                  ? Colors.black.withValues(alpha: 0.32)
                                  : Colors.black.withValues(alpha: 0.06),
                            )
                          : null,
                      child: Text(
                        _engine.promptText,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: promptColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Dial + dedicated thumb tap target
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _handleTapDown(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 264,
                height: 264,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(264, 264),
                      painter: _RotatingLockDialPainter(
                        pickAngleRad: _engine.pickAngleRad,
                        slots: _engine.slots,
                        slotArcRad: _engine.slotArcRad,
                        slotVisibility: _engine.slotVisibility,
                        direction: _engine.direction,
                        isFeintReversing: _engine.isFeintReversing,
                        streak: _engine.streak,
                        keysRequired: widget.profile.keysRequired,
                        rotationProgress: _engine.rotationProgress,
                        errorFlash: _errorFlash,
                        hitFlash: _hitFlash,
                        palette: p,
                      ),
                    ),
                    SizedBox(
                      width: 132,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_engine.streak}/${widget.profile.keysRequired}',
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w300,
                              letterSpacing: -1.0,
                              color: _errorFlash > 0.25
                                  ? p.danger
                                  : _won
                                      ? p.success
                                      : p.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _feedbackText,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _errorFlash > 0.25
                                  ? p.danger
                                  : _hitFlash > 0.25
                                      ? p.accent
                                      : p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GlassSurface(
                locked: true,
                elevated: true,
                borderRadius: 999,
                tintOverride: _errorFlash > 0.15
                    ? p.danger.withValues(alpha: 0.22)
                    : p.accent.withValues(alpha: 0.14),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _engine.direction > 0
                          ? CupertinoIcons.arrow_clockwise
                          : CupertinoIcons.arrow_counterclockwise,
                      size: 17,
                      color: p.accent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Tap to Lock',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BannerChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color bg;
  final Color border;

  const _BannerChip({
    required this.label,
    required this.color,
    required this.bg,
    required this.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: bg,
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: color,
        ),
      ),
    );
  }
}

class _RotatingLockDialPainter extends CustomPainter {
  final double pickAngleRad;
  final List<LockEdgeSlot> slots;
  final double slotArcRad;
  final double slotVisibility;
  final int direction;
  final bool isFeintReversing;
  final int streak;
  final int keysRequired;
  final double rotationProgress;
  final double errorFlash;
  final double hitFlash;
  final GlassPalette palette;

  _RotatingLockDialPainter({
    required this.pickAngleRad,
    required this.slots,
    required this.slotArcRad,
    required this.slotVisibility,
    required this.direction,
    required this.isFeintReversing,
    required this.streak,
    required this.keysRequired,
    required this.rotationProgress,
    required this.errorFlash,
    required this.hitFlash,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 6;
    final pipR = outerR - 4;
    final trackR = outerR - 26;
    final innerGlassR = trackR - 26;

    // Subtle frosted glass center plate
    final glassFillPaint = Paint()
      ..color = Color.lerp(
        palette.glassFill,
        palette.danger.withValues(alpha: 0.22),
        errorFlash,
      )!;
    canvas.drawCircle(center, innerGlassR, glassFillPaint);

    final innerBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color =
          palette.glassBorderTop.withValues(alpha: palette.isDark ? 0.16 : 0.75);
    canvas.drawCircle(center, innerGlassR, innerBorderPaint);

    // Outer streak pips
    for (var i = 0; i < keysRequired; i++) {
      final angle = -math.pi / 2 + (i * 2 * math.pi / keysRequired);
      final lit = i < streak;
      final pipPos = Offset(
        center.dx + math.cos(angle) * pipR,
        center.dy + math.sin(angle) * pipR,
      );
      if (lit) {
        final glowPaint = Paint()
          ..color = palette.accent.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas.drawCircle(pipPos, 4.2, glowPaint);
      }
      final pipPaint = Paint()
        ..color = lit
            ? palette.accent
            : palette.textTertiary.withValues(alpha: palette.isDark ? 0.35 : 0.4);
      canvas.drawCircle(pipPos, lit ? 2.8 : 2.0, pipPaint);
    }

    // Track ring
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26.0
      ..color =
          palette.glassBorderTop.withValues(alpha: palette.isDark ? 0.10 : 0.35);
    canvas.drawCircle(center, trackR, trackPaint);

    final trackBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color =
          palette.glassBorderTop.withValues(alpha: palette.isDark ? 0.16 : 0.7);
    canvas.drawCircle(center, trackR + 13, trackBorderPaint);
    canvas.drawCircle(center, trackR - 13, trackBorderPaint);

    // Subtle 1-revolution timeout progress arc along inner rim
    if (rotationProgress > 0.01) {
      final progColor = rotationProgress > 0.72
          ? palette.danger.withValues(alpha: 0.75)
          : palette.textSecondary.withValues(alpha: 0.45);
      final progPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = progColor;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: innerGlassR + 4),
        -math.pi / 2,
        2 * math.pi * rotationProgress * direction,
        false,
        progPaint,
      );
    }

    // 3 colored numbered arcs (Amber, Cyan, Rose), faded by slotVisibility
    final vis = slotVisibility.clamp(0.08, 1.0);
    for (final slot in slots) {
      final slotColor = slotDisplayColor(slot.color, isDark: palette.isDark);
      final slotStart = slot.angleRad - slotArcRad / 2;

      final slotGlow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28.0
        ..strokeCap = StrokeCap.butt
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
        ..color = slotColor.withValues(alpha: (0.28 + hitFlash * 0.18) * vis);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trackR),
        slotStart,
        slotArcRad,
        false,
        slotGlow,
      );

      final slotPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 25.0
        ..strokeCap = StrokeCap.butt
        ..color = slotColor.withValues(alpha: 0.92 * vis);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trackR),
        slotStart,
        slotArcRad,
        false,
        slotPaint,
      );

      final edgeMarkerPaint = Paint()
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.9 * vis);
      for (final edgeAngle in [slotStart, slotStart + slotArcRad]) {
        final p1 = Offset(
          center.dx + math.cos(edgeAngle) * (trackR - 13),
          center.dy + math.sin(edgeAngle) * (trackR - 13),
        );
        final p2 = Offset(
          center.dx + math.cos(edgeAngle) * (trackR + 13),
          center.dy + math.sin(edgeAngle) * (trackR + 13),
        );
        canvas.drawLine(p1, p2, edgeMarkerPaint);
      }

      // Crisp 2-digit number painted along each arc's radial midpoint
      final textPainter = TextPainter(
        text: TextSpan(
          text: '${slot.numberValue}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: (palette.isDark ? const Color(0xFF090A0D) : Colors.white)
                .withValues(alpha: vis),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final midPoint = Offset(
        center.dx + math.cos(slot.angleRad) * trackR,
        center.dy + math.sin(slot.angleRad) * trackR,
      );
      textPainter.paint(
        canvas,
        Offset(
          midPoint.dx - textPainter.width / 2,
          midPoint.dy - textPainter.height / 2,
        ),
      );
    }

    // Sweeping metallic pick needle with specular glow
    final needleColor = errorFlash > 0.2
        ? palette.danger
        : isFeintReversing
            ? palette.accent
            : palette.isDark
                ? const Color(0xFFF7F8FA)
                : const Color(0xFF111318);
    final needleInner = Offset(
      center.dx + math.cos(pickAngleRad) * (innerGlassR + 3),
      center.dy + math.sin(pickAngleRad) * (innerGlassR + 3),
    );
    final needleOuter = Offset(
      center.dx + math.cos(pickAngleRad) * (trackR + 15),
      center.dy + math.sin(pickAngleRad) * (trackR + 15),
    );

    final needleGlow = Paint()
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
      ..color = (errorFlash > 0.2 ? palette.danger : Colors.white)
          .withValues(alpha: 0.45);
    canvas.drawLine(needleInner, needleOuter, needleGlow);

    final needlePaint = Paint()
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = needleColor;
    canvas.drawLine(needleInner, needleOuter, needlePaint);

    // Specular tip dot
    final tipPaint = Paint()
      ..color = palette.isDark ? Colors.white : palette.accent;
    canvas.drawCircle(needleOuter, 2.8, tipPaint);
  }

  @override
  bool shouldRepaint(covariant _RotatingLockDialPainter oldDelegate) {
    return oldDelegate.pickAngleRad != pickAngleRad ||
        oldDelegate.slots != slots ||
        oldDelegate.slotArcRad != slotArcRad ||
        oldDelegate.slotVisibility != slotVisibility ||
        oldDelegate.direction != direction ||
        oldDelegate.isFeintReversing != isFeintReversing ||
        oldDelegate.streak != streak ||
        oldDelegate.rotationProgress != rotationProgress ||
        oldDelegate.errorFlash != errorFlash ||
        oldDelegate.hitFlash != hitFlash ||
        oldDelegate.palette != palette;
  }
}
