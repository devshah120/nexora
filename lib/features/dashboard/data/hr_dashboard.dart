import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/utils/json.dart';

/// `GET /api/hr/dashboard` (`hrDashboard()` in src/lib/hr/insights.ts):
/// headcount, today's attendance, pending HR work and the latest payroll.
class HrDashboardData {
  const HrDashboardData(this.j);
  final Json j;

  int get headcount => j.integer('headcount');
  int? get maxEmployees => j['maxEmployees'] == null ? null : j.integer('maxEmployees');
  int get joiners => j.integer('joinersThisMonth');
  int get exits => j.integer('exitsThisMonth');

  Json get _att => j.obj('attendanceToday');
  int get marked => _att.integer('marked');
  int get present => _att.integer('present');
  int get halfDay => _att.integer('halfDay');
  int get absent => _att.integer('absent');
  int get onLeave => _att.integer('onLeave');
  int get unmarked => _att.integer('unmarked');

  int get pendingLeaveCount => j.obj('pendingLeaves').integer('count');
  List<Json> get pendingLeaves => j.obj('pendingLeaves').list('items');
  List<String> get onLeaveToday => j.strings('onLeaveToday');
  int get pendingClaimCount => j.obj('pendingClaims').integer('count');
  String get pendingClaimAmount => j.obj('pendingClaims').money('amount');
  int get pendingCorrections => j.integer('pendingCorrections');

  Json? get latestPayroll => j.objOrNull('latestPayroll');
  List<Json> get payrollTrend => j.list('payrollTrend');
  List<Json> get departments => j.list('departments');
  List<Json> get celebrations => j.list('celebrations');
  List<Json> get holidays => j.list('holidays');
  List<Json> get announcements => j.list('announcements');
}

final hrDashboardProvider = FutureProvider.autoDispose<HrDashboardData>((ref) async => HrDashboardData(await ref.watch(apiClientProvider).getJson('/api/hr/dashboard')));
