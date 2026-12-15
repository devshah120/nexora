import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/cards.dart';
import '../../shared/catalog.dart';
import '../../shared/forms/form_config.dart';
import '../../shared/forms/list_fields.dart';
import '../../shared/forms/lookups.dart';
import 'master_repository.dart';

/// The name behind a reference id.
class RefText extends ConsumerWidget {
  const RefText({super.key, required this.config, required this.id, this.style, this.textAlign});
  final RefConfig config;
  final String id;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(lookupRecordProvider((config.resource, config.url, id)));
    return Text(r.isLoading ? '…' : (r.value == null ? 'Not available' : recordLabel(r.value!, config)), style: style, textAlign: textAlign, maxLines: 2, overflow: TextOverflow.ellipsis);
  }
}

/// A stored value as a person reads it, by the kind of column or field it is.
String? displayValue(String type, dynamic v, {Map<String, String> labels = const {}}) {
  if (v == null) return null;
  final s = v.toString();
  switch (type) {
    case 'money':
      return Money.format({'v': v}.cast<String, dynamic>().money('v'));
    case 'date':
      return s.isEmpty ? null : Dates.day(s.length == 10 ? Dates.parseDay(s) : DateTime.tryParse(s)?.toLocal());
    case 'yesno' || 'checkbox':
      return v == true ? 'Yes' : 'No';
    case 'count':
      return v is List ? '${v.length}' : s;
    case 'number':
      return v is num ? formatQty(v) : s;
    default:
      if (s.isEmpty) return null;
      if (v is List) return v.join(', ');
      return labels[s] ?? s;
  }
}

/// A record's values laid out like its form: the same sections, labels and
/// choices, with blank and hidden fields left out.
class MasterSections extends StatelessWidget {
  const MasterSections({super.key, required this.type, required this.record});
  final MasterType type;
  final Json record;

  bool _shown(FieldConfig f) => f.showWhenField == null || f.showWhenField!.startsWith('_') || f.showWhenValues.contains(record.path(f.showWhenField!)?.toString() ?? '');

  Widget? _row(FieldConfig f) {
    if (f.isLocal || f.type == FieldType.image || !_shown(f)) return null;
    final v = record.path(f.name);
    if (v == null || v == '') return null;
    if (f.type == FieldType.reference) {
      return KeyValueRow(f.label, '', trailing: RefText(config: f.reference!, id: v.toString(), textAlign: TextAlign.right));
    }
    if (f.type == FieldType.multiReference) {
      if (v is! List || v.isEmpty) return null;
      return KeyValueRow(f.label, '', trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final id in v) RefText(config: f.reference!, id: id.toString(), textAlign: TextAlign.right)]));
    }
    final text = displayValue(f.type.name, v, labels: {for (final o in f.options) o.value: o.label});
    return text == null || text.isEmpty ? null : KeyValueRow(f.label, text);
  }

  @override
  Widget build(BuildContext context) {
    final form = type.form!;
    final cards = <Widget>[];
    // Values the form doesn't ask for: the auto-generated code, use counts …
    final names = {for (final f in form.fields) f.name};
    final extra = <Widget>[
      for (final c in form.columns)
        if (!names.contains(c.key) && c.type != 'badge' && c.key != 'createdAt' && record.path(c.key) != null && record.path(c.key) != '')
          c.reference != null && record.path(c.key) is! List
              ? KeyValueRow(c.label, '', trailing: RefText(config: c.reference!, id: record.path(c.key).toString(), textAlign: TextAlign.right))
              : KeyValueRow(c.label, displayValue(c.type, record.path(c.key), labels: c.labels) ?? '—'),
    ];
    for (final s in form.sections) {
      final rows = [if (cards.isEmpty) ...extra, for (final f in s.fields) if (!f.isList || f.type == FieldType.multiReference) ?_row(f)];
      if (rows.isNotEmpty) cards.add(SectionCard(title: s.label, children: rows));
      for (final f in s.fields.where((f) => f.type == FieldType.lines || f.type == FieldType.variants)) {
        final lines = record.list(f.name);
        if (lines.isEmpty || !_shown(f)) continue;
        final cols = f.type == FieldType.lines ? f.columns : const [LineColumn('sku', 'SKU', 'text'), LineColumn('size', 'Size', 'text'), LineColumn('color', 'Colour', 'text'), LineColumn('barcode', 'Barcode', 'text')];
        cards.add(SectionCard(title: '${f.label} (${lines.length})', children: [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) const Divider(),
            Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.sm), child: LineSummary(columns: cols, row: lines[i])),
          ],
        ]));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), cards[i]],
    ]);
  }
}

/// A record's title; for records named by what they point at, that name.
class MasterTitle extends ConsumerWidget {
  const MasterTitle({super.key, required this.type, required this.record, required this.builder});
  final MasterType type;
  final Json record;
  final Widget Function(String title) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = type.titleRef;
    final cfg = key == null ? null : type.form?.columns.where((c) => c.key == key).firstOrNull?.reference;
    if (cfg == null) return builder(MasterLabels.title(record, type));
    final r = ref.watch(lookupRecordProvider((cfg.resource, cfg.url, record.str(key!)))).value;
    return builder(r == null ? MasterLabels.title(record, type) : recordLabel(r, cfg));
  }
}
