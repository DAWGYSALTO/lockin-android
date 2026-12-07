import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import '../logic/rotating_lock_engine.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';
import '../widgets/rotating_lock_game.dart';

enum _SheetView { menu, confirmPickLock, pickLock, confirmEmergency }

class UnlockOptionsSheet extends StatefulWidget {
  final LockController controller;

  const UnlockOptionsSheet({super.key, required this.controller});

  @override
  State<UnlockOptionsSheet> createState() => _UnlockOptionsSheetState();
}

class _UnlockOptionsSheetState extends State<UnlockOptionsSheet> {
  _SheetView _view = _SheetView.menu;
  String _errorText = '';
  bool _submitting = false;

  Future<void> _onGameFail() async {
    final res = await widget.controller.recordBreakFail();
    if (!mounted) return;
    if (res.roundExhausted == true || res.lockedOut == true) {
      HapticFeedback.heavyImpact();
      Navigator.of(context).pop();
      return;
    }
    if (!res.ok && res.error != null) {
      setState(() => _errorText = res.error!);
    }
  }

  Future<void> _onGameWin() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorText = '';
    });
    final res = await widget.controller.completeBreakLock();
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _errorText = res.error ?? 'Could not unlock.');
    }
  }

  Future<void> _useEmergency() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorText = '';
    });
    final res = await widget.controller.useEmergencyOpen();
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _errorText = res.error ?? 'Could not use emergency open.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = GlassPalette.of(context, locked: true);
        final state = widget.controller.state;
        final breakInfo = state.breakInfo;
        final waitSec = widget.controller.liveWaitRemainingSeconds;
        final emergencyOnly = state.emergencyOnly;
        final pickBlocked = emergencyOnly || breakInfo.lockedOut || waitSec > 0;

        switch (_view) {
          case _SheetView.confirmPickLock:
            if (pickBlocked) {
              return _buildMenuView(
                context,
                p,
                breakInfo,
                waitSec,
                state.emergency,
                emergencyOnly,
              );
            }
            return _buildConfirmPickLockView(context, p, breakInfo);
          case _SheetView.pickLock:
            if (emergencyOnly) {
              return _buildMenuView(
                context,
                p,
                breakInfo,
                waitSec,
                state.emergency,
                emergencyOnly,
              );
            }
            if (breakInfo.lockedOut) {
              return _buildLockedOutView(context, p, breakInfo, state.emergency);
            }
            if (waitSec > 0) {
              return _buildCooldownView(
                context,
                p,
                breakInfo,
                waitSec,
                state.emergency,
              );
            }
            return _buildGameView(context, p, breakInfo);
          case _SheetView.confirmEmergency:
            return _buildConfirmEmergencyView(
              context,
              p,
              state.emergency,
              state.serverNowMs,
            );
          case _SheetView.menu:
            return _buildMenuView(
              context,
              p,
              breakInfo,
              waitSec,
              state.emergency,
              emergencyOnly,
            );
        }
      },
    );
  }

  Widget _buildMenuView(
    BuildContext context,
    GlassPalette p,
    BreakInfo breakInfo,
    int waitSec,
    EmergencyInfo emergency,
    bool emergencyOnly,
  ) {
    final pickBlocked = emergencyOnly || breakInfo.lockedOut || waitSec > 0;
    String pickSubtitle;
    String? pickBadge;
    Color pickBadgeColor = p.accent;

    if (emergencyOnly) {
      pickBadge = 'Emergency only';
      pickBadgeColor = p.danger;
      pickSubtitle =
          'Strict Class Lock active · Only Emergency Open can unlock early.';
    } else if (breakInfo.lockedOut) {
      pickBadge = 'Locked out';
      pickBadgeColor = p.danger;
      pickSubtitle =
          'All ${breakInfo.maxRounds} tries used · Locked out until timer ends.';
    } else if (waitSec > 0) {
      pickBadge = formatClock(waitSec);
      pickBadgeColor = p.accent;
      pickSubtitle =
          'Cooldown active · Try ${breakInfo.round} of ${breakInfo.maxRounds} opens at 00:00';
    } else {
      pickSubtitle =
          'Try ${breakInfo.round} of ${breakInfo.maxRounds} · ${breakInfo.failsRemaining}/${breakInfo.roundMaxFails} fails left';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Unlock Options',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Stay focused until your timer ends, or choose an early exit below.',
          style: TextStyle(fontSize: 13, color: p.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 18),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: pickBlocked
              ? null
              : () => setState(() {
                    _errorText = '';
                    _view = _SheetView.confirmPickLock;
                  }),
          child: Opacity(
            opacity: pickBlocked ? 0.55 : 1.0,
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: p.glassFill,
                border: Border.all(
                  color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.16 : 0.8),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    emergencyOnly
                        ? CupertinoIcons.lock_shield_fill
                        : breakInfo.lockedOut
                            ? CupertinoIcons.lock_slash
                            : waitSec > 0
                                ? CupertinoIcons.hourglass
                                : CupertinoIcons.dial,
                    color: (emergencyOnly || breakInfo.lockedOut)
                        ? p.danger
                        : waitSec > 0
                            ? p.accent
                            : p.textPrimary,
                    size: 22,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Pick the Lock',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                            ),
                            if (pickBadge != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  color: pickBadgeColor.withValues(alpha: 0.15),
                                ),
                                child: Text(
                                  pickBadge,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: pickBadgeColor,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          pickSubtitle,
                          style: TextStyle(fontSize: 12, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (!pickBlocked)
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 16,
                      color: p.textTertiary,
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: emergency.remaining > 0
              ? () => setState(() {
                    _errorText = '';
                    _view = _SheetView.confirmEmergency;
                  })
              : null,
          child: Opacity(
            opacity: emergency.remaining > 0 ? 1.0 : 0.45,
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: p.danger.withValues(alpha: 0.10),
                border: Border.all(color: p.danger.withValues(alpha: 0.28)),
              ),
              child: Row(
                children: [
                  Icon(CupertinoIcons.shield_slash, color: p.danger, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Emergency Open',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.danger,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${emergency.remaining} of ${emergency.limit} seals remaining · Next lock becomes harder to break',
                          style: TextStyle(fontSize: 12, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(CupertinoIcons.chevron_right, size: 16, color: p.danger),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        GlassPillButton(
          primary: true,
          locked: true,
          onTap: () => Navigator.of(context).pop(),
          child: const Text('Keep Phone Locked'),
        ),
      ],
    );
  }

  Widget _buildConfirmPickLockView(
    BuildContext context,
    GlassPalette p,
    BreakInfo breakInfo,
  ) {
    final cooldownSec = breakCooldownSecondsForFailedTry(breakInfo.round);
    final warningText = cooldownSec != null
        ? 'Using all ${breakInfo.roundMaxFails} fails triggers a ${formatDurationLabel(cooldownSec)} cooldown (5m, 10m, 20m, then lockout).'
        : 'Final try: using all ${breakInfo.roundMaxFails} fails locks you out until the timer ends.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Pick the Lock',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Try ${breakInfo.round} of ${breakInfo.maxRounds} · ${breakInfo.failsRemaining}/${breakInfo.roundMaxFails} fails left',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.accent,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '• Hit 15 matching targets in a row to unlock early.',
                style: TextStyle(
                  fontSize: 13,
                  color: p.textPrimary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '• Follow the rule shown above the dial (color, math, or logic).',
                style: TextStyle(
                  fontSize: 13,
                  color: p.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '• $warningText',
                style: TextStyle(
                  fontSize: 13,
                  color: p.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassPillButton(
          primary: true,
          locked: true,
          onTap: () => Navigator.of(context).pop(),
          child: const Text('Keep Phone Locked'),
        ),
        const SizedBox(height: 10),
        GlassPillButton(
          danger: true,
          locked: true,
          onTap: () => setState(() {
            _errorText = '';
            _view = _SheetView.pickLock;
          }),
          child: Text('Start Try ${breakInfo.round} of ${breakInfo.maxRounds}'),
        ),
      ],
    );
  }

  Widget _buildGameView(
    BuildContext context,
    GlassPalette p,
    BreakInfo breakInfo,
  ) {
    final profile = LockDifficultyProfile.breakLock(
      breakInfo.difficultyLevel,
      maxFails: breakInfo.roundMaxFails,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Pick the Lock',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                color: p.textPrimary,
              ),
            ),
            CupertinoButton(
              minimumSize: const Size(44, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: () => setState(() => _view = _SheetView.menu),
              child: Text(
                'Options',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
            ),
          ],
        ),
        if (_errorText.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(_errorText, style: TextStyle(fontSize: 12, color: p.danger)),
        ],
        const SizedBox(height: 8),
        RotatingLockGame(
          profile: profile,
          failsRemaining: breakInfo.failsRemaining,
          maxFails: breakInfo.roundMaxFails,
          roundLabel: 'Try ${breakInfo.round} of ${breakInfo.maxRounds}',
          difficultyLevel: breakInfo.difficultyLevel,
          onFail: _onGameFail,
          onWin: _onGameWin,
        ),
        const SizedBox(height: 12),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(vertical: 10),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Keep Phone Locked',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCooldownView(
    BuildContext context,
    GlassPalette p,
    BreakInfo breakInfo,
    int waitSec,
    EmergencyInfo emergency,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Lock-Pick Cooldown',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
            ),
          ),
          child: Column(
            children: [
              Text(
                'Try ${breakInfo.round} of ${breakInfo.maxRounds} · ${breakInfo.roundMaxFails} fails allowed',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                formatClock(waitSec),
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w200,
                  letterSpacing: -1,
                  color: p.accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Next try opens when the timer reaches 00:00.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassPillButton(
          primary: true,
          locked: true,
          onTap: () => Navigator.of(context).pop(),
          child: const Text('Return to Lock'),
        ),
        if (emergency.remaining > 0) ...[
          const SizedBox(height: 10),
          GlassPillButton(
            danger: true,
            onTap: () => setState(() => _view = _SheetView.confirmEmergency),
            child: const Text('Emergency Open'),
          ),
        ],
      ],
    );
  }

  Widget _buildLockedOutView(
    BuildContext context,
    GlassPalette p,
    BreakInfo breakInfo,
    EmergencyInfo emergency,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Lock-Picking Locked Out',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: p.danger.withValues(alpha: 0.10),
            border: Border.all(color: p.danger.withValues(alpha: 0.28)),
          ),
          child: Column(
            children: [
              Icon(CupertinoIcons.lock_slash, size: 28, color: p.danger),
              const SizedBox(height: 10),
              Text(
                'All ${breakInfo.maxRounds} tries were exhausted. No more lock-picking attempts are possible until your timer ends.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: p.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassPillButton(
          primary: true,
          locked: true,
          onTap: () => Navigator.of(context).pop(),
          child: const Text('Keep Phone Locked'),
        ),
        if (emergency.remaining > 0) ...[
          const SizedBox(height: 10),
          GlassPillButton(
            danger: true,
            onTap: () => setState(() => _view = _SheetView.confirmEmergency),
            child: Text('Emergency Open (${emergency.remaining} left)'),
          ),
        ],
      ],
    );
  }

  Widget _buildConfirmEmergencyView(
    BuildContext context,
    GlassPalette p,
    EmergencyInfo emergency,
    int nowMs,
  ) {
    final after = (emergency.remaining - 1).clamp(0, emergency.limit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Use Emergency Open',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'This ends your active lock immediately, spends 1 weekly seal ($after left until Monday reset in ${formatResetCountdown(emergency.resetsAtMs, nowMs)}), and makes your next lock harder to break.',
          style: TextStyle(fontSize: 13, color: p.textSecondary, height: 1.45),
        ),
        if (_errorText.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(_errorText, style: TextStyle(fontSize: 13, color: p.danger)),
        ],
        const SizedBox(height: 18),
        GlassPillButton(
          primary: true,
          locked: true,
          onTap: () => Navigator.of(context).pop(),
          child: const Text('Keep Lock Active'),
        ),
        const SizedBox(height: 10),
        GlassPillButton(
          danger: true,
          onTap: _submitting ? null : _useEmergency,
          child: Text(_submitting ? 'Unlocking...' : 'Use 1 Emergency Open'),
        ),
      ],
    );
  }
}
