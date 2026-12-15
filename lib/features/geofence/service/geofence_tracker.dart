import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../data/geofence_models.dart';
import '../data/geofence_repository.dart';
import '../domain/detector.dart';
import '../domain/geo.dart';

/// Location tracking for the employee's assigned geofences.
///
/// How it runs:
/// - Readings come from the OS location stream with a distance filter, so a
///   phone that doesn't move costs nearly nothing. On Android the stream runs
///   in a foreground service with a visible notification, so it keeps going
///   while the app is in the background or minimised. On iOS it uses
///   background location updates (needs the "location" background mode).
/// - A heartbeat every few minutes (set by the server) takes one reading and
///   checks in, so the server can tell "not moving" from "phone gone quiet".
/// - Every reading is queued on disk first and sent in batches; with no
///   signal the queue simply grows and is sent, with the original times, when
///   the network is back. Reading ids make a re-sent batch count once.
/// - The phone works out its own status with the server's rules only to show
///   it and to send readings at once when a change looks likely. The entries
///   and exits on record are the server's.
///
/// What it can't do: once the app is swiped away or force-stopped, or the
/// phone restarts, the OS stops the stream; tracking resumes the next time
/// the app is opened, and meanwhile the server flags the phone as quiet.
enum TrackerPhase { idle, starting, running, notAssigned, needsPermission, servicesOff, error }

class TrackerState {
  const TrackerState({
    this.phase = TrackerPhase.idle,
    this.permission = LocationPermission.unableToDetermine,
    this.servicesEnabled = true,
    this.overview,
    this.position,
    this.local = const {},
    this.lastSyncAt,
    this.lastSyncError,
    this.pending = 0,
    this.syncing = false,
    this.message,
    this.eventSeq = 0,
    this.lastEvents = const [],
  });

  final TrackerPhase phase;
  final LocationPermission permission;
  final bool servicesEnabled;
  final GeofenceOverview? overview;
  final Position? position;

  /// The phone's own reading of each geofence (id → status).
  final Map<String, LocalPresence> local;
  final DateTime? lastSyncAt;
  final String? lastSyncError;
  final int pending;
  final bool syncing;
  final String? message;

  /// Bumped when a sync brings new server events, for the screen to announce.
  final int eventSeq;
  final List<SyncEvent> lastEvents;

  bool get running => phase == TrackerPhase.running;
  bool get backgroundAllowed => permission == LocationPermission.always;

  TrackerState copyWith({
    TrackerPhase? phase,
    LocationPermission? permission,
    bool? servicesEnabled,
    GeofenceOverview? overview,
    Position? position,
    Map<String, LocalPresence>? local,
    DateTime? lastSyncAt,
    String? lastSyncError,
    bool clearSyncError = false,
    int? pending,
    bool? syncing,
    String? message,
    bool clearMessage = false,
    int? eventSeq,
    List<SyncEvent>? lastEvents,
  }) =>
      TrackerState(
        phase: phase ?? this.phase,
        permission: permission ?? this.permission,
        servicesEnabled: servicesEnabled ?? this.servicesEnabled,
        overview: overview ?? this.overview,
        position: position ?? this.position,
        local: local ?? this.local,
        lastSyncAt: lastSyncAt ?? this.lastSyncAt,
        lastSyncError: clearSyncError ? null : (lastSyncError ?? this.lastSyncError),
        pending: pending ?? this.pending,
        syncing: syncing ?? this.syncing,
        message: clearMessage ? null : (message ?? this.message),
        eventSeq: eventSeq ?? this.eventSeq,
        lastEvents: lastEvents ?? this.lastEvents,
      );
}

String permissionCode(LocationPermission p) => switch (p) {
      LocationPermission.always => 'ALWAYS',
      LocationPermission.whileInUse => 'WHILE_IN_USE',
      LocationPermission.denied => 'DENIED',
      LocationPermission.deniedForever => 'DENIED_FOREVER',
      _ => 'UNKNOWN',
    };

class GeofenceTracker extends Notifier<TrackerState> {
  static const _deviceKey = 'geofence_device_id';
  static const _batch = 500;

  StreamSubscription<Position>? _positions;
  StreamSubscription<ServiceStatus>? _serviceStatus;
  Timer? _heartbeat;
  Timer? _flushTimer;
  ReadingQueue? _queue;
  String? _deviceId;
  DateTime? _lastReadingAt;
  DateTime? _lastFlushAt;
  int _failures = 0;
  int? _streamDistance;

  @override
  TrackerState build() {
    ref.onDispose(_teardown);
    return const TrackerState();
  }

  GeofenceRepository get _repo => ref.read(geofenceRepositoryProvider);

  /// App start / back to foreground: carry on if the employee already allowed location. Never prompts.
  Future<void> resume() async {
    if (state.running || state.phase == TrackerPhase.starting) return;
    final perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) await start();
  }

  /// Asks for location (and, if [background], "Allow all the time"; and the
  /// notification the Android service shows). Call only after showing why.
  Future<LocationPermission> requestPermissions({bool background = false}) async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (background && perm == LocationPermission.whileInUse) {
      // Android 11+ / iOS show this as a separate step (Settings on Android 11+).
      await ph.Permission.locationAlways.request();
      perm = await Geolocator.checkPermission();
    }
    if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
      await ph.Permission.notification.request();
    }
    state = state.copyWith(permission: perm);
    return perm;
  }

  Future<void> openSettings({bool location = false}) async {
    if (location) {
      await Geolocator.openLocationSettings();
    } else {
      await ph.openAppSettings();
    }
  }

  Future<void> start() async {
    state = state.copyWith(phase: TrackerPhase.starting, clearMessage: true);
    _queue ??= await ReadingQueue.open();
    _deviceId ??= await _loadDeviceId();
    final services = await Geolocator.isLocationServiceEnabled();
    final perm = await Geolocator.checkPermission();
    state = state.copyWith(servicesEnabled: services, permission: perm, pending: _queue!.length);
    _watchServiceStatus();

    GeofenceOverview? overview = state.overview;
    try {
      overview = await _repo.overview();
    } catch (e) {
      // Offline at start: carry on with what we had; readings queue up.
      if (overview == null) {
        state = state.copyWith(phase: TrackerPhase.error, message: e is ApiException ? e.displayMessage : 'Could not reach the server. Pull down to try again.');
        return;
      }
    }
    state = state.copyWith(overview: overview, local: _seedLocal(overview));
    if (!overview.config.tracked) {
      await _stopStream();
      state = state.copyWith(phase: TrackerPhase.notAssigned);
      if (!_queue!.isEmpty) unawaited(flush());
      return;
    }
    if (perm != LocationPermission.whileInUse && perm != LocationPermission.always) {
      state = state.copyWith(phase: TrackerPhase.needsPermission);
      unawaited(flush(statusOnly: true));
      return;
    }
    if (!services) {
      state = state.copyWith(phase: TrackerPhase.servicesOff);
      unawaited(flush(statusOnly: true));
      return;
    }
    await _startStream(overview.config);
    _scheduleTimers(overview.config);
    state = state.copyWith(phase: TrackerPhase.running);
    // A first fix straight away rather than waiting for movement.
    unawaited(_takeOne());
  }

  /// Stops tracking. With [report] the server is told it was switched off on purpose.
  Future<void> stop({bool report = true}) async {
    await _stopStream();
    _heartbeat?.cancel();
    _flushTimer?.cancel();
    if (report) {
      try {
        await flush(trackingEnabled: false, statusOnly: _queue?.isEmpty ?? true);
      } catch (_) {}
    }
    state = state.copyWith(phase: TrackerPhase.idle, message: 'Tracking stopped');
  }

  /// Signing out: tell the server, stop, and drop readings that belong to this login.
  Future<void> signOut() async {
    try {
      await stop(report: true);
    } catch (_) {}
    await _queue?.clear();
    state = const TrackerState();
  }

  Future<void> refreshOverview() async {
    try {
      final o = await _repo.overview();
      state = state.copyWith(overview: o, local: _mergeLocal(o));
      if (o.config.tracked && !state.running && state.phase != TrackerPhase.starting) await resume();
      if (!o.config.tracked && state.running) {
        await _stopStream();
        state = state.copyWith(phase: TrackerPhase.notAssigned);
      }
    } catch (e) {
      state = state.copyWith(message: e is ApiException ? e.displayMessage : 'Could not refresh');
    }
  }

  /* ---------------------------------------------------------------- */

  Future<String> _loadDeviceId() async {
    final store = ref.read(secureStoreProvider);
    final existing = await store.read(_deviceKey);
    if (existing != null && existing.length >= 8) return existing;
    final id = _randomId(16);
    await store.write(_deviceKey, id);
    return id;
  }

  static final _rng = math.Random.secure();
  static String _randomId(int bytes) => List.generate(bytes, (_) => _rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  Map<String, LocalPresence> _seedLocal(GeofenceOverview o) => {for (final g in o.geofences) g.id: state.local[g.id] ?? LocalPresence(state: g.serverState, distance: g.serverDistance)};

  Map<String, LocalPresence> _mergeLocal(GeofenceOverview o) => {for (final g in o.geofences) g.id: LocalPresence(state: g.serverState, distance: state.local[g.id]?.distance ?? g.serverDistance)};

  void _watchServiceStatus() {
    _serviceStatus ??= Geolocator.getServiceStatusStream().listen((s) async {
      final on = s == ServiceStatus.enabled;
      state = state.copyWith(servicesEnabled: on);
      if (!on) {
        await _stopStream();
        state = state.copyWith(phase: TrackerPhase.servicesOff);
        unawaited(flush(statusOnly: true));
      } else if (state.phase == TrackerPhase.servicesOff) {
        await start();
      }
    }, onError: (_) {});
  }

  LocationSettings _settings(TrackingConfig cfg) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: cfg.distanceFilterMeters,
        intervalDuration: const Duration(seconds: 20),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Work location is on',
          notificationText: 'NEXORA records when you arrive at and leave your assigned work sites.',
          notificationChannelName: 'Work location',
          setOngoing: true,
          enableWakeLock: false,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.best,
        activityType: ActivityType.other,
        distanceFilter: cfg.distanceFilterMeters,
        pauseLocationUpdatesAutomatically: true,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: cfg.distanceFilterMeters);
  }

  Future<void> _startStream(TrackingConfig cfg) async {
    if (_positions != null && _streamDistance == cfg.distanceFilterMeters) return;
    await _stopStream();
    _streamDistance = cfg.distanceFilterMeters;
    _positions = Geolocator.getPositionStream(locationSettings: _settings(cfg)).listen(
      (p) => unawaited(_onReading(p)),
      onError: (Object e) async {
        debugPrint('location stream: $e');
        final perm = await Geolocator.checkPermission();
        final services = await Geolocator.isLocationServiceEnabled();
        await _stopStream();
        state = state.copyWith(
          permission: perm,
          servicesEnabled: services,
          phase: !services ? TrackerPhase.servicesOff : (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) ? TrackerPhase.needsPermission : TrackerPhase.error,
          message: 'Location stopped: $e',
        );
        unawaited(flush(statusOnly: true));
      },
    );
  }

  Future<void> _stopStream() async {
    await _positions?.cancel();
    _positions = null;
    _streamDistance = null;
  }

  void _scheduleTimers(TrackingConfig cfg) {
    _heartbeat?.cancel();
    _flushTimer?.cancel();
    _heartbeat = Timer.periodic(Duration(minutes: cfg.heartbeatMinutes), (_) async {
      final quiet = _lastReadingAt == null || DateTime.now().difference(_lastReadingAt!) >= Duration(minutes: cfg.heartbeatMinutes);
      if (quiet) await _takeOne();
      await flush();
    });
    // Batches go out at least once a minute while readings are waiting (with backoff after failures).
    _flushTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (_queue == null || _queue!.isEmpty) return;
      final wait = Duration(seconds: math.min(900, 60 * (1 << math.min(_failures, 4))));
      if (_lastFlushAt == null || DateTime.now().difference(_lastFlushAt!) >= wait) unawaited(flush());
    });
  }

  Future<void> _takeOne() async {
    try {
      final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 25)));
      await _onReading(p);
    } catch (e) {
      debugPrint('one-off location failed: $e');
    }
  }

  Future<void> _onReading(Position p) async {
    _lastReadingAt = DateTime.now();
    final o = state.overview;
    final reading = PendingReading(
      id: '${p.timestamp.millisecondsSinceEpoch.toRadixString(36)}-${_randomId(6)}',
      lat: p.latitude,
      lng: p.longitude,
      accuracy: p.accuracy.isFinite ? p.accuracy : null,
      speed: p.speed.isFinite && p.speed >= 0 ? p.speed : null,
      heading: p.heading.isFinite && p.heading >= 0 ? p.heading : null,
      recordedAt: p.timestamp,
      mocked: p.isMocked,
    );
    await _queue?.add(reading);

    var urgent = false;
    final local = Map<String, LocalPresence>.of(state.local);
    if (o != null) {
      final here = GeoPoint(p.latitude, p.longitude);
      for (final g in o.geofences) {
        final before = local[g.id] ?? const LocalPresence();
        final after = stepPresence(before, distance: g.distanceFrom(here), accuracy: reading.accuracy, rules: o.config.rules);
        if (after.changing || after.state != before.state) urgent = true;
        local[g.id] = after;
      }
    }
    state = state.copyWith(position: p, local: local, pending: _queue?.length ?? 0);
    // Send now when something is changing, or the batch is big; otherwise the minute timer does it.
    if (urgent || (_queue?.length ?? 0) >= 25) unawaited(flush());
  }

  /// Sends queued readings (or, with [statusOnly], just the phone's status).
  Future<void> flush({bool trackingEnabled = true, bool statusOnly = false}) async {
    final q = _queue ??= await ReadingQueue.open();
    if (state.syncing) return;
    if (q.isEmpty && !statusOnly) return;
    _deviceId ??= await _loadDeviceId();
    state = state.copyWith(syncing: true);
    _lastFlushAt = DateTime.now();
    try {
      final batch = statusOnly && q.isEmpty ? <PendingReading>[] : q.peek(_batch);
      final perm = await Geolocator.checkPermission();
      final services = await Geolocator.isLocationServiceEnabled();
      final res = await _repo.sync(
        readings: batch,
        deviceId: _deviceId!,
        appVersion: AppConfig.version,
        permission: permissionCode(perm),
        servicesEnabled: services,
        trackingEnabled: trackingEnabled,
      );
      // Every reading in the batch has an answer (accepted, already had, or refused): none is sent again.
      await q.remove(batch.map((r) => r.id));
      _failures = 0;
      final local = Map<String, LocalPresence>.of(state.local);
      res.presence.forEach((id, s) {
        final cur = local[id];
        // The server's state is the record; keep the phone's pending change only if it agrees.
        local[id] = LocalPresence(state: s, pending: cur?.pending == s ? null : cur?.pending, pendingCount: cur?.pending == s ? 0 : (cur?.pendingCount ?? 0), distance: cur?.distance);
      });
      state = state.copyWith(
        syncing: false,
        lastSyncAt: DateTime.now(),
        clearSyncError: true,
        pending: q.length,
        permission: perm,
        servicesEnabled: services,
        local: local,
        eventSeq: res.events.isEmpty ? state.eventSeq : state.eventSeq + 1,
        lastEvents: res.events.isEmpty ? state.lastEvents : res.events,
      );
      if (res.events.isNotEmpty) unawaited(refreshOverview());
      // Settings changed on the server: follow them.
      final cfg = res.config;
      if (state.running && (cfg.distanceFilterMeters != _streamDistance)) await _startStream(cfg);
      if (state.running) _scheduleTimers(cfg);
      if (!cfg.tracked && state.running) {
        await _stopStream();
        state = state.copyWith(phase: TrackerPhase.notAssigned);
      }
      // More than one batch waiting (back online after a long time): keep going.
      if (q.length > 0 && batch.length == _batch) unawaited(flush());
    } on ApiException catch (e) {
      _failures++;
      state = state.copyWith(syncing: false, lastSyncError: e.displayMessage, pending: q.length);
      if (e.status == 401 || e.status == 403) await _stopStream();
    } catch (e) {
      _failures++;
      state = state.copyWith(syncing: false, lastSyncError: 'Waiting for internet: readings are kept on the phone', pending: q.length);
    }
  }

  void _teardown() {
    _positions?.cancel();
    _serviceStatus?.cancel();
    _heartbeat?.cancel();
    _flushTimer?.cancel();
  }
}

final geofenceTrackerProvider = NotifierProvider<GeofenceTracker, TrackerState>(GeofenceTracker.new);
