import 'package:material_ui/material_ui.dart';

class GlassPalette {
  final bool isDark;
  final Color canvas;
  final Color ambientTop;
  final Color ambientBottom;
  final Color glassFill;
  final Color glassElevated;
  final Color glassBorderTop;
  final Color glassBorderBottom;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color ctaFill;
  final Color ctaInk;
  final Color accent;
  final Color danger;
  final Color success;

  const GlassPalette({
    required this.isDark,
    required this.canvas,
    required this.ambientTop,
    required this.ambientBottom,
    required this.glassFill,
    required this.glassElevated,
    required this.glassBorderTop,
    required this.glassBorderBottom,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.ctaFill,
    required this.ctaInk,
    required this.accent,
    required this.danger,
    required this.success,
  });

  static GlassPalette of(BuildContext context, {bool locked = false}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return GlassPalette(
        isDark: true,
        canvas: locked ? const Color(0xFF070604) : const Color(0xFF050609),
        ambientTop: locked ? const Color(0xFF422C12) : const Color(0xFF1A2842),
        ambientBottom: locked ? const Color(0xFF1A2436) : const Color(0xFF281F18),
        glassFill: const Color(0x13FFFFFF),
        glassElevated: const Color(0x22FFFFFF),
        glassBorderTop: const Color(0x3DFFFFFF),
        glassBorderBottom: const Color(0x0DFFFFFF),
        textPrimary: const Color(0xFFF7F8FA),
        textSecondary: const Color(0xFFA9B1C0),
        textTertiary: const Color(0xFF838C9E),
        ctaFill: const Color(0xFFF5F6F8),
        ctaInk: const Color(0xFF090A0D),
        accent: const Color(0xFFF2B44B),
        danger: const Color(0xFFFF6B6B),
        success: const Color(0xFF3BD188),
      );
    }

    return GlassPalette(
      isDark: false,
      canvas: locked ? const Color(0xFFF5F1E9) : const Color(0xFFF2F4F8),
      ambientTop: locked ? const Color(0xFFEEDAB8) : const Color(0xFFD6E2F5),
      ambientBottom: locked ? const Color(0xFFDEE6F2) : const Color(0xFFEDE3D6),
      glassFill: const Color(0xB8FFFFFF),
      glassElevated: const Color(0xE8FFFFFF),
      glassBorderTop: const Color(0xFFFFFFFF),
      glassBorderBottom: const Color(0x18111318),
      textPrimary: const Color(0xFF111318),
      textSecondary: const Color(0xFF4D5464),
      textTertiary: const Color(0xFF6B7282),
      ctaFill: const Color(0xFF111318),
      ctaInk: const Color(0xFFFFFFFF),
      accent: const Color(0xFFA96800),
      danger: const Color(0xFFD93025),
      success: const Color(0xFF18804B),
    );
  }
}

String formatClock(int totalSeconds) {
  final s = totalSeconds < 0 ? 0 : totalSeconds;
  final d = s ~/ 86400;
  final h = (s % 86400) ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  if (d > 0) {
    return '${d}d ${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m';
  }
  if (h > 0) {
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
}

String formatDurationLabel(int totalSeconds) {
  final s = totalSeconds < 0 ? 0 : totalSeconds;
  final d = s ~/ 86400;
  final h = (s % 86400) ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final parts = <String>[];
  if (d > 0) parts.add('${d}d');
  if (h > 0) parts.add('${h}h');
  if (m > 0 || parts.isEmpty) {
    if (s > 0 && s < 60 && parts.isEmpty) return '${s}s';
    parts.add('${m}m');
  }
  return parts.join(' ');
}

String formatUnlockTarget(DateTime target, DateTime now) {
  final hour = target.hour % 12 == 0 ? 12 : target.hour % 12;
  final min = target.minute.toString().padLeft(2, '0');
  final amPm = target.hour >= 12 ? 'PM' : 'AM';
  final timeText = '$hour:$min $amPm';

  final today = DateTime(now.year, now.month, now.day);
  final targetDay = DateTime(target.year, target.month, target.day);
  final dayDiff = targetDay.difference(today).inDays;

  if (dayDiff == 0) return 'today at $timeText';
  if (dayDiff == 1) return 'tomorrow at $timeText';
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${weekdays[target.weekday - 1]} at $timeText';
}

String formatResetCountdown(int resetsAtMs, int nowMs) {
  final diffSec = ((resetsAtMs - nowMs) / 1000).floor().clamp(0, 99999999);
  final d = diffSec ~/ 86400;
  final h = (diffSec % 86400) ~/ 3600;
  final m = (diffSec % 3600) ~/ 60;
  if (d > 0) return '${d}d ${h}h ${m}m';
  if (h > 0) return '${h}h ${m}m';
  return '${m}m';
}

String formatDateTime(int epochMs) {
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final min = dt.minute.toString().padLeft(2, '0');
  final amPm = dt.hour >= 12 ? 'PM' : 'AM';
  return '${months[dt.month - 1]} ${dt.day}, $hour:$min $amPm';
}

int minutesUntilMidnight(DateTime now) {
  final midnight = DateTime(now.year, now.month, now.day + 1);
  return midnight.difference(now).inMinutes.clamp(1, 1440);
}
