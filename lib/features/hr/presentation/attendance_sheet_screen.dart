import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/components/month_field.dart';
import '../../../shared/forms/form_config.dart';
import '../../../shared/forms/form_scaffold.dart';
import '../../../shared/forms/form_sheet.dart';
import '../../../shared/forms/lookups.dart';
import '../../ops/op_screens.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// The four attendance sheets: everyone on one day, or one person's whole
/// month, for employees and for contract workers. They differ only in where
/// the rows come from and what a row is keyed by.
enum AttendanceKind {
  daily('Daily Attendance', '/api/hr/attendance', 'hr-attendance'),
  monthly('Monthly Attendance', '/api/hr/attendance/employee', 'hr-attendance-monthly'),
  labourDaily('Labour Attendance', '/api/hr/contract-labour/attendance', 'hr-contract-attendance'),
  labourMonthly('Labour Monthly Attendance', '/api/hr/contract-labour/attendance/monthly', 'hr-contract-attendance-monthly');

  const AttendanceKind(this.title, this.path, this.module);
  final String title;
  final String path;
  final String module;

  bool get isMonth => this == monthly || this == labourMonthly;
  bool get isLabour => this == labourDaily || this == labourMonthly;

  /// What a row is keyed by, in the response and in the save.
  String get rowKey => isMonth ? 'date' : (isLabour ? 'workerId' : 'employeeId');

  /// Who a month belongs to.
  String get personKey => isLabour ? 'workerId' : 'employeeId';
  String get peopleKey => isLabour ? 'workers' : 'employees';

  List<String> get statuses => switch (this) {
        daily => const ['PRESENT', 'ABSENT', 'HALF_DAY', 'ON_DUTY', 'LEAVE', 'HOLIDAY', 'WEEKLY_OFF'],
        monthly => const ['PRESENT', 'ABSENT', 'HALF_DAY', 'ON_DUTY', 'HOLIDAY', 'WEEKLY_OFF'],
        _ => const ['PRESENT', 'ABSENT', 'HALF_DAY', 'HOLIDAY', 'WEEKLY_OFF'],
      };
}

const _timed = ['PRESENT', 'HALF_DAY', 'ON_DUTY'];

class AttendanceSheetScreen extends ConsumerStatefulWidget {
  const AttendanceSheetScreen({super.key, required this.kind});
  final AttendanceKind kind;

  @override
  ConsumerState<AttendanceSheetScreen> createState() => _AttendanceSheetScreenState();
}

class _AttendanceSheetScreenState extends ConsumerState<AttendanceSheetScreen> {
  Json? _data;
  Object? _error;
  bool _saving = false;
  int _generation = 0;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String _person = '';
  String _query = '';

  /// Rows changed here and not saved yet.
  final _changes = <String, Json>{};

  AttendanceKind get k => widget.kind;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gen = ++_generation;
    setState(() => _error = null);
    try {
      final j = await ref.read(apiClientProvider).getJson(k.path, query: k.isMonth ? {'year': _date.year, 'month': _date.month, if (_person.isNotEmpty) k.personKey: _person} : {'date': Dates.api(_date)});
      if (mounted && gen == _generation) setState(() => _data = j);
    } catch (e) {
      if (mounted && gen == _generation) setState(() => _error = e);
    }
  }

  /// Moves to another day, month or person, unless there is unsaved work the
  /// user wants to keep.
  Future<void> _go(VoidCallback move) async {
    if (_changes.isNotEmpty && !await confirmSheet(context, title: 'Leave without saving?', message: '${_changes.length} change(s) will be lost.', confirmLabel: 'Leave', destructive: true)) return;
    if (!mounted) return;
    setState(() {
      _changes.clear();
      _data = null;
      move();
    });
    await _load();
  }

  List<Json> get _rows => _data!.list(k.isMonth ? 'days' : 'rows');

  String? _lockReason(Json r) {
    if (_data!.boolean('locked')) return 'Payroll approved';
    final by = r.strOrNull('lockedBy');
    if (by != null) return 'Locked by $by';
    if (r.obj('record').boolean('fromLeave')) return 'Approved leave';
    if (k == AttendanceKind.monthly && !r.boolean('employed', true)) return 'Not on the rolls';
    if (k == AttendanceKind.labourMonthly && !r.boolean('onRolls', true)) return 'Not on the rolls';
    if (k == AttendanceKind.labourMonthly && r.boolean('future')) return 'Yet to come';
    return null;
  }

  /// What the row says now: the change made here, else what is recorded.
  Json? _current(Json r) => _changes[r.str(k.rowKey)] ?? r.objOrNull('record');

  void _mark(Json r, Json values) {
    final status = values.str('status');
    final timed = _timed.contains(status);
    final contractor = values.str('contractorId', r.str('contractorId'));
    final next = {
      'status': status,
      'checkIn': timed ? values.str('checkIn') : '',
      'checkOut': timed ? values.str('checkOut') : '',
      'notes': values.str('notes'),
      if (k.isLabour) 'contractorId': contractor,
    };
    final rec = r.objOrNull('record');
    final same = rec != null && ['status', 'checkIn', 'checkOut', 'notes'].every((f) => rec.str(f) == next[f]) && (!k.isLabour || contractor == r.str('contractorId'));
    setState(() => same ? _changes.remove(r.str(k.rowKey)) : _changes[r.str(k.rowKey)] = next);
  }

  List<Json> _contractors(Json r) => k == AttendanceKind.labourMonthly ? _data!.obj('worker').list('contractors') : r.list('contractors');

  Future<void> _edit(Json r) async {
    final contractors = k.isLabour ? _contractors(r) : const <Json>[];
    final cur = _current(r);
    final values = await showFormSheet<Json>(
      context,
      title: _title(r),
      submitLabel: 'Done',
      record: {'status': cur?.str('status') ?? r.str('suggested'), 'checkIn': cur?['checkIn'], 'checkOut': cur?['checkOut'], 'notes': cur?['notes'], 'contractorId': cur?.strOrNull('contractorId') ?? r['contractorId']},
      fields: [
        FieldConfig('status', 'Status', FieldType.select, required: true, options: [for (final s in k.statuses) FieldOption(s, statusLabel(s))]),
        if (contractors.length > 1) FieldConfig('contractorId', 'Working for', FieldType.select, required: true, options: [for (final c in contractors) FieldOption(c.str('id'), c.str('name'))]),
        const FieldConfig('checkIn', 'In time', FieldType.time, showWhenField: 'status', showWhenValues: _timed),
        const FieldConfig('checkOut', 'Out time', FieldType.time, showWhenField: 'status', showWhenValues: _timed),
        const FieldConfig('notes', 'Note', FieldType.text),
      ],
      onSubmit: (v) async => v,
    );
    if (values != null && mounted) _mark(r, values);
  }

  /// Fills every unmarked row with what the calendar says it should be.
  void _fill() {
    for (final r in _rows) {
      if (_current(r) == null && _lockReason(r) == null && !(k.isMonth && _isFuture(r))) _mark(r, {'status': r.str('suggested', 'PRESENT')});
    }
  }

  static bool _isFuture(Json r) => Dates.parseDay(r.str('date'))?.isAfter(DateTime.now()) ?? false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await ref.read(apiClientProvider).put(k.path, body: {
        if (k.isMonth) ...{k.personKey: _person, 'year': _date.year, 'month': _date.month} else 'date': Dates.api(_date),
        'rows': [for (final e in _changes.entries) {k.rowKey: e.key, ...e.value}],
      });
      if (!mounted) return;
      announce(context, res, 'Attendance saved');
      setState(_changes.clear);
      await _load();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPerson() async {
    final r = await pickReference(
      context,
      RefConfig(k.peopleKey, url: '${k.path}?year=${_date.year}&month=${_date.month}#${k.peopleKey}', detailField: 'code'),
      title: k.isLabour ? 'Choose a worker' : 'Choose an employee',
    );
    if (r != null && mounted) await _go(() => _person = r.str('id'));
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 366)));
    if (d != null && mounted) await _go(() => _date = d);
  }

  String _title(Json r) {
    if (!k.isMonth) return r.str('name');
    final d = Dates.parseDay(r.str('date'));
    return d == null ? r.str('date') : '${Dates.dayShort(d)} · ${Dates.weekday(d)}';
  }

  String _subtitle(Json r) {
    final cur = _current(r);
    final times = [if (cur?.strOrNull('checkIn') != null) 'In ${cur!.str('checkIn')}', if (cur?.strOrNull('checkOut') != null) 'Out ${cur!.str('checkOut')}'].join(' · ');
    final kind = r.str('dayKind') == 'WORKING' ? '' : statusLabel(r.str('dayKind'));
    final contractors = k.isLabour ? _contractors(r) : const <Json>[];
    final contractorId = cur?.strOrNull('contractorId') ?? r.str('contractorId');
    return [
      if (!k.isMonth) r.str('employeeCode', r.str('workerCode')),
      if (!k.isMonth) r.str('department'),
      if (contractors.length > 1 || (k.isLabour && !k.isMonth)) contractors.where((c) => c.str('id') == contractorId).firstOrNull?.str('name') ?? '',
      r.str('holiday', kind),
      times,
      if ((_changes.containsKey(r.str(k.rowKey)) ? 0 : r.obj('record').integer('overtimeMinutes')) > 0) 'OT ${_hours(r.obj('record').integer('overtimeMinutes'))}',
      cur?.str('notes') ?? '',
    ].where((s) => s.isNotEmpty).join(' · ');
  }

  static String _hours(int minutes) => '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    if (!access.can('${k.module}.view')) return NoAccessScreen(title: k.title);
    final canEdit = access.can('${k.module}.edit');
    final data = _data;
    final needsPerson = k.isMonth && _person.isEmpty;
    final rows = data == null ? const <Json>[] : _rows;
    final shown = _query.isEmpty ? rows : [for (final r in rows) if ('${r.str('name')} ${r.str('employeeCode')} ${r.str('workerCode')} ${r.str('department')}'.toLowerCase().contains(_query)) r];
    final fillable = canEdit && rows.any((r) => _current(r) == null && _lockReason(r) == null && !(k.isMonth && _isFuture(r)));

    return UnsavedGuard(
      isDirty: () => _changes.isNotEmpty,
      child: Scaffold(
        appBar: AppTopBar(title: Text(k.title), actions: [if (fillable) TextButton(onPressed: _fill, child: const Text('Fill the rest'))]),
        body: Column(children: [
          k.isMonth
              ? MonthBar(year: _date.year, month: _date.month, onChanged: (y, m) => _go(() => _date = DateTime(y, m)))
              : Row(children: [
                  IconButton(tooltip: 'Previous day', icon: const Icon(AppIcons.chevronLeft), onPressed: () => _go(() => _date = DateUtils.addDaysToDate(_date, -1))),
                  Expanded(child: TextButton(onPressed: _pickDate, child: Text('${Dates.weekday(_date)}, ${Dates.day(_date)}', style: AppText.headline))),
                  IconButton(tooltip: 'Next day', icon: const Icon(AppIcons.chevronRight), onPressed: () => _go(() => _date = DateUtils.addDaysToDate(_date, 1))),
                ]),
          if (k.isMonth)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
              child: ListRow(
                title: data == null || needsPerson ? (k.isLabour ? 'Choose a worker' : 'Choose an employee') : data.obj(k.isLabour ? 'worker' : 'employee').str('name', '—'),
                subtitle: data == null || needsPerson ? null : _monthSummary(data.obj('summary')),
                leading: const Icon(AppIcons.personSearch, color: AppColors.textSecondary),
                trailingTop: const Icon(AppIcons.chevronDown, color: AppColors.textTertiary),
                onTap: _pickPerson,
              ),
            )
          else ...[
            Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter), child: SearchField(hint: 'Find by name or code', onChanged: (q) => setState(() => _query = q.toLowerCase()))),
            if (data != null) Padding(padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 0), child: Align(alignment: Alignment.centerLeft, child: Text(_daySummary(data), style: AppText.secondary))),
          ],
          Expanded(
            child: data == null
                ? (_error == null ? const SkeletonList() : ErrorState(error: _error!, onRetry: _load))
                : needsPerson
                    ? EmptyState(icon: AppIcons.calendarMonth, title: 'Whose month?', message: 'Choose one person, then mark the whole month in one go.', action: AppButton(label: k.isLabour ? 'Choose a worker' : 'Choose an employee', onPressed: _pickPerson))
                    : shown.isEmpty
                        ? const EmptyState(icon: AppIcons.personOff, title: 'Nobody to mark')
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, AppSpace.xxl),
                              itemCount: shown.length,
                              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
                              itemBuilder: (_, i) => _tile(shown[i], canEdit),
                            ),
                          ),
          ),
        ]),
        bottomNavigationBar: _changes.isEmpty ? null : BottomActions(children: [AppButton(label: 'Save ${_changes.length} change${_changes.length == 1 ? '' : 's'}', expand: true, loading: _saving, onPressed: _save)]),
      ),
    );
  }

  String _daySummary(Json d) {
    final counts = d.obj('counts');
    return [
      if (d.strOrNull('holiday') != null) 'Holiday: ${d.str('holiday')}',
      if (d.boolean('locked')) 'Payroll is approved, so this day is locked',
      for (final e in counts.entries) if (counts.integer(e.key) > 0) '${counts.integer(e.key)} ${statusLabel(e.key).toLowerCase()}',
      '${d.integer('unmarked')} unmarked',
    ].join(' · ');
  }

  String _monthSummary(Json s) => [
        if (s.number('present') > 0) '${formatQty(s.number('present'))} present',
        if (s.number('halfDays') > 0) '${formatQty(s.number('halfDays'))} half day',
        if (s.number('absent') > 0) '${formatQty(s.number('absent'))} absent',
        if (s.number('lopDays') > 0) '${formatQty(s.number('lopDays'))} loss of pay',
        if (s.number('payableDays') > 0) '${formatQty(s.number('payableDays'))} payable',
        '${s.integer('unmarked')} unmarked',
      ].join(' · ');

  Widget _tile(Json r, bool canEdit) {
    final cur = _current(r);
    final lock = _lockReason(r);
    final changed = _changes.containsKey(r.str(k.rowKey));
    final editable = canEdit && lock == null;
    final subtitle = [_subtitle(r), ?lock].where((s) => s.isNotEmpty).join(' · ');
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
      borderColor: changed ? AppColors.primaryBorder : null,
      onTap: editable ? () => _edit(r) : null,
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title(r), style: AppText.bodyStrong),
            if (subtitle.isNotEmpty) Text(subtitle, style: AppText.caption),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        if (editable && (cur == null || _quick.containsKey(cur.str('status'))))
          for (final e in _quick.entries)
            _QuickMark(letter: e.value, label: statusLabel(e.key), tone: toneForStatus(e.key), on: cur?.str('status') == e.key, onTap: () => _mark(r, {...?cur, 'status': e.key}))
        else
          StatusBadge(cur?.str('status') ?? 'UNMARKED', dense: true),
      ]),
    );
  }

  static const _quick = {'PRESENT': 'P', 'HALF_DAY': '½', 'ABSENT': 'A'};
}

/// One-tap marking; the card itself opens times and notes.
class _QuickMark extends StatelessWidget {
  const _QuickMark({required this.letter, required this.label, required this.tone, required this.on, required this.onTap});
  final String letter;
  final String label;
  final Tone tone;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.control,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? tone.bg : null, borderRadius: AppRadius.control, border: Border.all(color: on ? tone.fg : AppColors.border)),
              child: Text(letter, style: AppText.bodyStrong.copyWith(color: on ? tone.fg : AppColors.textTertiary)),
            ),
          ),
        ),
      );
}
