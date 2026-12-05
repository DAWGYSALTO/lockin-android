import 'package:cupertino_ui/cupertino_ui.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';
import 'permissions_sheet.dart';
import 'schedules_sheet.dart';

class SettingsSheet extends StatelessWidget {
  final LockController controller;

  const SettingsSheet({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final themeMode = controller.state.themeMode;
        final screenPinningEnabled = controller.state.screenPinningEnabled;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Settings',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Appearance',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            GlassSegmentedControl<String>(
              options: const [
                GlassSegmentedOption(value: 'dark', label: 'Dark'),
                GlassSegmentedOption(value: 'light', label: 'Light'),
                GlassSegmentedOption(value: 'system', label: 'System'),
              ],
              value: themeMode,
              onChanged: controller.setThemeMode,
            ),
            const SizedBox(height: 16),
            Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: p.glassFill,
                border: Border.all(
                  color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pin App While Locked',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Optional Android Screen Pinning on Full Phone locks. Accessibility Lock Shield enforces locks even with pinning off.',
                          style: TextStyle(
                            fontSize: 12,
                            color: p.textSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  CupertinoSwitch(
                    value: screenPinningEnabled,
                    activeTrackColor: p.accent,
                    onChanged: controller.setScreenPinningEnabled,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Navigator.of(context).pop();
                showGlassSheet(
                  context: context,
                  builder: (_) => SchedulesSheet(controller: controller),
                );
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: p.glassFill,
                  border: Border.all(
                    color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Auto-Lock Schedules',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          summarizeSchedulesStatus(controller.state.schedules),
                          style: TextStyle(
                            fontSize: 12,
                            color: p.textSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          CupertinoIcons.chevron_right,
                          size: 16,
                          color: p.textTertiary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Navigator.of(context).pop();
                showGlassSheet(
                  context: context,
                  builder: (_) => PermissionsSheet(controller: controller),
                );
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: p.glassFill,
                  border: Border.all(
                    color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Permissions & Strict Shield',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 16,
                      color: p.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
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
