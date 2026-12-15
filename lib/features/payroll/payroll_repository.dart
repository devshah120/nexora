import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/paged.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';

/// Payroll rights (`/api/hr/payroll` accepts any of them: Generate / Approve /
/// Disburse / Rollback each have their own sub-menu permission).
abstract final class PayrollPerms {
  static const any = ['hr-payroll.view', 'hr-payroll-approve.view', 'hr-payroll-disburse.view', 'hr-payroll-rollback.view'];
}

/// `runRow()` in src/lib/hr/payroll.ts.
class PayrollRun {
  const PayrollRun(this.j);
  final Json j;
  String get id => j.str('id');
  String get number => j.str('runNumber');
  String get period => j.str('period');
  int get month => j.integer('month');
  int get year => j.integer('year');
  String get status => j.str('status');
  int get employees => j.integer('employeeCount');
  String get gross => j.money('totalGross');
  String get reimbursements => j.money('totalReimbursements');
  String get deductions => j.money('totalDeductions');
  String get net => j.money('totalNet');
  String get employerContribution => j.money('totalEmployerContribution');
  DateTime? get approvedAt => j.date('approvedAt');
  DateTime? get paidAt => j.date('paidAt');
  String get paymentReference => j.str('paymentReference');
  int get unmarkedDaysPaid => j.integer('unmarkedDaysPaid');
  String get cancelReason => j.str('cancelReason');
  String get notes => j.str('notes');
}

/// `slipRow()`: one employee's payslip inside a run.
class RunPayslip {
  const RunPayslip(this.j);
  final Json j;
  String get id => j.str('id');
  Json get employee => j.obj('employee');
  String get name => employee.str('name', '—');
  String get code => employee.str('code');
  String get department => employee.str('department');
  String get designation => employee.str('designation');
  num get payableDays => j.number('payableDays');
  num get daysInMonth => j.number('daysInMonth');
  num get lopDays => j.number('lopDays');
  List<Json> get earnings => j.list('earnings');
  List<Json> get deductions => j.list('deductions');
  List<Json> get employerContributions => j.list('employerContributions');
  String get gross => j.money('grossEarnings');
  String get reimbursements => j.money('reimbursements');
  String get totalDeductions => j.money('totalDeductions');
  String get net => j.money('netPay');
  String get netInWords => j.str('netPayInWords');
  String get status => j.str('status');
}

class RunDetail {
  const RunDetail({required this.run, required this.payslips, required this.onHold});
  final PayrollRun run;
  final List<RunPayslip> payslips;
  final List<Json> onHold;
}

/// `src/app/api/hr/payroll/**`: payroll is computed, approved and posted on
/// the server; the app shows runs and payslips exactly as stored.
class PayrollRepository {
  PayrollRepository(this._api);
  final ApiClient _api;

  Future<Paged<PayrollRun>> runs({int page = 1, String? status}) async {
    final j = await _api.getJson('/api/hr/payroll', query: {'page': page, 'pageSize': 20, 'status': status});
    // listRuns returns { items, total } without page fields.
    return Paged.fromJson({...j, 'page': page, 'pageSize': 20}, PayrollRun.new);
  }

  Future<RunDetail> run(String id) async {
    final j = await _api.getJson('/api/hr/payroll/$id');
    return RunDetail(run: PayrollRun(j.obj('run')), payslips: j.list('payslips').map(RunPayslip.new).toList(), onHold: j.list('onHold'));
  }

  /// Every payslip of the run in one PDF (server-rendered).
  Future<Uint8List> runPdf(String id) => _api.getBytes('/api/hr/payroll/$id/pdf');

  Future<Uint8List> payslipPdf(String id) => _api.getBytes('/api/hr/payslips/$id/pdf');
}

final payrollRepositoryProvider = Provider<PayrollRepository>((ref) => PayrollRepository(ref.watch(apiClientProvider)));

final payrollRunProvider = FutureProvider.autoDispose.family<RunDetail, String>((ref, id) => ref.watch(payrollRepositoryProvider).run(id));
