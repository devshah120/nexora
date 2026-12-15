import '../utils/json.dart';

/// The backend's list envelope: `{ items, total, page, pageSize }` (masters,
/// documents, payments, approvals, HR lists all share it).
class Paged<T> {
  const Paged({required this.items, required this.total, required this.page, required this.pageSize});

  final List<T> items;
  final int total;
  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;

  factory Paged.fromJson(Json j, T Function(Json) map) {
    final items = j.list('items').map(map).toList();
    return Paged(
      items: items,
      total: j.integer('total', items.length),
      page: j.integer('page', 1),
      pageSize: j.integer('pageSize', items.isEmpty ? 15 : items.length),
    );
  }
}
