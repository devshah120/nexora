
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../shared/catalog.dart';
import '../../shared/forms/form_config.dart';
import 'op.dart';
import '../../core/theme/app_icons.dart';

/// HR's side of leave, corrections, claims, advances and assets.

const _employee = FieldConfig('employeeId', 'Employee', FieldType.reference, required: true, reference: employeeRef);

String _who(Json r) => [r.str('employeeCode'), r.str('department')].where((s) => s.isNotEmpty).join(' · ');
OpSection _decision(Json r) => OpSection('Decision', rows: [('Note', r.str('decisionNote')), ('Decided', r.date('decidedAt') == null ? '' : Dates.dayTime(r.date('decidedAt')))]);
bool _pending(Json r) => r.str('status') == 'PENDING';
String _days(num n) => '${formatQty(n)} day${n == 1 ? '' : 's'}';

final leavesOp = OpModule(
  key: 'hr-leaves',
  title: 'Leave Requests',
  singular: 'Leave Request',
  icon: AppIcons.leave,
  anyOf: const ['hr-leaves.view'],
  list: '/api/hr/leaves',
  paged: true,
  search: 'Search employee or number',
  filters: OpFilter.statuses(const ['PENDING', 'APPROVED', 'REJECTED', 'CANCELLED']),
  keywords: 'leave apply approve absence',
  row: (r) => OpRow(
    title: r.str('employeeName'),
    subtitle: '${r.str('leaveType')} · ${_days(r.number('days'))}',
    meta: r.str('fromDate') == r.str('toDate') ? Dates.dayKeyLabel(r.str('fromDate')) : '${Dates.dayKeyLabel(r.str('fromDate'))} – ${Dates.dayKeyLabel(r.str('toDate'))}',
    status: r.str('status'),
  ),
  sections: (r) => [
    OpSection('Request', rows: [('Number', r.str('leaveNumber')), ('Employee', _who(r)), ('Half day', r.boolean('halfDay') ? 'Yes' : ''), ('Reason', r.str('reason'))]),
    _decision(r),
  ],
  create: OpAction(
    'Apply leave',
    anyOf: const ['hr-leaves.create'],
    fullScreen: true,
    submitLabel: 'Apply',
    initial: (_) => {'fromDate': todayKey(), 'toDate': todayKey()},
    form: (_) => oneSection(const [
      _employee,
      FieldConfig('leaveTypeId', 'Leave type', FieldType.reference, required: true, reference: RefConfig('hr-leave-types')),
      FieldConfig('fromDate', 'First day', FieldType.date, required: true),
      FieldConfig('toDate', 'Last day', FieldType.date, required: true),
      FieldConfig('halfDay', 'Half day', FieldType.checkbox),
      FieldConfig('reason', 'Reason', FieldType.textarea),
    ]),
    preview: (api, _, v) async {
      final j = await api.getJson('/api/hr/leaves/preview', query: {'employeeId': v['employeeId'], 'fromDate': v['fromDate'], 'toDate': v['toDate'], 'halfDay': v['halfDay']});
      return 'This takes ${_days(j.number('days'))} of leave. Weekly offs and holidays are not counted.';
    },
    run: (api, _, v) => api.post('/api/hr/leaves', body: v),
  ),
  actions: [
    ...decisions(anyOf: const ['hr-leaves.approve'], path: '/api/hr/leaves', when: (r) => _pending(r) && r.boolean('decidable')),
    OpAction(
      'Cancel leave',
      anyOf: const ['hr-leaves.approve'],
      danger: true,
      when: (r) => r.str('status') == 'APPROVED' && r.boolean('decidable'),
      message: (_) => 'The days go back to the balance and the attendance is cleared.',
      form: (_) => oneSection(const [FieldConfig('note', 'Why', FieldType.textarea)]),
      run: (api, r, v) => api.post('/api/hr/leaves/${r.str('id')}', body: {...v, 'action': 'cancel'}),
    ),
  ],
);

final leaveBalancesOp = OpModule(
  key: 'hr-leave-balances',
  title: 'Leave Balances',
  singular: 'Leave Balance',
  icon: AppIcons.wallet,
  anyOf: const ['hr-leave-balances.view'],
  list: '/api/hr/leaves/balances',
  search: 'Search employee',
  filters: [for (final y in [DateTime.now().year, DateTime.now().year - 1, DateTime.now().year + 1]) OpFilter('$y', {'year': '$y'})],
  keywords: 'leave quota allocation carry forward',
  idField: 'employeeId',
  items: (data) => [for (final r in asJson(data).list('rows')) {...r, 'year': asJson(data).integer('year')}],
  row: (r) => OpRow(title: r.str('name'), subtitle: r.str('employeeCode'), meta: [for (final b in r.list('balances')) '${b.str('code')} ${formatQty(b.number('available'))}'].join('  ·  ')),
  sections: (r) => [
    OpSection('Balances for ${r.integer('year')}', lines: [
      for (final b in r.list('balances'))
        OpLine(
          '${b.str('name')}: ${formatQty(b.number('available'))} left',
          detail: 'Granted ${formatQty(b.number('allocated'))} · carried ${formatQty(b.number('carriedForward'))} · used ${formatQty(b.number('used'))} · pending ${formatQty(b.number('pending'))}',
        ),
    ]),
  ],
  actionsFor: (r) => [
    for (final b in r.list('balances'))
      OpAction(
        'Set ${b.str('name')} days',
        anyOf: const ['hr-leave-balances.allocate'],
        message: (_) => "For ${r.str('name')} in ${r.integer('year')}, instead of the leave type's own quota.",
        initial: (_) => {'allocated': b.number('allocated'), 'carriedForward': b.number('carriedForward')},
        form: (_) => oneSection(const [
          FieldConfig('allocated', 'Days granted', FieldType.number, required: true),
          FieldConfig('carriedForward', 'Carried forward from last year', FieldType.number),
          FieldConfig('notes', 'Note', FieldType.text),
        ]),
        submitLabel: 'Save',
        run: (api, _, v) => api.put('/api/hr/leaves/balances', body: {...v, 'employeeId': r.str('employeeId'), 'leaveTypeId': b.str('leaveTypeId'), 'year': r.integer('year')}),
      ),
  ],
  listActions: [
    OpAction(
      'Carry forward to next year',
      anyOf: const ['hr-leave-balances.allocate'],
      initial: (_) => {'fromYear': DateTime.now().year},
      message: (_) => "Moves unused days of every carry-forward leave type into the next year, up to each type's limit. The rest lapse.",
      form: (_) => oneSection(const [FieldConfig('fromYear', 'From year', FieldType.number, required: true)]),
      submitLabel: 'Carry forward',
      preview: (api, _, v) async {
        final j = (await api.post('/api/hr/leaves/carry-forward', body: {...v, 'commit': false})).json;
        final t = j.obj('totals');
        final people = {for (final r in j.list('rows')) r.str('employeeId')}.length;
        return people == 0 ? 'Nobody has unused days to carry forward.' : '${_days(t.number('carried'))} carried for $people employee(s); ${_days(t.number('lapsed'))} lapse.';
      },
      run: (api, _, v) => api.post('/api/hr/leaves/carry-forward', body: {...v, 'commit': true}),
    ),
  ],
);

final correctionsOp = OpModule(
  key: 'hr-attendance-corrections',
  title: 'Attendance Corrections',
  singular: 'Correction',
  icon: AppIcons.calendarEdit,
  anyOf: const ['hr-attendance-corrections.view'],
  list: '/api/hr/attendance/requests',
  paged: true,
  search: 'Search employee or number',
  filters: OpFilter.statuses(const ['PENDING', 'APPROVED', 'REJECTED', 'CANCELLED']),
  keywords: 'regularization missed punch',
  row: correctionRow,
  sections: correctionSections,
  actions: decisions(anyOf: const ['hr-attendance-corrections.approve'], path: '/api/hr/attendance/requests', when: _pending),
);

OpRow correctionRow(Json r) => OpRow(
      title: r.str('employeeName', humanize(r.str('requestedStatus'))),
      subtitle: '${humanize(r.str('requestedStatus'))} on ${Dates.dayKeyLabel(r.str('date'))}',
      meta: [r.str('reasonName'), r.str('reason')].where((s) => s.isNotEmpty).join(' · '),
      status: r.str('status'),
    );

List<OpSection> correctionSections(Json r) {
  String times(Json j) => [j.str('checkIn'), j.str('checkOut')].where((s) => s.isNotEmpty).join(' – ');
  final before = r.obj('previous');
  return [
    OpSection('Change', rows: [
      ('Number', r.str('requestNumber')),
      ('Employee', _who(r)),
      ('Day', Dates.dayKeyLabel(r.str('date'))),
      ('Now recorded', [before.str('status').isEmpty ? 'Not marked' : humanize(before.str('status')), times(before)].where((s) => s.isNotEmpty).join(', ')),
      ('Asked for', [humanize(r.str('requestedStatus')), times(r)].where((s) => s.isNotEmpty).join(', ')),
      ('Reason', [r.str('reasonName'), r.str('reason')].where((s) => s.isNotEmpty).join(' · ')),
    ]),
    _decision(r),
  ];
}

String _settled(Json r) {
  final month = monthOf(r.number('payInYear'), r.number('payInMonth'));
  return switch (r.str('settlementMode')) {
    'PAYROLL' => month.isEmpty ? 'With payroll' : 'With $month payroll',
    'ADVANCE' => 'Set off against an advance',
    '' => '',
    final m => [humanize(m), r.str('settlementReference')].where((s) => s.isNotEmpty).join(' · '),
  };
}

OpRow _claimRow(Json r) => OpRow(
      title: r.str('employeeName'),
      subtitle: [r.str('claimNumber'), humanize(r.str('category'))].join(' · '),
      meta: '${Dates.dayKeyLabel(r.str('claimDate'))} · ${r.str('description')}',
      amount: r.money('amount'),
      status: r.str('status'),
    );

List<OpSection> _claimSections(Json r) => [
      OpSection('Claim', rows: [
        ('Employee', _who(r)),
        ('For', r.str('description')),
        ('Bill number', r.str('billReference')),
        ('Paid', _settled(r)),
      ]),
      _decision(r),
    ];

OpFile claimBill(String path, Json r) {
  final bill = r.objOrNull('attachment');
  return OpFile(label: 'Bill', path: '$path/${r.str('id')}/attachment', fileName: bill?.str('fileName'), mime: bill?.str('mimeType') ?? '', canUpload: _pending(r), uploadAnyOf: const ['hr-claims.create']);
}

final claimsOp = OpModule(
  key: 'hr-claims',
  title: 'Expense Claims',
  singular: 'Claim',
  icon: AppIcons.receipt,
  anyOf: const ['hr-claims.view'],
  list: '/api/hr/claims',
  paged: true,
  search: 'Search employee or number',
  filters: OpFilter.statuses(const ['PENDING', 'APPROVED', 'REIMBURSED', 'REJECTED', 'CANCELLED']),
  keywords: 'reimbursement travel medical',
  row: _claimRow,
  sections: _claimSections,
  file: (r) => claimBill('/api/hr/claims', r),
  create: OpAction(
    'New claim',
    anyOf: const ['hr-claims.create'],
    fullScreen: true,
    submitLabel: 'Record claim',
    initial: (_) => {'claimDate': todayKey()},
    form: (_) => oneSection([
      _employee,
      const FieldConfig('claimDate', 'Date of the expense', FieldType.date, required: true, maxToday: true),
      FieldConfig('category', 'Category', FieldType.select, required: true, defaultValue: 'OTHER', options: optionsOf(claimCategories)),
      const FieldConfig('amount', 'Amount', FieldType.money, required: true),
      const FieldConfig('description', 'What it was for', FieldType.textarea, required: true, minLength: 3),
      const FieldConfig('billReference', 'Bill number', FieldType.text),
    ]),
    run: (api, _, v) => api.post('/api/hr/claims', body: v),
  ),
  actions: decisions(anyOf: const ['hr-claims.approve'], path: '/api/hr/claims', when: _pending),
);

const _openClaims = RefConfig('claims', labelField: 'claimNumber', url: '/api/hr/claims?status=APPROVED&pageSize=200', detailField: 'employeeName,amount,description');

final claimSettlementOp = OpModule(
  key: 'hr-claim-settlement',
  title: 'Claim Settlement',
  singular: 'Claim',
  icon: AppIcons.priceCheck,
  anyOf: const ['hr-claim-settlement.view'],
  list: '/api/hr/claims',
  paged: true,
  search: 'Search employee or number',
  filters: const [OpFilter('To be paid', {'status': 'APPROVED'}), OpFilter('Paid', {'status': 'REIMBURSED'})],
  keywords: 'pay claims reimburse',
  summary: (j) => '${j.integer('unsettledCount')} approved claim(s) not yet paid · ${Money.format(j.money('unsettledAmount'))}',
  row: _claimRow,
  sections: _claimSections,
  create: OpAction(
    'Settle claims',
    anyOf: const ['hr-claim-settlement.edit'],
    fullScreen: true,
    submitLabel: 'Settle',
    initial: (_) => {'paidOn': todayKey(), 'payIn': todayKey().substring(0, 7)},
    form: (_) => oneSection(const [
      FieldConfig('claimIds', 'Claims', FieldType.multiReference, required: true, reference: _openClaims),
      FieldConfig('mode', 'How they are paid', FieldType.select, required: true, defaultValue: 'BANK', options: [FieldOption('BANK', 'Bank transfer'), FieldOption('CASH', 'Cash'), FieldOption('CHEQUE', 'Cheque'), FieldOption('PAYROLL', 'With payroll')]),
      FieldConfig('payIn', 'Payroll month', FieldType.month, required: true, showWhenField: 'mode', showWhenValues: ['PAYROLL']),
      FieldConfig('paidOn', 'Paid on', FieldType.date, required: true, showWhenField: 'mode', showWhenValues: ['BANK', 'CASH', 'CHEQUE']),
      FieldConfig('reference', 'Payment reference', FieldType.text, showWhenField: 'mode', showWhenValues: ['BANK', 'CASH', 'CHEQUE']),
    ]),
    run: (api, _, v) => api.post('/api/hr/claims/settle', body: splitMonth(v, 'payIn', year: 'payInYear', month: 'payInMonth')),
  ),
);

final _loanTypes = optionsOf(const ['ADVANCE', 'LOAN'], labels: const {'ADVANCE': 'Salary advance', 'LOAN': 'Loan'});

List<FieldConfig> _loanAsk() => [
      FieldConfig('loanType', 'Type', FieldType.select, required: true, defaultValue: 'ADVANCE', options: _loanTypes),
      const FieldConfig('amount', 'Amount', FieldType.money, required: true),
      const FieldConfig('emiAmount', 'Instalment each month', FieldType.money, required: true),
    ];

const _recovery = [
  FieldConfig('issueDate', 'Issued on', FieldType.date, required: true),
  FieldConfig('start', 'Recover from', FieldType.month, required: true),
];

String _nextMonth() => Dates.api(DateTime(DateTime.now().year, DateTime.now().month + 1)).substring(0, 7);

List<OpSection> _loanSections(Json r) => [
      OpSection('Terms', rows: [
        ('Employee', _who(r)),
        ('Type', humanize(r.str('loanType'))),
        ('Issued on', r.str('status') == 'REQUESTED' ? '' : Dates.dayKeyLabel(r.str('issueDate'))),
        ('Instalment', Money.format(r.money('emiAmount'))),
        ('Recover from', monthOf(r.number('startYear'), r.number('startMonth'))),
        ('Repaid', Money.format(r.money('repaidAmount'))),
        ('Still owed', Money.format(r.money('outstanding'))),
        ('Instalments left', r.str('instalmentsLeft')),
        ('Reason', r.str('reason')),
      ]),
      OpSection('Repayments', lines: [for (final p in r.list('repayments')) OpLine(p.str('note').isEmpty ? 'Payroll' : p.str('note'), detail: monthOf(p.number('year'), p.number('month')), amount: p.money('amount'))]),
      _decision(r),
    ];

final loansOp = OpModule(
  key: 'hr-loans',
  title: 'Loans & Advances',
  singular: 'Loan',
  icon: AppIcons.savings,
  anyOf: const ['hr-loans.view'],
  list: '/api/hr/loans',
  detail: (id) => '/api/hr/loans/$id',
  paged: true,
  search: 'Search employee or number',
  filters: OpFilter.statuses(const ['ACTIVE', 'CLOSED', 'CANCELLED']),
  keywords: 'advance emi instalment repayment',
  summary: (j) => 'Still owed ${Money.format(j.money('totalOutstanding'))}',
  row: (r) => OpRow(title: r.str('employeeName'), subtitle: '${r.str('loanNumber')} · ${humanize(r.str('loanType'))}', meta: 'Owes ${Money.format(r.money('outstanding'))}', amount: r.money('amount'), status: r.str('status')),
  sections: _loanSections,
  create: OpAction(
    'Issue loan',
    anyOf: const ['hr-loans.create'],
    fullScreen: true,
    submitLabel: 'Issue',
    initial: (_) => {'issueDate': todayKey(), 'start': _nextMonth()},
    form: (_) => oneSection([_employee, ..._loanAsk(), ..._recovery, const FieldConfig('reason', 'Reason', FieldType.textarea)]),
    run: (api, _, v) => api.post('/api/hr/loans', body: splitMonth(v, 'start', year: 'startYear', month: 'startMonth')),
  ),
  actions: [
    OpAction(
      'Record repayment',
      primary: true,
      anyOf: const ['hr-loans.create'],
      when: (r) => r.str('status') == 'ACTIVE',
      message: (r) => '${Money.format(r.money('outstanding'))} is still owed. Use this for money paid back outside payroll.',
      form: (_) => oneSection(const [FieldConfig('amount', 'Amount', FieldType.money, required: true), FieldConfig('note', 'Note', FieldType.text)]),
      run: (api, r, v) => api.post('/api/hr/loans/${r.str('id')}', body: {...v, 'action': 'repay'}),
    ),
    OpAction(
      'Set off claims',
      anyOf: const ['hr-claim-settlement.edit'],
      when: (r) => r.str('status') == 'ACTIVE',
      message: (_) => "The employee's approved claims reduce what they owe instead of being paid out.",
      form: (r) => oneSection([
        FieldConfig('claimIds', 'Claims', FieldType.multiReference, required: true, reference: RefConfig('claims', labelField: 'claimNumber', url: '/api/hr/claims?status=APPROVED&pageSize=200&employeeId=${r.str('employeeId')}', detailField: 'amount,description')),
      ]),
      run: (api, r, v) => api.post('/api/hr/loans/${r.str('id')}', body: {...v, 'action': 'adjust-claims'}),
    ),
    OpAction(
      'Cancel loan',
      anyOf: const ['hr-loans.cancel'],
      danger: true,
      when: (r) => r.str('status') == 'ACTIVE' && Money.isZero(r.money('repaidAmount')),
      message: (_) => 'Only a loan with nothing repaid yet can be cancelled.',
      run: (api, r, _) => api.post('/api/hr/loans/${r.str('id')}', body: {'action': 'cancel'}),
    ),
  ],
);

final loanRequestsOp = OpModule(
  key: 'hr-loan-requests',
  title: 'Advance Requests',
  singular: 'Advance Request',
  icon: AppIcons.quote,
  anyOf: const ['hr-loan-requests.view'],
  list: '/api/hr/loans',
  detail: (id) => '/api/hr/loans/$id',
  paged: true,
  search: 'Search employee or number',
  filters: const [OpFilter('Waiting', {'status': 'REQUESTED'}), OpFilter('Issued', {'status': 'ACTIVE'}), OpFilter('Rejected', {'status': 'REJECTED'})],
  keywords: 'loan request approve advance',
  summary: (j) => '${j.integer('requestedCount')} waiting · ${Money.format(j.money('requestedAmount'))}',
  row: (r) => OpRow(title: r.str('employeeName'), subtitle: '${r.str('loanNumber')} · ${humanize(r.str('loanType'))}', meta: r.str('reason'), amount: r.money('amount'), status: r.str('status')),
  sections: _loanSections,
  create: OpAction(
    'New request',
    anyOf: const ['hr-loan-requests.create'],
    fullScreen: true,
    submitLabel: 'Raise request',
    form: (_) => oneSection([_employee, ..._loanAsk(), const FieldConfig('reason', 'Reason', FieldType.textarea)]),
    run: (api, _, v) => api.post('/api/hr/loans/requests', body: v),
  ),
  actions: [
    OpAction(
      'Approve',
      primary: true,
      anyOf: const ['hr-loan-requests.approve'],
      when: (r) => r.str('status') == 'REQUESTED',
      message: (_) => 'Approving issues the money. You may approve less, or change the instalment.',
      initial: (r) => {'amount': r.money('amount'), 'emiAmount': r.money('emiAmount'), 'issueDate': todayKey(), 'start': _nextMonth()},
      form: (_) => oneSection([..._loanAsk().skip(1), ..._recovery, const FieldConfig('note', 'Note', FieldType.text)]),
      run: (api, r, v) => api.post('/api/hr/loans/requests/${r.str('id')}', body: {...splitMonth(v, 'start', year: 'startYear', month: 'startMonth'), 'action': 'approve'}),
    ),
    OpAction(
      'Reject',
      primary: true,
      danger: true,
      anyOf: const ['hr-loan-requests.approve'],
      when: (r) => r.str('status') == 'REQUESTED',
      form: (_) => oneSection(const [FieldConfig('note', 'Why', FieldType.textarea, required: true, minLength: 3)]),
      run: (api, r, v) => api.post('/api/hr/loans/requests/${r.str('id')}', body: {...v, 'action': 'reject'}),
    ),
  ],
);

const _conditions = ['NEW', 'GOOD', 'FAIR', 'DAMAGED'];

OpRow _allocationRow(Json r) => OpRow(
      title: '${r.str('assetName')} (${r.str('assetTag')})',
      subtitle: '${r.str('employeeName')} · ${r.str('employeeCode')}',
      meta: r.str('status') == 'RETURNED' ? 'Returned ${Dates.dayKeyLabel(r.str('returnedOn'))}' : 'Since ${Dates.dayKeyLabel(r.str('allocatedOn'))} · ${_days(r.number('daysHeld'))}',
      status: r.boolean('overdue') ? 'OVERDUE' : (r.strOrNull('outcome') ?? r.str('status')),
    );

List<OpSection> _allocationSections(Json r) => [
      OpSection('Handed out', rows: [
        ('Number', r.str('allocationNumber')),
        ('Serial number', r.str('serialNumber')),
        ('Value', Money.format(r.money('value'))),
        ('Given on', Dates.dayKeyLabel(r.str('allocatedOn'))),
        ('Due back', r.str('expectedReturnDate').isEmpty ? '' : Dates.dayKeyLabel(r.str('expectedReturnDate'))),
        ('Condition', humanize(r.str('conditionAtIssue'))),
        ('Notes', r.str('issueNotes')),
      ]),
      if (r.str('status') == 'RETURNED')
        OpSection('Returned', rows: [
          ('Returned on', Dates.dayKeyLabel(r.str('returnedOn'))),
          ('Outcome', humanize(r.str('outcome'))),
          ('Condition', humanize(r.str('conditionAtReturn'))),
          ('Recovered', Money.isZero(r.money('recoveryAmount')) ? '' : Money.format(r.money('recoveryAmount'))),
          ('Notes', r.str('returnNotes')),
        ]),
    ];

final assetAllocationOp = OpModule(
  key: 'hr-asset-allocation',
  title: 'Asset Allocation',
  singular: 'Allocation',
  icon: AppIcons.devices,
  anyOf: const ['hr-asset-allocation.view'],
  list: '/api/hr/assets/allocations',
  paged: true,
  search: 'Search asset or employee',
  filters: const [OpFilter('With employees', {'status': 'ALLOCATED'}), OpFilter('All', {})],
  keywords: 'laptop phone issue asset',
  row: _allocationRow,
  sections: _allocationSections,
  create: OpAction(
    'Allocate asset',
    anyOf: const ['hr-asset-allocation.edit'],
    fullScreen: true,
    submitLabel: 'Allocate',
    initial: (_) => {'allocatedOn': todayKey()},
    form: (_) => oneSection([
      const FieldConfig('assetId', 'Asset', FieldType.reference, required: true, reference: RefConfig('hr-assets', url: '/api/hr/assets/available', detailField: 'assetTag,serialNumber')),
      _employee,
      const FieldConfig('allocatedOn', 'Given on', FieldType.date, required: true),
      const FieldConfig('expectedReturnDate', 'Due back', FieldType.date),
      FieldConfig('condition', 'Condition', FieldType.select, required: true, defaultValue: 'GOOD', options: optionsOf(_conditions)),
      const FieldConfig('notes', 'Notes', FieldType.textarea),
    ]),
    run: (api, _, v) => api.post('/api/hr/assets/allocations', body: v),
  ),
);

final assetReturnOp = OpModule(
  key: 'hr-asset-return',
  title: 'Asset Return',
  singular: 'Asset Return',
  icon: AppIcons.returns,
  anyOf: const ['hr-asset-return.view'],
  list: '/api/hr/assets/allocations',
  paged: true,
  search: 'Search asset or employee',
  filters: const [OpFilter('To return', {'status': 'ALLOCATED'}), OpFilter('Returned', {'status': 'RETURNED'})],
  keywords: 'asset lost damaged return',
  row: _allocationRow,
  sections: _allocationSections,
  actions: [
    OpAction(
      'Take back',
      primary: true,
      anyOf: const ['hr-asset-return.edit'],
      when: (r) => r.str('status') == 'ALLOCATED',
      initial: (r) => {'returnedOn': todayKey(), 'condition': r.str('conditionAtIssue'), 'recoveryAmount': '0'},
      form: (_) => oneSection([
        const FieldConfig('returnedOn', 'Returned on', FieldType.date, required: true, maxToday: true),
        FieldConfig('outcome', 'Outcome', FieldType.select, required: true, defaultValue: 'RETURNED', options: optionsOf(const ['RETURNED', 'DAMAGED', 'LOST'])),
        FieldConfig('condition', 'Condition', FieldType.select, required: true, options: optionsOf(_conditions), showWhenField: 'outcome', showWhenValues: const ['RETURNED', 'DAMAGED']),
        const FieldConfig('recoveryAmount', 'Recover from employee', FieldType.money, showWhenField: 'outcome', showWhenValues: ['DAMAGED', 'LOST']),
        const FieldConfig('notes', 'Notes', FieldType.textarea, hint: 'Needed when the asset is lost.'),
      ]),
      run: (api, r, v) => api.post('/api/hr/assets/allocations/${r.str('id')}/return', body: v),
    ),
  ],
);
