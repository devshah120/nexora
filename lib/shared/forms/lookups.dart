import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../features/masters/master_repository.dart';
import '../components/record_picker.dart';
import 'form_config.dart';
import '../../core/theme/app_icons.dart';

/// A list loaded from its own endpoint (`{ items }`), e.g. roles or logins.
/// "…/expenses?options=1#paidFromAccounts" reads that list instead of `items`.
final urlItemsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, url) async {
  final [path, ...key] = url.split('#');
  final res = await ref.watch(apiClientProvider).get(path);
  final data = res.data;
  if (data is List) return [for (final x in data) asJson(x)];
  // "a.b" reads a list inside the response.
  final keys = (key.firstOrNull ?? 'items').split('.');
  var at = res.json;
  for (final k in keys.take(keys.length - 1)) {
    at = at.obj(k);
  }
  return at.list(keys.last);
});

/// The record behind an id a form or a detail screen holds. A record the user
/// may not read shows as a plain "Selected" instead of failing the screen.
final lookupRecordProvider = FutureProvider.autoDispose.family<Json?, (String resource, String? url, String id)>((ref, k) async {
  final (resource, url, id) = k;
  if (id.isEmpty) return null;
  try {
    if (url != null) {
      final items = await ref.watch(urlItemsProvider(url).future);
      return items.where((x) => x.str('id') == id).firstOrNull;
    }
    return await ref.watch(masterRepositoryProvider).get(resource, id);
  } catch (_) {
    return null;
  }
});

String recordLabel(Json r, RefConfig ref) {
  final label = r.str(ref.labelField);
  if (label.isNotEmpty) return label;
  return MasterLabels.title(r);
}

/// The second line of a choice: the reference's own detail fields
/// ("employeeName,amount"), else the record's code.
String recordDetail(Json r, RefConfig ref) {
  final fields = ref.detailField;
  if (fields == null) return MasterLabels.code(r);
  return [for (final f in fields.split(',')) r.str(f)].where((s) => s.isNotEmpty).join(' · ');
}

/// The sizes/colours an item is stocked in.
List<FieldOption> variantOptions(Json? item) => [
      for (final v in item?.list('variants') ?? const <Json>[])
        if (v.boolean('isActive', true))
          FieldOption(v.str('sku'), [v.str('size'), v.str('color')].where((s) => s.isNotEmpty).join(' / ').isEmpty ? v.str('sku') : [v.str('size'), v.str('color')].where((s) => s.isNotEmpty).join(' / ')),
    ];

/// Opens the right picker for a reference: the searchable master list, or a
/// list from the reference's own endpoint.
Future<Json?> pickReference(BuildContext context, RefConfig ref, {required String title}) {
  if (ref.url == null) return pickRecord(context, resource: ref.resource, title: title);
  return showAppSheet<Json>(context, scrollable: false, builder: (_) => _UrlPicker(config: ref, title: title));
}

class _UrlPicker extends ConsumerStatefulWidget {
  const _UrlPicker({required this.config, required this.title});
  final RefConfig config;
  final String title;

  @override
  ConsumerState<_UrlPicker> createState() => _UrlPickerState();
}

class _UrlPickerState extends ConsumerState<_UrlPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(urlItemsProvider(widget.config.url!));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.md), child: Text(widget.title, style: AppText.title)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter), child: SearchField(hint: 'Search', onChanged: (v) => setState(() => _q = v.toLowerCase()))),
        Expanded(
          child: AsyncView<List<Json>>(
            value: async,
            onRetry: () => ref.invalidate(urlItemsProvider(widget.config.url!)),
            builder: (items) {
              final shown = [
                for (final x in items)
                  if (x['isActive'] != false && '${recordLabel(x, widget.config)} ${recordDetail(x, widget.config)}'.toLowerCase().contains(_q)) x,
              ];
              if (shown.isEmpty) return const EmptyState(title: 'No matches');
              return ListView(children: [
                for (final x in shown)
                  ListTile(
                    title: Text(recordLabel(x, widget.config), style: AppText.bodyStrong),
                    subtitle: widget.config.detailField == null || recordDetail(x, widget.config).isEmpty ? null : Text(recordDetail(x, widget.config), style: AppText.caption),
                    onTap: () => Navigator.pop(context, x),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

/// Picks one of a fixed set of choices. Returns null when dismissed.
Future<FieldOption?> pickOption(BuildContext context, {required String title, required List<FieldOption> options, String? selected}) {
  return showAppSheet<FieldOption>(
    context,
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Padding(padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.sm), child: Text(title, style: AppText.title)),
      for (final o in options)
        ListTile(
          title: Text(o.label, style: AppText.body),
          trailing: o.value == selected ? const Icon(AppIcons.check, color: AppColors.primary, size: 20) : null,
          onTap: () => Navigator.pop(ctx, o),
        ),
      const SizedBox(height: AppSpace.md),
    ]),
  );
}

/// Ticks any number of a master's records. Returns null when dismissed.
Future<List<String>?> pickMany(BuildContext context, {required RefConfig config, required String title, required List<String> selected}) {
  return showAppSheet<List<String>>(context, scrollable: false, builder: (_) => _ManyPicker(config: config, title: title, selected: selected));
}

class _ManyPicker extends ConsumerStatefulWidget {
  const _ManyPicker({required this.config, required this.title, required this.selected});
  final RefConfig config;
  final String title;
  final List<String> selected;

  @override
  ConsumerState<_ManyPicker> createState() => _ManyPickerState();
}

class _ManyPickerState extends ConsumerState<_ManyPicker> {
  late final _picked = {...widget.selected};
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final url = widget.config.url ?? '/api/masters/${widget.config.resource}?pageSize=200&status=ACTIVE';
    final async = ref.watch(urlItemsProvider(url));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.md), child: Text(widget.title, style: AppText.title)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter), child: SearchField(hint: 'Search', onChanged: (v) => setState(() => _q = v.toLowerCase()))),
        Expanded(
          child: AsyncView<List<Json>>(
            value: async,
            onRetry: () => ref.invalidate(urlItemsProvider(url)),
            builder: (items) {
              final shown = [for (final x in items) if ('${recordLabel(x, widget.config)} ${recordDetail(x, widget.config)}'.toLowerCase().contains(_q)) x];
              if (shown.isEmpty) return const EmptyState(title: 'No matches');
              return ListView(children: [
                for (final x in shown)
                  CheckboxListTile(
                    value: _picked.contains(x.str('id')),
                    title: Text(recordLabel(x, widget.config), style: AppText.body),
                    subtitle: recordDetail(x, widget.config).isEmpty ? null : Text(recordDetail(x, widget.config), style: AppText.caption),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (v) => setState(() => v == true ? _picked.add(x.str('id')) : _picked.remove(x.str('id'))),
                  ),
              ]);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.xl),
          child: AppButton(label: 'Done (${_picked.length})', expand: true, onPressed: () => Navigator.pop(context, _picked.toList())),
        ),
      ]),
    );
  }
}
