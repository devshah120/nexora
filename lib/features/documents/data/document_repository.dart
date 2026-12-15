import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged.dart';
import '../../../core/providers.dart';
import '../../../shared/catalog.dart';
import 'document_models.dart';

/// `src/app/api/documents/[docType]/**`: the generic document engine. The
/// server computes every total and tax split, enforces the workflow, posts
/// stock and ledger entries, and gates approvals. The app sends inputs only.
class DocumentRepository {
  DocumentRepository(this._api);
  final ApiClient _api;

  Future<Paged<DocumentRecord>> list(DocType t, {int page = 1, String? query, String? status, Map<String, String> extra = const {}, int pageSize = 20}) async {
    final j = await _api.getJson('/api/documents/${t.key}', query: {...extra, 'page': page, 'pageSize': pageSize, 'query': query, 'status': status});
    return Paged.fromJson(j, (x) => DocumentRecord(x, partyField: t.partyField));
  }

  Future<DocumentRecord> get(DocType t, String id) async => DocumentRecord(await _api.getJson('/api/documents/${t.key}/$id'), partyField: t.partyField);

  /// Workflow move. Returns the server's message (which says when an
  /// approval scheme now holds the document instead).
  Future<String?> transition(DocType t, String id, String toStatus, {String? reason}) async {
    final res = await _api.post('/api/documents/${t.key}/$id/transition', body: {'toStatus': toStatus, if (reason != null && reason.isNotEmpty) 'reason': reason});
    return res.message;
  }

  /// Creates a draft. `lines` carry item, quantity and rate only; the server
  /// prices tax and totals.
  Future<DocumentRecord> create(DocType t, Map<String, dynamic> body) async {
    final res = await _api.post('/api/documents/${t.key}', body: body);
    return DocumentRecord(res.json, partyField: t.partyField);
  }

  /// Edits a document the workflow still lets be edited; the server prices it
  /// again and restarts an approval that was under way.
  Future<DocumentRecord> update(DocType t, String id, Map<String, dynamic> body) async {
    final res = await _api.patch('/api/documents/${t.key}/$id', body: body);
    return DocumentRecord(res.json, partyField: t.partyField);
  }

  Future<void> deleteDraft(DocType t, String id) => _api.delete('/api/documents/${t.key}/$id');

  /// Converts into a child document (e.g. order → invoice); `extra` carries
  /// target-specific fields such as `warehouseId` for a delivery. Returns the
  /// new document's id.
  Future<(String id, String? message)> convert(DocType t, String id, String toType, {Map<String, dynamic> extra = const {}}) async {
    final res = await _api.post('/api/documents/${t.key}/$id/convert', body: {'toType': toType, 'extra': extra});
    return (res.json['id']?.toString() ?? '', res.message);
  }
}

final documentRepositoryProvider = Provider<DocumentRepository>((ref) => DocumentRepository(ref.watch(apiClientProvider)));

final documentProvider = FutureProvider.autoDispose.family<DocumentRecord, (DocType, String)>((ref, k) => ref.watch(documentRepositoryProvider).get(k.$1, k.$2));
