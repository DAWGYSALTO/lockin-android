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

  void _applyPreset(int minutes) {
    HapticFeedback.selectionClick();
    widget.controller.setDurationMinutes(minutes);
    setState(() => _pickerVersion++);
  }

  Future<void> _onLockPressed() async {
    if (_starting) return;
    final ctrl = widget.controller;
    final isFullPhone = ctrl.selectedMode == 'full_phone';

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
        final isFullPhone = ctrl.selectedMode == 'full_phone';
        final needsAppsPerms = !isFullPhone && !ctrl.permissions.isReadyForApps;
        final allowedCount = ctrl.allowedNotificationPackages.length;
        final difficultyLevel = ctrl.state.difficultyLevel;

        final now = DateTime.now();
        final unlockTarget = now.add(Duration(minutes: ctrl.durationMinutes));
        final midnightMins = minutesUntilMidnight(now);

        final presets = <(String, int)>[
          ('15m', 15),
          ('30m', 30),
          ('1h', 60),
          ('2h', 120),
          ('Midnight', midnightMins),
        ];

        final ctaText = isFullPhone
            ? 'Lock Phone · ${formatDurationLabel(ctrl.durationMinutes * 60)}'
            : ctrl.selectedPackages.isEmpty
                ? 'Choose Apps to Lock'
                : 'Lock ${ctrl.selectedPackages.length} App${ctrl.selectedPackages.length == 1 ? '' : 's'} · ${formatDurationLabel(ctrl.durationMinutes * 60)}';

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
              if (needsAppsPerms) ...[
                const SizedBox(height: 12),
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
                      vertical: 13,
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
                            'Enable Accessibility for Selected Apps',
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
              const SizedBox(height: 14),
              GlassSurface(
                borderRadius: 30,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Column(
                  children: [
                    SizedBox(
                      height: 176,
                      child: CupertinoTheme(
                        data: CupertinoThemeData(
                          brightness:
                              p.isDark ? Brightness.dark : Brightness.light,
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
                          initialTimerDuration:
                              Duration(minutes: ctrl.durationMinutes),
                          onTimerDurationChanged: (dur) {
                            final mins = dur.inMinutes.clamp(1, 7 * 24 * 60);
                            if (mins != ctrl.durationMinutes) {
                              ctrl.setDurationMinutes(mins);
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
                                fontWeight:
                                    active ? FontWeight.w600 : FontWeight.w500,
                                color: active ? p.textPrimary : p.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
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
                isFullPhone
                    ? 'Pins LockIn fullscreen and filters notifications until the timer finishes. Calls and alarms stay accessible.'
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
