import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';

class ReportInfo {
  const ReportInfo({required this.key, required this.title, required this.module, required this.description, required this.filters});
  final String key;
  final String title;
  final String module;
  final String description;

  /// dateRange | party | item | status | warehouse | account
  final List<String> filters;

  factory ReportInfo.fromJson(Json j) => ReportInfo(key: j.str('key'), title: j.str('title'), module: j.str('module'), description: j.str('description'), filters: j.strings('filters'));
}

class ReportColumn {
  const ReportColumn(this.key, this.label, this.type, this.total);
  final String key;
  final String label;

  /// text | date | datetime | money | number | status | link
  final String type;
  final bool total;
  factory ReportColumn.fromJson(Json j) => ReportColumn(j.str('key'), j.str('label'), j.str('type', 'text'), j.boolean('total'));
}

class ReportResult {
  const ReportResult({required this.info, required this.columns, required this.rows, required this.totals, required this.summary, required this.total, required this.page, required this.pageSize});
  final ReportInfo info;
  final List<ReportColumn> columns;
  final List<Json> rows;
  final Json totals;
  final List<(String, String)> summary;
  final int total;
  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;

  factory ReportResult.fromJson(Json j) => ReportResult(
        info: ReportInfo.fromJson(j),
        columns: j.list('columns').map(ReportColumn.fromJson).toList(),
        rows: j.list('rows'),
        totals: j.obj('totals'),
        summary: j.list('summary').map((s) => (s.str('label'), s.str('value'))).toList(),
        total: j.integer('total'),
        page: j.integer('page', 1),
        pageSize: j.integer('pageSize', 50),
      );
}

/// `src/app/api/reports/**`: the report engine. Every figure, total and
/// running balance is computed on the server.
class ReportRepository {
  ReportRepository(this._api);
  final ApiClient _api;

  Future<List<ReportInfo>> catalog() async => (await _api.getJson('/api/reports')).list('reports').map(ReportInfo.fromJson).toList();

  Future<ReportResult> run(String key, Map<String, String> query, {int page = 1, int pageSize = 50}) async =>
      ReportResult.fromJson(await _api.getJson('/api/reports/$key', query: {...query, 'page': page, 'pageSize': pageSize}));
}

final reportRepositoryProvider = Provider<ReportRepository>((ref) => ReportRepository(ref.watch(apiClientProvider)));

final reportCatalogProvider = FutureProvider.autoDispose<List<ReportInfo>>((ref) => ref.watch(reportRepositoryProvider).catalog());
