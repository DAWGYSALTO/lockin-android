import 'package:cupertino_ui/cupertino_ui.dart';
import '../services/lock_channel.dart';
import '../sheets/unlock_options_sheet.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';
import '../widgets/vault_ring.dart';

class LockedScreen extends StatelessWidget {
  final LockController controller;

  const LockedScreen({super.key, required this.controller});

  String _formatRelativeTime(int postedAtMs, int nowMs) {
    if (postedAtMs <= 0) return 'now';
    final diffSec = ((nowMs - postedAtMs) / 1000).floor();
    if (diffSec < 60) return 'just now';
    final diffMin = diffSec ~/ 60;
    if (diffMin < 60) return '${diffMin}m ago';
    final diffHour = diffMin ~/ 60;
    if (diffHour < 24) return '${diffHour}h ago';
    final diffDay = diffHour ~/ 24;
    return '${diffDay}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: true);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final remaining = controller.liveRemainingSeconds;
        final waitSec = controller.liveWaitRemainingSeconds;
        final isFullPhone = state.mode == 'full_phone';
        final modeLabel = isFullPhone
            ? 'Phone Locked'
            : '${state.blockedNames.length} App${state.blockedNames.length == 1 ? '' : 's'} Locked';
        final notifications = state.readOnlyNotifications;
        final nowMs = state.serverNowMs > 0
            ? state.serverNowMs
            : DateTime.now().millisecondsSinceEpoch;

        final hasStatusPill = state.breakInfo.lockedOut || waitSec > 0;

        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          child: Column(
            children: [
              Expanded(
                child: notifications.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              VaultRing(
                                remainingSeconds: remaining,
                                totalDurationSeconds: state.durationSeconds,
                                endsAtMs: state.endsAtMs,
                                serverNowMs: state.serverNowMs,
                                modeLabel: modeLabel,
                              ),
                              if (state.pomodoro.isFocus) ...[
                                const SizedBox(height: 14),
                                _PomodoroRoundPill(pomodoro: state.pomodoro),
                              ],
                              if (state.emergencyOnly) ...[
                                const SizedBox(height: 16),
                                const _EmergencyOnlyPill(),
                              ],
                              if (hasStatusPill) ...[
                                const SizedBox(height: 14),
                                _StatusPill(
                                  lockedOut: state.breakInfo.lockedOut,
                                  waitSec: waitSec,
                                ),
                              ],
                              if (!isFullPhone &&
                                  state.blockedNames.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                Text(
                                  state.blockedNames.join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        child: Column(
                          children: [
                            const SizedBox(height: 10),
                            VaultRing(
                              remainingSeconds: remaining,
                              totalDurationSeconds: state.durationSeconds,
                              endsAtMs: state.endsAtMs,
                              serverNowMs: state.serverNowMs,
                              modeLabel: modeLabel,
                            ),
                            if (state.pomodoro.isFocus) ...[
                              const SizedBox(height: 14),
                              _PomodoroRoundPill(pomodoro: state.pomodoro),
                            ],
                            if (state.emergencyOnly) ...[
                              const SizedBox(height: 14),
                              const _EmergencyOnlyPill(),
                            ],
                            if (hasStatusPill) ...[
                              const SizedBox(height: 12),
                              _StatusPill(
                                lockedOut: state.breakInfo.lockedOut,
                                waitSec: waitSec,
                              ),
                            ],
                            if (!isFullPhone &&
                                state.blockedNames.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text(
                                state.blockedNames.join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Allowed Notifications',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...notifications.map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: GlassSurface(
                                  locked: true,
                                  borderRadius: 20,
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.appName.isNotEmpty
                                                  ? item.appName
                                                  : item.packageName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: p.accent,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${_formatRelativeTime(item.postedAtMs, nowMs)} · Read-only',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: p.textTertiary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (item.title.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          item.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                      ],
                                      if (item.text.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          item.text,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: p.textSecondary,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              GlassPillButton(
                locked: true,
                onTap: () => showGlassSheet(
                  context: context,
                  builder: (_) => UnlockOptionsSheet(controller: controller),
                ),
                child: const Text('Unlock Options'),
              ),
              const SizedBox(height: 8),
              CupertinoButton(
                minimumSize: const Size(44, 44),
                onPressed: controller.openEmergencyDialer,
                child: Text(
                  'Emergency Call',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: p.textSecondary,
                    shadows: p.isDark
                        ? const [
                            Shadow(
                              color: Color(0xAA000000),
                              blurRadius: 8,
                              offset: Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PomodoroRoundPill extends StatelessWidget {
  final PomodoroInfo pomodoro;

  const _PomodoroRoundPill({required this.pomodoro});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: true);
    final label = pomodoro.currentRound < pomodoro.totalRounds
        ? 'Pomodoro · Round ${pomodoro.currentRound} of ${pomodoro.totalRounds} · ${pomodoro.breakMinutes}m break next'
        : 'Pomodoro · Final Round ${pomodoro.currentRound} of ${pomodoro.totalRounds}';

    return GlassSurface(
      locked: true,
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.timer,
            size: 14,
            color: p.accent,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyOnlyPill extends StatelessWidget {
  const _EmergencyOnlyPill();

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: true);
    return GlassSurface(
      locked: true,
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.lock_shield_fill,
            size: 14,
            color: p.danger,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Class Lock · Emergency open only',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool lockedOut;
  final int waitSec;

  const _StatusPill({
    required this.lockedOut,
    required this.waitSec,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: true);
    final color = lockedOut ? p.danger : p.accent;
    final label = lockedOut
        ? 'Lock pick locked out until timer ends'
        : 'Next lock pick in ${formatClock(waitSec)}';

    return GlassSurface(
      locked: true,
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            lockedOut ? CupertinoIcons.lock_slash : CupertinoIcons.hourglass,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
