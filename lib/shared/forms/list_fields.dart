import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/feedback.dart';
import 'form_config.dart';
import 'form_sheet.dart';
import 'lookups.dart';
import '../../core/theme/app_icons.dart';

class _ListShell extends StatelessWidget {
  const _ListShell({required this.field, required this.count, required this.children, required this.actions, this.error});
  final FieldConfig field;
  final int count;
  final String? error;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FieldLabel('${field.label}${count > 0 ? ' ($count)' : ''}', required: field.required),
        if (field.hint != null) Text(field.hint!, style: AppText.caption),
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(height: 1), children[i]],
        if (error != null) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(error!, style: AppText.caption.copyWith(color: AppColors.danger))),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: actions),
      ]);
}

List<Json> _without(List<Json> rows, int index) => [
      for (var i = 0; i < rows.length; i++)
        if (i != index) rows[i],
    ];

/// The website's inline table of sub-rows, as a list edited one row at a time.
class LinesField extends StatelessWidget {
  const LinesField({super.key, required this.field, required this.rows, required this.onChanged, this.error});
  final FieldConfig field;
  final List<Json> rows;
  final String? error;
  final ValueChanged<List<Json>> onChanged;

  static FieldConfig _asField(LineColumn c) => FieldConfig(
        c.name,
        c.label,
        switch (c.type) { 'number' => FieldType.number, 'money' => FieldType.money, 'reference' => FieldType.reference, 'select' => FieldType.select, _ => FieldType.text },
        required: c.required,
        placeholder: c.placeholder,
        options: c.options,
        reference: c.reference,
        variantOf: c.type == 'variant' ? c.itemColumn : null,
        defaultValue: c.defaultValue ?? (c.type == 'number' ? 1 : null),
      );

  Future<void> _edit(BuildContext context, int? index) async {
    final result = await showFormSheet<Json>(
      context,
      title: index == null ? (field.addLabel ?? 'Add row') : 'Edit row',
      submitLabel: 'Done',
      fields: [for (final c in field.columns) _asField(c)],
      record: index == null ? null : rows[index],
      onSubmit: (values) async => values,
    );
    if (result == null) return;
    // A cell left blank is missing from the result and must clear the old value.
    final row = <String, dynamic>{for (final c in field.columns) c.name: result[c.name] ?? ''};
    onChanged([for (var i = 0; i < rows.length; i++) i == index ? row : rows[i], if (index == null) row]);
  }

  @override
  Widget build(BuildContext context) => _ListShell(
        field: field,
        count: rows.length,
        error: error,
        actions: [AppButton.secondary(label: field.addLabel ?? 'Add row', icon: AppIcons.add, compact: true, onPressed: () => _edit(context, null))],
        children: [
          for (var i = 0; i < rows.length; i++)
            InkWell(
              onTap: () => _edit(context, i),
              child: Row(children: [
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.md), child: LineSummary(columns: field.columns, row: rows[i]))),
                IconButton(tooltip: 'Remove', icon: const Icon(AppIcons.delete, size: 20), onPressed: () => onChanged(_without(rows, i))),
              ]),
            ),
        ],
      );
}

/// One sub-row in words: its first column as the title, the rest beneath.
class LineSummary extends ConsumerWidget {
  const LineSummary({super.key, required this.columns, required this.row});
  final List<LineColumn> columns;
  final Json row;

  String _show(WidgetRef ref, LineColumn c) {
    final v = row.str(c.name);
    if (v.isEmpty) return '';
    switch (c.type) {
      case 'reference':
        final cfg = c.reference!;
        final r = ref.watch(lookupRecordProvider((cfg.resource, cfg.url, v)));
        return r.isLoading ? '…' : (r.value == null ? 'Selected' : recordLabel(r.value!, cfg));
      case 'select':
        return c.options.where((o) => o.value == v).firstOrNull?.label ?? v;
      case 'money':
        return Money.format(v);
      case 'number':
        return formatQty(row.number(c.name));
      default:
        return v;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (columns.isEmpty) return const SizedBox.shrink();
    final first = columns.first;
    final rest = <String>[];
    for (final c in columns.skip(1)) {
      final s = _show(ref, c);
      if (s.isNotEmpty) rest.add(c.type == 'select' || c.type == 'variant' ? s : '${c.label}: $s');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(first.type == 'number' ? '${first.label}: ${_show(ref, first)}' : _show(ref, first), style: AppText.bodyStrong),
      if (rest.isNotEmpty) Text(rest.join(' · '), style: AppText.caption),
    ]);
  }
}

/// SKU from the item and its size/colour, as the website builds it.
String makeSku(String prefix, String color, String size) {
  var p = (prefix.isEmpty ? 'ITEM' : prefix).toUpperCase().replaceAll(RegExp('[^A-Z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  if (p.length > 16) p = p.substring(0, 16);
  var c = color.replaceAll(RegExp('[^A-Za-z0-9]'), '');
  if (c.length > 3) c = c.substring(0, 3);
  return [p, c, size.replaceAll(RegExp(r'\s+'), '')].where((s) => s.isNotEmpty).join('-').toUpperCase();
}

/// Every new size × colour pair, skipping those the item already has.
List<Json> buildVariants({required List<Json> existing, required List<String> sizes, required List<String> colours, required String prefix}) {
  String key(String c, String s) => '${c.trim().toLowerCase()}|${s.trim().toLowerCase()}';
  final have = {for (final r in existing) key(r.str('color'), r.str('size'))};
  return [
    for (final c in colours)
      for (final s in sizes)
        if (!have.contains(key(c, s))) {'sku': makeSku(prefix, c, s), 'color': c, 'size': s, 'barcode': '', 'isActive': true},
  ];
}

/// An item's sizes and colours; each row is a SKU stock is kept in.
class VariantsField extends ConsumerWidget {
  const VariantsField({super.key, required this.field, required this.rows, required this.onChanged, required this.skuPrefix, required this.categoryId, this.error});
  final FieldConfig field;
  final List<Json> rows;
  final String skuPrefix;
  final String categoryId;
  final String? error;
  final ValueChanged<List<Json>> onChanged;

  static const _fields = [
    FieldConfig('size', 'Size', FieldType.text),
    FieldConfig('color', 'Colour', FieldType.text),
    FieldConfig('sku', 'SKU', FieldType.text, hint: 'Leave blank to build it from the item, colour and size'),
    FieldConfig('barcode', 'Barcode', FieldType.text),
    FieldConfig('isActive', 'In use', FieldType.checkbox, defaultValue: true),
  ];

  Future<void> _edit(BuildContext context, int? index) async {
    final result = await showFormSheet<Json>(
      context,
      title: index == null ? 'Add size / colour' : 'Edit size / colour',
      submitLabel: 'Done',
      fields: _fields,
      record: index == null ? null : rows[index],
      onSubmit: (v) async => v,
    );
    if (result == null) return;
    final row = <String, dynamic>{'size': '', 'color': '', 'barcode': '', 'sku': '', ...result};
    if (row.str('sku').isEmpty) row['sku'] = makeSku(skuPrefix, row.str('color'), row.str('size'));
    onChanged([for (var i = 0; i < rows.length; i++) i == index ? {...rows[i], ...row} : rows[i], if (index == null) row]);
  }

  Future<void> _generate(BuildContext context, WidgetRef ref) async {
    Json range = const {};
    try {
      final items = await ref.read(urlItemsProvider('/api/masters/category-variants?pageSize=200&status=ACTIVE').future);
      range = items.where((r) => r.str('categoryId') == categoryId).firstOrNull ?? const {};
    } catch (_) {
      // Without access to the saved ranges there is just nothing to suggest.
    }
    if (!context.mounted) return;
    final added = await showAppSheet<List<Json>>(context, builder: (_) => _GenerateSheet(existing: rows, prefix: skuPrefix, sizes: range.str('sizes'), colours: range.str('colours')));
    if (added != null && added.isNotEmpty) onChanged([...rows, ...added]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => _ListShell(
        field: field,
        count: rows.length,
        error: error,
        actions: [
          AppButton.secondary(label: 'Generate sizes × colours', icon: AppIcons.grid, compact: true, onPressed: () => _generate(context, ref)),
          AppButton.ghost(label: 'Add one', icon: AppIcons.add, compact: true, onPressed: () => _edit(context, null)),
        ],
        children: [
          for (var i = 0; i < rows.length; i++)
            InkWell(
              onTap: () => _edit(context, i),
              child: Row(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text([rows[i].str('size'), rows[i].str('color')].where((s) => s.isNotEmpty).join(' / '), style: AppText.bodyStrong),
                      Text([rows[i].str('sku'), rows[i].str('barcode'), if (!rows[i].boolean('isActive', true)) 'Not in use'].where((s) => s.isNotEmpty).join(' · '), style: AppText.caption),
                    ]),
                  ),
                ),
                IconButton(tooltip: 'Remove', icon: const Icon(AppIcons.delete, size: 20), onPressed: () => onChanged(_without(rows, i))),
              ]),
            ),
        ],
      );
}

class _GenerateSheet extends StatefulWidget {
  const _GenerateSheet({required this.existing, required this.prefix, required this.sizes, required this.colours});
  final List<Json> existing;
  final String prefix;
  final String sizes;
  final String colours;

  @override
  State<_GenerateSheet> createState() => _GenerateSheetState();
}

class _GenerateSheetState extends State<_GenerateSheet> {
  static const _presets = [('XS–XXL', 'XS, S, M, L, XL, XXL'), ('Waist 28–40', '28, 30, 32, 34, 36, 38, 40'), ('Kids 2–12', '2Y, 4Y, 6Y, 8Y, 10Y, 12Y'), ('Free size', 'FS')];
  late final _sizes = TextEditingController(text: widget.sizes);
  late final _colours = TextEditingController(text: widget.colours);

  @override
  void dispose() {
    _sizes.dispose();
    _colours.dispose();
    super.dispose();
  }

  static List<String> _split(String s) => {
        for (final x in s.split(RegExp(r'[,\n]')))
          if (x.trim().isNotEmpty) x.trim(),
      }.toList();

  @override
  Widget build(BuildContext context) {
    final added = buildVariants(existing: widget.existing, sizes: _split(_sizes.text.toUpperCase()), colours: _split(_colours.text), prefix: widget.prefix);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Text('Generate sizes × colours', style: AppText.title),
        const SizedBox(height: AppSpace.lg),
        AppTextField(label: 'Sizes', hint: 'S, M, L', controller: _sizes, onChanged: (_) => setState(() {})),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.sm, children: [
          for (final (label, sizes) in _presets) ActionChip(label: Text(label), onPressed: () => setState(() => _sizes.text = sizes)),
        ]),
        const SizedBox(height: AppSpace.lg),
        AppTextField(label: 'Colours', hint: 'Black, Navy, White', controller: _colours, onChanged: (_) => setState(() {})),
        const SizedBox(height: AppSpace.xl),
        AppButton(label: added.isEmpty ? 'Enter sizes and colours' : 'Add ${added.length}', expand: true, onPressed: added.isEmpty ? null : () => Navigator.pop(context, added)),
      ]),
    );
  }
}

/// The role form's rights, grouped like the website's role editor.
class PermissionsField extends StatelessWidget {
  const PermissionsField({super.key, required this.field, required this.keys, required this.onChanged, this.error});
  final FieldConfig field;
  final Set<String> keys;
  final String? error;
  final ValueChanged<Set<String>> onChanged;

  void _toggle(PermissionModule m, List<String> change, bool on) {
    final next = {...keys};
    if (on) {
      next
        ..addAll(change)
        ..addAll(m.requires);
      // Doing anything to a record includes seeing it.
      if (m.actions.contains('view')) next.add('${m.key}.view');
    } else {
      next.removeAll(change);
      if (change.contains('${m.key}.view')) next.removeAll(m.keys);
    }
    onChanged(next);
  }

  Widget _module(PermissionModule m) {
    final all = m.keys.every(keys.contains);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(m.label, style: AppText.body)),
          TextButton(onPressed: () => _toggle(m, m.keys, !all), child: Text(all ? 'None' : 'All')),
        ]),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
          for (final a in m.actions)
            FilterChip(label: Text('${a[0].toUpperCase()}${a.substring(1)}'), selected: keys.contains('${m.key}.$a'), onSelected: (v) => _toggle(m, ['${m.key}.$a'], v)),
        ]),
      ]),
    );
  }

  Widget _group(PermissionGroup g) {
    final all = g.modules.expand((m) => m.keys);
    final on = all.where(keys.contains).length;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: AppSpace.md),
      shape: const Border(),
      title: Text(g.label, style: AppText.bodyStrong),
      subtitle: Text(on == 0 ? 'No access' : '$on of ${all.length}', style: AppText.caption),
      children: [for (final m in g.modules) _module(m)],
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FieldLabel('${field.label} (${keys.length})', required: field.required),
        if (error != null) Text(error!, style: AppText.caption.copyWith(color: AppColors.danger)),
        for (final g in FormCatalog.current.permissionGroups) _group(g),
      ]);
}
