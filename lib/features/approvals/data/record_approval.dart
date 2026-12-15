import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import 'approval_models.dart';
import 'approval_repository.dart';

/// Finds the approval request for a record (document key + record number),
/// looking through the queues this user may see: waiting for them, raised by
/// them, decided by them, and (with approvals.view) every request. Returns
/// null when the record has no approval the user is part of.
final recordApprovalProvider = FutureProvider.autoDispose.family<ApprovalRequest?, (String document, String recordNumber, String recordId)>((ref, k) async {
  final repo = ref.watch(approvalRepositoryProvider);
  final access = ref.watch(accessProvider);
  final scopes = [ApprovalScope.mine, ApprovalScope.raised, ApprovalScope.history, if (access.can('approvals.view')) ApprovalScope.all];
  for (final scope in scopes) {
    try {
      final page = await repo.queue(scope: scope, query: k.$2, pageSize: 10);
      for (final r in page.items) {
        if (r.document == k.$1 && (r.recordId == k.$3 || r.recordNumber == k.$2)) return r;
      }
    } catch (_) {
      // A scope the user can't read is simply skipped.
    }
  }
  return null;
});
