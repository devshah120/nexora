import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import 'hr_models.dart';

/// Employee self-service: `src/app/api/hr/self/**`. Every call is scoped by
/// the server to the employee record linked to the signed-in login.
class HrSelfRepository {
  HrSelfRepository(this._api);
  final ApiClient _api;

  Future<SelfProfile> profile() async => SelfProfile.fromJson(await _api.getJson('/api/hr/self'));

  Future<MonthAttendance> attendance(int year, int month) async => MonthAttendance.fromJson(await _api.getJson('/api/hr/self/attendance', query: {'year': year, 'month': month}));

  /// Check-in or check-out, decided by the server from today's record.
  /// The phone's position goes with it, for HR.
  Future<(String action, String message)> punch({required double latitude, required double longitude, double? accuracy, bool mocked = false}) async {
    final res = await _api.post('/api/hr/self/punch', body: {
      'location': {'latitude': latitude, 'longitude': longitude, 'accuracy': accuracy, 'mocked': mocked},
    });
    return (res.json.str('action'), res.message ?? 'Done');
  }

  Future<Paged<LeaveRow>> leaves({int page = 1, String? status}) async =>
      Paged.fromJson(await _api.getJson('/api/hr/self/leaves', query: {'page': page, 'pageSize': 20, 'status': status}), LeaveRow.fromJson);

  Future<String?> applyLeave({required String leaveTypeId, required String fromDate, required String toDate, required bool halfDay, required String reason}) async {
    final res = await _api.post('/api/hr/self/leaves', body: {'leaveTypeId': leaveTypeId, 'fromDate': fromDate, 'toDate': toDate, 'halfDay': halfDay, 'reason': reason});
    return res.message;
  }

  Future<String?> withdrawLeave(String id) async => (await _api.delete('/api/hr/self/leaves/$id')).message;

  Future<List<PayslipRow>> payslips() async {
    final res = await _api.get('/api/hr/self/payslips');
    final data = res.data;
    final list = data is List ? data : asJson(data)['items'];
    if (list is! List) return const [];
    return list.whereType<Map<dynamic, dynamic>>().map((e) => PayslipRow.fromJson(e.cast<String, dynamic>())).toList();
  }

  Future<Uint8List> payslipPdf(String id) => _api.getBytes('/api/hr/self/payslips/$id/pdf');

  Future<Paged<ClaimRow>> claims({int page = 1, String? status}) async =>
      Paged.fromJson(await _api.getJson('/api/hr/self/claims', query: {'page': page, 'pageSize': 20, 'status': status}), ClaimRow.fromJson);

  Future<String?> withdrawClaim(String id) async => (await _api.delete('/api/hr/self/claims/$id')).message;

  Future<String?> withdrawAdvance(String id) async => (await _api.delete('/api/hr/self/loans/$id')).message;

  static String claimBillPath(String id) => '/api/hr/self/claims/$id/attachment';

  Future<Uint8List> claimBill(String id) => _api.getBytes(claimBillPath(id));

  Future<void> attachClaimBill(String id, {required List<int> bytes, required String filename}) => _api.upload(claimBillPath(id), bytes: bytes, filename: filename);

  /// Returns the new claim's id, for attaching its bill.
  Future<(String id, String? message)> createClaim({required String claimDate, required String category, required String amount, required String description, String billReference = ''}) async {
    final res = await _api.post('/api/hr/self/claims', body: {'claimDate': claimDate, 'category': category, 'amount': amount, 'description': description, 'billReference': billReference});
    return (res.json.str('id'), res.message);
  }

  Future<Paged<LoanRow>> loans({int page = 1}) async =>
      Paged.fromJson(await _api.getJson('/api/hr/self/loans', query: {'page': page, 'pageSize': 20}), LoanRow.fromJson);

  Future<String?> requestAdvance({required String loanType, required String amount, required String emiAmount, required String reason}) async {
    final res = await _api.post('/api/hr/self/loans', body: {'loanType': loanType, 'amount': amount, 'emiAmount': emiAmount, 'reason': reason});
    return res.message;
  }

  Future<Paged<LeaveRow>> teamLeaves({int page = 1, String? status}) async =>
      Paged.fromJson(await _api.getJson('/api/hr/self/team/leaves', query: {'page': page, 'pageSize': 20, 'status': status}), LeaveRow.fromJson);

  /// Manager decision on a direct report's leave. May return 202 (held by an approval scheme).
  Future<ApiResponse> decideTeamLeave(String id, String action, String note) => _api.post('/api/hr/self/team/leaves/$id', body: {'action': action, 'note': note});
}

final hrSelfRepositoryProvider = Provider<HrSelfRepository>((ref) => HrSelfRepository(ref.watch(apiClientProvider)));

final selfProfileProvider = FutureProvider.autoDispose<SelfProfile>((ref) => ref.watch(hrSelfRepositoryProvider).profile());

final selfAttendanceProvider = FutureProvider.autoDispose.family<MonthAttendance, (int, int)>((ref, ym) => ref.watch(hrSelfRepositoryProvider).attendance(ym.$1, ym.$2));

/// Self-service permission keys (portal rights: `hr-self` and `hr-self-*`).
abstract final class SelfPerms {
  static const overview = 'hr-self.view';
  static const attendance = 'hr-self-attendance.view';
  static const leave = 'hr-self-leave.view';
  static const payslips = 'hr-self-payslips.view';
  static const claims = 'hr-self-claims.view';
  static const advances = 'hr-self-advances.view';
  static const team = 'hr-self-team.view';
  static const geofence = 'hr-self-geofence.view';
  static const any = [overview, attendance, leave, payslips, claims, advances, team, geofence];
}
