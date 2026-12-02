import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import '../services/lock_channel.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_surface.dart';

String formatScheduleTime(int hour, int minute) {
  final hh = hour.toString().padLeft(2, '0');
  final mm = minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

int computeScheduleDurationMinutes({
  required int startHour,
  required int startMinute,
  required int endHour,
  required int endMinute,
}) {
  final startTotal = startHour.clamp(0, 23) * 60 + startMinute.clamp(0, 59);
  final endTotal = endHour.clamp(0, 23) * 60 + endMinute.clamp(0, 59);
  var diff = endTotal - startTotal;
  if (diff <= 0) {
    diff += 1440;
  }
  return diff.clamp(1, 1440);
}

(int hour, int minute) computeScheduleEndTime(
  int startHour,
  int startMinute,
  int durationMinutes,
) {
  final startTotal = startHour.clamp(0, 23) * 60 + startMinute.clamp(0, 59);
  final endTotal = (startTotal + durationMinutes.clamp(1, 1440)) % 1440;
  return (endTotal ~/ 60, endTotal % 60);
}

String formatScheduleDays(List<int> daysOfWeek) {
  final sorted = daysOfWeek.toSet().toList()..sort();
  if (sorted.isEmpty || sorted.length == 7) return 'Every day';
  if (sorted.length == 5 &&
      sorted[0] == 1 &&
      sorted[1] == 2 &&
      sorted[2] == 3 &&
      sorted[3] == 4 &&
      sorted[4] == 5) {
    return 'Mon-Fri';
  }
  if (sorted.length == 2 && sorted[0] == 6 && sorted[1] == 7) {
    return 'Weekends';
  }
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return sorted.map((d) => names[(d - 1).clamp(0, 6)]).join(', ');
}

String summarizeSchedulesStatus(List<AutoLockSchedule> schedules) {
  final active = schedules.where((s) => s.enabled).toList();
  if (active.isEmpty) return 'Off';
  if (active.length == 1) {
    final s = active.first;
    return '1 active · ${formatScheduleTime(s.startHour, s.startMinute)}';
  }
  return '${active.length} active';
}

enum _TimeField { start, end }

class SchedulesSheet extends StatefulWidget {
  final LockController controller;

  const SchedulesSheet({super.key, required this.controller});

  @override
  State<SchedulesSheet> createState() => _SchedulesSheetState();
}

class _SchedulesSheetState extends State<SchedulesSheet> {
  bool _editing = false;
  String? _editingId;
  late TextEditingController _labelController;
  int _startHour = 22;
  int _startMinute = 0;
  int _endHour = 23;
  int _endMinute = 0;
  _TimeField _activeTimeField = _TimeField.start;
  int _pickerVersion = 0;
  Set<int> _days = {1, 2, 3, 4, 5, 6, 7};
  String _mode = 'full_phone';
  bool _emergencyOnly = false;
  bool _enabled = true;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController();
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  void _openEditor({AutoLockSchedule? existing}) {
    HapticFeedback.selectionClick();
    setState(() {
      _error = '';
      _editing = true;
      _activeTimeField = _TimeField.start;
      _pickerVersion++;
      if (existing != null) {
        _editingId = existing.id;
        _labelController.text = existing.label;
        _startHour = existing.startHour;
        _startMinute = existing.startMinute;
        final (eh, em) = computeScheduleEndTime(
          existing.startHour,
          existing.startMinute,
          existing.durationMinutes,
        );
        _endHour = eh;
        _endMinute = em;
        _days = existing.daysOfWeek.toSet();
        _mode = existing.mode;
        _emergencyOnly = existing.emergencyOnly;
        _enabled = existing.enabled;
      } else {
        _editingId = null;
        _labelController.text = '';
        _startHour = 22;
        _startMinute = 0;
        _endHour = 23;
        _endMinute = 0;
        _days = {1, 2, 3, 4, 5, 6, 7};
        _mode = 'full_phone';
        _emergencyOnly = false;
        _enabled = true;
      }
    });
  }

  Future<void> _saveCurrent() async {
    if (_saving) return;
    if (_days.isEmpty) {
      setState(() => _error = 'Select at least one day.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final sortedDays = _days.toList()..sort();
    final durationMinutes = computeScheduleDurationMinutes(
      startHour: _startHour,
      startMinute: _startMinute,
      endHour: _endHour,
      endMinute: _endMinute,
    );
    final res = await widget.controller.saveSchedule(
      id: _editingId,
      label: _labelController.text.trim(),
      enabled: _enabled,
      startHour: _startHour,
      startMinute: _startMinute,
      durationMinutes: durationMinutes,
      daysOfWeek: sortedDays,
      mode: _mode,
      emergencyOnly: _emergencyOnly,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.ok) {
      setState(() => _editing = false);
    } else {
      setState(() => _error = res.error ?? 'Could not save schedule.');
    }
  }

  Future<void> _deleteCurrent() async {
    final id = _editingId;
    if (_saving || id == null) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _saving = true;
      _error = '';
    });
    final res = await widget.controller.deleteSchedule(id);
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.ok) {
      setState(() {
        _editing = false;
        _editingId = null;
      });
    } else {
      setState(() => _error = res.error ?? 'Could not delete schedule.');
    }
  }

  Future<void> _applyTemplate({
    required String label,
    required int hour,
    required int minute,
    required int durationMinutes,
    required List<int> daysOfWeek,
    bool emergencyOnly = false,
  }) async {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(() {
      _saving = true;
      _error = '';
    });
    final res = await widget.controller.saveSchedule(
      label: label,
      enabled: true,
      startHour: hour,
      startMinute: minute,
      durationMinutes: durationMinutes,
      daysOfWeek: daysOfWeek,
      mode: 'full_phone',
      emergencyOnly: emergencyOnly,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!res.ok && res.error != null) {
      setState(() => _error = res.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        if (state.isLocked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Schedules Unavailable',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Schedules cannot be viewed or changed while your phone is locked.',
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

        if (_editing) {
          return _buildEditorView(context, p);
        }
        return _buildListView(context, p, state.schedules);
      },
    );
  }

  Widget _buildListView(
    BuildContext context,
    GlassPalette p,
    List<AutoLockSchedule> schedules,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Auto-Lock Schedules',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                ),
              ),
            ),
            if (schedules.isNotEmpty)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openEditor(),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: p.accent.withValues(alpha: 0.16),
                    border: Border.all(color: p.accent.withValues(alpha: 0.35)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '+ Add',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Automatically start focus locks at scheduled times.',
          style: TextStyle(fontSize: 13, color: p.textSecondary, height: 1.4),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(_error, style: TextStyle(fontSize: 12, color: p.danger)),
        ],
        const SizedBox(height: 16),
        if (schedules.isEmpty)
          _buildEmptyState(p)
        else
          ...schedules.map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ScheduleTile(
                  schedule: s,
                  palette: p,
                  onTap: () => _openEditor(existing: s),
                  onToggle: (val) async {
                    final res = await widget.controller.toggleSchedule(s.id, val);
                    if (!mounted) return;
                    if (!res.ok && res.error != null) {
                      setState(() => _error = res.error!);
                    }
                  },
                  onDelete: () async {
                    final res = await widget.controller.deleteSchedule(s.id);
                    if (!mounted) return;
                    if (!res.ok && res.error != null) {
                      setState(() => _error = res.error!);
                    }
                  },
                ),
              )),
        const SizedBox(height: 8),
        GlassPillButton(
          onTap: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _buildEmptyState(GlassPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'No schedules yet',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Start with a quick preset or build your own.',
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
              const SizedBox(height: 12),
              _TemplatePill(
                title: 'Class · 08:30 to 10:00 · 1h 30m',
                subtitle: 'Mon-Fri · Full Phone · Emergency only',
                palette: p,
                onTap: _saving
                    ? null
                    : () => _applyTemplate(
                          label: 'Class',
                          hour: 8,
                          minute: 30,
                          durationMinutes: 90,
                          daysOfWeek: const [1, 2, 3, 4, 5],
                          emergencyOnly: true,
                        ),
              ),
              const SizedBox(height: 8),
              _TemplatePill(
                title: 'Sleep · 23:00 to 07:00 · 8h',
                subtitle: 'Every day · Full Phone',
                palette: p,
                onTap: _saving
                    ? null
                    : () => _applyTemplate(
                          label: 'Sleep',
                          hour: 23,
                          minute: 0,
                          durationMinutes: 480,
                          daysOfWeek: const [1, 2, 3, 4, 5, 6, 7],
                        ),
              ),
              const SizedBox(height: 8),
              _TemplatePill(
                title: 'Deep Work · 09:00 to 11:00 · 2h',
                subtitle: 'Mon-Fri · Full Phone',
                palette: p,
                onTap: _saving
                    ? null
                    : () => _applyTemplate(
                          label: 'Deep Work',
                          hour: 9,
                          minute: 0,
                          durationMinutes: 120,
                          daysOfWeek: const [1, 2, 3, 4, 5],
                        ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassPillButton(
          primary: true,
          onTap: () => _openEditor(),
          child: const Text('+ Add Schedule'),
        ),
      ],
    );
  }

  Widget _buildEditorView(BuildContext context, GlassPalette p) {
    const quickLengths = <(String, int)>[
      ('45m', 45),
      ('50m', 50),
      ('1h 15m', 75),
      ('1h 30m', 90),
      ('2h', 120),
    ];
    const dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    final durationMinutes = computeScheduleDurationMinutes(
      startHour: _startHour,
      startMinute: _startMinute,
      endHour: _endHour,
      endMinute: _endMinute,
    );
    final startTotal = _startHour * 60 + _startMinute;
    final endTotal = _endHour * 60 + _endMinute;
    final isNextDay = endTotal <= startTotal;
    final pickerHour =
        _activeTimeField == _TimeField.start ? _startHour : _endHour;
    final pickerMinute =
        _activeTimeField == _TimeField.start ? _startMinute : _endMinute;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _editingId == null ? 'New Schedule' : 'Edit Schedule',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        CupertinoTextField(
          controller: _labelController,
          placeholder: 'Class or schedule name (e.g. Math 101)',
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style: TextStyle(fontSize: 14, color: p.textPrimary),
          placeholderStyle: TextStyle(fontSize: 14, color: p.textTertiary),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TimeEndpointPill(
                label: 'Starts',
                timeText: formatScheduleTime(_startHour, _startMinute),
                active: _activeTimeField == _TimeField.start,
                palette: p,
                onTap: () {
                  if (_activeTimeField != _TimeField.start) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _activeTimeField = _TimeField.start;
                      _pickerVersion++;
                    });
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TimeEndpointPill(
                label: 'Ends',
                badge: isNextDay ? 'Next day' : null,
                timeText: formatScheduleTime(_endHour, _endMinute),
                active: _activeTimeField == _TimeField.end,
                palette: p,
                onTap: () {
                  if (_activeTimeField != _TimeField.end) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _activeTimeField = _TimeField.end;
                      _pickerVersion++;
                    });
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Locks for ${formatDurationLabel(durationMinutes * 60)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: p.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 128,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: p.glassFill,
            border: Border.all(
              color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
            ),
          ),
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: p.isDark ? Brightness.dark : Brightness.light,
              textTheme: CupertinoTextThemeData(
                dateTimePickerTextStyle: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w400,
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            child: CupertinoDatePicker(
              key: ValueKey(
                'picker_${_editingId}_${_activeTimeField.name}_$_pickerVersion',
              ),
              mode: CupertinoDatePickerMode.time,
              use24hFormat: true,
              initialDateTime: DateTime(2026, 1, 1, pickerHour, pickerMinute),
              onDateTimeChanged: (dt) {
                setState(() {
                  if (_activeTimeField == _TimeField.start) {
                    _startHour = dt.hour;
                    _startMinute = dt.minute;
                  } else {
                    _endHour = dt.hour;
                    _endMinute = dt.minute;
                  }
                });
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Quick Length',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: quickLengths.map((item) {
            final (label, mins) = item;
            final active = durationMinutes == mins;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                final (eh, em) =
                    computeScheduleEndTime(_startHour, _startMinute, mins);
                setState(() {
                  _endHour = eh;
                  _endMinute = em;
                  _pickerVersion++;
                });
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 52),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: active
                      ? p.accent.withValues(alpha: 0.2)
                      : p.glassFill,
                  border: Border.all(
                    color: active
                        ? p.accent.withValues(alpha: 0.65)
                        : p.glassBorderTop.withValues(alpha: p.isDark ? 0.12 : 0.65),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? p.accent : p.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Text(
          'Repeat',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: List.generate(7, (idx) {
            final day = idx + 1;
            final active = _days.contains(day);
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (active) {
                      _days.remove(day);
                    } else {
                      _days.add(day);
                    }
                  });
                },
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active
                            ? p.accent.withValues(alpha: 0.22)
                            : p.glassFill,
                        border: Border.all(
                          color: active
                              ? p.accent.withValues(alpha: 0.7)
                              : p.glassBorderTop.withValues(
                                  alpha: p.isDark ? 0.12 : 0.65,
                                ),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        dayLetters[idx],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: active ? p.accent : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        GlassSegmentedControl<String>(
          options: const [
            GlassSegmentedOption(value: 'full_phone', label: 'Full Phone'),
            GlassSegmentedOption(value: 'apps', label: 'Selected Apps'),
          ],
          value: _mode,
          onChanged: (val) => setState(() => _mode = val),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _emergencyOnly = !_emergencyOnly);
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: p.glassFill,
              border: Border.all(
                color: _emergencyOnly
                    ? p.danger.withValues(alpha: 0.4)
                    : p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Strict Class Lock',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Disables normal lock picking. Only Emergency Open can unlock early.',
                        style: TextStyle(
                          fontSize: 12,
                          color: p.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CupertinoSwitch(
                  value: _emergencyOnly,
                  activeTrackColor: p.danger,
                  onChanged: (val) {
                    HapticFeedback.selectionClick();
                    setState(() => _emergencyOnly = val);
                  },
                ),
              ],
            ),
          ),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(_error, style: TextStyle(fontSize: 12, color: p.danger)),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: GlassPillButton(
                onTap: _saving ? null : () => setState(() => _editing = false),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlassPillButton(
                primary: true,
                onTap: _saving ? null : _saveCurrent,
                child: Text(_saving ? 'Saving...' : 'Save'),
              ),
            ),
          ],
        ),
        if (_editingId != null) ...[
          const SizedBox(height: 10),
          GlassPillButton(
            danger: true,
            onTap: _saving ? null : _deleteCurrent,
            child: const Text('Delete Schedule'),
          ),
        ],
      ],
    );
  }
}

class _TimeEndpointPill extends StatelessWidget {
  final String label;
  final String? badge;
  final String timeText;
  final bool active;
  final GlassPalette palette;
  final VoidCallback onTap;

  const _TimeEndpointPill({
    required this.label,
    this.badge,
    required this.timeText,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: active ? p.accent.withValues(alpha: 0.14) : p.glassFill,
          border: Border.all(
            color: active
                ? p.accent.withValues(alpha: 0.65)
                : p.glassBorderTop.withValues(alpha: p.isDark ? 0.14 : 0.7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: active ? p.accent : p.textSecondary,
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: p.accent.withValues(alpha: 0.16),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: p.accent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              timeText,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.5,
                color: p.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleTile extends StatelessWidget {
  final AutoLockSchedule schedule;
  final GlassPalette palette;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  const _ScheduleTile({
    required this.schedule,
    required this.palette,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final startStr = formatScheduleTime(schedule.startHour, schedule.startMinute);
    final (endH, endM) = computeScheduleEndTime(
      schedule.startHour,
      schedule.startMinute,
      schedule.durationMinutes,
    );
    final endStr = formatScheduleTime(endH, endM);
    final durStr = formatDurationLabel(schedule.durationMinutes * 60);
    final daysStr = formatScheduleDays(schedule.daysOfWeek);
    final modeStr = schedule.mode == 'apps' ? 'Selected Apps' : 'Full Phone';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$startStr to $endStr · $durStr',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: schedule.enabled ? p.textPrimary : p.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (schedule.label.isNotEmpty)
                        Text(
                          schedule.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: p.accent,
                          ),
                        ),
                      if (schedule.emergencyOnly)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: p.danger.withValues(alpha: 0.14),
                          ),
                          child: Text(
                            'Emergency only',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: p.danger,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$daysStr · $modeStr',
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                  ),
                ],
              ),
            ),
            CupertinoSwitch(
              value: schedule.enabled,
              activeTrackColor: p.accent,
              onChanged: onToggle,
            ),
            CupertinoButton(
              minimumSize: const Size(44, 44),
              padding: EdgeInsets.zero,
              onPressed: onDelete,
              child: Icon(
                CupertinoIcons.trash,
                size: 18,
                color: p.danger.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplatePill extends StatelessWidget {
  final String title;
  final String subtitle;
  final GlassPalette palette;
  final VoidCallback? onTap;

  const _TemplatePill({
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: p.glassElevated,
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
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: p.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(CupertinoIcons.plus_circle, size: 18, color: p.accent),
          ],
        ),
      ),
    );
  }
}
