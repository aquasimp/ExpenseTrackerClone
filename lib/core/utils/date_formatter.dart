import 'package:intl/intl.dart';

abstract final class DateFormatter {
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy', 'en_IN');
  static final DateFormat _timeFmt = DateFormat('hh:mm a', 'en_IN');
  static final DateFormat _monthYearFmt = DateFormat('MMMM yyyy', 'en_IN');
  static final DateFormat _shortDayFmt = DateFormat('dd MMM', 'en_IN');
  static final DateFormat _isoDateFmt = DateFormat('yyyy-MM-dd');

  static String formatDate(DateTime dt, {String? pattern}) {
    if (pattern != null && pattern != 'dd MMM yyyy') {
      return DateFormat(pattern, 'en_IN').format(dt);
    }
    return _dateFmt.format(dt);
  }

  static String formatTime(DateTime dt, {bool use24Hour = false}) {
    if (use24Hour) {
      return DateFormat('HH:mm', 'en_IN').format(dt);
    }
    return _timeFmt.format(dt).toUpperCase();
  }

  static String formatMonthYear(DateTime dt) => _monthYearFmt.format(dt);

  static String reportingMonth(DateTime start) {
    if (start.day == 1) return formatMonthYear(start);
    final last = DateTime(start.year, start.month + 1, start.day - 1);
    return '${formatShortDay(start)} – ${formatDate(last)}';
  }

  static String formatShortDay(DateTime dt) => _shortDayFmt.format(dt);

  static String formatIsoDate(DateTime dt) => _isoDateFmt.format(dt);

  static String formatRelativeDay(DateTime dt, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return _dateFmt.format(dt);
  }

  static String greetingForHour(int hour) {
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  /// Formats a human-readable relative time for backup status.
  static String formatLastSynced(int syncedAtMs, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final dt = DateTime.fromMillisecondsSinceEpoch(syncedAtMs);
    final diff = ref.difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${_dateFmt.format(dt)} · ${_timeFmt.format(dt)}';
  }
}
