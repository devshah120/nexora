import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../shared/components/month_field.dart';
import '../../shared/forms/form_config.dart';
import '../../shared/forms/form_scaffold.dart';
import '../../shared/forms/form_sheet.dart';
import '../ops/op_screens.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// A month's bonuses, incentives and one-off deductions: one sheet of amounts
/// per employee, saved together.
class VariablePayScreen extends ConsumerStatefulWidget {
  const VariablePayScreen({super.key});

  @override
  ConsumerState<VariablePayScreen> createState() => _VariablePayScreenState();
}

class _VariablePayScreenState extends ConsumerState<VariablePayScreen> {
  static const _path = '/api/hr/payroll/variables';
  Json? _data;
  Object? _error;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month - 1);
  String _query = '';
  bool _saving = false;
  int _generation = 0;

  /// Employee → component → amount, as changed here.
  final _changes = <String, Map<String, String>>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gen = ++_generation;
    setState(() => _error = null);
    try {
      final j = await ref.read(apiClientProvider).getJson(_path, query: {'year': _month.year, 'month': _month.month});
      if (mounted && gen == _generation) setState(() => _data = j);
    } catch (e) {
      if (mounted && gen == _generation) setState(() => _error = e);
    }
  }

  Future<void> _move(int y, int m) async {
    if (_changes.isNotEmpty && !await confirmSheet(context, title: 'Leave without saving?', message: 'The amounts you changed will be lost.', confirmLabel: 'Leave', destructive: true)) return;
    if (!mounted) return;
    setState(() {
      _changes.clear();
      _data = null;
      _month = DateTime(y, m);
    });
    await _load();
  }

  Map<String, String> _amounts(Json r) => {for (final e in r.obj('amounts').entries) e.key: '${e.value ?? ''}', ...?_changes[r.str('employeeId')]};

  Future<void> _edit(Json r) async {
    final id = r.str('employeeId');
    final v = await showFormSheet<Json>(
      context,
      title: r.str('name'),
      message: 'Leave an amount blank to clear it.',
      submitLabel: 'Done',
      record: _amounts(r),
      fields: [for (final c in _data!.list('components')) FieldConfig(c.str('id'), c.str('kind') == 'DEDUCTION' ? '${c.str('name')} (deduction)' : c.str('name'), FieldType.money, sendBlank: true)],
      onSubmit: (v) async => v,
    );
    if (v == null || !mounted) return;
    final saved = r.obj('amounts');
    final changed = {for (final e in v.entries) if (Money.format('${e.value}'.isEmpty ? '0' : '${e.value}') != Money.format(saved.money(e.key))) e.key: '${e.value}'};
    setState(() => changed.isEmpty ? _changes.remove(id) : _changes[id] = changed);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await ref.read(apiClientProvider).put(_path, body: {
        'year': _month.year,
        'month': _month.month,
        'rows': [for (final e in _changes.entries) {'employeeId': e.key, 'amounts': e.value}],
      });
      if (!mounted) return;
      announce(context, res, 'Variable pay saved');
      setState(_changes.clear);
      await _load();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    if (!access.can('hr-variable-pay.view')) return const NoAccessScreen(title: 'Variable Pay');
    final data = _data;
    final canEdit = access.can('hr-variable-pay.edit') && data?.boolean('locked') == false;
    final components = {for (final c in data?.list('components') ?? const <Json>[]) c.str('id'): c};
    final rows = [for (final r in data?.list('rows') ?? const <Json>[]) if ('${r.str('name')} ${r.str('employeeCode')} ${r.str('department')}'.toLowerCase().contains(_query)) r];
    return UnsavedGuard(
      isDirty: () => _changes.isNotEmpty,
      child: Scaffold(
        appBar: const AppTopBar(title: Text('Variable Pay')),
        body: Column(children: [
          MonthBar(year: _month.year, month: _month.month, onChanged: _move),
          Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter), child: SearchField(hint: 'Find by name, code or department', onChanged: (q) => setState(() => _query = q.toLowerCase()))),
          if (data != null && (data.boolean('locked') || data.objOrNull('draftRun') != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 0),
              child: Text(data.boolean('locked') ? 'This month\'s payroll is approved, so its variable pay is locked.' : 'A draft payroll (${data.obj('draftRun').str('runNumber')}) exists. Recalculate it after changing amounts.', style: AppText.secondary),
            ),
          Expanded(
            child: data == null
                ? (_error == null ? const SkeletonList() : ErrorState(error: _error!, onRetry: _load))
                : components.isEmpty
                    ? const EmptyState(icon: AppIcons.tune, title: 'No pay components', message: 'Add a bonus, incentive or deduction under Pay Components first.')
                    : rows.isEmpty
                        ? const EmptyState(icon: AppIcons.personSearch, title: 'Nobody here')
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, AppSpace.xxl),
                              itemCount: rows.length,
                              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
                              itemBuilder: (_, i) {
                                final r = rows[i];
                                final set = [for (final e in _amounts(r).entries) if (components.containsKey(e.key) && !Money.isZero(e.value)) e];
                                return AppCard(
                                  borderColor: _changes.containsKey(r.str('employeeId')) ? AppColors.primaryBorder : null,
                                  onTap: canEdit ? () => _edit(r) : null,
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(r.str('name'), style: AppText.bodyStrong),
                                    Text([r.str('employeeCode'), r.str('designation'), r.str('department')].where((s) => s.isNotEmpty).join(' · '), style: AppText.caption),
                                    if (set.isEmpty) const Padding(padding: EdgeInsets.only(top: AppSpace.sm), child: Text('Nothing this month', style: AppText.caption)),
                                    for (final e in set) KeyValueRow(components[e.key]!.str('name'), '${components[e.key]!.str('kind') == 'DEDUCTION' ? '− ' : ''}${Money.format(e.value)}'),
                                  ]),
                                );
                              },
                            ),
                          ),
          ),
        ]),
        bottomNavigationBar: _changes.isEmpty ? null : BottomActions(children: [AppButton(label: 'Save ${_changes.length} employee${_changes.length == 1 ? '' : 's'}', expand: true, loading: _saving, onPressed: _save)]),
      ),
    );
  }
}
