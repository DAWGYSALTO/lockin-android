 import 'dart:async';
import 'package:cupertino_ui/cupertino_ui.dart';
import '../logic/earn_seal_math_engine.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';

class SealsScreen extends StatelessWidget {
  final LockController controller;

  const SealsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final emergency = controller.state.emergency;
        final cooldownSec = controller.liveEarnCooldownSeconds;
        final maxBonusReached = emergency.earnedBonus >= 5;
        final nowMs = DateTime.now().millisecondsSinceEpoch;

        final slotRows = <List<int>>[];
        for (var i = 0; i < emergency.limit; i += 5) {
          final end = (i + 5).clamp(0, emergency.limit);
          slotRows.add([for (var j = i; j < end; j++) j]);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSurface(
                borderRadius: 28,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Weekly Emergency Seals',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          '${emergency.remaining}/${emergency.limit}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.accent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ...slotRows.asMap().entries.map((rowEntry) {
                      final rowIdx = rowEntry.key;
                      final row = rowEntry.value;
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: rowIdx == slotRows.length - 1 ? 0 : 8,
                        ),
                        child: Row(
                          children: row.map((idx) {
                            final intact = idx < emergency.remaining;
                            return Expanded(
                              child: Container(
                                height: 36,
                                margin: EdgeInsets.only(
                                  right: idx == row.last ? 0 : 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  color: intact
                                      ? p.accent.withValues(alpha: 0.16)
                                      : p.glassFill,
                                  border: Border.all(
                                    color: intact
                                        ? p.accent.withValues(alpha: 0.45)
                                        : p.glassBorderTop.withValues(
                                            alpha: p.isDark ? 0.10 : 0.5,
                                          ),
                                  ),
                                ),
                                child: Center(
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: intact
                                          ? p.accent
                                          : p.textTertiary
                                              .withValues(alpha: 0.35),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: p.glassFill,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                CupertinoIcons.clock,
                                size: 15,
                                color: p.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Resets Monday',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            formatResetCountdown(emergency.resetsAtMs, nowMs),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Emergency opens unlock your phone immediately without picking the Rotating Lock, but using one makes the next lock harder to break. Five base seals refresh every Monday at 00:00 UTC.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassSurface(
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Earn +1 Emergency Seal',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: p.accent.withValues(alpha: 0.14),
                          ),
                          child: Text(
                            '+${emergency.earnedBonus}/5 bonus',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: p.accent,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Solve 6 intermediate math problems · 3 mistakes allowed',
                      style: TextStyle(
                        fontSize: 13,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    GlassPillButton(
                      primary: !controller.state.isLocked &&
                          !maxBonusReached &&
                          cooldownSec == 0,
                      onTap: (controller.state.isLocked ||
                              maxBonusReached ||
                              cooldownSec > 0)
                          ? null
                          : () => showGlassSheet(
                                context: context,
                                builder: (_) => _EarnSealChallengeSheet(
                                  controller: controller,
                                ),
                              ),
                      child: Text(
                        controller.state.isLocked
                            ? 'Available While Unlocked'
                            : maxBonusReached
                                ? 'Weekly Bonus Cap Reached (5/5)'
                                : cooldownSec > 0
                                    ? 'Retry in ${formatClock(cooldownSec)}'
                                    : 'Start Math Challenge',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassSurface(
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Usage Log',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (emergency.history.isEmpty)
                      Text(
                        'No emergency opens used yet. All ${emergency.limit} seals are intact.',
                        style: TextStyle(fontSize: 13, color: p.textSecondary),
                      )
                    else
                      ...emergency.history.map((entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: p.glassFill,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        formatDateTime(entry.usedAtMs),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        entry.mode == 'full_phone'
                                            ? 'Full Phone lock'
                                            : entry.appNames.join(', '),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    formatDurationLabel(entry.durationSeconds),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: p.textSecondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _EarnChallengeState { playing, won, failed }

class _EarnSealChallengeSheet extends StatefulWidget {
  final LockController controller;

  const _EarnSealChallengeSheet({required this.controller});

  @override
  State<_EarnSealChallengeSheet> createState() =>
      _EarnSealChallengeSheetState();
}

class _EarnSealChallengeSheetState extends State<_EarnSealChallengeSheet> {
  final EarnSealMathEngine _engine = EarnSealMathEngine();
  final TextEditingController _answerController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  _EarnChallengeState _challengeState = _EarnChallengeState.playing;
  String? _feedbackText;
  bool _feedbackIsError = false;
  Timer? _closeTimer;

  @override
  void dispose() {
    _closeTimer?.cancel();
    _answerController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_challengeState != _EarnChallengeState.playing) return;
    final parsed = _engine.parseAnswer(_answerController.text);
    if (parsed == null) {
      setState(() {
        _feedbackText = 'Enter a whole number';
        _feedbackIsError = true;
      });
      return;
    }

    final outcome = _engine.submitAnswer(parsed);
    switch (outcome) {
      case MathSubmitOutcome.won:
        setState(() => _challengeState = _EarnChallengeState.won);
        await widget.controller.awardEmergencyOpen();
        if (!mounted) return;
        _closeTimer = Timer(const Duration(milliseconds: 900), () {
          if (mounted) Navigator.of(context).pop();
        });
      case MathSubmitOutcome.correct:
        _answerController.clear();
        setState(() {
          _feedbackText = 'Correct! Next problem';
          _feedbackIsError = false;
        });
        _focusNode.requestFocus();
      case MathSubmitOutcome.wrong:
        _answerController.clear();
        setState(() {
          _feedbackText = 'Not quite · New problem loaded';
          _feedbackIsError = true;
        });
        _focusNode.requestFocus();
      case MathSubmitOutcome.failed:
        setState(() => _challengeState = _EarnChallengeState.failed);
        await widget.controller.recordEarnChallengeFailed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    if (widget.controller.state.isLocked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Unavailable While Locked',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Math Challenge is only available when your phone is unlocked.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: p.textSecondary),
          ),
          const SizedBox(height: 18),
          GlassPillButton(
            primary: true,
            onTap: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    }

    if (_challengeState == _EarnChallengeState.won) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CupertinoIcons.checkmark_seal_fill, size: 44, color: p.success),
          const SizedBox(height: 12),
          Text(
            'Seal Earned',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '+1 Emergency Seal has been added to your weekly allowance.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: p.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 18),
          GlassPillButton(
            primary: true,
            onTap: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      );
    }

    if (_challengeState == _EarnChallengeState.failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CupertinoIcons.xmark_circle, size: 42, color: p.danger),
          const SizedBox(height: 12),
          Text(
            'Challenge Failed',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Out of attempts. A 2m cooldown is active before you can try again.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: p.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 18),
          GlassPillButton(
            primary: true,
            onTap: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    }

    final solved = _engine.solvedCount;
    final mistakesLeft = _engine.mistakesRemaining;
    final problem = _engine.currentProblem;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Earn +1 Emergency Seal',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Solve 6 intermediate math problems · 3 mistakes allowed',
          style: TextStyle(fontSize: 12, color: p.textSecondary),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: p.glassFill,
                border: Border.all(
                  color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
                ),
              ),
              child: Text(
                'Problem ${solved + 1} of $earnMathProblemsRequired',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: p.glassFill,
                border: Border.all(
                  color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < earnMathMaxMistakes; i++) ...[
                    Container(
                      width: 7,
                      height: 7,
                      margin: EdgeInsets.only(
                        right: i == earnMathMaxMistakes - 1 ? 7 : 4,
                      ),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < mistakesLeft
                            ? p.accent
                            : p.danger.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                  Text(
                    '$mistakesLeft/$earnMathMaxMistakes tries',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: mistakesLeft <= 1 ? p.danger : p.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        GlassSurface(
          borderRadius: 20,
          elevated: true,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: p.accent.withValues(alpha: 0.14),
                ),
                child: Text(
                  problem.categoryLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                problem.instruction,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                problem.expression,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        CupertinoTextField(
          controller: _answerController,
          focusNode: _focusNode,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          placeholder: 'Enter integer answer',
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: p.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          placeholderStyle: TextStyle(fontSize: 15, color: p.textTertiary),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.16 : 0.8),
            ),
          ),
        ),
        if (_feedbackText != null) ...[
          const SizedBox(height: 8),
          Text(
            _feedbackText!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _feedbackIsError ? p.danger : p.success,
            ),
          ),
        ],
        const SizedBox(height: 14),
        GlassPillButton(
          primary: true,
          onTap: _submit,
          child: const Text('Check Answer'),
        ),
        const SizedBox(height: 10),
        GlassPillButton(
          onTap: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
