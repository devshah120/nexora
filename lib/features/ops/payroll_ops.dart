import 'package:flutter/material.dart';

import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../shared/forms/form_config.dart';
import 'op.dart';
import '../../core/theme/app_icons.dart';

/// Salary holds, arrears, full & final settlements and labour wages.

const _employee = FieldConfig('employeeId', 'Employee', FieldType.reference, required: true, reference: employeeRef);
const _why = FieldConfig('reason', 'Reason', FieldType.textarea, required: true, minLength: 3);

final holdsOp = OpModule(
  key: 'hr-payroll-holds',
  title: 'Salary Holds',
  singular: 'Salary Hold',
  icon: AppIcons.pause,
  anyOf: const ['hr-payroll-holds.view'],
  list: '/api/hr/payroll/holds',
  month: true,
  search: 'Search employee',
  keywords: 'block payroll hold salary',
  items: (data) => [for (final r in asJson(data).list('items')) {...r, '_locked': asJson(data).boolean('locked')}],
  summary: (j) => j.boolean('locked') ? 'This payroll is approved, so holds can no longer change.' : 'Employees on hold get no payslip for the month.',
  row: (r) => OpRow(title: r.str('employeeName'), subtitle: [r.str('employeeCode'), r.str('department')].where((s) => s.isNotEmpty).join(' · '), meta: r.str('reason')),
  create: OpAction(
    'Hold a salary',
    anyOf: const ['hr-payroll-holds.edit'],
    form: (_) => oneSection(const [_employee, _why]),
    message: (r) => 'For ${monthOf(r.number('year'), r.number('month'))}.',
    submitLabel: 'Put on hold',
    run: (api, r, v) => api.post('/api/hr/payroll/holds', body: {...v, 'year': r['year'], 'month': r['month']}),
  ),
  actions: [
    OpAction(
      'Release hold',
      primary: true,
      anyOf: const ['hr-payroll-holds.edit'],
      when: (r) => !r.boolean('_locked'),
      message: (_) => "The employee is paid with this month's payroll again.",
      run: (api, r, _) => api.delete('/api/hr/payroll/holds/${r.str('id')}'),
    ),
  ],
);

OpModule _arrears(String kind, String key, String title, IconData icon, {OpAction? create, String keywords = ''}) => OpModule(
      key: key,
      title: title,
      singular: 'Arrear',
      icon: icon,
      anyOf: ['$key.view'],
      list: '/api/hr/payroll/arrears',
      query: {'kind': kind},
      search: 'Search employee',
      filters: OpFilter.statuses(const ['PENDING', 'INCLUDED', 'CANCELLED'], labels: const {'PENDING': 'To be paid', 'INCLUDED': 'Paid'}),
      keywords: 'arrear backdated $keywords',
      summary: (j) => '${j.integer('pendingCount')} to be paid · ${Money.format(j.money('pendingTotal'))}',
      row: (r) {
        final from = monthOf(r.obj('from').number('year'), r.obj('from').number('month')), to = monthOf(r.obj('to').number('year'), r.obj('to').number('month'));
        return OpRow(title: r.str('employeeName'), subtitle: [r.str('employeeCode'), from == to ? from : '$from – $to'].join(' · '), meta: r.str('reason'), amount: r.money('amount'), status: r.str('status'));
      },
      sections: (r) => [
        OpSection('Arrear', rows: [
          ('Days', r['days'] == null ? '' : formatQty(r.number('days'))),
          ('DA increase', r['percent'] == null ? '' : '${formatQty(r.number('percent'))}% of basic'),
          ('Paid in', r.obj('paidIn').str('runNumber')),
        ]),
        OpSection('Made up of', lines: [for (final b in r.list('breakdown')) OpLine(b.str('label'), amount: b.money('amount'))]),
      ],
      create: create,
      actions: [
        if (kind != 'INCREMENT')
          OpAction(
            'Cancel arrear',
            anyOf: ['$key.edit'],
            danger: true,
            when: (r) => r.str('status') == 'PENDING',
            message: (_) => 'It is not paid with the next payroll.',
            run: (api, r, _) => api.delete('/api/hr/payroll/arrears/${r.str('id')}'),
          ),
      ],
    );

final dayArrearsOp = _arrears(
  'DAY',
  'hr-arrears-day',
  'Day Arrears',
  AppIcons.shiftAssign,
  keywords: 'loss of pay refund',
  create: OpAction(
    'New arrear',
    anyOf: const ['hr-arrears-day.edit'],
    message: (_) => 'Pays days that an approved payroll left out.',
    form: (_) => oneSection(const [
      _employee,
      FieldConfig('month', 'Month the days belong to', FieldType.month, required: true),
      FieldConfig('days', 'Days', FieldType.number, required: true, defaultValue: 1, hint: 'In half days: 0.5, 1, 1.5 …'),
      _why,
    ]),
    submitLabel: 'Add to next payroll',
    run: (api, _, v) => api.post('/api/hr/payroll/arrears', body: {...splitMonth(v, 'month'), 'kind': 'DAY'}),
  ),
);

final incrementArrearsOp = _arrears('INCREMENT', 'hr-arrears-increment', 'Increment Arrears', AppIcons.trendingUp, keywords: 'salary revision');

Json _daBody(Json v, {required bool commit}) => {
      ...splitMonth(splitMonth(v, 'from', year: 'fromYear', month: 'fromMonth'), 'to', year: 'toYear', month: 'toMonth'),
      'kind': 'DA',
      'commit': commit,
    };

final daArrearsOp = _arrears(
  'DA',
  'hr-arrears-da',
  'DA Arrears',
  AppIcons.lineChart,
  keywords: 'dearness allowance',
  create: OpAction(
    'New DA arrears',
    anyOf: const ['hr-arrears-da.edit'],
    fullScreen: true,
    submitLabel: 'Add DA arrears',
    message: (_) => 'A percentage of the basic actually paid in each approved month of the range.',
    form: (_) => oneSection(const [
      FieldConfig('percent', 'DA increase (% of basic)', FieldType.number, required: true),
      FieldConfig('from', 'From month', FieldType.month, required: true),
      FieldConfig('to', 'To month', FieldType.month, required: true),
      FieldConfig('departmentId', 'Only this department', FieldType.reference, reference: RefConfig('hr-departments')),
      _why,
    ]),
    preview: (api, _, v) async {
      final j = (await api.post('/api/hr/payroll/arrears', body: _daBody(v, commit: false))).json;
      final rows = j.list('rows');
      final skipped = rows.where((r) => r.boolean('skipped')).length;
      if (rows.length == skipped) return 'Nobody has approved payroll in these months without DA arrears already.';
      return '${Money.format(j.money('total'))} for ${rows.length - skipped} employee(s), paid with the next payroll.${skipped == 0 ? '' : ' $skipped already have DA arrears for these months and are left out.'}';
    },
    run: (api, _, v) => api.post('/api/hr/payroll/arrears', body: _daBody(v, commit: true)),
  ),
);

const _treatments = [FieldOption('RECOVER', 'Recover notice not served'), FieldOption('PAY', 'Pay in lieu of notice'), FieldOption('WAIVE', 'Waive')];

final fnfOp = OpModule(
  key: 'hr-fnf',
  title: 'Full & Final',
  singular: 'Settlement',
  icon: AppIcons.handshake,
  anyOf: const ['hr-fnf.view'],
  list: '/api/hr/payroll/fnf',
  detail: (id) => '/api/hr/payroll/fnf/$id',
  search: 'Search employee',
  filters: OpFilter.statuses(const ['DRAFT', 'APPROVED', 'PAID', 'CANCELLED']),
  keywords: 'fnf exit resignation settlement gratuity',
  row: (r) => OpRow(
    title: r.str('employeeName'),
    subtitle: [r.str('settlementNumber'), r.str('employeeCode')].where((s) => s.isNotEmpty).join(' · '),
    meta: '${humanize(r.str('separationType'))} · last day ${Dates.dayKeyLabel(r.str('lastWorkingDay'))}',
    amount: r.money('netPayable'),
    status: r.str('status'),
  ),
  sections: (r) => [
    OpSection('Exit', rows: [
      ('Department', r.str('department')),
      ('Joined', Dates.dayKeyLabel(r.str('dateOfJoining'))),
      ('Resigned on', r.str('resignationDate').isEmpty ? '' : Dates.dayKeyLabel(r.str('resignationDate'))),
      ('Service', r.obj('gratuity').str('service')),
      ('Notice', '${r.str('noticeServedDays')} of ${r.str('noticeDays')} days served'),
      ('Short notice', humanize(r.str('noticeTreatment'))),
      ('Reason', r.str('exitReason')),
      ('Notes', r.str('notes')),
    ]),
    OpSection('Earnings', lines: [for (final l in r.list('earnings')) OpLine(l.str('label'), detail: l.str('note'), amount: l.money('amount')), OpLine('Total', amount: r.money('totalEarnings'), strong: true)]),
    OpSection('Deductions', lines: [for (final l in r.list('deductions')) OpLine(l.str('label'), detail: l.str('note'), amount: l.money('amount')), OpLine('Total', amount: r.money('totalDeductions'), strong: true)]),
    OpSection('Assets not returned', lines: [for (final a in r.list('assetsPending')) OpLine(a.str('name'), detail: a.str('assetTag'))]),
    OpSection('Payment', rows: [('Paid on', r.date('paidAt') == null ? '' : Dates.day(r.date('paidAt'))), ('Reference', r.str('paymentReference')), ('Cancelled because', r.str('cancelReason'))]),
  ],
  create: OpAction(
    'New settlement',
    anyOf: const ['hr-fnf.process'],
    fullScreen: true,
    submitLabel: 'Calculate settlement',
    initial: (_) => {'lastWorkingDay': todayKey()},
    form: (_) => oneSection([
      _employee,
      FieldConfig('separationType', 'How they are leaving', FieldType.select, required: true, defaultValue: 'RESIGNED', options: optionsOf(const ['RESIGNED', 'TERMINATED', 'RETIRED'])),
      const FieldConfig('resignationDate', 'Resigned on', FieldType.date),
      const FieldConfig('lastWorkingDay', 'Last working day', FieldType.date, required: true),
      const FieldConfig('noticeDays', 'Notice period (days)', FieldType.number, defaultValue: 30),
      const FieldConfig('noticeTreatment', 'If notice is short', FieldType.select, defaultValue: 'RECOVER', options: _treatments),
      const FieldConfig('exitReason', 'Reason for leaving', FieldType.text),
      const FieldConfig('notes', 'Notes', FieldType.textarea),
    ]),
    run: (api, _, v) => api.post('/api/hr/payroll/fnf', body: v),
  ),
  actions: [
    OpAction(
      'Adjust',
      anyOf: const ['hr-fnf.process'],
      when: (r) => r.str('status') == 'DRAFT',
      fullScreen: true,
      submitLabel: 'Recalculate',
      initial: (r) => {'noticeDays': r['noticeDays'], 'noticeTreatment': r['noticeTreatment'], 'manualLines': r['manualLines'], 'notes': r['notes']},
      form: (_) => const [
        SectionConfig('Notice', [FieldConfig('noticeDays', 'Notice period (days)', FieldType.number), FieldConfig('noticeTreatment', 'If notice is short', FieldType.select, required: true, options: _treatments)]),
        SectionConfig('Added by hand', [
          FieldConfig('manualLines', 'Earnings and deductions', FieldType.lines, addLabel: 'Add line', columns: [
            LineColumn('kind', 'Kind', 'select', required: true, defaultValue: 'EARNING', options: [FieldOption('EARNING', 'Earning'), FieldOption('DEDUCTION', 'Deduction')]),
            LineColumn('label', 'What for', 'text', required: true),
            LineColumn('amount', 'Amount', 'money', required: true),
          ]),
          FieldConfig('notes', 'Notes', FieldType.textarea, sendBlank: true),
        ]),
      ],
      run: (api, r, v) => api.put('/api/hr/payroll/fnf/${r.str('id')}', body: v),
    ),
    OpAction(
      'Approve',
      primary: true,
      anyOf: const ['hr-fnf.approve'],
      when: (r) => r.str('status') == 'DRAFT',
      message: (_) => 'Loans are recovered, arrears settled and the exit is recorded on the employee.',
      run: (api, r, _) => api.post('/api/hr/payroll/fnf/${r.str('id')}', body: {'action': 'approve'}),
    ),
    OpAction(
      'Mark paid',
      primary: true,
      anyOf: const ['hr-fnf.approve'],
      when: (r) => r.str('status') == 'APPROVED',
      initial: (_) => {'paidOn': todayKey()},
      form: (_) => oneSection(const [FieldConfig('paidOn', 'Paid on', FieldType.date, required: true), FieldConfig('reference', 'Payment reference', FieldType.text)]),
      run: (api, r, v) => api.post('/api/hr/payroll/fnf/${r.str('id')}', body: {...v, 'action': 'pay'}),
    ),
    OpAction(
      'Cancel settlement',
      anyOf: const ['hr-fnf.approve'],
      danger: true,
      when: (r) => const ['DRAFT', 'APPROVED'].contains(r.str('status')),
      message: (r) => r.str('status') == 'DRAFT' ? 'The draft is deleted.' : 'Loan recoveries and arrears are put back.',
      form: (_) => oneSection(const [_why]),
      run: (api, r, v) => api.post('/api/hr/payroll/fnf/${r.str('id')}', body: {...v, 'action': 'cancel'}),
    ),
  ],
);

String _contractor(Json r) => r['contractor'] is Map ? r.obj('contractor').str('name') : r.str('contractor');

final labourPayrollOp = OpModule(
  key: 'hr-labour-payroll',
  title: 'Labour Wages',
  singular: 'Labour Wages',
  icon: AppIcons.labour,
  anyOf: const ['hr-labour-payroll.view'],
  list: '/api/hr/contract-labour/payroll',
  detail: (id) => '/api/hr/contract-labour/payroll/$id',
  unwrap: (j) => {...j.obj('run'), 'slips': j['slips'], 'staleNames': j['stale'], 'unmarked': j['unmarked']},
  idField: 'runId',
  month: true,
  search: 'Search contractor',
  keywords: 'contract labour payroll wage sheet',
  items: (data) => asJson(data).list('rows'),
  summary: (j) => '${j.obj('totals').integer('workers')} worker(s) · net ${Money.format(j.obj('totals').money('net'))}${j.integer('toGenerate') > 0 ? ' · ${j.integer('toGenerate')} to generate' : ''}',
  row: (r) => OpRow(
    title: _contractor(r),
    subtitle: [r.str('runNumber'), '${r.integer('workers')} worker(s)'].where((s) => s.isNotEmpty).join(' · '),
    meta: r.str('period').isNotEmpty ? r.str('period') : (r.integer('stale') > 0 ? 'Attendance changed since it was calculated' : ''),
    amount: r.money('net'),
    status: r.str('status'),
  ),
  sections: (r) => [
    OpSection('Wages', rows: [
      ('Days paid', formatQty(r.number('payableDays'))),
      ('Wages', Money.format(r.money('wages'))),
      ('Overtime', Money.format(r.money('overtimeAmount'))),
      ('Incentive', Money.format(r.money('incentiveAmount'))),
      ('Gross', Money.format(r.money('gross'))),
      ('Deductions', Money.format(r.money('deductions'))),
      ('Paid on', r.str('paidOn').isEmpty ? '' : Dates.dayKeyLabel(r.str('paidOn'))),
      ('Payment', [humanize(r.str('paymentMode')), r.str('paymentReference')].where((s) => s.isNotEmpty).join(' · ')),
    ]),
    OpSection('Check before approving', lines: [
      if (r.strings('staleNames').isNotEmpty) OpLine('${r.strings('staleNames').length} worker(s) changed since this was calculated', detail: 'Recalculate to bring the wages up to date.'),
      for (final u in r.list('unmarked')) OpLine(u.str('name'), detail: '${u.str('days')} working day(s) not marked, so not paid'),
    ]),
    OpSection('Workers', lines: [
      for (final s in r.list('slips'))
        OpLine(
          s.str('name'),
          detail: [
            s.str('workerCode'),
            '${formatQty(s.number('payableDays'))} days × ${Money.format(s.money('dailyWage'))}',
            if (s.number('overtimeHours') > 0) 'OT ${s.str('overtimeHours')} h',
            if (!Money.isZero(s.money('deduction'))) 'less ${Money.format(s.money('deduction'))} ${s.str('deductionNote')}'.trim(),
          ].join(' · '),
          amount: s.money('netPay'),
        ),
    ]),
  ],
  create: OpAction(
    'Generate',
    anyOf: const ['hr-labour-payroll.process'],
    message: (r) => 'Calculates ${monthOf(r.number('year'), r.number('month'))} wages for every contractor from attendance, overtime and incentive, and recalculates drafts that are out of date.',
    submitLabel: 'Generate wages',
    run: (api, r, _) => api.post('/api/hr/contract-labour/payroll', body: {'year': r['year'], 'month': r['month']}),
  ),
  actions: [
    OpAction(
      'Approve',
      primary: true,
      anyOf: const ['hr-labour-payroll.approve'],
      when: (r) => r.str('status') == 'DRAFT',
      message: (_) => "The month's attendance and incentive for this contractor are locked.",
      run: (api, r, _) => api.post('/api/hr/contract-labour/payroll/${r.str('id')}', body: {'action': 'approve'}),
    ),
    OpAction(
      'Mark paid',
      primary: true,
      anyOf: const ['hr-labour-payroll.approve'],
      when: (r) => r.str('status') == 'APPROVED',
      initial: (r) => {'paidOn': todayKey(), 'paymentMode': r.obj('contractor').str('paymentMode', 'BANK')},
      form: (_) => oneSection([
        const FieldConfig('paidOn', 'Paid on', FieldType.date, required: true),
        FieldConfig('paymentMode', 'Mode', FieldType.select, required: true, options: optionsOf(const ['BANK', 'CASH', 'CHEQUE'])),
        const FieldConfig('reference', 'Payment reference', FieldType.text),
      ]),
      run: (api, r, v) => api.post('/api/hr/contract-labour/payroll/${r.str('id')}', body: {...v, 'action': 'pay'}),
    ),
    OpAction(
      'Recalculate',
      anyOf: const ['hr-labour-payroll.process'],
      when: (r) => r.str('status') == 'DRAFT',
      message: (_) => 'Takes the latest attendance, overtime, incentive and rates. Deductions you entered are kept.',
      run: (api, r, _) => api.post('/api/hr/contract-labour/payroll/${r.str('id')}', body: {'action': 'recompute'}),
    ),
    OpAction(
      'Deductions',
      anyOf: const ['hr-labour-payroll.process'],
      when: (r) => r.str('status') == 'DRAFT',
      fullScreen: true,
      submitLabel: 'Save deductions',
      initial: (r) => {
        'rows': [for (final s in r.list('slips')) if (!Money.isZero(s.money('deduction'))) {'workerId': s.str('workerId'), 'amount': s.money('deduction'), 'note': s.str('deductionNote')}],
      },
      form: (r) => oneSection([
        FieldConfig('rows', 'Deductions', FieldType.lines, addLabel: 'Add deduction', columns: [
          LineColumn('workerId', 'Worker', 'select', required: true, options: [for (final s in r.list('slips')) FieldOption(s.str('workerId'), '${s.str('name')} (${s.str('workerCode')})')]),
          const LineColumn('amount', 'Amount', 'money', required: true),
          const LineColumn('note', 'For', 'text'),
        ]),
      ]),
      run: (api, r, v) => api.post('/api/hr/contract-labour/payroll/${r.str('id')}', body: {'action': 'deductions', 'rows': deductionRows(r, v)}),
    ),
    OpAction(
      'Cancel wages',
      anyOf: const ['hr-labour-payroll.process', 'hr-labour-payroll.approve'],
      danger: true,
      when: (r) => const ['DRAFT', 'APPROVED'].contains(r.str('status')),
      message: (r) => r.str('status') == 'DRAFT' ? 'The draft is deleted.' : 'The approval and its ledger entry are reversed.',
      form: (_) => oneSection(const [_why]),
      run: (api, r, v) => api.post('/api/hr/contract-labour/payroll/${r.str('id')}', body: {...v, 'action': 'cancel'}),
    ),
  ],
);

/// The server only changes the workers it is sent, so one taken off the list
/// is sent with nothing to deduct.
List<Json> deductionRows(Json run, Json values) {
  final rows = [for (final x in values.list('rows')) Json.of(x)];
  final kept = {for (final x in rows) x.str('workerId')};
  return [
    ...rows,
    for (final s in run.list('slips'))
      if (!Money.isZero(s.money('deduction')) && !kept.contains(s.str('workerId'))) {'workerId': s.str('workerId'), 'amount': '0', 'note': ''},
  ];
}
