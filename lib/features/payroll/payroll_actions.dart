import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../shared/components/month_field.dart';
import '../../shared/forms/form_config.dart';
import '../ops/op.dart';

/// What can be done to a payroll run, with the website's own rights: prepare,
/// approve, pay and roll back are separate jobs.

String _names(List<Json> people) => [for (final p in people.take(5)) p.str('name'), if (people.length > 5) '${people.length - 5} more'].join(', ');

/// What HR should know before generating a month, as the server checks it.
Future<String> payrollReadiness(ApiClient api, Json _, Json v) async {
  final ym = parseMonth(v.str('period'))!;
  final r = await api.getJson('/api/hr/payroll/readiness', query: {'year': ym.$1, 'month': ym.$2});
  return [
    '${r.integer('employees')} employee(s) will get a payslip for ${monthOf(ym.$1, ym.$2)}.',
    if (r.list('noSalary').isNotEmpty) 'No salary set: ${_names(r.list('noSalary'))}.',
    if (r.list('noBank').isNotEmpty) 'No bank account: ${_names(r.list('noBank'))}.',
    if (r.integer('pendingLeaves') > 0) '${r.integer('pendingLeaves')} leave request(s) are still waiting.',
    if (r.integer('unmarkedDays') > 0) '${r.integer('unmarkedDays')} working day(s) are unmarked and count as present: ${_names(r.list('unmarked'))}.',
    if (r.list('blocked').isNotEmpty) 'On hold, left out: ${_names(r.list('blocked'))}.',
  ].join('\n\n');
}

final generatePayroll = OpAction(
  'Generate payroll',
  anyOf: const ['hr-payroll.process'],
  submitLabel: 'Generate',
  initial: (_) => {'period': Dates.api(DateTime(DateTime.now().year, DateTime.now().month - 1)).substring(0, 7)},
  form: (_) => oneSection(const [
    FieldConfig('period', 'Month', FieldType.month, required: true),
    FieldConfig('notes', 'Notes', FieldType.textarea),
  ]),
  preview: payrollReadiness,
  run: (api, _, v) => api.post('/api/hr/payroll', body: splitMonth(v, 'period')),
  done: 'Draft payroll ready',
);

bool _is(Json r, String status) => r.str('status') == status;

/// Approving refuses a month with unmarked days until someone says they are
/// to be paid, so that is asked before the second try.
Future<ApiResponse> approvePayroll(ApiClient api, String id, Future<bool> Function(String message) askUnmarked) async {
  try {
    return await api.post('/api/hr/payroll/$id', body: {'action': 'approve', 'payUnmarkedAsPresent': false});
  } on ApiException catch (e) {
    if (e.code != 'UNMARKED_ATTENDANCE' || !await askUnmarked(e.displayMessage)) rethrow;
    return api.post('/api/hr/payroll/$id', body: {'action': 'approve', 'payUnmarkedAsPresent': true});
  }
}

final payrollRunActions = [
  OpAction(
    'Mark as paid',
    primary: true,
    anyOf: const ['hr-payroll-disburse.edit'],
    when: (r) => _is(r, 'APPROVED'),
    message: (_) => 'Records that salaries were paid. No money is sent from NEXORA.',
    initial: (_) => {'paidOn': todayKey()},
    form: (_) => oneSection(const [
      FieldConfig('paidOn', 'Paid on', FieldType.date, required: true),
      FieldConfig('reference', 'Payment reference', FieldType.text, hint: 'Bank batch or UTR number'),
    ]),
    run: (api, r, v) => api.post('/api/hr/payroll/${r.str('id')}', body: {...v, 'action': 'pay'}),
  ),
  OpAction(
    'Recalculate',
    anyOf: const ['hr-payroll.process'],
    when: (r) => _is(r, 'DRAFT'),
    message: (_) => 'Works every payslip out again from current attendance, leave, salaries and variable pay.',
    run: (api, r, _) => api.post('/api/hr/payroll/${r.str('id')}', body: {'action': 'recompute'}),
  ),
  OpAction(
    'Delete draft',
    anyOf: const ['hr-payroll.process'],
    danger: true,
    closes: true,
    when: (r) => _is(r, 'DRAFT'),
    form: _reason,
    run: _cancel,
  ),
  OpAction(
    'Roll back payroll',
    anyOf: const ['hr-payroll-rollback.edit'],
    danger: true,
    when: (r) => _is(r, 'APPROVED'),
    message: (_) => 'Unlocks the month and reverses the loan instalments, claims and accounting entries that approval recorded.',
    form: _reason,
    run: _cancel,
  ),
];

List<SectionConfig> _reason(Json _) => oneSection(const [FieldConfig('reason', 'Why', FieldType.textarea, required: true, minLength: 3)]);

Future<ApiResponse> _cancel(ApiClient api, Json r, Json v) => api.post('/api/hr/payroll/${r.str('id')}', body: {...v, 'action': 'cancel'});
