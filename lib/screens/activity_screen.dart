import 'package:material_ui/material_ui.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';
import '../widgets/screen_time_chart.dart';

class ActivityScreen extends StatefulWidget {
  final LockController controller;

  const ActivityScreen({super.key, required this.controller});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    if (!widget.controller.state.isLocked) {
      widget.controller.loadScreenTime();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final stats = widget.controller.state.stats;
        final history = widget.controller.state.history.where((item) {
          if (_filter == 'all') return true;
          return item.status == _filter;
        }).toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _StatGlassCard(
                      value: '${stats.streakDays}d',
                      label: 'Streak',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatGlassCard(
                      value: '${stats.totalCompleted}',
                      label: 'Completed',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatGlassCard(
                      value: formatDurationLabel(stats.weeklyCompletedSeconds),
                      label: 'This week',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ScreenTimeChartCard(controller: widget.controller),
              const SizedBox(height: 14),
              GlassSegmentedControl<String>(
                options: const [
                  GlassSegmentedOption(value: 'all', label: 'All'),
                  GlassSegmentedOption(value: 'completed', label: 'Done'),
                  GlassSegmentedOption(value: 'emergency_open', label: 'Opens'),
                  GlassSegmentedOption(value: 'broken', label: 'Broken'),
                ],
                value: _filter,
                onChanged: (v) => setState(() => _filter = v),
              ),
              const SizedBox(height: 14),
              if (history.isEmpty)
                GlassSurface(
                  borderRadius: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
                  child: Column(
                    children: [
                      Text(
                        widget.controller.state.history.isEmpty
                            ? 'No sessions yet'
                            : 'No matching sessions',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.controller.state.history.isEmpty
                            ? 'Your completed and early-unlocked focus sessions will appear here.'
                            : 'Try switching the filter above.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: p.textSecondary),
                      ),
                    ],
                  ),
                )
              else
                ...history.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HistoryRow(item: item),
                    )),
            ],
          ),
        );
      },
    );
  }
}

class _StatGlassCard extends StatelessWidget {
  final String value;
  final String label;

  const _StatGlassCard({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return GlassSurface(
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final SessionHistoryItem item;

  const _HistoryRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final (badgeText, badgeColor) = switch (item.status) {
      'completed' => ('Completed', p.success),
      'emergency_open' => ('Emergency', p.accent),
      _ => ('Broken', p.danger),
    };

    final modeText = item.mode == 'full_phone'
        ? 'Full Phone'
        : item.appNames.isEmpty
            ? 'Selected Apps'
            : item.appNames.join(', ');

    return GlassSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: badgeColor.withValues(alpha: 0.14),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: badgeColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatDurationLabel(item.durationSeconds),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Text(
                formatDateTime(item.endedAtMs),
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            modeText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}
