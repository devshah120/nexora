/// Typed readers over decoded JSON. The analyzer runs with `strict-casts`, so
/// every DTO reads fields through these instead of trusting `dynamic`.
/// A missing or mistyped field falls back to an empty value rather than
/// crashing a screen: the backend is the source of truth and may add or
/// omit optional fields between versions.
typedef Json = Map<String, dynamic>;

extension JsonRead on Json {
  String str(String key, [String fallback = '']) {
    final v = this[key];
    if (v == null) return fallback;
    if (v is String) return v;
    return v.toString();
  }

  String? strOrNull(String key) {
    final v = this[key];
    if (v == null) return null;
    final s = v is String ? v : v.toString();
    return s.isEmpty ? null : s;
  }

  int integer(String key, [int fallback = 0]) {
    final v = this[key];
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  /// For quantities and day counts only (never money: money is a string).
  num number(String key, [num fallback = 0]) {
    final v = this[key];
    if (v is num) return v;
    if (v is String) return num.tryParse(v) ?? fallback;
    return fallback;
  }

  bool boolean(String key, [bool fallback = false]) {
    final v = this[key];
    if (v is bool) return v;
    if (v is String) return v == 'true';
    return fallback;
  }

  /// A money/decimal value, kept as the exact decimal string the server sent.
  String money(String key) {
    final v = this[key];
    if (v == null) return '0';
    if (v is String) return v.isEmpty ? '0' : v;
    if (v is Map && v[r'$numberDecimal'] != null) return v[r'$numberDecimal'].toString();
    return v.toString();
  }

  String? moneyOrNull(String key) => this[key] == null ? null : money(key);

  DateTime? date(String key) {
    final v = this[key];
    if (v is String && v.isNotEmpty) return DateTime.tryParse(v)?.toLocal();
    return null;
  }

  Json obj(String key) {
    final v = this[key];
    if (v is Map) return v.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  Json? objOrNull(String key) {
    final v = this[key];
    if (v is Map) return v.cast<String, dynamic>();
    return null;
  }

  List<Json> list(String key) {
    final v = this[key];
    if (v is List) return v.whereType<Map<dynamic, dynamic>>().map((e) => e.cast<String, dynamic>()).toList();
    return const [];
  }

  List<String> strings(String key) {
    final v = this[key];
    if (v is List) return v.map((e) => e.toString()).toList();
    return const [];
  }

  /// Reads a dotted path such as `customer.name` or `totals.grandTotal`.
  dynamic path(String dotted) {
    dynamic cur = this;
    for (final part in dotted.split('.')) {
      if (cur is Map) {
        cur = cur[part];
      } else {
        return null;
      }
    }
    return cur;
  }
}

Json asJson(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
