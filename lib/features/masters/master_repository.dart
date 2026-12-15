import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/paged.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../shared/catalog.dart';

/// `src/app/api/masters/[resource]/**`: the generic resource framework.
/// Soft-deleted records are excluded by the server; tenant scoping is by the
/// signed token, never by anything the app sends.
class MasterRepository {
  MasterRepository(this._api);
  final ApiClient _api;

  Future<Paged<Json>> list(String resource, {int page = 1, String? query, String? status, int pageSize = 20, String? sortBy, String? sortDir}) async {
    final j = await _api.getJson('/api/masters/$resource', query: {'page': page, 'pageSize': pageSize, 'query': query, 'status': status, 'sortBy': sortBy, 'sortDir': sortDir});
    return Paged.fromJson(j, (x) => x);
  }

  Future<Json> get(String resource, String id) => _api.getJson('/api/masters/$resource/$id');

  // Any of these may come back held (202): an approval scheme on the master
  // stores the change until it is approved.
  Future<ApiResponse> create(String resource, Json values) => _api.post('/api/masters/$resource', body: values);
  Future<ApiResponse> update(String resource, String id, Json values) => _api.patch('/api/masters/$resource/$id', body: values);
  Future<ApiResponse> delete(String resource, String id) => _api.delete('/api/masters/$resource/$id');
}

final masterRepositoryProvider = Provider<MasterRepository>((ref) => MasterRepository(ref.watch(apiClientProvider)));

final masterRecordProvider = FutureProvider.autoDispose.family<Json, (String, String)>((ref, k) => ref.watch(masterRepositoryProvider).get(k.$1, k.$2));

/// Title / code / subtitle for any master record, using the catalog hints
/// first and common field names as the fallback.
class MasterLabels {
  static String title(Json r, [MasterType? t]) {
    final keys = [t?.titleField ?? 'name', 'name', 'title', 'accountName', 'deviceName', 'planName', 'couponCode', 'label'];
    for (final k in keys) {
      final v = r.str(k);
      if (v.isNotEmpty) return v;
    }
    return code(r, t).isNotEmpty ? code(r, t) : 'Untitled';
  }

  static String code(Json r, [MasterType? t]) {
    if (t?.codeField != null && r.str(t!.codeField!).isNotEmpty) return r.str(t.codeField!);
    for (final e in r.entries) {
      if ((e.key.endsWith('Code') || e.key == 'code') && e.value is String && (e.value as String).isNotEmpty) return e.value as String;
    }
    return '';
  }

  static String subtitle(Json r, [MasterType? t]) {
    final parts = <String>[];
    for (final f in t?.subtitleFields ?? const ['phone', 'email', 'city']) {
      final v = r.path(f);
      if (v == null) continue;
      final s = v is List ? v.join(', ') : v.toString();
      if (s.isNotEmpty) parts.add(f.toLowerCase().contains('date') && s.length >= 10 ? s.substring(0, 10) : s);
    }
    return parts.join(' · ');
  }
}
