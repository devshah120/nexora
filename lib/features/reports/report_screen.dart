import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/links.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/components/record_picker.dart';
import 'report_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// Runs any server report and lays its rows out as cards: the first text
/// column titles each row, money columns sit on the right, the rest are
/// label/value pairs. Totals and headline tiles come straight from the server.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, required this.reportKey, this.initialQuery = const {}, this.title});
  final String reportKey;
  final Map<String, String> initialQuery;
  final String? title;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  late Map<String, String> _query = {...widget.initialQuery};
  final Map<String, String> _labels = {};
  ReportResult? _result;
  final List<Json> _rows = [];
  Object? _error;
  bool _loading = true;
  bool _loadingMore = false;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run({bool more = false}) async {
    final gen = more ? _gen : ++_gen;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = _result == null;
        _error = null;
      }
    });
    try {
      final page = more ? (_result!.page + 1) : 1;
      final r = await ref.read(reportRepositoryProvider).run(widget.reportKey, _query, page: page);
      if (!mounted || gen != _gen) return;
      setState(() {
        if (!more) _rows.clear();
        _rows.addAll(r.rows);
        _result = r;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      if (more) {
        Toast.error(context, e);
      } else {
        setState(() => _error = e);
      }
    } finally {
      if (mounted && gen == _gen) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _set(String key, String? value, {String? label}) {
    setState(() {
      if (value == null || value.isEmpty) {
        _query.remove(key);
        _labels.remove(key);
      } else {
        _query[key] = value;
        if (label != null) _labels[key] = label;
      }
    });
    _run();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final from = Dates.parseDay(_query['fromDate']);
    final to = Dates.parseDay(_query['toDate']);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 6),
      lastDate: DateTime(now.year + 1),
      initialDateRange: from != null && to != null ? DateTimeRange(start: from, end: to) : null,
    );
    if (picked == null) return;
    setState(() => _query = {..._query, 'fromDate': Dates.api(picked.start), 'toDate': Dates.api(picked.end)});
    await _run();
  }

  Future<void> _textFilter(String key, String label) async {
    final c = TextEditingController(text: _query[key] ?? '');
    final v = await showAppSheet<String>(
      context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: AppText.title),
          const SizedBox(height: AppSpace.lg),
          AppTextField(controller: c, autofocus: true, hint: 'Contains…', onSubmitted: (v) => Navigator.pop(ctx, v)),
          const SizedBox(height: AppSpace.lg),
          AppButton(label: 'Apply', expand: true, onPressed: () => Navigator.pop(ctx, c.text)),
        ]),
      ),
    );
    c.dispose();
    if (v != null) _set(key, v.trim());
  }

  Future<void> _pickRef(String key, String resource, String title) async {
    final r = await pickRecord(context, resource: resource, title: title, status: '');
    if (r != null) _set(key, r.str('id'), label: [r.str('code'), r.str('name')].where((s) => s.isNotEmpty).join(' · '));
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final title = widget.title ?? r?.info.title ?? 'Report';
    return Scaffold(
      appBar: AppTopBar(title: Text(title)),
      body: _loading
          ? const SkeletonList()
          : _error != null && r == null
              ? ErrorState(error: _error!, onRetry: _run)
              : RefreshIndicator(onRefresh: _run, child: _body(r!)),
    );
  }

  Widget _filters(ReportResult r) {
    final f = r.info.filters;
    final chips = <Widget>[];
    Widget chip(String label, bool on, VoidCallback onTap, {VoidCallback? onClear}) => InputChip(
          label: Text(label),
          selected: on,
          onPressed: onTap,
          onDeleted: on ? onClear : null,
          deleteIcon: const Icon(AppIcons.close, size: 16),
          selectedColor: AppColors.primarySoft,
          labelStyle: AppText.label.copyWith(color: on ? AppColors.primary : AppColors.textSecondary),
          side: BorderSide(color: on ? AppColors.primaryBorder : AppColors.border),
        );
    if (f.contains('dateRange')) {
      final on = _query['fromDate'] != null || _query['toDate'] != null;
      chips.add(chip(on ? '${Dates.dayKeyLabel(_query['fromDate'])} – ${Dates.dayKeyLabel(_query['toDate'])}' : 'Date range', on, _pickRange, onClear: () {
        _query.remove('fromDate');
        _query.remove('toDate');
        _run();
        setState(() {});
      }));
    }
    if (f.contains('account')) chips.add(chip(_labels['accountId'] ?? (_query['accountId'] != null ? 'Account' : 'Choose account'), _query['accountId'] != null, () => _pickRef('accountId', 'chart-of-accounts', 'Choose account'), onClear: () => _set('accountId', null)));
    if (f.contains('warehouse')) chips.add(chip(_labels['warehouseId'] ?? (_query['warehouseId'] != null ? 'Warehouse' : 'All warehouses'), _query['warehouseId'] != null, () => _pickRef('warehouseId', 'warehouses', 'Choose warehouse'), onClear: () => _set('warehouseId', null)));
    if (f.contains('party')) chips.add(chip(_query['partyName'] ?? 'Party', _query['partyName'] != null, () => _textFilter('partyName', 'Party name'), onClear: () => _set('partyName', null)));
    if (f.contains('item')) chips.add(chip(_query['itemName'] ?? 'Item', _query['itemName'] != null, () => _textFilter('itemName', 'Item name'), onClear: () => _set('itemName', null)));
    if (widget.reportKey == 'stock-summary') {
      for (final (k, label) in const [('LOW', 'Low stock'), ('OUT', 'Out of stock'), ('NEGATIVE', 'Negative')]) {
        final on = _query['stockFilter'] == k;
        chips.add(chip(label, on, () => _set('stockFilter', on ? null : k), onClear: () => _set('stockFilter', null)));
      }
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.sm),
        itemBuilder: (_, i) => chips[i],
      ),
    );
  }

  String _cell(ReportColumn c, dynamic v) {
    if (v == null) return '';
    final s = v.toString();
    if (s.isEmpty) return '';
    return switch (c.type) {
      'money' => Money.format(s),
      'number' => v is num ? formatQty(v) : s,
      'date' => Dates.day(DateTime.tryParse(s)?.toLocal()),
      'datetime' => Dates.dayTime(DateTime.tryParse(s)?.toLocal()),
      'status' => statusLabel(s),
      _ => s,
    };
  }

  Widget _body(ReportResult r) {
    final cols = r.columns;
    final titleCol = cols.firstWhere((c) => c.type == 'text' || c.type == 'link', orElse: () => cols.isEmpty ? const ReportColumn('', '', 'text', false) : cols.first);
    final moneyCols = cols.where((c) => c.type == 'money').toList();
    final headlineMoney = moneyCols.isEmpty ? null : moneyCols.last;
    final restCols = cols.where((c) => c != titleCol && c != headlineMoney).toList();
    final totalCols = cols.where((c) => c.total && r.totals[c.key] != null).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.xxl),
      children: [
        if (r.info.description.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.sm), child: Text(r.info.description, style: AppText.secondary)),
        _filters(r),
        if (r.summary.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          SizedBox(
            // Grows with the system font size instead of clipping.
            height: MediaQuery.textScalerOf(context).scale(76).clamp(76.0, 132.0),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
              itemCount: r.summary.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.sm),
              itemBuilder: (_, i) => SizedBox(
                width: 160,
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(r.summary[i].$1, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(RegExp(r'^-?\d+(\.\d+)?$').hasMatch(r.summary[i].$2) && r.summary[i].$2.contains('.') ? Money.format(r.summary[i].$2) : r.summary[i].$2, style: AppText.figureSmall)),
                  ]),
                ),
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.md, AppSpace.gutter, AppSpace.sm),
          child: Text(r.total == 1 ? '1 row' : '${r.total} rows', style: AppText.caption),
        ),
        if (_rows.isEmpty)
          const EmptyState(icon: AppIcons.table, title: 'No rows', message: 'Nothing matches these filters.')
        else
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.sm),
              child: AppCard(
                onTap: appRouteForWebHref(row.strOrNull('${titleCol.key}Href')) == null ? null : () => context.push(appRouteForWebHref(row.str('${titleCol.key}Href'))!),
                padding: const EdgeInsets.all(AppSpace.md + 2),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(_cell(titleCol, row[titleCol.key]).isEmpty ? '—' : _cell(titleCol, row[titleCol.key]), style: AppText.bodyStrong)),
                    if (headlineMoney != null) ...[
                      const SizedBox(width: AppSpace.sm),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(_cell(headlineMoney, row[headlineMoney.key]), style: AppText.figureSmall),
                        Text(headlineMoney.label, style: AppText.caption),
                      ]),
                    ],
                  ]),
                  const SizedBox(height: AppSpace.xs),
                  Wrap(spacing: AppSpace.lg, runSpacing: 4, children: [
                    for (final c in restCols)
                      if (_cell(c, row[c.key]).isNotEmpty)
                        Text.rich(TextSpan(children: [
                          TextSpan(text: '${c.label} ', style: AppText.caption),
                          TextSpan(text: _cell(c, row[c.key]), style: AppText.caption.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w500)),
                        ])),
                  ]),
                ]),
              ),
            ),
        if (r.hasMore)
          Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Center(child: AppButton.secondary(label: 'Load more', loading: _loadingMore, onPressed: () => _run(more: true))),
          ),
        if (totalCols.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 0),
            // The server totals the rows of the page it returned (reports/service.ts).
            child: SectionCard(title: r.page == 1 && !r.hasMore ? 'Totals' : 'Totals for page ${r.page} of ${(r.total / r.pageSize).ceil()}', children: [
              for (final c in totalCols) KeyValueRow(c.label, _cell(c, r.totals[c.key]), emphasize: true),
            ]),
          ),
      ],
    );
  }
}
