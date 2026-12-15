import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/permissions/access.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/forms/form_config.dart';
import '../../../shared/forms/form_scaffold.dart';
import '../../ops/op.dart';
import '../../ops/op_screens.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

const _money = ['basic', 'hra', 'conveyance', 'specialAllowance', 'otherAllowance', 'professionalTax', 'monthlyTds'];
const _pay = ['SALARY_REVISION', 'PROMOTION', 'CORRECTION'];
const _place = ['PROMOTION', 'TRANSFER', 'CORRECTION'];
const _status = ['STATUS_CHANGE', 'CORRECTION'];

/// Only what differs from [current] is sent, so a change never rewrites a
/// value somebody else set. Amounts compare by value, not by spelling.
Json changedValues(Json current, Json values) {
  String norm(String k, dynamic v) => _money.contains(k) ? Money.format('${v ?? 0}') : '${v ?? ''}';
  // A cleared link is sent as null and a cleared amount as zero.
  dynamic sent(String k, dynamic v) => v != '' ? v : (_money.contains(k) ? '0' : (k.endsWith('Id') ? null : ''));
  return {for (final e in values.entries) if (norm(e.key, current[e.key]) != norm(e.key, e.value)) e.key: sent(e.key, e.value)};
}

/// An employee as HR works with them: their record, dated changes to pay and
/// placement, and their sign-in.
class EmployeeScreen extends ConsumerStatefulWidget {
  const EmployeeScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<EmployeeScreen> createState() => _EmployeeScreenState();
}

class _EmployeeScreenState extends ConsumerState<EmployeeScreen> {
  Json? _emp;
  Json _history = const {};
  Object? _error;

  String get _path => '/api/hr/employees/${widget.id}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = ref.read(apiClientProvider);
      final [emp, history] = await Future.wait([api.getJson(_path), api.getJson('$_path/history')]);
      if (mounted) {
        setState(() {
          _emp = emp;
          _history = history;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _act(OpAction a, [Json? record]) async {
    if (await runOpAction(context, ref, a, record ?? _emp!) && mounted) await _load();
  }

  RefConfig _option(String key) => RefConfig(key, url: '$_path/history#options.$key');

  OpAction get _change => OpAction(
        'Record a change',
        anyOf: const ['hr-employee-directory.edit'],
        fullScreen: true,
        submitLabel: 'Record change',
        message: (_) => 'Pay and placement follow this from the date you choose. Resignations and exits are recorded on the employee record.',
        initial: (_) => {..._history.obj('current'), 'changeType': 'SALARY_REVISION', 'effectiveDate': todayKey()},
        form: (_) => [
          SectionConfig('Change', [
            FieldConfig('changeType', 'What is it', FieldType.select, required: true, options: optionsOf(const ['SALARY_REVISION', 'PROMOTION', 'TRANSFER', 'STATUS_CHANGE', 'CORRECTION'])),
            const FieldConfig('effectiveDate', 'Effective from', FieldType.date, required: true),
            const FieldConfig('reason', 'Reason', FieldType.textarea),
          ]),
          SectionConfig('Placement', [
            FieldConfig('designationId', 'Designation', FieldType.reference, reference: _option('designations'), sendBlank: true, showWhenField: 'changeType', showWhenValues: _place),
            FieldConfig('departmentId', 'Department', FieldType.reference, reference: _option('departments'), sendBlank: true, showWhenField: 'changeType', showWhenValues: _place),
            FieldConfig('reportingManagerId', 'Reports to', FieldType.reference, reference: _option('managers'), sendBlank: true, showWhenField: 'changeType', showWhenValues: _place),
            FieldConfig('branchId', 'Branch', FieldType.reference, reference: _option('branches'), sendBlank: true, showWhenField: 'changeType', showWhenValues: _place),
            const FieldConfig('workLocation', 'Work location', FieldType.text, sendBlank: true, showWhenField: 'changeType', showWhenValues: _place),
            FieldConfig('employmentType', 'Employment type', FieldType.select, options: optionsOf(const ['FULL_TIME', 'PART_TIME', 'CONTRACT', 'INTERN', 'CONSULTANT']), showWhenField: 'changeType', showWhenValues: _status),
            FieldConfig('employmentStatus', 'Employment status', FieldType.select, options: optionsOf(const ['PROBATION', 'CONFIRMED', 'ON_NOTICE']), showWhenField: 'changeType', showWhenValues: _status),
          ]),
          const SectionConfig('Monthly pay', [
            FieldConfig('basic', 'Basic', FieldType.money, sendBlank: true, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('hra', 'HRA', FieldType.money, sendBlank: true, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('conveyance', 'Conveyance', FieldType.money, sendBlank: true, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('specialAllowance', 'Special allowance', FieldType.money, sendBlank: true, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('otherAllowance', 'Other allowance', FieldType.money, sendBlank: true, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('professionalTax', 'Professional tax', FieldType.money, sendBlank: true, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('monthlyTds', 'Monthly TDS', FieldType.money, sendBlank: true, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('pfApplicable', 'PF applies', FieldType.checkbox, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('esiApplicable', 'ESI applies', FieldType.checkbox, showWhenField: 'changeType', showWhenValues: _pay),
            FieldConfig('ptApplicable', 'Professional tax applies', FieldType.checkbox, showWhenField: 'changeType', showWhenValues: _pay),
          ]),
        ],
        run: (api, _, v) {
          final values = Json.of(v);
          final head = {for (final k in const ['changeType', 'effectiveDate', 'reason']) if (values.containsKey(k)) k: values.remove(k)};
          return api.post('$_path/history', body: {...head, 'changes': changedValues(_history.obj('current'), values)});
        },
        done: 'Change recorded',
      );

  OpAction get _removeChange => OpAction(
        'Remove this change',
        anyOf: const ['hr-employee-directory.edit'],
        danger: true,
        submitLabel: 'Remove',
        message: (c) => 'From ${Dates.dayKeyLabel(c.str('effectiveDate'))} the earlier values apply again.',
        run: (api, c, _) => api.delete('$_path/history/${c.str('id')}'),
        done: 'Change removed',
      );

  List<OpAction> _loginActions(Access access) => [
        if (access.can('users.create'))
          OpAction(
            'Give a login',
            anyOf: const ['hr-employee-directory.edit', 'hr-employees.edit'],
            when: (e) => e.objOrNull('portal') == null,
            message: (_) => 'With it they see their own attendance, leave and payslips. An email that already signs in here is linked instead.',
            initial: (e) => {'email': e.strOrNull('workEmail') ?? e.str('email')},
            form: (_) => oneSection([
              const FieldConfig('email', 'Email they sign in with', FieldType.email, required: true),
              const FieldConfig('password', 'Temporary password', FieldType.text, minLength: 8, generatePassword: true, hint: 'Hand it over yourself. They choose their own at first sign-in.'),
              if (access.can('roles.view')) const FieldConfig('roleId', 'Role', FieldType.reference, reference: RefConfig('roles', url: '/api/admin/roles', detailField: 'description'), hint: 'Blank = Employee (Self Service)'),
            ]),
            run: (api, _, v) => api.post('$_path/portal', body: v),
          ),
        if (access.can('users.disable'))
          OpAction(
            'Remove login',
            anyOf: const ['hr-employee-directory.edit', 'hr-employees.edit'],
            danger: true,
            when: (e) => e.objOrNull('portal') != null,
            message: (_) => 'They can no longer see their workspace. Their record stays.',
            run: (api, _, _) => api.delete('$_path/portal'),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    if (!access.can('hr-employee-directory.view')) return const NoAccessScreen(title: 'Employee');
    final e = _emp;
    if (e == null) return Scaffold(appBar: const AppTopBar(title: Text('Employee')), body: _error == null ? const SkeletonList() : ErrorState(error: _error!, onRetry: _load));
    final login = [for (final a in _loginActions(access)) if (opAllowed(a, access, e)) a];
    final portal = e.objOrNull('portal');
    return Scaffold(
      appBar: AppTopBar(title: const Text('Employee'), actions: [
        if (login.isNotEmpty)
          PopupMenuButton<OpAction>(
            tooltip: 'More',
            icon: const Icon(AppIcons.moreVert),
            onSelected: _act,
            itemBuilder: (_) => [for (final a in login) PopupMenuItem(value: a, child: Text(a.label, style: a.danger ? const TextStyle(color: AppColors.danger) : null))],
          ),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
          children: [
            for (final card in _cards(e, portal, access)) Padding(padding: const EdgeInsets.only(bottom: AppSpace.md), child: card),
          ],
        ),
      ),
      bottomNavigationBar: BottomActions(children: [
        if (access.can('hr-employees.view')) AppButton.secondary(label: 'Full record', expand: true, onPressed: () async {
          await context.push('/masters/hr-employees/${widget.id}');
          if (mounted) await _load();
        }),
        if (opAllowed(_change, access, e)) AppButton(label: _change.label, expand: true, onPressed: () => _act(_change)),
      ]),
    );
  }

  List<Widget> _cards(Json e, Json? portal, Access access) {
    Widget section(String title, List<(String, String)> rows) => SectionCard(title: title, children: [for (final (k, v) in rows) if (v.isNotEmpty) KeyValueRow(k, v)]);
    final shift = e.obj('shift');
    final changes = _history.list('items');
    return [
      RecordHeader(title: e.str('name'), subtitle: [e.str('employeeCode'), e.str('designation'), e.str('department')].where((s) => s.isNotEmpty).join(' · '), icon: AppIcons.person, badge: StatusBadge(e.str('employmentStatus'))),
      section('At work', [
        ('Reports to', e.obj('manager').str('name')),
        ('Shift', shift.isEmpty ? '' : '${shift.str('name')} (${shift.str('startTime')}–${shift.str('endTime')})'),
        ('Joined', Dates.day(e.date('dateOfJoining'))),
        ('Phone', e.str('phone')),
        ('Work email', e.str('workEmail')),
      ]),
      section('Pay', [('Monthly gross', Money.format(e.money('monthlyGross'))), ('Annual', Money.format(e.money('annualCtc')))]),
      section('Login', portal == null ? [('Status', 'No login')] : [('Email', portal.str('email')), ('Status', statusLabel(portal.str('status'))), ('Last signed in', portal.date('lastLoginAt') == null ? 'Never' : Dates.dayTime(portal.date('lastLoginAt')))]),
      if (e.list('leaveBalances').isNotEmpty) section('Leave left this year', [for (final b in e.list('leaveBalances')) (b.str('name'), formatQty(b.number('available')))]),
      if (e.list('activeLoans').isNotEmpty) section('Advances', [for (final l in e.list('activeLoans')) (l.str('loanNumber'), '${Money.format(l.money('outstanding'))} left')]),
      if (e.list('assets').isNotEmpty) section('Assets held', [for (final a in e.list('assets')) (a.str('assetTag'), a.str('name'))]),
      if (e.list('directReports').isNotEmpty) section('Team', [for (final r in e.list('directReports')) (r.str('employeeCode'), r.str('name'))]),
      SectionCard(title: 'History', children: [
        if (changes.isEmpty) const Text('No changes recorded yet.', style: AppText.secondary),
        for (var i = 0; i < changes.length; i++) ...[if (i > 0) const Divider(), _historyTile(changes[i], access)],
      ]),
    ];
  }

  Widget _historyTile(Json c, Access access) {
    final removable = c.str('source') != 'BASELINE' && opAllowed(_removeChange, access, c);
    String shown(Json x, String k) => x.boolean('money') && x.str(k).isNotEmpty && x.str(k) != '—' ? Money.format(x.str(k)) : statusOrText(x.str(k));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${statusLabel(c.str('changeType'))} · ${Dates.dayKeyLabel(c.str('effectiveDate'))}${c.boolean('scheduled') ? ' · scheduled' : ''}', style: AppText.bodyStrong),
            for (final x in c.list('changes')) Text(x.str('from').isEmpty ? '${x.str('label')}: ${shown(x, 'to')}' : '${x.str('label')}: ${shown(x, 'from')} → ${shown(x, 'to')}', style: AppText.secondary),
            if (c.str('reason').isNotEmpty) Text(c.str('reason'), style: AppText.caption),
          ]),
        ),
        if (removable) IconButton(tooltip: 'Remove this change', icon: const Icon(AppIcons.delete, size: 20), onPressed: () => _act(_removeChange, c)),
      ]),
    );
  }

  /// FULL_TIME reads as "Full time"; names stay as they are.
  static String statusOrText(String v) => RegExp(r'^[A-Z]+(_[A-Z]+)+$|^(PROBATION|CONFIRMED|CONTRACT|INTERN|CONSULTANT|RESIGNED|TERMINATED|RETIRED)$').hasMatch(v) ? statusLabel(v) : v;
}
