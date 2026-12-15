import 'package:intl/intl.dart';

abstract final class Dates {
  static final _day = DateFormat('d MMM yyyy');
  static final _dayShort = DateFormat('d MMM');
  static final _dayTime = DateFormat('d MMM yyyy, h:mm a');
  static final _time = DateFormat('h:mm a');
  static final _api = DateFormat('yyyy-MM-dd');
  static final _month = DateFormat('MMMM yyyy');
  static final _weekday = DateFormat('EEEE');

  static String day(DateTime? d) => d == null ? '—' : _day.format(d);
  static String dayShort(DateTime? d) => d == null ? '—' : _dayShort.format(d);
  static String dayTime(DateTime? d) => d == null ? '—' : _dayTime.format(d);
  static String time(DateTime? d) => d == null ? '—' : _time.format(d);
  static String month(DateTime d) => _month.format(d);
  static String weekday(DateTime d) => _weekday.format(d);

  /// The server's day keys and filters use `yyyy-MM-dd`.
  static String api(DateTime d) => _api.format(d);

  /// Parses a `yyyy-MM-dd` day key as a local calendar date.
  static DateTime? parseDay(String? key) {
    if (key == null || key.length < 10) return null;
    return DateTime.tryParse(key.substring(0, 10));
  }

  static String dayKeyLabel(String? key) => day(parseDay(key));

  /// "just now", "5m", "3h", "2d", else a date.
  static String relative(DateTime? d, {DateTime? now}) {
    if (d == null) return '';
    final n = now ?? DateTime.now();
    final diff = n.difference(d);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return d.year == n.year ? dayShort(d) : day(d);
  }

  static String greeting([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }
}

/// "SALES_INVOICE" / "sales-invoices" → "Sales Invoice(s)".
String humanize(String raw) {
  if (raw.isEmpty) return raw;
  final words = raw.replaceAll(RegExp(r'[_\-]+'), ' ').trim().toLowerCase().split(RegExp(r'\s+'));
  return words.map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}
