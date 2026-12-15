import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';

class AppNotification {
  const AppNotification({required this.id, required this.kind, required this.title, required this.body, required this.href, required this.read, required this.at});
  final String id;

  /// APPROVAL_PENDING | APPROVAL_DECIDED | APPROVAL_COMMENT (Notification.kind).
  final String kind;
  final String title;
  final String body;
  final String href;
  final bool read;
  final DateTime? at;

  String get category => kind.startsWith('APPROVAL') ? 'Approvals' : 'System';

  factory AppNotification.fromJson(Json j) => AppNotification(
        id: j.str('id'),
        kind: j.str('kind'),
        title: j.str('title'),
        body: j.str('body'),
        href: j.str('href'),
        read: j.boolean('read'),
        at: j.date('at'),
      );

  AppNotification markRead() => AppNotification(id: id, kind: kind, title: title, body: body, href: href, read: true, at: at);
}

class NotificationFeed {
  const NotificationFeed({required this.unread, required this.items});
  final int unread;
  final List<AppNotification> items;
}

/// `GET/POST /api/notifications`: the signed-in user's in-app notices.
class NotificationRepository {
  NotificationRepository(this._api);
  final ApiClient _api;

  /// The backend returns the newest notices (max 50) plus the unread count.
  Future<NotificationFeed> feed({bool unreadOnly = false, int limit = 50}) async {
    final j = await _api.getJson('/api/notifications', query: {'limit': limit, if (unreadOnly) 'unread': 'true'});
    return NotificationFeed(unread: j.integer('unread'), items: j.list('items').map(AppNotification.fromJson).toList());
  }

  Future<void> markRead(List<String> ids) => _api.post('/api/notifications', body: {'ids': ids});
  Future<void> markAllRead() => _api.post('/api/notifications', body: {'ids': 'all'});
}

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) => NotificationRepository(ref.watch(apiClientProvider)));

/// Cheap unread badge: one notice + the count.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((ref) async {
  final feed = await ref.watch(notificationRepositoryProvider).feed(limit: 1);
  return feed.unread;
});
