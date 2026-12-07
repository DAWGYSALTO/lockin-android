import 'package:cupertino_ui/cupertino_ui.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';

enum AppPickerPurpose { blockedApps, allowedNotifications }

class AppPickerSheet extends StatefulWidget {
  final LockController controller;
  final AppPickerPurpose purpose;

  const AppPickerSheet({
    super.key,
    required this.controller,
    this.purpose = AppPickerPurpose.blockedApps,
  });

  @override
  State<AppPickerSheet> createState() => _AppPickerSheetState();
}

class _AppPickerSheetState extends State<AppPickerSheet> {
  String _query = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    widget.controller.loadInstalledApps();
  }

  Future<void> _onDone() async {
    if (_saving) return;
    if (widget.purpose == AppPickerPurpose.allowedNotifications) {
      setState(() => _saving = true);
      await widget.controller.saveAllowedNotificationPackages();
      if (!mounted) return;
      setState(() => _saving = false);
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final isAllowedNotifs =
        widget.purpose == AppPickerPurpose.allowedNotifications;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final apps = widget.controller.installedApps.where((app) {
          if (_query.trim().isEmpty) return true;
          return app.label.toLowerCase().contains(_query.trim().toLowerCase());
        }).toList();

        final selected = isAllowedNotifs
            ? widget.controller.allowedNotificationPackages
            : widget.controller.selectedPackages;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    isAllowedNotifs ? 'Allowed Notifications' : 'Blocked Apps',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                CupertinoButton(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  onPressed: selected.isEmpty
                      ? (isAllowedNotifs
                          ? widget.controller.selectAllAllowedNotificationPackages
                          : widget.controller.selectAllPackages)
                      : (isAllowedNotifs
                          ? widget.controller.clearAllowedNotificationPackages
                          : widget.controller.clearSelectedPackages),
                  child: Text(
                    selected.isEmpty ? 'Select all' : 'Clear',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isAllowedNotifs
                  ? 'Previewed as read-only cards while locked. Calls and alarms always come through.'
                  : 'Pick specific apps to block, or leave none selected to lock all apps.',
              style: TextStyle(
                fontSize: 12,
                color: p.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            CupertinoSearchTextField(
              placeholder: 'Search installed apps',
              style: TextStyle(color: p.textPrimary, fontSize: 14),
              placeholderStyle: TextStyle(color: p.textTertiary, fontSize: 14),
              backgroundColor: p.glassFill,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 14),
            if (apps.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  widget.controller.installedApps.isEmpty
                      ? 'Loading installed apps on your phone...'
                      : 'No matching apps found.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: p.textSecondary),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: apps.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final app = apps[idx];
                    final isOn = selected.contains(app.packageName);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (isAllowedNotifs) {
                          widget.controller
                              .toggleAllowedNotificationPackage(app.packageName);
                        } else {
                          widget.controller.togglePackage(app.packageName);
                        }
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: isOn
                              ? p.accent.withValues(alpha: 0.14)
                              : p.glassFill,
                          border: Border.all(
                            color: isOn
                                ? p.accent.withValues(alpha: 0.38)
                                : p.glassBorderTop.withValues(
                                    alpha: p.isDark ? 0.10 : 0.6,
                                  ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    app.label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    app.packageName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: p.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isOn
                                  ? CupertinoIcons.checkmark_circle_fill
                                  : CupertinoIcons.circle,
                              color: isOn ? p.accent : p.textTertiary,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
            GlassPillButton(
              primary: true,
              onTap: _saving ? null : _onDone,
              child: Text(
                _saving
                    ? 'Saving...'
                    : selected.isEmpty
                        ? 'Done'
                        : 'Done · ${selected.length} selected',
              ),
            ),
          ],
        );
      },
    );
  }
}
