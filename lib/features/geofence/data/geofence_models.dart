import '../../../core/utils/json.dart';
import '../domain/detector.dart';
import '../domain/geo.dart';

/// DTOs of `GET /api/hr/self/geofence` and `POST /api/hr/self/geofence/sync`
/// (ERP `src/lib/geofence/tracking.ts`).

class TrackingConfig {
  const TrackingConfig({required this.tracked, required this.heartbeatMinutes, required this.distanceFilterMeters, required this.rules});
  final bool tracked;
  final int heartbeatMinutes;
  final int distanceFilterMeters;
  final DetectorRules rules;

  static const fallback = TrackingConfig(tracked: false, heartbeatMinutes: 5, distanceFilterMeters: 20, rules: DetectorRules());

  factory TrackingConfig.fromJson(Json j) => TrackingConfig(
        tracked: j.boolean('tracked'),
        heartbeatMinutes: j.integer('heartbeatMinutes', 5).clamp(1, 60),
        distanceFilterMeters: j.integer('distanceFilterMeters', 20).clamp(5, 500),
        rules: DetectorRules(
          maxAccuracy: j.number('maxAccuracyMeters', 100).toDouble(),
          exitBuffer: j.number('exitBufferMeters', 25).toDouble(),
          confirmReadings: j.integer('confirmReadings', 2),
        ),
      );
}

class Schedule {
  const Schedule({required this.days, required this.start, required this.end});
  final List<int> days;
  final String start;
  final String end;

  static const _short = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  String get label {
    if (days.isEmpty) return 'Always';
    final d = [...days]..sort();
    final run = d.length > 2 && [for (var i = 1; i < d.length; i++) d[i] == d[i - 1] + 1].every((x) => x);
    final dayText = d.length == 7 ? 'Every day' : run ? '${_short[d.first]}–${_short[d.last]}' : d.map((x) => _short[x]).join(', ');
    return '$dayText · $start–$end';
  }

  static Schedule? fromJson(Json? j) {
    if (j == null) return null;
    return Schedule(days: [for (final v in (j['days'] as List? ?? const [])) (v as num).toInt()], start: j.str('start'), end: j.str('end'));
  }
}

class MyGeofence {
  const MyGeofence({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.isCircle,
    required this.restricted,
    required this.centre,
    required this.radius,
    required this.polygon,
    required this.address,
    required this.schedule,
    required this.serverState,
    required this.since,
    required this.serverDistance,
  });

  final String id;
  final String code;
  final String name;
  final String description;
  final bool isCircle;
  final bool restricted;
  final GeoPoint centre;
  final double radius;
  final List<GeoPoint> polygon;
  final String address;
  final Schedule? schedule;
  final Presence serverState;
  final DateTime? since;
  final double? serverDistance;

  double distanceFrom(GeoPoint p) => signedDistance(circle: isCircle, centre: centre, radius: radius, polygon: polygon, p: p);

  factory MyGeofence.fromJson(Json j) => MyGeofence(
        id: j.str('id'),
        code: j.str('code'),
        name: j.str('name'),
        description: j.str('description'),
        isCircle: j.str('type') == 'CIRCLE',
        restricted: j.str('purpose') == 'RESTRICTED',
        centre: GeoPoint(j.number('latitude').toDouble(), j.number('longitude').toDouble()),
        radius: j.number('radius').toDouble(),
        polygon: [for (final p in j.list('polygon')) GeoPoint(p.number('lat').toDouble(), p.number('lng').toDouble())],
        address: j.str('address'),
        schedule: Schedule.fromJson(j.objOrNull('schedule')),
        serverState: presenceFrom(j.str('state')),
        since: j.date('since'),
        serverDistance: j['distance'] == null ? null : j.number('distance').toDouble(),
      );
}

class GeofenceEventItem {
  const GeofenceEventItem({required this.id, required this.geofenceName, required this.entry, required this.at, required this.delayed, required this.initial, this.accuracy});
  final String id;
  final String geofenceName;
  final bool entry;
  final DateTime at;
  final bool delayed;
  final bool initial;
  final double? accuracy;

  factory GeofenceEventItem.fromJson(Json j) => GeofenceEventItem(
        id: j.str('id'),
        geofenceName: j.str('geofenceName'),
        entry: j.str('eventType') == 'ENTRY',
        at: (j.date('occurredAt') ?? DateTime.now()).toLocal(),
        delayed: j.boolean('delayed'),
        initial: j.boolean('initial'),
        accuracy: j['accuracy'] == null ? null : j.number('accuracy').toDouble(),
      );
}

class GeofenceOverview {
  const GeofenceOverview({required this.config, required this.geofences, required this.recentEvents, required this.lastSyncAt, required this.employeeName});
  final TrackingConfig config;
  final List<MyGeofence> geofences;
  final List<GeofenceEventItem> recentEvents;
  final DateTime? lastSyncAt;
  final String employeeName;

  factory GeofenceOverview.fromJson(Json j) => GeofenceOverview(
        config: TrackingConfig.fromJson(j.obj('config')),
        geofences: [for (final g in j.list('geofences')) MyGeofence.fromJson(g)],
        recentEvents: [for (final e in j.list('recentEvents')) GeofenceEventItem.fromJson(e)],
        lastSyncAt: j.date('lastSyncAt')?.toLocal(),
        employeeName: j.obj('employee').str('name'),
      );
}

/// One GPS reading waiting to be sent. Its id makes a re-sent reading count once.
class PendingReading {
  const PendingReading({required this.id, required this.lat, required this.lng, required this.accuracy, required this.speed, required this.heading, required this.recordedAt, required this.mocked});
  final String id;
  final double lat;
  final double lng;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final DateTime recordedAt;
  final bool mocked;

  Json toJson() => {
        'id': id,
        'lat': lat,
        'lng': lng,
        'accuracy': accuracy,
        'speed': speed,
        'heading': heading,
        'recordedAt': recordedAt.toUtc().toIso8601String(),
        if (mocked) 'mocked': true,
      };

  factory PendingReading.fromJson(Json j) => PendingReading(
        id: j.str('id'),
        lat: j.number('lat').toDouble(),
        lng: j.number('lng').toDouble(),
        accuracy: j['accuracy'] == null ? null : j.number('accuracy').toDouble(),
        speed: j['speed'] == null ? null : j.number('speed').toDouble(),
        heading: j['heading'] == null ? null : j.number('heading').toDouble(),
        recordedAt: j.date('recordedAt') ?? DateTime.now(),
        mocked: j.boolean('mocked'),
      );
}

class SyncEvent {
  const SyncEvent({required this.geofenceName, required this.entry, required this.notifyEmployee});
  final String geofenceName;
  final bool entry;
  final bool notifyEmployee;
}

class SyncResult {
  const SyncResult({required this.accepted, required this.rejected, required this.events, required this.presence, required this.config, required this.clockSkewMs});
  final int accepted;
  final int rejected;
  final List<SyncEvent> events;
  final Map<String, Presence> presence;
  final TrackingConfig config;
  final int clockSkewMs;

  factory SyncResult.fromJson(Json j) => SyncResult(
        accepted: j.integer('accepted'),
        rejected: j.list('rejected').length,
        events: [for (final e in j.list('events')) SyncEvent(geofenceName: e.str('geofenceName'), entry: e.str('eventType') == 'ENTRY', notifyEmployee: e.boolean('notifyEmployee', true))],
        presence: {for (final p in j.list('presence')) p.str('geofenceId'): presenceFrom(p.str('state'))},
        config: TrackingConfig.fromJson(j.obj('config')),
        clockSkewMs: j.integer('clockSkewMs'),
      );
}
