import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
  bool _starting = false;
  bool _breakActionSubmitting = false;

  void _applyPreset(int minutes) {
    HapticFeedback.selectionClick();
    widget.controller.setDurationMinutes(minutes);
  }

  (String, String) _formatDialDuration(int totalMinutes) {
    final m = totalMinutes.clamp(1, 7 * 24 * 60);
    if (m >= 1440) {
      final days = m ~/ 1440;
      final hrs = (m % 1440) ~/ 60;
      return ('${days}d ${hrs.toString().padLeft(2, '0')}h', 'days : hr');
    }
    final hrs = m ~/ 60;
    final mins = m % 60;
    return (
      '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}',
      'hr : min',
    );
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

    if (!ctrl.permissions.isReadyForApps) {
      await showGlassSheet(
        context: context,
        builder: (_) => PermissionsSheet(controller: ctrl),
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

        final hasBlockedApps = ctrl.selectedPackages.isNotEmpty;
        final showPermsBanner = !ctrl.permissions.isReadyForApps;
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
          ctaText = hasBlockedApps
              ? 'Start Pomodoro · ${ctrl.selectedPackages.length} App${ctrl.selectedPackages.length == 1 ? '' : 's'}'
              : 'Start Pomodoro · ${ctrl.pomodoroTotalRounds}×${ctrl.pomodoroFocusMinutes}m';
        } else {
          ctaText = hasBlockedApps
              ? 'Lock ${ctrl.selectedPackages.length} App${ctrl.selectedPackages.length == 1 ? '' : 's'} · ${formatDurationLabel(ctrl.durationMinutes * 60)}'
              : 'Lock Phone · ${formatDurationLabel(ctrl.durationMinutes * 60)}';
        }

        final (dialDisplay, dialUnit) =
            _formatDialDuration(ctrl.durationMinutes);
        final hasActiveSchedule = ctrl.state.schedules.any((s) => s.enabled);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Your focus',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  height: 30 / 24,
                  letterSpacing: -0.3,
                  color: p.isDark ? p.textPrimary : const Color(0xFFFFF4E4),
                  shadows: p.isDark
                      ? null
                      : const [
                          Shadow(
                            color: Color(0x8C140F0A),
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ],
                ),
              ),
              if (showPermsBanner) ...[
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showGlassSheet(
                    context: context,
                    builder: (_) => PermissionsSheet(controller: ctrl),
                  ),
                  child: GlassSurface(
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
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
                            'Enable Accessibility Lock Shield',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.accent,
                            ),
                          ),
                        ),
                        SvgPicture.asset(
                          'assets/icons/chevron_right.svg',
                          width: 14,
                          height: 14,
                          colorFilter: ColorFilter.mode(
                            p.accent,
                            BlendMode.srcIn,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              GlassSurface(
                borderRadius: 28,
                pearlLight: true,
                padding: const EdgeInsets.all(11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TimerModeToggle(
                      pomodoroEnabled: ctrl.pomodoroEnabled,
                      onChanged: ctrl.setPomodoroEnabled,
                    ),
                    const SizedBox(height: 6),
                    if (ctrl.pomodoroEnabled)
                      _PomodoroConfigCardContent(
                        controller: ctrl,
                        finishTarget: unlockTarget,
                        now: now,
                      )
                    else
                      Column(
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              showGlassSheet(
                                context: context,
                                builder: (_) =>
                                    _TimerDurationPickerSheet(controller: ctrl),
                              );
                            },
                            child: SizedBox(
                              height: 196,
                              width: double.infinity,
                              child: Center(
                                child: SizedBox(
                                  width: 192,
                                  height: 192,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      SvgPicture.asset(
                                        p.isDark
                                            ? 'assets/icons/sixty_minute_markers.svg'
                                            : 'assets/icons/sixty_minute_markers_light.svg',
                                        width: 192,
                                        height: 192,
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SvgPicture.asset(
                                            p.isDark
                                                ? 'assets/icons/focus_keyhole.svg'
                                                : 'assets/icons/focus_keyhole_light.svg',
                                            width: 12.95,
                                            height: 23,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            dialDisplay,
                                            style: TextStyle(
                                              fontSize: 44,
                                              fontWeight: FontWeight.w500,
                                              height: 1.15,
                                              letterSpacing: -0.5,
                                              color: p.textPrimary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            dialUnit,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w400,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: List.generate(presets.length, (idx) {
                              final (label, mins) = presets[idx];
                              final active = ctrl.durationMinutes == mins;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: idx == presets.length - 1 ? 0 : 6,
                                  ),
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _applyPreset(mins),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 160),
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        color: active
                                            ? (p.isDark
                                                ? const Color(0x38F0BD75)
                                                : const Color(0x59E5BF83))
                                            : (p.isDark
                                                ? const Color(0x0DFFF4E7)
                                                : const Color(0x4DFFF9EC)),
                                        border: active
                                            ? Border.all(
                                                color: p.isDark
                                                    ? const Color(0x57F0BD75)
                                                    : const Color(0x66A67832),
                                                width: 1,
                                              )
                                            : (p.isDark
                                                ? null
                                                : Border.all(
                                                    color: const Color(
                                                      0x24584A39,
                                                    ),
                                                    width: 0.5,
                                                  )),
                                      ),
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          height: 1.25,
                                          fontWeight: active
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: active
                                              ? p.textPrimary
                                              : p.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Unlocks ${formatUnlockTarget(unlockTarget, now)}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              height: 1.25,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    if (difficultyLevel > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.only(top: 8, bottom: 2),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: p.isDark
                                  ? const Color(0x1FFFE5C4)
                                  : p.glassBorderBottom,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            SvgPicture.asset(
                              p.isDark
                                  ? 'assets/icons/shield_hardened.svg'
                                  : 'assets/icons/shield_hardened_light.svg',
                              width: 22,
                              height: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Lock hardened · Lv. $difficultyLevel',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      height: 1.25,
                                      color: p.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    'Complete a lock to reduce difficulty',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w400,
                                      height: 1.25,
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
                  ],
                ),
              ),
              const SizedBox(height: 10),
              GlassSurface(
                borderRadius: 28,
                child: Column(
                  children: [
                    _SessionSettingRow(
                      iconAsset: 'assets/icons/bell.svg',
                      label: 'Notifications',
                      summary: allowedCount == 0
                          ? 'Calls & alarms'
                          : '$allowedCount app${allowedCount == 1 ? '' : 's'}',
                      summaryAccent: false,
                      trailingActionLabel: !ctrl.permissions.notificationAccess
                          ? 'Enable filter'
                          : null,
                      onTrailingActionTap: !ctrl.permissions.notificationAccess
                          ? ctrl.openNotificationAccessSettings
                          : null,
                      showTopDivider: false,
                      onTap: () => showGlassSheet(
                        context: context,
                        builder: (_) => AppPickerSheet(
                          controller: ctrl,
                          purpose: AppPickerPurpose.allowedNotifications,
                        ),
                      ),
                    ),
                    _SessionSettingRow(
                      iconAsset: 'assets/icons/calendar.svg',
                      label: 'Auto-lock',
                      summary: summarizeSchedulesStatus(ctrl.state.schedules),
                      summaryAccent: hasActiveSchedule,
                      showTopDivider: true,
                      onTap: () => showGlassSheet(
                        context: context,
                        builder: (_) => SchedulesSheet(controller: ctrl),
                      ),
                    ),
                    _SessionSettingRow(
                      iconAsset: 'assets/icons/apps_grid.svg',
                      label: 'Blocked apps',
                      summary: hasBlockedApps
                          ? '${ctrl.selectedPackages.length} selected'
                          : 'All apps',
                      summaryAccent: hasBlockedApps,
                      showTopDivider: true,
                      onTap: () => showGlassSheet(
                        context: context,
                        builder: (_) => AppPickerSheet(
                          controller: ctrl,
                          purpose: AppPickerPurpose.blockedApps,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              GlassPillButton(
                primary: true,
                minHeight: 50,
                onTap: _starting ? null : _onLockPressed,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/lock_dark.svg',
                      width: 20,
                      height: 20,
                      colorFilter: ColorFilter.mode(
                        p.ctaInk,
                        BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(_starting ? 'Locking...' : ctaText),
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

class _SessionSettingRow extends StatelessWidget {
  final String iconAsset;
  final String label;
  final String summary;
  final bool summaryAccent;
  final bool showTopDivider;
  final VoidCallback onTap;
  final String? trailingActionLabel;
  final VoidCallback? onTrailingActionTap;

  const _SessionSettingRow({
    required this.iconAsset,
    required this.label,
    required this.summary,
    required this.summaryAccent,
    required this.showTopDivider,
    required this.onTap,
    this.trailingActionLabel,
    this.onTrailingActionTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 14, right: 12),
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: p.isDark
                      ? const Color(0x17FFE5C4)
                      : p.glassBorderBottom,
                  width: 1,
                ),
              ),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Row(
                children: [
                  SvgPicture.asset(
                    iconAsset,
                    width: 19,
                    height: 19,
                    colorFilter: ColorFilter.mode(
                      p.textSecondary,
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.25,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      height: 1.25,
                      color: summaryAccent ? p.accent : p.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SvgPicture.asset(
                    'assets/icons/chevron_right.svg',
                    width: 14,
                    height: 14,
                    colorFilter: ColorFilter.mode(
                      p.textSecondary,
                      BlendMode.srcIn,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (trailingActionLabel != null && onTrailingActionTap != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTrailingActionTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: p.accent.withValues(alpha: 0.16),
                  border: Border.all(
                    color: p.accent.withValues(alpha: 0.34),
                    width: 1,
                  ),
                ),
                child: Text(
                  trailingActionLabel!,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimerDurationPickerSheet extends StatefulWidget {
  final LockController controller;

  const _TimerDurationPickerSheet({required this.controller});

  @override
  State<_TimerDurationPickerSheet> createState() =>
      _TimerDurationPickerSheetState();
}

class _TimerDurationPickerSheetState extends State<_TimerDurationPickerSheet> {
  int _pickerVersion = 0;

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final now = DateTime.now();
    final presets = <(String, int)>[
      ('15m', 15),
      ('30m', 30),
      ('1h', 60),
      ('2h', 120),
      ('Midnight', minutesUntilMidnight(now)),
    ];

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final mins = widget.controller.durationMinutes;
        final clampedPickerMins = mins.clamp(1, 23 * 60 + 59);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Focus Duration',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Scroll to set your exact focus lock duration.',
              style: TextStyle(fontSize: 13, color: p.textSecondary),
            ),
            const SizedBox(height: 14),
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
                  initialTimerDuration: Duration(minutes: clampedPickerMins),
                  onTimerDurationChanged: (dur) {
                    final next = dur.inMinutes.clamp(1, 7 * 24 * 60);
                    if (next != widget.controller.durationMinutes) {
                      widget.controller.setDurationMinutes(next);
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
              children: presets.map((item) {
                final (label, val) = item;
                final active = mins == val;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.controller.setDurationMinutes(val);
                    setState(() => _pickerVersion++);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: active
                          ? p.accent.withValues(alpha: 0.22)
                          : p.glassFill,
                      border: Border.all(
                        color: active
                            ? p.accent.withValues(alpha: 0.45)
                            : p.glassBorderTop
                                .withValues(alpha: p.isDark ? 0.18 : 0.7),
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              'Unlocks ${formatUnlockTarget(DateTime.now().add(Duration(minutes: mins)), DateTime.now())}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.accent,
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
    final activeIdx = pomodoroEnabled ? 1 : 0;

    return Container(
      height: 36,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: p.isDark ? const Color(0x7A0F0E0D) : const Color(0x33FFF7E6),
        border: Border.all(
          color: p.isDark ? const Color(0x1FFFE5C4) : const Color(0x1F584A39),
          width: 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = (constraints.maxWidth - 4) / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: activeIdx == 0 ? 0 : itemWidth + 4,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: p.isDark
                        ? const Color(0x38F0BD75)
                        : const Color(0x4AE5BF83),
                    border: Border.all(
                      color: p.isDark
                          ? const Color(0x57F0BD75)
                          : const Color(0x40A67832),
                      width: 1,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          final (value, _) = items[i];
                          if (value != pomodoroEnabled) {
                            HapticFeedback.selectionClick();
                            onChanged(value);
                          }
                        },
                        child: Center(
                          child: Text(
                            items[i].$2,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.25,
                              fontWeight: i == activeIdx
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: i == activeIdx
                                  ? p.textPrimary
                                  : p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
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
