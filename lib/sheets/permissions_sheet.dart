import 'dart:ui';
import 'package:cupertino_ui/cupertino_ui.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';

class PermissionsSheet extends StatelessWidget {
  final LockController controller;

  const PermissionsSheet({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final perm = controller.permissions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Permissions',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'LockIn uses Android Accessibility Focus Shield to block apps, floating windows, sidebars, and Settings tampering during active locks.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: p.accent.withValues(alpha: 0.12),
                    border: Border.all(
                      color: p.accent.withValues(alpha: 0.32),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          CupertinoIcons.exclamationmark_shield_fill,
                          color: p.accent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'About Android System Warnings',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Android shows a strong warning when granting Notification Access, Usage Access, or Accessibility. LockIn works 100% offline on your phone, never reads passwords or uploads data, and only uses enabled permissions during active locks.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.38,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Required Lock Core',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            _PermissionTile(
              title: 'Accessibility Lock Shield',
              subtitle:
                  'Enforces Full Phone and Selected Apps locks above other apps, sidebars, and Settings.',
              guideHint: 'Installed apps → LockIn Focus Shield → Turn on',
              granted: perm.accessibility,
              badge: 'Required',
              onTap: controller.openAccessibilitySettings,
            ),
            if (!perm.accessibility || !perm.notificationAccess) ...[
              const SizedBox(height: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: controller.openAppInfoSettings,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: p.glassFill,
                    border: Border.all(
                      color: p.accent.withValues(alpha: 0.28),
                      width: 0.75,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.info_circle,
                        size: 18,
                        color: p.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'See "Restricted setting" blocked?',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Open App Info → ⋮ (top right) → Allow restricted settings',
                              style: TextStyle(
                                fontSize: 11,
                                color: p.textSecondary,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Open',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              'Anti-Bypass Hardening',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            _PermissionTile(
              title: 'Uninstall Protection',
              subtitle:
                  'Prevents uninstalling LockIn while locked. You can turn it off here when unlocked.',
              granted: perm.deviceAdmin,
              badge: 'Anti-Uninstall',
              onTap: controller.requestDeviceAdmin,
              secondaryLabel: perm.deviceAdmin && !controller.state.isLocked
                  ? 'Disable'
                  : null,
              onSecondaryTap: perm.deviceAdmin && !controller.state.isLocked
                  ? () => controller.removeDeviceAdmin()
                  : null,
            ),
            const SizedBox(height: 10),
            _PermissionTile(
              title: 'Unrestricted Battery',
              subtitle:
                  'Stops OEM battery savers from killing the lock timer and reboot recovery.',
              granted: perm.batteryUnrestricted,
              badge: 'Reboot Safe',
              onTap: controller.requestBatteryOptimizationExemption,
            ),
            const SizedBox(height: 10),
            _PermissionTile(
              title: 'Display Over Other Apps',
              subtitle:
                  'Draws a backup lock shield right after reboot before Accessibility wakes up.',
              granted: perm.overlay,
              badge: 'Backup Shield',
              onTap: controller.requestOverlayPermission,
            ),
            const SizedBox(height: 18),
            Text(
              'Optional Features',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            _PermissionTile(
              title: 'Notification Access',
              subtitle:
                  'Hides distracting alerts during lock, restores them after, and previews allowed apps read-only.',
              granted: perm.notificationAccess,
              badge: 'Recommended',
              onTap: controller.openNotificationAccessSettings,
            ),
            const SizedBox(height: 10),
            _PermissionTile(
              title: 'Timer Notification',
              subtitle:
                  'Shows your live remaining countdown and notifies when the lock ends.',
              granted: perm.notifications,
              badge: 'Recommended',
              onTap: controller.requestNotificationPermission,
            ),
            const SizedBox(height: 10),
            _PermissionTile(
              title: 'Usage Access',
              subtitle:
                  'Reads local daily screen time to draw your Activity line chart.',
              granted: perm.usageAccess,
              badge: 'Screen Time',
              onTap: controller.openUsageAccessSettings,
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

class _PermissionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? guideHint;
  final bool granted;
  final String badge;
  final VoidCallback onTap;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryTap;

  const _PermissionTile({
    required this.title,
    required this.subtitle,
    this.guideHint,
    required this.granted,
    required this.badge,
    required this.onTap,
    this.secondaryLabel,
    this.onSecondaryTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: granted ? null : onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: p.glassFill,
          border: Border.all(
            color: granted
                ? p.success.withValues(alpha: 0.35)
                : p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: granted ? p.success : p.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  if (!granted && guideHint != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      guideHint!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.accent,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (granted)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (secondaryLabel != null && onSecondaryTap != null) ...[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onSecondaryTap,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: p.danger.withValues(alpha: 0.14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          secondaryLabel!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.danger,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    color: p.success,
                    size: 22,
                  ),
                ],
              )
            else
              Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: p.accent.withValues(alpha: 0.16),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Enable',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
