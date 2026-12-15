import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import 'geofence_models.dart';

/// `src/app/api/hr/self/geofence/**`: the employee's own geofences and the
/// location sync. The server only ever receives positions, never "entered".
class GeofenceRepository {
  GeofenceRepository(this._api);
  final ApiClient _api;

  Future<GeofenceOverview> overview() async => GeofenceOverview.fromJson(await _api.getJson('/api/hr/self/geofence'));

  Future<Paged<GeofenceEventItem>> events({int page = 1}) async =>
      Paged.fromJson(await _api.getJson('/api/hr/self/geofence/events', query: {'page': page, 'pageSize': 30}), GeofenceEventItem.fromJson);

  Future<SyncResult> sync({
    required List<PendingReading> readings,
    required String deviceId,
    required String appVersion,
    required String permission,
    required bool servicesEnabled,
    required bool trackingEnabled,
  }) async {
    final res = await _api.post('/api/hr/self/geofence/sync', body: {
      'deviceId': deviceId,
      'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
      'appVersion': appVersion,
      // The phone's clock now: the server corrects every reading time by the difference.
      'sentAt': DateTime.now().toUtc().toIso8601String(),
      'permission': permission,
      'servicesEnabled': servicesEnabled,
      'trackingEnabled': trackingEnabled,
      'samples': [for (final r in readings) r.toJson()],
    });
    return SyncResult.fromJson(res.json);
  }
}

final geofenceRepositoryProvider = Provider<GeofenceRepository>((ref) => GeofenceRepository(ref.watch(apiClientProvider)));

/// Readings not yet accepted by the server, kept in a file in the app's
/// private storage so they survive no signal, a crash or a restart, with
/// their original times. Oldest dropped past [maxReadings].
class ReadingQueue {
  ReadingQueue._(this._file, this._items);

  static const maxReadings = 3000;
  final File _file;
  final List<PendingReading> _items;

  static Future<ReadingQueue> open() async {
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}/geofence_queue.json');
    var items = <PendingReading>[];
    try {
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is List) items = [for (final r in raw) PendingReading.fromJson(asJson(r))];
      }
    } catch (e) {
      debugPrint('geofence queue unreadable, starting empty: $e');
    }
    return ReadingQueue._(file, items);
  }

  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;

  /// The oldest [n] readings, to send in one batch.
  List<PendingReading> peek(int n) => _items.take(n).toList();

  Future<void> add(PendingReading r) async {
    _items.add(r);
    if (_items.length > maxReadings) _items.removeRange(0, _items.length - maxReadings);
    await _save();
  }

  /// Drops readings the server has answered for (accepted, duplicate or refused).
  Future<void> remove(Iterable<String> ids) async {
    final gone = ids.toSet();
    _items.removeWhere((r) => gone.contains(r.id));
    await _save();
  }

  Future<void> clear() async {
    _items.clear();
    await _save();
  }

  Future<void> _save() async {
    try {
      await _file.writeAsString(jsonEncode([for (final r in _items) r.toJson()]), flush: true);
    } catch (e) {
      debugPrint('geofence queue not saved: $e');
    }
  }
}
