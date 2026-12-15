import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/permissions/access.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import 'form_config.dart';

/// Values of a form and the rules around them: what shows, what is still
/// missing and what is sent. The rules are the website's
/// (`ResourceFormView.tsx`), so the server sees the same payload from both.
///
/// Values are held flat by field name ("billingAddress.city"); numbers and
/// amounts stay the text the user typed until they are sent.
class FormModel extends ChangeNotifier {
  FormModel({required List<SectionConfig> sections, required Access access, this.editing = false, Json? record, this.salarySplit = false})
      : sections = [
          for (final s in sections)
            if ((!s.createOnly || !editing) && s.permissions.every(access.can))
              SectionConfig(s.label, [for (final f in s.fields) if (f.permissions.every(access.can)) f], description: s.description),
        ].where((s) => s.fields.isNotEmpty).toList() {
    for (final f in fields) {
      _values[f.name] = _initial(f);
    }
    if (record != null) fill(record);
    if (!editing) {
      for (final f in fields) {
        if (f.generatePassword && _blank(_values[f.name])) _values[f.name] = generatePassword();
      }
    }
    _dirty = false;
  }

  final List<SectionConfig> sections;
  final bool editing;
  final bool salarySplit;
  final Map<String, dynamic> _values = {};
  Map<String, String> _errors = {};
  bool _dirty = false;

  /// Photos chosen on screen: bytes to upload, or null to remove.
  final Map<String, ({Uint8List bytes, String filename})?> images = {};

  Iterable<FieldConfig> get fields => sections.expand((s) => s.fields);
  bool get dirty => _dirty;
  Map<String, String> get errors => _errors;

  static const salaryHeads = {'basic', 'hra', 'conveyance', 'specialAllowance', 'otherAllowance'};

  dynamic operator [](String name) => _values[name];
  String text(String name) => _values[name]?.toString() ?? '';

  void set(String name, dynamic value) {
    _values[name] = value;
    _errors = {for (final e in _errors.entries) if (e.key != name && !e.key.startsWith('$name.')) e.key: e.value};
    _dirty = true;
    notifyListeners();
  }

  /// Fills in a value that came from the workspace, not from the user.
  void prefill(String name, dynamic value) {
    if (!_values.containsKey(name)) return;
    final f = fields.firstWhere((f) => f.name == name);
    _values[name] = _fromRecord(f, value);
    notifyListeners();
  }

  void setImage(String name, ({Uint8List bytes, String filename})? image) {
    images[name] = image;
    _dirty = true;
    notifyListeners();
  }

  void showErrors(Map<String, String> errors) {
    _errors = errors;
    notifyListeners();
  }

  void markSaved() => _dirty = false;

  static Object? _initial(FieldConfig f) {
    final d = f.defaultValue;
    switch (f.type) {
      case FieldType.checkbox:
        return d == true;
      case FieldType.lines:
        return [if (d is List) for (final r in d) Map<String, dynamic>.of(asJson(r))];
      case FieldType.variants || FieldType.multiReference || FieldType.permissions:
        return d is List ? [...d] : <dynamic>[];
      case FieldType.number:
        return d == null ? '0' : _numText(d);
      default:
        return d?.toString() ?? '';
    }
  }

  /// Copies a record's values in, as an edit or a copy starts from them.
  void fill(Json record) {
    for (final f in fields) {
      final v = f.type == FieldType.image ? record.path(f.imageVersionField ?? '') : record.path(f.name);
      if (v == null) continue;
      _values[f.name] = _fromRecord(f, v);
    }
    // The buyer form asks for a second address only when there is one.
    if (_values.containsKey('_shippingDiffers')) _values['_shippingDiffers'] = text('shippingAddress.line1').isNotEmpty;
  }

  static Object? _fromRecord(FieldConfig f, dynamic v) {
    switch (f.type) {
      case FieldType.checkbox:
        return v == true || v == 'true';
      case FieldType.lines || FieldType.variants:
        return v is List ? [for (final r in v) Map<String, dynamic>.of(asJson(r))] : <dynamic>[];
      case FieldType.multiReference || FieldType.permissions:
        return v is List ? [for (final r in v) r.toString()] : <dynamic>[];
      case FieldType.number:
        return _numText(v);
      case FieldType.money:
        return v is Map ? (v[r'$numberDecimal'] ?? '').toString() : v.toString();
      case FieldType.date:
        final s = v.toString();
        return s.length >= 10 ? s.substring(0, 10) : s;
      default:
        return v.toString();
    }
  }

  static String _numText(dynamic v) => v is num ? formatQty(v) : v.toString();
  static bool _blank(dynamic v) => v == null || v.toString().trim().isEmpty;

  bool shown(FieldConfig f) => f.showWhenField == null || f.showWhenValues.contains(text(f.showWhenField!));

  /// Salary heads follow the structure once one is chosen: the server works
  /// them out from the amount on save.
  bool locked(FieldConfig f) => salarySplit && salaryHeads.contains(f.name) && text('salaryStructureId').isNotEmpty;

  /// A value the server will work out, shown while typing.
  String computed(FieldConfig f) {
    final minutes = shiftMinutes(text('startTime'), text('endTime'));
    if (minutes == null) return '0';
    final hours = f.compute == 'shiftHalfDayHours' ? minutes / 120 : minutes / 60;
    return formatQty((hours * 100).round() / 100);
  }

  /// Length of a shift; one that ends before it starts runs past midnight.
  static int? shiftMinutes(String start, String end) {
    int? at(String t) {
      final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(t.trim());
      return m == null ? null : int.parse(m[1]!) * 60 + int.parse(m[2]!);
    }

    final s = at(start), e = at(end);
    if (s == null || e == null || s == e) return null;
    return e > s ? e - s : e + 24 * 60 - s;
  }

  /// Problems that can be seen without the server, by field name.
  Map<String, String> validate() {
    final out = <String, String>{};
    for (final f in fields) {
      if (!shown(f) || f.compute != null || f.type == FieldType.image || f.type == FieldType.checkbox) continue;
      final v = _values[f.name];
      if (f.isList) {
        final rows = v is List ? v : const <dynamic>[];
        if (f.type == FieldType.lines) {
          final problem = _lineProblem(f, rows);
          if (problem != null) out[f.name] = problem;
        }
        if (f.required && rows.isEmpty) out[f.name] = f.type == FieldType.lines ? 'Add at least one row' : 'Choose at least one';
        continue;
      }
      final t = text(f.name).trim();
      if (t.isEmpty) {
        if (f.required) out[f.name] = f.type == FieldType.select || f.type == FieldType.reference ? 'Choose one' : 'Required';
        continue;
      }
      if (t.length < f.minLength) out[f.name] = 'Write at least ${f.minLength} characters';
      if (f.type == FieldType.money && !Money.isValidInput(Money.normalizeInput(t), allowZero: true)) out[f.name] = 'Enter an amount like 1500 or 1500.50';
      if (f.type == FieldType.number && num.tryParse(t) == null) out[f.name] = 'Enter a number';
      if (f.type == FieldType.email && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(t)) out[f.name] = 'Enter a valid email';
    }
    return out;
  }

  static String? _lineProblem(FieldConfig f, List<dynamic> rows) {
    for (var i = 0; i < rows.length; i++) {
      final row = asJson(rows[i]);
      if (!_rowFilled(f, row)) continue;
      for (final c in f.columns) {
        if (c.required && _blank(row[c.name])) return 'Row ${i + 1}: ${c.label.toLowerCase()} is required';
      }
    }
    return null;
  }

  /// A row added but never filled in is dropped, not reported. Rows are judged
  /// by their text columns (numbers start pre-filled); a table of only
  /// numbers, like incentive slabs, by its numbers.
  static bool _rowFilled(FieldConfig f, Json row) {
    final textCols = f.columns.where((c) => c.type != 'number');
    return (textCols.isEmpty ? f.columns : textCols).any((c) => !_blank(row[c.name]));
  }

  static num _toNum(dynamic v) => v is num ? v : (num.tryParse(v?.toString().trim() ?? '') ?? 0);

  /// What is sent to the server.
  Json payload() {
    final out = <String, dynamic>{};
    for (final f in fields) {
      if (!shown(f) || f.isLocal || f.type == FieldType.image || f.compute != null) continue;
      final v = _values[f.name];
      switch (f.type) {
        case FieldType.lines:
          _put(out, f.name, [
            for (final r in (v as List? ?? const <dynamic>[]).map(asJson))
              if (_rowFilled(f, r))
                {
                  for (final c in f.columns)
                    if (c.type == 'number') c.name: _toNum(r[c.name]) else if (!_blank(r[c.name])) c.name: c.type == 'money' ? Money.normalizeInput(r[c.name].toString()) : r[c.name],
                },
          ]);
        case FieldType.variants || FieldType.multiReference || FieldType.permissions:
          _put(out, f.name, v ?? <dynamic>[]);
        case FieldType.date:
          // "" is sent on purpose: it is how an edit clears a date.
          _put(out, f.name, v ?? '');
        case FieldType.number:
          _put(out, f.name, _toNum(v));
        case FieldType.checkbox:
          _put(out, f.name, v == true);
        default:
          final t = text(f.name).trim();
          if (t.isEmpty && !f.required && !f.sendBlank) continue;
          _put(out, f.name, f.type == FieldType.money ? Money.normalizeInput(t) : t);
      }
    }
    return out;
  }

  static void _put(Json target, String dotted, Object? value) {
    final parts = dotted.split('.');
    var cur = target;
    for (final p in parts.take(parts.length - 1)) {
      cur = cur.putIfAbsent(p, () => <String, dynamic>{}) as Json;
    }
    cur[parts.last] = value;
  }

  /// A strong temporary password: upper, lower, digit and symbol, 12
  /// characters, no look-alikes.
  static String generatePassword() {
    const sets = ['ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnpqrstuvwxyz', '23456789', r'@#$%&*!?'];
    final rnd = Random.secure();
    String pick(String s) => s[rnd.nextInt(s.length)];
    final all = sets.join();
    return ([...sets.map(pick), for (var i = 0; i < 8; i++) pick(all)]..shuffle(rnd)).join();
  }
}
