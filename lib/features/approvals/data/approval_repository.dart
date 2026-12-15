import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged.dart';
import '../../../core/providers.dart';
import 'approval_models.dart';

/// `src/app/api/approvals/**`. The server enforces every rule: who may act
/// on which stage, no approving your own request, amount thresholds,
/// fingerprint restarts and concurrent-decision conflicts. This class only
/// carries the user's intent there.
class ApprovalRepository {
  ApprovalRepository(this._api);
  final ApiClient _api;

  Future<Paged<ApprovalRequest>> queue({required ApprovalScope scope, String status = '', String? query, int page = 1, int pageSize = 20}) async {
    final j = await _api.getJson('/api/approvals/queue', query: {'scope': scope.key, 'status': status, 'query': query, 'page': page, 'pageSize': pageSize});
    return Paged.fromJson(j, ApprovalRequest.fromJson);
  }

  Future<ApprovalCounts> counts() async => ApprovalCounts.fromJson(await _api.getJson('/api/approvals/counts'));

  Future<ApprovalDetail> detail(String id) async => ApprovalDetail.fromJson(await _api.getJson('/api/approvals/$id'));

  /// action: approve | reject | send-back. Reject and send-back need a note (≥ 3 chars).
  Future<String?> decide(String id, String action, String note) async {
    final res = await _api.post('/api/approvals/$id/decide', body: {'action': action, 'note': note});
    return res.message;
  }

  Future<void> comment(String id, String text) => _api.post('/api/approvals/$id/comments', body: {'text': text});

  Future<String?> resubmit(String id, String note) async => (await _api.post('/api/approvals/$id/resubmit', body: {'note': note})).message;

  Future<String?> withdraw(String id, String note) async => (await _api.post('/api/approvals/$id/withdraw', body: {'note': note})).message;
}

final approvalRepositoryProvider = Provider<ApprovalRepository>((ref) => ApprovalRepository(ref.watch(apiClientProvider)));

final approvalCountsProvider = FutureProvider.autoDispose<ApprovalCounts>((ref) => ref.watch(approvalRepositoryProvider).counts());

final approvalDetailProvider = FutureProvider.autoDispose.family<ApprovalDetail, String>((ref, id) => ref.watch(approvalRepositoryProvider).detail(id));
