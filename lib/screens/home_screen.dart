import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../services/lock_channel.dart';
import '../sheets/app_picker_sheet.dart';
import '../sheets/permissions_sheet.dart';
import '../sheets/schedules_sheet.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';

class HomeScreen extends StatefulWidget {
  final LockController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _pickerVersion = 0;
  bool _starting = false;
  bool _breakActionSubmitting = false;

  void _applyPreset(int minutes) {
    HapticFeedback.selectionClick();
    widget.controller.setDurationMinutes(minutes);
    setState(() => _pickerVersion++);
  }

  Future<void> _onBreakAction(Future<ActionResult> Function() action) async {
    if (_breakActionSubmitting) return;
    setState(() => _breakActionSubmitting = true);
    final res = await action();
    if (!mounted) return;
    setState(() => _breakActionSubmitting = false);
    if (!res.ok && res.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.error!)),
      );
    }
  }

  Future<void> _onLockPressed() async {
    if (_starting) return;
    final ctrl = widget.controller;
    final isFullPhone = ctrl.selectedMode == 'full_phone';

    if (isFullPhone && !ctrl.permissions.isReadyForFullPhone) {
      await showGlassSheet(
        context: context,
        builder: (_) => PermissionsSheet(controller: ctrl),
      );
      return;
    }

    if (!isFullPhone && !ctrl.permissions.isReadyForApps) {
      await showGlassSheet(
        context: context,
        builder: (_) => PermissionsSheet(controller: ctrl),
      );
      return;
    }

    if (!isFullPhone && ctrl.selectedPackages.isEmpty) {
      await showGlassSheet(
        context: context,
        builder: (_) => AppPickerSheet(
          controller: ctrl,
          purpose: AppPickerPurpose.blockedApps,
        ),
      );
      return;
    }

    setState(() => _starting = true);
    final res = await ctrl.startLock();
    if (!mounted) return;
    setState(() => _starting = false);

    if (!res.ok && res.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.error!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        if (ctrl.state.pomodoro.isBreak) {
          return _PomodoroBreakView(
            controller: ctrl,
            submitting: _breakActionSubmitting,
            onSkipBreak: () => _onBreakAction(ctrl.skipPomodoroBreak),
            onStopSession: () => _onBreakAction(ctrl.stopPomodoroSession),
          );
        }

        final isFullPhone = ctrl.selectedMode == 'full_phone';
        final needsFullPhonePerms =
            isFullPhone && !ctrl.permissions.isReadyForFullPhone;
        final needsAppsPerms = !isFullPhone && !ctrl.permissions.isReadyForApps;
        final showPermsBanner = needsFullPhonePerms || needsAppsPerms;
        final allowedCount = ctrl.allowedNotificationPackages.length;
        final difficultyLevel = ctrl.state.difficultyLevel;

        final now = DateTime.now();
        final unlockTarget = now.add(
          Duration(
            minutes: ctrl.pomodoroEnabled
                ? ctrl.pomodoroTotalMinutes
                : ctrl.durationMinutes,
          ),
        );
        final midnightMins = minutesUntilMidnight(now);

        final presets = <(String, int)>[
          ('15m', 15),
          ('30m', 30),
          ('1h', 60),
          ('2h', 120),
          ('Midnight', midnightMins),
        ];

        final String ctaText;
        if (ctrl.pomodoroEnabled) {
          ctaText = isFullPhone
              ? 'Start Pomodoro · ${ctrl.pomodoroTotalRounds}×${ctrl.pomodoroFocusMinutes}m'
              : ctrl.selectedPackages.isEmpty
                  ? 'Choose Apps to Lock'
                  : 'Start Pomodoro · ${ctrl.selectedPackages.length} App${ctrl.selectedPackages.length == 1 ? '' : 's'}';
        } else {
          ctaText = isFullPhone
              ? 'Lock Phone · ${formatDurationLabel(ctrl.durationMinutes * 60)}'
              : ctrl.selectedPackages.isEmpty
                  ? 'Choose Apps to Lock'
                  : 'Lock ${ctrl.selectedPackages.length} App${ctrl.selectedPackages.length == 1 ? '' : 's'} · ${formatDurationLabel(ctrl.durationMinutes * 60)}';
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSegmentedControl<String>(
                options: const [
                  GlassSegmentedOption(value: 'full_phone', label: 'Full Phone'),
                  GlassSegmentedOption(value: 'apps', label: 'Selected Apps'),
                ],
                value: ctrl.selectedMode,
                onChanged: ctrl.setSelectedMode,
              ),
              if (difficultyLevel > 0) ...[
                const SizedBox(height: 12),
                GlassSurface(
                  borderRadius: 18,
                  tintOverride: p.accent.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.shield_lefthalf_fill,
                        size: 16,
                        color: p.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Lock Hardened · Lv. $difficultyLevel',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                            ),
                            Text(
                              'Completing a lock reduces difficulty.',
                              style: TextStyle(
                                fontSize: 11,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (showPermsBanner) ...[
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showGlassSheet(
                    context: context,
                    builder: (_) => PermissionsSheet(controller: ctrl),
                  ),
                  child: GlassSurface(
                    borderRadius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isFullPhone
                                ? 'Enable Lock Shield for Full Phone'
                                : 'Enable Accessibility for Selected Apps',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.accent,
                            ),
                          ),
                        ),
                        Icon(
                          CupertinoIcons.chevron_right,
                          size: 15,
                          color: p.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              GlassSurface(
                borderRadius: 30,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TimerModeToggle(
                      pomodoroEnabled: ctrl.pomodoroEnabled,
                      onChanged: ctrl.setPomodoroEnabled,
                    ),
                    const SizedBox(height: 10),
                    if (ctrl.pomodoroEnabled)
                      _PomodoroConfigCardContent(
                        controller: ctrl,
                        finishTarget: unlockTarget,
                        now: now,
                      )
                    else
                      Column(
                        children: [
                          SizedBox(
                            height: 146,
                            child: CupertinoTheme(
                              data: CupertinoThemeData(
                                brightness: p.isDark
                                    ? Brightness.dark
                                    : Brightness.light,
                                textTheme: CupertinoTextThemeData(
                                  pickerTextStyle: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w400,
                                    color: p.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              child: CupertinoTimerPicker(
                                key: ValueKey(_pickerVersion),
                                mode: CupertinoTimerPickerMode.hm,
                                minuteInterval: 1,
                                initialTimerDuration: Duration(
                                  minutes: ctrl.durationMinutes,
                                ),
                                onTimerDurationChanged: (dur) {
                                  final mins =
                                      dur.inMinutes.clamp(1, 7 * 24 * 60);
                                  if (mins != ctrl.durationMinutes) {
                                    ctrl.setDurationMinutes(mins);
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: presets.map((item) {
                              final (label, mins) = item;
                              final active = ctrl.durationMinutes == mins;
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _applyPreset(mins),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  constraints: const BoxConstraints(minHeight: 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: active
                                        ? p.textPrimary.withValues(alpha: 0.16)
                                        : p.glassFill,
                                    border: Border.all(
                                      color: active
                                          ? p.textPrimary.withValues(alpha: 0.36)
                                          : p.glassBorderTop.withValues(
                                              alpha: p.isDark ? 0.10 : 0.65,
                                            ),
                                    ),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: active
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: active
                                          ? p.textPrimary
                                          : p.textSecondary,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Unlocks ${formatUnlockTarget(unlockTarget, now)}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GlassSurface(
                borderRadius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => showGlassSheet(
                          context: context,
                          builder: (_) => AppPickerSheet(
                            controller: ctrl,
                            purpose: AppPickerPurpose.allowedNotifications,
                          ),
                        ),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Allowed notifications',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    allowedCount == 0
                                        ? 'Calls & alarms only'
                                        : '$allowedCount app${allowedCount == 1 ? '' : 's'}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              if (ctrl.permissions.notificationAccess)
                                Icon(
                                  CupertinoIcons.chevron_right,
                                  size: 15,
                                  color: p.textTertiary,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!ctrl.permissions.notificationAccess) ...[
                      const SizedBox(width: 10),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: ctrl.openNotificationAccessSettings,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: p.accent.withValues(alpha: 0.14),
                            border: Border.all(
                              color: p.accent.withValues(alpha: 0.3),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Enable filter',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showGlassSheet(
                  context: context,
                  builder: (_) => SchedulesSheet(controller: ctrl),
                ),
                child: GlassSurface(
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Auto-lock schedule',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              summarizeSchedulesStatus(ctrl.state.schedules),
                              style: TextStyle(
                                fontSize: 13,
                                color: ctrl.state.schedules.any((s) => s.enabled)
                                    ? p.accent
                                    : p.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              CupertinoIcons.chevron_right,
                              size: 15,
                              color: p.textTertiary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!isFullPhone) ...[
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showGlassSheet(
                    context: context,
                    builder: (_) => AppPickerSheet(
                      controller: ctrl,
                      purpose: AppPickerPurpose.blockedApps,
                    ),
                  ),
                  child: GlassSurface(
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Blocked apps',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              ctrl.selectedPackages.isEmpty
                                  ? 'Select'
                                  : '${ctrl.selectedPackages.length} selected',
                              style: TextStyle(
                                fontSize: 13,
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              CupertinoIcons.chevron_right,
                              size: 15,
                              color: p.textTertiary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              GlassPillButton(
                primary: true,
                minHeight: 56,
                onTap: _starting ? null : _onLockPressed,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(CupertinoIcons.lock_fill, size: 17),
                    const SizedBox(width: 8),
                    Text(_starting ? 'Locking...' : ctaText),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                ctrl.pomodoroEnabled
                    ? 'Alternates ${ctrl.pomodoroFocusMinutes}m locked focus with ${ctrl.pomodoroBreakMinutes}m unlocked breaks for ${ctrl.pomodoroTotalRounds} rounds.'
                    : isFullPhone
                        ? 'Uses Focus Shield to block apps and tampering until the timer finishes. Calls and alarms stay accessible.'
                        : 'Only your selected apps are blocked until the timer ends.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: p.textTertiary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TimerModeToggle extends StatelessWidget {
  final bool pomodoroEnabled;
  final ValueChanged<bool> onChanged;

  const _TimerModeToggle({
    required this.pomodoroEnabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    const items = [(false, 'Timer'), (true, 'Pomodoro')];

    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: p.glassFill,
        border: Border.all(
          color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.12 : 0.55),
        ),
      ),
      child: Row(
        children: items.map((entry) {
          final (value, label) = entry;
          final selected = value == pomodoroEnabled;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!selected) {
                  HapticFeedback.selectionClick();
                  onChanged(value);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: selected
                      ? (p.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white)
                      : Colors.transparent,
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? p.textPrimary : p.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _PomodoroConfigCardContent extends StatelessWidget {
  final LockController controller;
  final DateTime finishTarget;
  final DateTime now;

  const _PomodoroConfigCardContent({
    required this.controller,
    required this.finishTarget,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final rounds = controller.pomodoroTotalRounds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PomodoroCategoryTile(
          icon: CupertinoIcons.lock_fill,
          accentColor: p.accent,
          title: 'Focus Timer',
          subtitle: 'Locked focus block',
          valueText: formatDurationLabel(controller.pomodoroFocusMinutes * 60),
          onTap: () => showGlassSheet(
            context: context,
            builder: (_) => _FocusDurationPickerSheet(controller: controller),
          ),
        ),
        const SizedBox(height: 10),
        _PomodoroCategoryTile(
          icon: CupertinoIcons.pause_fill,
          accentColor: p.success,
          title: 'Break Timer',
          subtitle: 'Unlocked rest between rounds',
          valueText: '${controller.pomodoroBreakMinutes}m',
          onTap: () => showGlassSheet(
            context: context,
            builder: (_) => _BreakDurationPickerSheet(controller: controller),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.12 : 0.7),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rounds',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$rounds focus · ${rounds - 1} breaks',
                      style: TextStyle(
                        fontSize: 12,
                        color: p.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              _StepperButton(
                icon: CupertinoIcons.minus,
                enabled: rounds > 2,
                onTap: () {
                  HapticFeedback.selectionClick();
                  controller.setPomodoroTotalRounds(rounds - 1);
                },
              ),
              SizedBox(
                width: 34,
                child: Text(
                  '$rounds',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              _StepperButton(
                icon: CupertinoIcons.plus,
                enabled: rounds < 12,
                onTap: () {
                  HapticFeedback.selectionClick();
                  controller.setPomodoroTotalRounds(rounds + 1);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Total ${formatDurationLabel(controller.pomodoroTotalMinutes * 60)} · Finishes ${formatUnlockTarget(finishTarget, now)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: p.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PomodoroCategoryTile extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final String valueText;
  final VoidCallback onTap;

  const _PomodoroCategoryTile({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.valueText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: accentColor.withValues(alpha: p.isDark ? 0.10 : 0.08),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.28),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: accentColor.withValues(alpha: 0.16),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 17, color: accentColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: accentColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              CupertinoIcons.chevron_right,
              size: 15,
              color: p.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _StepperButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.35,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.glassElevated,
              border: Border.all(
                color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.16 : 0.8),
              ),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 15, color: p.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _FocusDurationPickerSheet extends StatefulWidget {
  final LockController controller;

  const _FocusDurationPickerSheet({required this.controller});

  @override
  State<_FocusDurationPickerSheet> createState() =>
      _FocusDurationPickerSheetState();
}

class _FocusDurationPickerSheetState extends State<_FocusDurationPickerSheet> {
  int _pickerVersion = 0;

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    const presets = [15, 25, 45, 60];

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final mins = widget.controller.pomodoroFocusMinutes;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Focus Timer',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Scroll to set any focus duration from 1 minute to 6 hours.',
              style: TextStyle(fontSize: 13, color: p.textSecondary),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 170,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: p.isDark ? Brightness.dark : Brightness.light,
                  textTheme: CupertinoTextThemeData(
                    pickerTextStyle: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                child: CupertinoTimerPicker(
                  key: ValueKey(_pickerVersion),
                  mode: CupertinoTimerPickerMode.hm,
                  minuteInterval: 1,
                  initialTimerDuration: Duration(minutes: mins),
                  onTimerDurationChanged: (dur) {
                    final next = dur.inMinutes.clamp(1, 360);
                    if (next != widget.controller.pomodoroFocusMinutes) {
                      widget.controller.setPomodoroFocusMinutes(next);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: presets.map((val) {
                final active = mins == val;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.controller.setPomodoroFocusMinutes(val);
                    setState(() => _pickerVersion++);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: active
                          ? p.accent.withValues(alpha: 0.18)
                          : p.glassFill,
                      border: Border.all(
                        color: active
                            ? p.accent.withValues(alpha: 0.4)
                            : p.glassBorderTop
                                .withValues(alpha: p.isDark ? 0.14 : 0.7),
                      ),
                    ),
                    child: Text(
                      formatDurationLabel(val * 60),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? p.accent : p.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              'Selected: ${formatDurationLabel(mins * 60)} per round',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 16),
            GlassPillButton(
              primary: true,
              onTap: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }
}

class _BreakDurationPickerSheet extends StatefulWidget {
  final LockController controller;

  const _BreakDurationPickerSheet({required this.controller});

  @override
  State<_BreakDurationPickerSheet> createState() =>
      _BreakDurationPickerSheetState();
}

class _BreakDurationPickerSheetState extends State<_BreakDurationPickerSheet> {
  late final FixedExtentScrollController _scrollController =
      FixedExtentScrollController(
    initialItem: (widget.controller.pomodoroBreakMinutes - 1).clamp(0, 59),
  );

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    const presets = [5, 10, 15, 20];

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final mins = widget.controller.pomodoroBreakMinutes;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Break Timer',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Scroll to set any unlocked break length from 1 to 60 minutes.',
              style: TextStyle(fontSize: 13, color: p.textSecondary),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: CupertinoPicker(
                scrollController: _scrollController,
                itemExtent: 40,
                onSelectedItemChanged: (idx) {
                  widget.controller.setPomodoroBreakMinutes(idx + 1);
                },
                children: List.generate(60, (idx) {
                  final m = idx + 1;
                  return Center(
                    child: Text(
                      '$m min',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w400,
                        color: p.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: presets.map((val) {
                final active = mins == val;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.controller.setPomodoroBreakMinutes(val);
                    _scrollController.animateToItem(
                      val - 1,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                    );
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: active
                          ? p.success.withValues(alpha: 0.18)
                          : p.glassFill,
                      border: Border.all(
                        color: active
                            ? p.success.withValues(alpha: 0.4)
                            : p.glassBorderTop
                                .withValues(alpha: p.isDark ? 0.14 : 0.7),
                      ),
                    ),
                    child: Text(
                      '${val}m',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? p.success : p.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              'Selected: ${mins}m unlocked break',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.success,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 16),
            GlassPillButton(
              primary: true,
              onTap: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }
}

class _PomodoroBreakView extends StatelessWidget {
  final LockController controller;
  final bool submitting;
  final VoidCallback onSkipBreak;
  final VoidCallback onStopSession;

  const _PomodoroBreakView({
    required this.controller,
    required this.submitting,
    required this.onSkipBreak,
    required this.onStopSession,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final pomo = controller.state.pomodoro;
    final remaining = controller.livePomodoroBreakRemainingSeconds;
    final totalSec = pomo.phaseDurationSeconds > 0
        ? pomo.phaseDurationSeconds
        : pomo.breakMinutes * 60;
    final progress = totalSec > 0 ? (remaining / totalSec).clamp(0.0, 1.0) : 0.0;
    final now = DateTime.now();
    final nextFocusTarget = pomo.phaseEndsAtMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(pomo.phaseEndsAtMs)
        : now.add(Duration(seconds: remaining));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassSurface(
            borderRadius: 30,
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 26),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: p.success.withValues(alpha: 0.14),
                    border: Border.all(
                      color: p.success.withValues(alpha: 0.34),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.pause_circle_fill,
                        size: 14,
                        color: p.success,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Break · Round ${pomo.currentRound} of ${pomo.totalRounds} done',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.success,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  formatClock(remaining),
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w200,
                    letterSpacing: -1.4,
                    color: p.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 6,
                    child: Stack(
                      children: [
                        Container(
                          color: p.glassBorderTop.withValues(
                            alpha: p.isDark ? 0.16 : 0.45,
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: progress,
                          child: Container(color: p.success),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Round ${pomo.currentRound + 1} starts ${formatUnlockTarget(nextFocusTarget, now)}',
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
          const SizedBox(height: 14),
          Text(
            'Your phone is unlocked during this break. LockIn will re-lock automatically when the timer ends.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          GlassPillButton(
            primary: true,
            minHeight: 56,
            onTap: submitting ? null : onSkipBreak,
            child: Text(
              submitting
                  ? 'Updating...'
                  : 'Start Round ${pomo.currentRound + 1} Now',
            ),
          ),
          const SizedBox(height: 10),
          GlassPillButton(
            minHeight: 52,
            onTap: submitting ? null : onStopSession,
            child: const Text('End Pomodoro'),
          ),
        ],
      ),
    );
  }
}
