import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_client.dart';
import '../../core/network/paged.dart';
import '../../core/permissions/access.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/components/month_field.dart';
import '../../shared/components/new_button.dart';
import '../../shared/components/pdf_open.dart';
import '../../shared/forms/form_fields.dart';
import '../../shared/forms/form_model.dart';
import '../../shared/forms/form_scaffold.dart';
import '../../shared/forms/form_sheet.dart';
import 'op.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

bool opAllowed(OpAction a, Access access, Json r) => (a.anyOf.isEmpty || access.canAny(a.anyOf)) && (a.when?.call(r) ?? true);

/// Says what the server did: applied, or sent to an approver.
void announce(BuildContext context, ApiResponse res, String? done) {
  final waiting = res.json.strOrNull('approvalMessage');
  if (res.held || waiting != null) return Toast.held(context, waiting ?? res.message);
  Toast.success(context, res.message ?? done ?? 'Done');
}

/// Runs an action, after showing what it would do if it can say so.
Future<ApiResponse> _submit(BuildContext context, ApiClient api, OpAction a, Json record, Json values) async {
  if (a.preview != null) {
    final text = await a.preview!(api, record, values);
    if (!context.mounted || !await confirmSheet(context, title: '${a.submitLabel ?? a.label}?', message: text, confirmLabel: a.submitLabel ?? a.label)) throw const FormCancelled();
  }
  return a.run(api, record, values);
}

/// Asks what an action needs and runs it. True when the server accepted it.
Future<bool> runOpAction(BuildContext context, WidgetRef ref, OpAction a, Json record, {String? title}) async {
  final api = ref.read(apiClientProvider);
  final sections = a.form?.call(record);
  final ApiResponse? res;
  if (sections == null) {
    if (!await confirmSheet(context, title: '${title ?? a.label}?', message: a.message?.call(record), confirmLabel: a.submitLabel ?? a.label, destructive: a.danger)) return false;
    if (!context.mounted) return false;
    try {
      res = await a.run(api, record, const {});
    } catch (e) {
      if (context.mounted) Toast.error(context, e);
      return false;
    }
  } else if (a.fullScreen) {
    res = await Navigator.of(context, rootNavigator: true).push<ApiResponse>(MaterialPageRoute(builder: (_) => OpFormScreen(action: a, record: record, title: title ?? a.label)));
  } else {
    res = await showFormSheet<ApiResponse>(
      context,
      title: title ?? a.label,
      message: a.message?.call(record),
      submitLabel: a.submitLabel ?? a.label,
      destructive: a.danger,
      fields: [for (final s in sections) ...s.fields],
      record: a.initial?.call(record),
      onSubmit: (v) => _submit(context, api, a, record, v),
    );
  }
  if (res == null || !context.mounted) return false;
  announce(context, res, a.done);
  return true;
}

/// Takes a photo and stores it at [path]. True when the server kept it.
Future<bool> uploadPhoto(BuildContext context, WidgetRef ref, String path) async {
  final photo = await pickPhoto(context);
  if (photo == null || !context.mounted) return false;
  try {
    final res = await ref.read(apiClientProvider).upload(path, bytes: photo.bytes, filename: photo.filename);
    if (context.mounted) announce(context, res, 'Photo attached');
    return true;
  } catch (e) {
    if (context.mounted) Toast.error(context, e);
    return false;
  }
}

class OpFormScreen extends ConsumerStatefulWidget {
  const OpFormScreen({super.key, required this.action, required this.record, required this.title});
  final OpAction action;
  final Json record;
  final String title;

  @override
  ConsumerState<OpFormScreen> createState() => _OpFormScreenState();
}

class _OpFormScreenState extends ConsumerState<OpFormScreen> {
  late final _model = FormModel(sections: widget.action.form!(widget.record), access: ref.read(accessProvider), record: widget.action.initial?.call(widget.record));

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.action.message?.call(widget.record);
    return FormScaffold(
      title: widget.title,
      submitLabel: widget.action.submitLabel ?? 'Save',
      model: _model,
      header: message == null ? null : Text(message, style: AppText.secondary),
      onSubmit: () async {
        final res = await _submit(context, ref.read(apiClientProvider), widget.action, widget.record, _model.payload());
        _model.markSaved();
        if (context.mounted) Navigator.of(context).pop(res);
      },
    );
  }
}

class OpListScreen extends ConsumerStatefulWidget {
  const OpListScreen({super.key, required this.module, this.initialQuery = const {}});
  final OpModule module;
  final Map<String, String> initialQuery;

  @override
  ConsumerState<OpListScreen> createState() => _OpListScreenState();
}

class _OpListScreenState extends ConsumerState<OpListScreen> {
  final _list = PagedListController();
  final _summary = ValueNotifier('');
  late OpFilter? _filter = _initialFilter();
  String _query = '';

  // Payroll-type work is done for the month that just ended.
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month - 1);

  OpModule get m => widget.module;

  OpFilter? _initialFilter() {
    final status = widget.initialQuery['status'];
    return m.filters.where((f) => status != null && f.query['status'] == status).firstOrNull ?? m.filters.firstOrNull;
  }

  @override
  void dispose() {
    _summary.dispose();
    super.dispose();
  }

  Future<Paged<Json>> _fetch(int page) async {
    final res = await ref.read(apiClientProvider).get(m.list, query: {
      ...m.query,
      ...?_filter?.query,
      if (m.month) ...{'year': _month.year, 'month': _month.month},
      if (m.paged) ...{'page': page, 'pageSize': 20, if (_query.isNotEmpty) 'query': _query},
    });
    final data = res.data;
    if (mounted && m.summary != null) _summary.value = m.summary!(res.json);
    if (m.paged) {
      final items = res.json.list('items');
      return Paged(items: items, total: res.json.integer('total', items.length), page: page, pageSize: 20);
    }
    var items = m.items?.call(data) ?? (data is List ? [for (final x in data) asJson(x)] : res.json.list('items'));
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      items = [for (final x in items) if (_text(m.row(x)).contains(q)) x];
    }
    return Paged(items: items, total: items.length, page: 1, pageSize: items.length + 1);
  }

  static String _text(OpRow r) => '${r.title} ${r.subtitle} ${r.meta}'.toLowerCase();

  Future<void> _open(Json r) async {
    if (r.str(m.idField).isEmpty) return;
    if (await context.push<bool>('/ops/${m.key}/${r.str(m.idField)}', extra: r) == true) _list.reload();
  }

  Json get _context => m.month ? {'year': _month.year, 'month': _month.month} : {};

  Future<void> _act(OpAction a) async {
    if (await runOpAction(context, ref, a, _context)) _list.reload();
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    if (!access.canAny(m.anyOf)) return NoAccessScreen(title: m.title);
    final create = m.create != null && opAllowed(m.create!, access, _context) ? m.create : null;
    final more = [for (final a in m.listActions) if (opAllowed(a, access, _context)) a];
    return Scaffold(
      appBar: AppTopBar(title: Text(m.title), actions: [
        if (more.isNotEmpty)
          PopupMenuButton<OpAction>(tooltip: 'More', icon: const Icon(AppIcons.moreVert), onSelected: _act, itemBuilder: (_) => [for (final a in more) PopupMenuItem(value: a, child: Text(a.label))]),
      ]),
      floatingActionButton: create == null ? null : NewButton(label: create.label, onPressed: () => _act(create)),
      body: Column(children: [
        if (m.month) MonthBar(year: _month.year, month: _month.month, onChanged: (y, mo) => setState(() => _month = DateTime(y, mo))),
        if (m.search != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.sm),
            child: SearchField(hint: m.search!, onChanged: (q) => setState(() => _query = q.trim())),
          ),
        if (m.filters.isNotEmpty) ChoiceChips<OpFilter>(options: m.filters, selected: _filter!, labelOf: (f) => f.label, onSelected: (f) => setState(() => _filter = f)),
        if (m.summary != null)
          ValueListenableBuilder(
            valueListenable: _summary,
            builder: (_, s, _) => s.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 0), child: Align(alignment: Alignment.centerLeft, child: Text(s, style: AppText.secondary))),
          ),
        Expanded(
          child: PagedListView<Json>(
            controller: _list,
            queryKey: (_query, _filter, _month),
            fetch: _fetch,
            padding: NewButton.listPadding,
            emptyIcon: m.icon,
            emptyTitle: 'No ${m.title.toLowerCase()}',
            emptyMessage: _query.isEmpty ? null : 'Nothing matches "$_query".',
            itemBuilder: (context, r) {
              final row = m.row(r);
              return ListRow(
                title: row.title,
                subtitle: row.subtitle,
                meta: row.meta,
                trailingTop: row.amount == null ? null : Text(Money.format(row.amount), style: AppText.figureSmall),
                trailingBottom: row.status.isEmpty ? null : StatusBadge(row.status, dense: true),
                onTap: () => _open(r),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class OpDetailScreen extends ConsumerStatefulWidget {
  const OpDetailScreen({super.key, required this.module, required this.id, this.row});
  final OpModule module;
  final String id;

  /// The list's own record, shown at once when there is no endpoint for one.
  final Json? row;

  @override
  ConsumerState<OpDetailScreen> createState() => _OpDetailScreenState();
}

class _OpDetailScreenState extends ConsumerState<OpDetailScreen> {
  Json? _record;
  Object? _error;
  bool _changed = false;

  OpModule get m => widget.module;

  @override
  void initState() {
    super.initState();
    if (m.detail == null && widget.row != null) {
      _record = widget.row;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final api = ref.read(apiClientProvider);
    try {
      final Json? r;
      if (m.detail != null) {
        final j = await api.getJson(m.detail!(widget.id));
        r = m.unwrap?.call(j) ?? j;
      } else {
        // Opened from a link: the record is somewhere in the list.
        final res = await api.get(m.list, query: {...m.query, if (m.paged) 'pageSize': 100});
        final items = m.items?.call(res.data) ?? (res.data is List ? [for (final x in res.data as List) asJson(x)] : res.json.list('items'));
        r = items.where((x) => x.str(m.idField) == widget.id).firstOrNull;
      }
      if (mounted) setState(() => r == null ? _error = StateError('missing') : _record = r);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _act(OpAction a) async {
    if (!await runOpAction(context, ref, a, _record!) || !mounted) return;
    _changed = true;
    if (a.closes || m.detail == null) {
      context.pop(true);
    } else {
      await _load();
      // A draft that was cancelled no longer exists.
      if (mounted && _error != null) context.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    if (!access.canAny(m.anyOf)) return NoAccessScreen(title: m.singular);
    final r = _record;
    final actions = r == null ? const <OpAction>[] : [for (final a in [...m.actions, ...?m.actionsFor?.call(r)]) if (opAllowed(a, access, r)) a];
    final buttons = [for (final a in actions) if (a.primary) a];
    final menu = [for (final a in actions) if (!a.primary) a];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_changed);
      },
      child: Scaffold(
        appBar: AppTopBar(title: Text(m.singular), actions: [
          if (menu.isNotEmpty)
            PopupMenuButton<OpAction>(
              tooltip: 'More',
              icon: const Icon(AppIcons.moreVert),
              onSelected: _act,
              itemBuilder: (_) => [for (final a in menu) PopupMenuItem(value: a, child: Text(a.label, style: a.danger ? const TextStyle(color: AppColors.danger) : null))],
            ),
        ]),
        body: r == null
            ? (_error == null ? const SkeletonList() : ErrorState(error: _error!, onRetry: _load))
            : RefreshIndicator(onRefresh: () async => m.detail == null ? null : await _load(), child: _body(r)),
        bottomNavigationBar: buttons.isEmpty
            ? null
            : BottomActions(children: [
                // The way back on the left, the way forward on the right.
                for (final a in buttons.where((a) => a.danger)) AppButton.secondary(label: a.label, expand: true, onPressed: () => _act(a)),
                for (final a in buttons.where((a) => !a.danger)) AppButton(label: a.label, expand: true, onPressed: () => _act(a)),
              ]),
      ),
    );
  }

  Widget _fileCard(OpFile f) {
    final canUpload = f.canUpload && (f.uploadAnyOf.isEmpty || ref.read(accessProvider).canAny(f.uploadAnyOf));
    return SectionCard(title: f.label, children: [
        Text(f.fileName ?? 'Nothing attached', style: AppText.secondary),
        if (f.fileName != null || canUpload) const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.sm, children: [
          if (f.fileName != null) AppButton.secondary(label: 'Open', compact: true, icon: AppIcons.openExternal, onPressed: () => openDownload(context, () => ref.read(apiClientProvider).getBytes(f.path), f.fileName!, f.mime)),
          if (canUpload) AppButton.secondary(label: f.fileName == null ? 'Add a photo' : 'Replace', compact: true, icon: AppIcons.camera, onPressed: () => _upload(f)),
        ]),
      ]);
  }

  Future<void> _upload(OpFile f) async {
    if (!await uploadPhoto(context, ref, f.path) || !mounted) return;
    _changed = true;
    m.detail == null ? context.pop(true) : await _load();
  }

  Widget _body(Json r) {
    final row = m.row(r);
    final cards = <Widget>[
      RecordHeader(title: row.title, subtitle: [row.subtitle, row.meta].where((s) => s.isNotEmpty).join('\n'), icon: m.icon, badge: row.status.isEmpty ? null : StatusBadge(row.status), amount: row.amount == null ? null : Money.format(row.amount)),
      for (final s in m.sections?.call(r) ?? const <OpSection>[])
        if (s.rows.any((x) => x.$2.isNotEmpty) || s.lines.isNotEmpty)
          SectionCard(title: s.title, children: [
            for (final (k, v) in s.rows) if (v.isNotEmpty) KeyValueRow(k, v),
            for (var i = 0; i < s.lines.length; i++) ...[if (i > 0 || s.rows.isNotEmpty) const Divider(), OpLineTile(s.lines[i])],
          ]),
      if (m.file != null) _fileCard(m.file!(r)),
    ];
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
      itemCount: cards.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpace.md),
      itemBuilder: (_, i) => cards[i],
    );
  }
}

class OpLineTile extends StatelessWidget {
  const OpLineTile(this.line, {super.key});
  final OpLine line;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(line.title, style: line.strong ? AppText.bodyStrong : AppText.body),
              if (line.detail.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(line.detail, style: AppText.caption)),
            ]),
          ),
          if (line.amount != null) Padding(padding: const EdgeInsets.only(left: AppSpace.md), child: Text(Money.format(line.amount), style: line.strong ? AppText.figureSmall : AppText.body)),
        ]),
      );
}

class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppTopBar(title: Text(title)),
        body: const EmptyState(icon: AppIcons.lock, title: 'No access', message: 'Ask your administrator for the right to open this.'),
      );
}
