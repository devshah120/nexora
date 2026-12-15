/// Money display without floating point.
///
/// The backend sends every amount as an exact decimal string (Decimal128 →
/// string). This formatter only regroups the digits of that string for
/// display (Indian grouping: 12,34,567.89). It never parses to `double`, so a
/// figure shown on the phone is byte-for-byte the figure in the ledger.
/// The app never computes totals, taxes or discounts itself: the server does.
abstract final class Money {
  static const rupee = '₹';

  /// "1234567.5" → "₹12,34,567.50". Non-numeric input is returned as-is.
  static String format(String? raw, {String symbol = rupee, int decimals = 2, bool showSymbol = true}) {
    final parts = _split(raw);
    if (parts == null) return raw ?? '—';
    final (negative, whole, frac) = parts;
    final fixedFrac = _fixFraction(frac, decimals);
    final grouped = _groupIndian(whole);
    final body = decimals > 0 ? '$grouped.$fixedFrac' : grouped;
    return '${negative ? '−' : ''}${showSymbol ? symbol : ''}$body';
  }

  /// Compact form for KPI tiles: ₹12.3L, ₹4.5Cr, ₹98.2K. Pure string maths on
  /// the integer part, so no float rounding sneaks into the display.
  static String compact(String? raw, {String symbol = rupee}) {
    final parts = _split(raw);
    if (parts == null) return raw ?? '—';
    final (negative, whole, _) = parts;
    final sign = negative ? '−' : '';
    String scaled(int zeros, String suffix) {
      final head = whole.substring(0, whole.length - zeros);
      final tenth = whole[whole.length - zeros];
      return '$sign$symbol${_groupIndian(head)}${tenth == '0' ? '' : '.$tenth'}$suffix';
    }

    if (whole.length > 7) return scaled(7, 'Cr');
    if (whole.length > 5) return scaled(5, 'L');
    if (whole.length > 3) return scaled(3, 'K');
    return '$sign$symbol$whole';
  }

  static bool isZero(String? raw) {
    final parts = _split(raw);
    if (parts == null) return false;
    final (_, whole, frac) = parts;
    return RegExp(r'^0*$').hasMatch(whole) && RegExp(r'^0*$').hasMatch(frac);
  }

  static bool isNegative(String? raw) {
    final parts = _split(raw);
    return parts != null && parts.$1 && !isZero(raw);
  }

  /// Validates a user-typed amount: digits with at most 2 decimals, > 0.
  static bool isValidInput(String input, {bool allowZero = false}) {
    final t = input.trim();
    if (!RegExp(r'^\d{1,13}(\.\d{1,2})?$').hasMatch(t)) return false;
    return allowZero || !isZero(t);
  }

  /// Normalises user input ("1,200.5" → "1200.5") before it is sent.
  static String normalizeInput(String input) => input.replaceAll(',', '').replaceAll(' ', '').trim();

  static (bool, String, String)? _split(String? raw) {
    if (raw == null) return null;
    var s = raw.trim();
    if (s.isEmpty) return null;
    var negative = false;
    if (s.startsWith('-')) {
      negative = true;
      s = s.substring(1);
    }
    if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(s)) return null;
    final dot = s.indexOf('.');
    final whole = (dot < 0 ? s : s.substring(0, dot)).replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final frac = dot < 0 ? '' : s.substring(dot + 1);
    return (negative, whole, frac);
  }

  /// Pads the fraction to [decimals]. The server already rounds money to
  /// 2 dp (ROUND_HALF_UP), so a longer fraction never arrives for money; for
  /// display of other decimals it is cut, never rounded on the client.
  static String _fixFraction(String frac, int decimals) {
    if (decimals == 0) return '';
    if (frac.length <= decimals) return frac.padRight(decimals, '0');
    return frac.substring(0, decimals);
  }

  static String _groupIndian(String whole) {
    if (whole.length <= 3) return whole;
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    return '${groups.join(',')},$last3';
  }
}

/// Quantities are plain numbers on the server; show them without trailing zeros.
String formatQty(num q) {
  if (q == q.roundToDouble()) return q.toInt().toString();
  return q.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}
