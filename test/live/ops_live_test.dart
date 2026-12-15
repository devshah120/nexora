import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/network/api_client.dart';
import 'package:nexora/core/utils/json.dart';
import 'package:nexora/features/hr/presentation/employee_screen.dart';
import 'package:nexora/features/ops/admin_ops.dart';
import 'package:nexora/features/ops/finance_ops.dart';
import 'package:nexora/features/ops/hr_ops.dart';
import 'package:nexora/features/ops/op.dart';
import 'package:nexora/features/ops/op_screens.dart';
import 'package:nexora/features/ops/payroll_ops.dart';
import 'package:nexora/features/ops/registry.dart';
import 'package:nexora/features/payroll/payroll_actions.dart';
import 'package:nexora/shared/forms/form_config.dart';

import 'live.dart';

/// Needs the records `masters_live_test.dart` leaves behind.
late ApiClient api;
late Filler filler;

/// Records of a module as its list screen reads them, each one drawn.
Future<List<Json>> rows(OpModule m, [Json query = const {}]) async {
  final res = await api.get(m.list, query: {...m.query, if (m.paged) 'pageSize': 100, ...query});
  final items = m.items?.call(res.data) ?? (res.data is List ? [for (final x in res.data as List) asJson(x)] : res.json.list('items'));
  m.summary?.call(res.json);
  for (final r in items) {
    expect(m.row(r).title, isNotEmpty, reason: '${m.key}: a row without a title: $r');
    expect(r.str(m.idField), isNotEmpty, reason: '${m.key}: a row without an id: $r');
    m.sections?.call(r);
  }
  return items;
}

Future<Json> open(OpModule m, String id) async {
  if (m.detail == null) return (await rows(m)).firstWhere((r) => r.str(m.idField) == id);
  final j = await api.getJson(m.detail!(id));
  final r = m.unwrap?.call(j) ?? j;
  expect(m.row(r).title, isNotEmpty);
  m.sections?.call(r);
  return r;
}

Future<ApiResponse> run(OpAction a, Json record, [Json given = const {}]) async {
  expect(opAllowed(a, everything, record), isTrue, reason: '"${a.label}" is not offered for $record');
  a.message?.call(record);
  var values = <String, dynamic>{};
  if (a.form != null) {
    final m = await filler.fill(a.form!(record), record: a.initial?.call(record), given: given, optional: false);
    expect(m.validate(), isEmpty, reason: a.label);
    values = m.payload();
  }
  try {
    if (a.preview != null) expect(await a.preview!(api, record, values), isNotEmpty);
    return await a.run(api, record, values);
  } catch (e) {
    fail('${a.label} with $values: ${say(e)}');
  }
}

Future<ApiResponse> act(OpModule m, String label, Json record, [Json given = const {}]) => run([...m.actions, ...?m.actionsFor?.call(record), ...m.listActions].firstWhere((a) => a.label == label, orElse: () => fail('${m.key} has no "$label"')), record, given);

Future<Json> add(OpModule m, [Json given = const {}, Json context = const {}]) async => (await run(m.create!, context, given)).json;

Future<List<Json>> masters(String key) async => (await api.getJson('/api/masters/$key', query: {'pageSize': 50})).list('items');

void main() {
  late String employee, other, leaver;

  setUpAll(() async {
    if (skipLive != null) return;
    api = await signIn();
    filler = Filler(api);
    // Three fresh employees, so the file can run again on the same database.
    final form = FormCatalog.current.resources['hr-employees']!;
    Future<String> hire() async {
      final m = await filler.fill(form.sections, given: {'bloodGroup': 'O+', 'salaryAmount': '40000', 'dateOfJoining': '2026-01-01', 'dateOfBirth': '1995-05-05'});
      return (await api.post('/api/masters/hr-employees', body: m.payload())).json.str('id');
    }

    employee = await hire();
    other = await hire();
    leaver = await hire();
  });

  void live(String name, Future<void> Function() body) => test(name, () async {
        try {
          await body();
        } catch (e) {
          if (e is TestFailure) rethrow;
          fail(say(e));
        }
      }, skip: skipLive, timeout: const Timeout(Duration(minutes: 3)));

  for (final m in opModules) {
    live('${m.key}: every filter of the list answers', () async {
      final person = m.anyOf.every((p) => p.startsWith('hr-self'));
      if (person) return; // The owner is not an employee; see self_live_test.
      for (final f in m.filters.isEmpty ? const [OpFilter('All', {})] : m.filters) {
        await rows(m, {...f.query, if (m.month) ...{'year': 2026, 'month': 11}});
      }
    });
  }

  live('expense: record, cancel', () async {
    // A workspace gets its account heads the first time its books are opened.
    await api.get('/api/reports/trial-balance');
    final e = await add(expensesOp);
    await act(expensesOp, 'Cancel expense', await open(expensesOp, e.str('id')));
    expect((await open(expensesOp, e.str('id'))).str('status'), 'CANCELLED');
  });

  live('journal voucher: post, cancel', () async {
    final accounts = (await masters('chart-of-accounts')).where((a) => !a.boolean('isGroup') && a.str('systemRole').isEmpty).toList();
    final v = await add(vouchersOp, {
      'lines': [
        {'accountId': accounts[0].str('id'), 'debit': '100.00'},
        {'accountId': accounts[1].str('id'), 'credit': '100.00'},
      ],
    });
    await act(vouchersOp, 'Cancel voucher', await open(vouchersOp, v.str('id')));
  });

  live('stock audit: post, cancel', () async {
    final a = await add(stockAuditsOp, {
      'lines': [
        {'itemId': (await masters('items')).first.str('id'), 'countedQuantity': '7'},
      ],
    });
    await act(stockAuditsOp, 'Cancel audit', await open(stockAuditsOp, a.str('id')));
  });

  live('leave: apply, approve, cancel, reject', () async {
    final types = await masters('hr-leave-types');
    for (final t in types) {
      await api.put('/api/hr/leaves/balances', body: {'employeeId': employee, 'leaveTypeId': t.str('id'), 'year': 2026, 'allocated': 10, 'carriedForward': 0});
    }
    final l = await add(leavesOp, {'employeeId': employee, 'fromDate': '2026-12-09', 'toDate': '2026-12-10'});
    await act(leavesOp, 'Approve', await open(leavesOp, l.str('id')));
    await act(leavesOp, 'Cancel leave', await open(leavesOp, l.str('id')));
    final second = await add(leavesOp, {'employeeId': employee, 'fromDate': '2026-12-16', 'toDate': '2026-12-16'});
    await act(leavesOp, 'Reject', await open(leavesOp, second.str('id')));
  });

  live('leave balances: set days, carry forward', () async {
    final r = (await rows(leaveBalancesOp, {'year': 2026})).firstWhere((r) => r.str('employeeId') == employee);
    final b = r.list('balances').first;
    await act(leaveBalancesOp, 'Set ${b.str('name')} days', r, {'allocated': '12'});
    final again = (await rows(leaveBalancesOp, {'year': 2026})).firstWhere((r) => r.str('employeeId') == employee);
    expect(again.list('balances').first.number('allocated'), 12);
    await act(leaveBalancesOp, 'Carry forward to next year', {});
  });

  live('claims: record, approve, reject, settle', () async {
    final a = await add(claimsOp, {'employeeId': employee}), b = await add(claimsOp, {'employeeId': employee});
    await act(claimsOp, 'Approve', await open(claimsOp, a.str('id')));
    await act(claimsOp, 'Reject', await open(claimsOp, b.str('id')));
    await add(claimSettlementOp, {'claimIds': [a.str('id')]});
    expect((await open(claimsOp, a.str('id'))).str('status'), 'REIMBURSED');
    final c = await add(claimsOp, {'employeeId': employee});
    await act(claimsOp, 'Approve', await open(claimsOp, c.str('id')));
    await add(claimSettlementOp, {'claimIds': [c.str('id')], 'mode': 'PAYROLL', 'payIn': '2026-12'});
  });

  live('advances: issue, repay, set off a claim, cancel; request, approve, reject', () async {
    final l = await add(loansOp, {'employeeId': employee, 'amount': '1000', 'emiAmount': '100'});
    await act(loansOp, 'Record repayment', await open(loansOp, l.str('id')), {'amount': '100'});
    final claim = await add(claimsOp, {'employeeId': employee, 'amount': '50'});
    await act(claimsOp, 'Approve', await open(claimsOp, claim.str('id')));
    await act(loansOp, 'Set off claims', await open(loansOp, l.str('id')), {'claimIds': [claim.str('id')]});
    expect((await open(loansOp, l.str('id'))).money('outstanding'), '850.00');
    final gone = await add(loansOp, {'employeeId': other, 'amount': '1000', 'emiAmount': '100'});
    await act(loansOp, 'Cancel loan', await open(loansOp, gone.str('id')));

    final yes = await add(loanRequestsOp, {'employeeId': other, 'amount': '500', 'emiAmount': '50'});
    await act(loanRequestsOp, 'Approve', (await rows(loanRequestsOp, {'status': 'REQUESTED'})).firstWhere((r) => r.str('id') == yes.str('id')));
    final no = await add(loanRequestsOp, {'employeeId': other, 'amount': '500', 'emiAmount': '50'});
    await act(loanRequestsOp, 'Reject', (await rows(loanRequestsOp, {'status': 'REQUESTED'})).firstWhere((r) => r.str('id') == no.str('id')));
  });

  live('assets: allocate, take back', () async {
    final asset = (await api.post('/api/masters/hr-assets', body: (await filler.fill(FormCatalog.current.resources['hr-assets']!.sections, optional: false)).payload())).json.str('id');
    await add(assetAllocationOp, {'assetId': asset, 'employeeId': other});
    final held = (await rows(assetReturnOp, {'status': 'ALLOCATED'})).firstWhere((r) => r.str('assetId') == asset || r.path('asset.id') == asset);
    await act(assetReturnOp, 'Take back', held, {'condition': 'GOOD'});
  });

  live('attendance sheets: daily, monthly', () async {
    final day = await api.getJson('/api/hr/attendance', query: {'date': '2026-12-03'});
    expect(day.list('rows').map((r) => r.str('employeeId')), contains(employee));
    await api.put('/api/hr/attendance', body: {
      'date': '2026-12-03',
      'rows': [
        {'employeeId': employee, 'status': 'PRESENT', 'checkIn': '09:00', 'checkOut': '18:00', 'notes': ''},
      ],
    });
    final month = await api.getJson('/api/hr/attendance/employee', query: {'employeeId': employee, 'year': 2026, 'month': 12});
    expect(month.list('days').firstWhere((d) => d.str('date') == '2026-12-03').obj('record').str('checkIn'), '09:00');
    await api.put('/api/hr/attendance/employee', body: {
      'employeeId': employee,
      'year': 2026,
      'month': 12,
      'rows': [
        {'date': '2026-12-02', 'status': 'HALF_DAY', 'checkIn': '', 'checkOut': '', 'notes': 'left early'},
      ],
    });
  });

  live('payroll: variable pay, hold, generate, approve, pay, roll back, arrears', () async {
    // Paid months stay paid, so each run of this file takes two new ones.
    final done = {for (final r in (await api.getJson('/api/hr/payroll', query: {'pageSize': 100})).list('items')) if (r.str('status') != 'CANCELLED') r.integer('month')};
    final first = [for (var m = 10; m >= 2; m--) m].firstWhere((m) => !done.contains(m) && !done.contains(m + 1), orElse: () => fail('No free month left. Start from a new database.'));
    String key(int m) => '2026-${m.toString().padLeft(2, '0')}';
    await api.put('/api/hr/attendance', body: {
      'date': '${key(first)}-07',
      'rows': [
        {'employeeId': employee, 'status': 'ABSENT', 'checkIn': '', 'checkOut': '', 'notes': ''},
      ],
    });
    final sheet = await api.getJson('/api/hr/payroll/variables', query: {'year': 2026, 'month': first});
    final component = sheet.list('components').firstWhere((c) => c.str('kind') != 'DEDUCTION').str('id');
    await api.put('/api/hr/payroll/variables', body: {
      'year': 2026,
      'month': first,
      'rows': [
        {'employeeId': employee, 'amounts': {component: '500.00'}},
      ],
    });
    final context = {'year': 2026, 'month': first};
    await add(holdsOp, {'employeeId': other}, context);
    final hold = (await rows(holdsOp, context)).firstWhere((r) => r.str('employeeId') == other);
    await act(holdsOp, 'Release hold', hold);

    for (final period in [key(first), key(first + 1)]) {
      await run(generatePayroll, {}, {'period': period});
    }
    Future<Json> runOf(int month) async => (await api.getJson('/api/hr/payroll', query: {'pageSize': 50})).list('items').firstWhere((r) => r.integer('month') == month && r.str('status') != 'CANCELLED');
    OpAction step(String label) => payrollRunActions.firstWhere((a) => a.label == label);
    await run(step('Recalculate'), await runOf(first));
    var asked = false;
    await approvePayroll(api, (await runOf(first)).str('id'), (message) async => asked = true);
    expect(asked, isTrue, reason: 'unmarked days are paid only after asking');
    await run(step('Mark as paid'), await runOf(first));
    expect((await runOf(first)).str('status'), 'PAID');
    await approvePayroll(api, (await runOf(first + 1)).str('id'), (_) async => true);

    final day = await add(dayArrearsOp, {'employeeId': employee, 'month': key(first), 'days': '1'});
    expect(day, isNotEmpty);
    await act(dayArrearsOp, 'Cancel arrear', (await rows(dayArrearsOp, {'status': 'PENDING'})).first);
    await add(daArrearsOp, {'percent': '5', 'from': key(first), 'to': key(first)});
    expect(await rows(daArrearsOp), isNotEmpty);

    await run(step('Roll back payroll'), await runOf(first + 1));
    await run(generatePayroll, {}, {'period': key(first + 1)});
    await run(step('Delete draft'), await runOf(first + 1));
  });

  live('employee: profile, dated change, remove it, login', () async {
    final path = '/api/hr/employees/$employee';
    expect((await api.getJson(path)).str('name'), isNotEmpty);
    final before = await api.getJson('$path/history');
    final changes = changedValues(before.obj('current'), {...before.obj('current'), 'basic': '25000', 'reportingManagerId': other});
    expect(changes.keys, unorderedEquals(['basic', 'reportingManagerId']));
    await api.post('$path/history', body: {'changeType': 'PROMOTION', 'effectiveDate': '2026-12-01', 'reason': '', 'changes': changes});
    final after = await api.getJson('$path/history');
    expect(after.obj('current').str('reportingManagerId'), other);
    await api.post('$path/history', body: {'changeType': 'TRANSFER', 'effectiveDate': '2026-12-01', 'reason': '', 'changes': changedValues(after.obj('current'), {'reportingManagerId': ''})});
    await api.delete('$path/history/${(await api.getJson('$path/history')).list('items').first.str('id')}');
    await api.post('$path/portal', body: {'email': 'worker${Filler.unique()}@example.test', 'password': 'Worker@12345'});
    await api.delete('$path/portal');
  });

  live('full & final: draft, adjust, approve, pay; another cancelled', () async {
    final dropped = await add(fnfOp, {'employeeId': leaver, 'lastWorkingDay': '2026-12-04'});
    await act(fnfOp, 'Cancel settlement', await open(fnfOp, dropped.str('id')));
    final s = await add(fnfOp, {'employeeId': leaver, 'lastWorkingDay': '2026-12-04'});
    await act(fnfOp, 'Adjust', await open(fnfOp, s.str('id')), {'noticeDays': '15'});
    await act(fnfOp, 'Approve', await open(fnfOp, s.str('id')));
    await act(fnfOp, 'Mark paid', await open(fnfOp, s.str('id')));
    expect((await open(fnfOp, s.str('id'))).str('status'), 'PAID');
  });

  live('contract labour: daily and monthly sheets, wages', () async {
    const path = '/api/hr/contract-labour/attendance';
    Future<String> make(String key, Json given) async =>
        (await api.post('/api/masters/$key', body: (await filler.fill(FormCatalog.current.resources[key]!.sections, given: given, optional: false)).payload())).json.str('id');
    final contractor = await make('hr-contractors', {});
    await make('hr-contract-workers', {'contractorIds': [contractor], 'dailyWage': '600', 'dateOfJoining': '2026-01-01'});
    final day = await api.getJson(path, query: {'date': '2026-11-03'});
    final r = day.list('rows').firstWhere((r) => r.str('contractorId') == contractor);
    final line = {'contractorId': r.str('contractorId'), 'status': 'PRESENT', 'checkIn': '09:00', 'checkOut': '20:00', 'notes': ''};
    await api.put(path, body: {
      'date': '2026-11-03',
      'rows': [
        {'workerId': r.str('workerId'), ...line},
      ],
    });
    await api.put('$path/monthly', body: {
      'workerId': r.str('workerId'),
      'year': 2026,
      'month': 11,
      'rows': [
        {'date': '2026-11-04', ...line},
      ],
    });
    final month = await api.getJson('$path/monthly', query: {'workerId': r.str('workerId'), 'year': 2026, 'month': 11});
    expect(month.obj('worker').list('contractors'), isNotEmpty);

    final context = {'year': 2026, 'month': 11};
    await add(labourPayrollOp, {}, context);
    Future<Json> wages() async => open(labourPayrollOp, (await rows(labourPayrollOp, context)).firstWhere((x) => x.path('contractor.id') == contractor || x.str('contractorId') == contractor).str(labourPayrollOp.idField));
    await act(labourPayrollOp, 'Recalculate', await wages());
    final w = await wages();
    await act(labourPayrollOp, 'Deductions', w, {
      'rows': [
        {'workerId': w.list('slips').first.str('workerId'), 'amount': '100', 'note': 'Advance'},
      ],
    });
    expect((await wages()).list('slips').first.money('deduction'), '100.00');
    // Taking it off the list clears it.
    await act(labourPayrollOp, 'Deductions', await wages(), {'rows': <Json>[]});
    expect((await wages()).list('slips').first.money('deduction'), '0.00');
    await act(labourPayrollOp, 'Approve', await wages());
    await act(labourPayrollOp, 'Cancel wages', await wages());
  });

  live('team: role and member added, edited, copied, switched off, deleted', () async {
    final name = 'Clerk ${Filler.unique()}';
    await add(rolesOp, {'name': name, 'permissions': ['items.view', 'customers.view']});
    Future<Json> role(String n) async => (await rows(rolesOp)).firstWhere((r) => r.str('name') == n);
    await act(rolesOp, 'Edit', await role(name), {'description': 'Counter clerk'});
    expect((await role(name)).strings('permissions'), containsAll(['items.view', 'customers.view']));
    await act(rolesOp, 'Copy', await role(name));
    await act(rolesOp, 'Deactivate', await role('$name copy'));
    await act(rolesOp, 'Activate', await role('$name copy'));
    await act(rolesOp, 'Delete role', await role('$name copy'));

    final email = 'clerk${Filler.unique()}@example.test';
    await add(usersOp, {'email': email, 'roleId': (await role(name)).str('id')});
    Future<Json> user() async => (await rows(usersOp)).firstWhere((r) => r.str('email') == email);
    await act(usersOp, 'Edit', await user(), {'name': 'New Name'});
    await act(usersOp, 'Disable login', await user());
    await act(usersOp, 'Enable login', await user());

    final group = 'Approvers ${Filler.unique()}';
    await add(approvalGroupsOp, {'name': group, 'userIds': [(await user()).str('id')]});
    Future<Json> g() async => (await rows(approvalGroupsOp)).firstWhere((r) => r.str('name') == group);
    await act(approvalGroupsOp, 'Edit', await g(), {'description': 'Two of them'});
    await act(approvalGroupsOp, 'Delete group', await g());
  });

  live('financial years: open the next, close, reopen', () async {
    await add(financialYearsOp);
    Json last(List<Json> years) => years.firstWhere((y) => !y.boolean('isCurrent'));
    await act(financialYearsOp, 'Close year', last(await rows(financialYearsOp)));
    await act(financialYearsOp, 'Reopen year', last(await rows(financialYearsOp)));
  });
}
