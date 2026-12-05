import 'dart:async';
import 'package:cupertino_ui/cupertino_ui.dart';
import '../logic/earn_seal_accessible_engine.dart';
import '../logic/earn_seal_math_engine.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/accessible_logic_widgets.dart';
import '../widgets/glass_surface.dart';

enum EarnChallengeMode { math, accessible }

class SealsScreen extends StatefulWidget {
  final LockController controller;

  const SealsScreen({super.key, required this.controller});

  @override
  State<SealsScreen> createState() => _SealsScreenState();
}

class _SealsScreenState extends State<SealsScreen> {
  EarnChallengeMode _selectedMode = EarnChallengeMode.math;

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final emergency = widget.controller.state.emergency;
        final cooldownSec = widget.controller.liveEarnCooldownSeconds;
        final maxBonusReached = emergency.earnedBonus >= 5;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final isMath = _selectedMode == EarnChallengeMode.math;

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
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: p.glassFill,
                        border: Border.all(
                          color: p.glassBorderTop.withValues(
                            alpha: p.isDark ? 0.14 : 0.75,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ModeToggleButton(
                              icon: CupertinoIcons.timer,
                              label: 'Timed Math',
                              selected: isMath,
                              onTap: () => setState(
                                () => _selectedMode = EarnChallengeMode.math,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _ModeToggleButton(
                              icon: CupertinoIcons.square_grid_2x2,
                              label: 'Accessible Logic',
                              selected: !isMath,
                              onTap: () => setState(
                                () => _selectedMode =
                                    EarnChallengeMode.accessible,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isMath
                          ? 'Solve 6 timed math problems · 25-35s each · 3 mistakes allowed'
                          : 'Solve 6 untimed pattern & logic puzzles · No math or reading load · 3 mistakes',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    GlassPillButton(
                      primary: !widget.controller.state.isLocked &&
                          !maxBonusReached &&
                          cooldownSec == 0,
                      onTap: (widget.controller.state.isLocked ||
                              maxBonusReached ||
                              cooldownSec > 0)
                          ? null
                          : () => showGlassSheet(
                                context: context,
                                builder: (_) => _EarnSealChallengeSheet(
                                  controller: widget.controller,
                                  mode: _selectedMode,
                                ),
                              ),
                      child: Text(
                        widget.controller.state.isLocked
                            ? 'Available While Unlocked'
                            : maxBonusReached
                                ? 'Weekly Bonus Cap Reached (5/5)'
                                : cooldownSec > 0
                                    ? 'Retry in ${formatClock(cooldownSec)}'
                                    : (isMath
                                        ? 'Start Math Challenge'
                                        : 'Start Accessible Challenge'),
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

class _ModeToggleButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeToggleButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected
                ? p.accent.withValues(alpha: 0.18)
                : CupertinoColors.transparent,
            border: selected
                ? Border.all(
                    color: p.accent.withValues(alpha: 0.65),
                    width: 1.2,
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? p.accent : p.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? p.textPrimary : p.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _EarnChallengeState { playing, won, failed }

class _EarnSealChallengeSheet extends StatefulWidget {
  final LockController controller;
  final EarnChallengeMode mode;

  const _EarnSealChallengeSheet({
    required this.controller,
    required this.mode,
  });

  @override
  State<_EarnSealChallengeSheet> createState() =>
      _EarnSealChallengeSheetState();
}

class _EarnSealChallengeSheetState extends State<_EarnSealChallengeSheet> {
  final EarnSealMathEngine _mathEngine = EarnSealMathEngine();
  final EarnSealAccessibleEngine _accessibleEngine = EarnSealAccessibleEngine();
  final TextEditingController _answerController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  _EarnChallengeState _challengeState = _EarnChallengeState.playing;
  String? _feedbackText;
  bool _feedbackIsError = false;
  Timer? _problemTimer;
  Timer? _closeTimer;
  int _totalSeconds = earnMathSecondsPerProblem;
  int _secondsLeft = earnMathSecondsPerProblem;

  @override
  void initState() {
    super.initState();
    if (widget.mode == EarnChallengeMode.math &&
        !widget.controller.state.isLocked) {
      _startMathCountdown();
    }
  }

  @override
  void dispose() {
    _problemTimer?.cancel();
    _closeTimer?.cancel();
    _answerController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startMathCountdown() {
    _problemTimer?.cancel();
    _totalSeconds = _mathEngine.currentProblemTimeLimitSeconds;
    _secondsLeft = _totalSeconds;
    _problemTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _challengeState != _EarnChallengeState.playing) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 1) {
        setState(() => _secondsLeft--);
        return;
      }
      _handleMathTimeout();
    });
  }

  Future<void> _handleMathTimeout() async {
    _problemTimer?.cancel();
    if (!mounted || _challengeState != _EarnChallengeState.playing) return;
    _secondsLeft = 0;

    final outcome = _mathEngine.expireCurrentProblem();
    switch (outcome) {
      case MathSubmitOutcome.won:
        setState(() => _challengeState = _EarnChallengeState.won);
        await widget.controller.awardEmergencyOpen();
        if (!mounted) return;
        _closeTimer = Timer(const Duration(milliseconds: 900), () {
          if (mounted) Navigator.of(context).pop();
        });
      case MathSubmitOutcome.timedOut:
      case MathSubmitOutcome.wrong:
        _answerController.clear();
        setState(() {
          _feedbackText = "Time's up · New problem loaded";
          _feedbackIsError = true;
        });
        _startMathCountdown();
        _focusNode.requestFocus();
      case MathSubmitOutcome.correct:
        break;
      case MathSubmitOutcome.failed:
        setState(() => _challengeState = _EarnChallengeState.failed);
        await widget.controller.recordEarnChallengeFailed();
    }
  }

  Future<void> _submitMath() async {
    if (_challengeState != _EarnChallengeState.playing) return;
    final parsed = _mathEngine.parseAnswer(_answerController.text);
    if (parsed == null) {
      setState(() {
        _feedbackText = 'Enter a whole number';
        _feedbackIsError = true;
      });
      return;
    }

    final outcome = _mathEngine.submitAnswer(parsed);
    switch (outcome) {
      case MathSubmitOutcome.won:
        _problemTimer?.cancel();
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
        _startMathCountdown();
        _focusNode.requestFocus();
      case MathSubmitOutcome.wrong:
      case MathSubmitOutcome.timedOut:
        _answerController.clear();
        setState(() {
          _feedbackText = 'Not quite · New problem loaded';
          _feedbackIsError = true;
        });
        _startMathCountdown();
        _focusNode.requestFocus();
      case MathSubmitOutcome.failed:
        _problemTimer?.cancel();
        setState(() => _challengeState = _EarnChallengeState.failed);
        await widget.controller.recordEarnChallengeFailed();
    }
  }

  Future<void> _handleAccessibleOutcome(
    AccessibleSubmitOutcome outcome,
  ) async {
    switch (outcome) {
      case AccessibleSubmitOutcome.won:
        setState(() => _challengeState = _EarnChallengeState.won);
        await widget.controller.awardEmergencyOpen();
        if (!mounted) return;
        _closeTimer = Timer(const Duration(milliseconds: 900), () {
          if (mounted) Navigator.of(context).pop();
        });
      case AccessibleSubmitOutcome.correct:
        setState(() {
          _feedbackText = 'Correct · Next puzzle';
          _feedbackIsError = false;
        });
      case AccessibleSubmitOutcome.wrong:
        setState(() {
          _feedbackText = 'Not quite · New puzzle loaded';
          _feedbackIsError = true;
        });
      case AccessibleSubmitOutcome.failed:
        setState(() => _challengeState = _EarnChallengeState.failed);
        await widget.controller.recordEarnChallengeFailed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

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
            'This challenge is only available when your phone is unlocked.',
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

    final isMath = widget.mode == EarnChallengeMode.math;
    final solved =
        isMath ? _mathEngine.solvedCount : _accessibleEngine.solvedCount;
    final totalCount =
        isMath ? earnMathProblemsRequired : earnAccessibleProblemsRequired;
    final mistakesLeft = isMath
        ? _mathEngine.mistakesRemaining
        : _accessibleEngine.mistakesRemaining;
    final maxMistakes =
        isMath ? earnMathMaxMistakes : earnAccessibleMaxMistakes;

    final timerColor = _secondsLeft <= 5
        ? p.danger
        : _secondsLeft <= 10
            ? p.accent
            : p.success;
    final progressFactor =
        _totalSeconds > 0 ? (_secondsLeft / _totalSeconds).clamp(0.0, 1.0) : 0.0;

    return SingleChildScrollView(
      child: Column(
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
            isMath
                ? 'Solve 6 timed math problems · 25-35s each · 3 mistakes allowed'
                : 'Solve 6 untimed pattern & logic puzzles · 3 mistakes allowed',
            style: TextStyle(fontSize: 12, color: p.textSecondary),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _StatusBadgePill(
                text: isMath
                    ? 'Problem ${solved + 1} of $totalCount'
                    : 'Puzzle ${solved + 1} of $totalCount',
                textColor: p.textPrimary,
              ),
              if (isMath)
                Semantics(
                  label: '$_secondsLeft seconds left',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: timerColor.withValues(alpha: 0.14),
                      border: Border.all(
                        color: timerColor.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.timer, size: 13, color: timerColor),
                        const SizedBox(width: 5),
                        Text(
                          '${_secondsLeft}s',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: timerColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: p.success.withValues(alpha: 0.14),
                    border: Border.all(
                      color: p.success.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.sparkles, size: 13, color: p.success),
                      const SizedBox(width: 5),
                      Text(
                        'Untimed',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: p.glassFill,
                  border: Border.all(
                    color: p.glassBorderTop.withValues(
                      alpha: p.isDark ? 0.14 : 0.7,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < maxMistakes; i++) ...[
                      Container(
                        width: 7,
                        height: 7,
                        margin: EdgeInsets.only(
                          right: i == maxMistakes - 1 ? 7 : 4,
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
                      '$mistakesLeft/$maxMistakes tries',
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
          if (isMath) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 6,
                color: p.glassFill,
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  widthFactor: progressFactor,
                  child: Container(
                    decoration: BoxDecoration(
                      color: timerColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (isMath)
            _buildMathSection(p)
          else
            _buildAccessibleSection(p),
          if (_feedbackText != null) ...[
            const SizedBox(height: 10),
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
          const SizedBox(height: 10),
          GlassPillButton(
            onTap: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Widget _buildMathSection(GlassPalette p) {
    final problem = _mathEngine.currentProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          borderRadius: 20,
          elevated: true,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
          onSubmitted: (_) => _submitMath(),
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
        const SizedBox(height: 14),
        GlassPillButton(
          primary: true,
          onTap: _submitMath,
          child: const Text('Check Answer'),
        ),
      ],
    );
  }

  Widget _buildAccessibleSection(GlassPalette p) {
    final puzzle = _accessibleEngine.currentPuzzle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          borderRadius: 18,
          elevated: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: p.accent.withValues(alpha: 0.14),
                ),
                child: Text(
                  puzzle.categoryLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                puzzle.instruction,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (puzzle.category) {
          AccessibleChallengeCategory.matrixLogic => MatrixLogicPuzzleView(
              puzzle: puzzle.matrix!,
              onSubmit: (idx) => _handleAccessibleOutcome(
                _accessibleEngine.submitMatrixOption(idx),
              ),
            ),
          AccessibleChallengeCategory.ruleFilter => RuleFilterPuzzleView(
              puzzle: puzzle.filter!,
              onSubmit: (indices) => _handleAccessibleOutcome(
                _accessibleEngine.submitRuleFilter(indices),
              ),
            ),
          AccessibleChallengeCategory.reverseMemory => ReverseMemoryPuzzleView(
              puzzle: puzzle.memory!,
              onSubmit: (seq) => _handleAccessibleOutcome(
                _accessibleEngine.submitReverseSequence(seq),
              ),
            ),
        },
      ],
    );
  }
}

class _StatusBadgePill extends StatelessWidget {
  final String text;
  final Color textColor;

  const _StatusBadgePill({
    required this.text,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: p.glassFill,
        border: Border.all(
          color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
