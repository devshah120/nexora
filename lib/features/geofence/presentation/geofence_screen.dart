import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../location/location_gate.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/bars.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/geofence_models.dart';
import '../data/geofence_repository.dart';
import '../domain/detector.dart';
import '../domain/geo.dart';
import '../service/geofence_tracker.dart';

/// OpenStreetMap tiles by default; a build can point at its own tile server
/// with `--dart-define=NEXORA_MAP_TILE_URL=https://tiles.example.com/{z}/{x}/{y}.png`.
const _tileUrl = String.fromEnvironment('NEXORA_MAP_TILE_URL', defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');

/// The employee's Geofencing screen: where they are, their assigned sites,
/// whether tracking works, and their entry / exit history.
class GeofenceScreen extends ConsumerStatefulWidget {
  const GeofenceScreen({super.key});

  @override
  ConsumerState<GeofenceScreen> createState() => _GeofenceScreenState();
}

class _GeofenceScreenState extends ConsumerState<GeofenceScreen> with WidgetsBindingObserver {
  final _map = MapController();
  bool _mapReady = false;
  bool _fitted = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
    // Keeps "2 min ago" labels honest.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Back from Settings (permission / GPS changed there).
    if (s == AppLifecycleState.resumed) _boot();
  }

  Future<void> _boot() async {
    final t = ref.read(geofenceTrackerProvider.notifier);
    final st = ref.read(geofenceTrackerProvider);
    if (st.running) {
      await t.refreshOverview();
    } else {
      await t.start();
    }
  }

  Future<void> _enable() => enableWorkLocation(context, ref);

  Future<void> _stop() async {
    final ok = await confirmSheet(
      context,
      title: 'Stop tracking?',
      message: 'Arrivals and departures at your work sites won\'t be recorded, and HR is told that tracking was switched off on this phone.',
      confirmLabel: 'Stop tracking',
      destructive: true,
    );
    if (ok) await ref.read(geofenceTrackerProvider.notifier).stop();
  }

  void _fit(TrackerState st) {
    if (!_mapReady) return;
    final pts = <LatLng>[
      for (final g in st.overview?.geofences ?? const <MyGeofence>[])
        if (g.isCircle) ...[
          LatLng(g.centre.lat, g.centre.lng),
        ] else
          for (final p in g.polygon) LatLng(p.lat, p.lng),
      if (st.position != null) LatLng(st.position!.latitude, st.position!.longitude),
    ];
    if (pts.isEmpty) return;
    if (pts.length == 1) {
      _map.move(pts.first, 16);
    } else {
      _map.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.all(48), maxZoom: 17));
    }
    _fitted = true;
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(geofenceTrackerProvider);
    ref.listen(geofenceTrackerProvider.select((s) => s.eventSeq), (prev, next) {
      final events = ref.read(geofenceTrackerProvider).lastEvents;
      if (prev != null && next != prev && events.isNotEmpty && mounted) {
        final e = events.last;
        Toast.show(context, e.entry ? 'Arrival recorded at ${e.geofenceName}' : 'Departure recorded from ${e.geofenceName}', tone: e.entry ? Tone.success : Tone.info);
      }
    });
    if (!_fitted && st.overview != null) WidgetsBinding.instance.addPostFrameCallback((_) => _fit(st));

    final o = st.overview;
    return Scaffold(
      appBar: AppTopBar(title: const Text('Work location'), actions: [
        IconButton(tooltip: 'Refresh', icon: const Icon(AppIcons.refresh), onPressed: () => ref.read(geofenceTrackerProvider.notifier).refreshOverview()),
      ]),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(geofenceTrackerProvider.notifier).refreshOverview();
          await ref.read(geofenceTrackerProvider.notifier).flush();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
          children: [
            if (o == null && st.phase == TrackerPhase.error)
              ErrorState(error: st.message ?? 'Could not load', onRetry: _boot)
            else if (o == null)
              const Skeleton(height: 280, radius: AppRadius.lg)
            else ...[
              _MapCard(state: st, controller: _map, onReady: () {
                _mapReady = true;
                _fit(st);
              }, onFit: () => _fit(st)),
              const SizedBox(height: AppSpace.md),
              _StatusCard(state: st),
              const SizedBox(height: AppSpace.md),
              _TrackingCard(state: st, onEnable: _enable, onStop: _stop),
              SectionHeader('My work sites', subtitle: o.geofences.isEmpty ? null : '${o.geofences.length} assigned by HR', padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.section, AppSpace.xs, AppSpace.md)),
              if (o.geofences.isEmpty)
                const AppCard(child: EmptyState(icon: AppIcons.mapPin, title: 'No work sites assigned', message: 'When HR assigns you a site, it appears here and your arrivals and departures are recorded.'))
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < o.geofences.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _FenceRow(g: o.geofences[i], local: st.local[o.geofences[i].id], here: st.position),
                    ],
                  ]),
                ),
              SectionHeader('Recent activity', action: 'See all', onAction: () => _history(context), padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.section, AppSpace.xs, AppSpace.md)),
              if (o.recentEvents.isEmpty)
                const AppCard(child: EmptyState(icon: AppIcons.history, title: 'Nothing recorded yet', message: 'Arrivals and departures show up here once the server confirms them.'))
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < o.recentEvents.take(8).length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _EventRow(e: o.recentEvents[i]),
                    ],
                  ]),
                ),
              const SizedBox(height: AppSpace.lg),
              const Text(
                'Your location is used only to record arrivals and departures at the sites HR assigned to you. HR sees your last position while tracking is on; the trail is deleted after the retention period your company set.',
                style: AppText.caption,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _history(BuildContext context) => showAppSheet<void>(context, scrollable: false, builder: (_) => const _HistorySheet());
}

/* ------------------------------------------------------------------ */

class _MapCard extends StatelessWidget {
  const _MapCard({required this.state, required this.controller, required this.onReady, required this.onFit});
  final TrackerState state;
  final MapController controller;
  final VoidCallback onReady;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) {
    final fences = state.overview?.geofences ?? const <MyGeofence>[];
    final p = state.position;
    Color tone(MyGeofence g) => g.restricted ? AppColors.danger : AppColors.primary;
    return ClipRRect(
      borderRadius: AppRadius.card,
      child: Container(
        height: 300,
        decoration: BoxDecoration(border: Border.all(color: AppColors.cardLine), borderRadius: AppRadius.card, color: AppColors.surfaceSunken),
        child: Stack(children: [
          FlutterMap(
            mapController: controller,
            options: MapOptions(
              initialCenter: p != null ? LatLng(p.latitude, p.longitude) : (fences.isNotEmpty ? LatLng(fences.first.centre.lat, fences.first.centre.lng) : const LatLng(22.5, 78.9)),
              initialZoom: fences.isEmpty && p == null ? 4.5 : 15,
              onMapReady: onReady,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            ),
            children: [
              TileLayer(urlTemplate: _tileUrl, userAgentPackageName: AppConfig.packageId, maxZoom: 19),
              PolygonLayer(polygons: [
                for (final g in fences.where((g) => !g.isCircle && g.polygon.length >= 3))
                  Polygon(points: [for (final q in g.polygon) LatLng(q.lat, q.lng)], color: tone(g).withValues(alpha: 0.14), borderColor: tone(g), borderStrokeWidth: 2.5),
              ]),
              CircleLayer(circles: [
                for (final g in fences.where((g) => g.isCircle))
                  CircleMarker(point: LatLng(g.centre.lat, g.centre.lng), radius: g.radius, useRadiusInMeter: true, color: tone(g).withValues(alpha: 0.14), borderColor: tone(g), borderStrokeWidth: 2.5),
                if (p != null && p.accuracy.isFinite && p.accuracy < 2000)
                  CircleMarker(point: LatLng(p.latitude, p.longitude), radius: p.accuracy, useRadiusInMeter: true, color: AppColors.info.withValues(alpha: 0.10), borderColor: AppColors.info.withValues(alpha: 0.35), borderStrokeWidth: 1),
              ]),
              MarkerLayer(markers: [
                for (final g in fences)
                  Marker(
                    point: LatLng(g.centre.lat, g.centre.lng),
                    width: 140,
                    height: 26,
                    child: IgnorePointer(child: Center(child: _MapLabel(g.name, color: tone(g)))),
                  ),
                if (p != null)
                  Marker(
                    point: LatLng(p.latitude, p.longitude),
                    width: 26,
                    height: 26,
                    child: Semantics(
                      label: 'Your location',
                      child: Container(
                        decoration: BoxDecoration(color: AppColors.info, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3), boxShadow: AppShadows.raised),
                      ),
                    ),
                  ),
              ]),
              // OpenStreetMap's tile policy: the attribution is always visible.
              SimpleAttributionLayer.singleLink(
                text: '© OpenStreetMap contributors',
                alignment: Alignment.bottomLeft,
                onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
              ),
            ],
          ),
          Positioned(
            right: AppSpace.sm,
            top: AppSpace.sm,
            child: Column(children: [
              _MapButton(icon: AppIcons.mapPin, tooltip: 'My location', onTap: p == null ? null : () => controller.move(LatLng(p.latitude, p.longitude), 17)),
              const SizedBox(height: AppSpace.sm),
              _MapButton(icon: AppIcons.layout, tooltip: 'Show all sites', onTap: onFit),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _MapLabel extends StatelessWidget {
  const _MapLabel(this.text, {required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: AppRadius.chip, border: Border.all(color: color.withValues(alpha: 0.4))),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
      );
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.control, side: BorderSide(color: AppColors.border)),
        elevation: 0,
        child: IconButton(tooltip: tooltip, icon: Icon(icon, size: AppIconSize.md), onPressed: onTap, color: AppColors.textPrimary),
      );
}

/// The headline: inside which site, or how far from the nearest.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});
  final TrackerState state;

  @override
  Widget build(BuildContext context) {
    final fences = state.overview?.geofences ?? const <MyGeofence>[];
    final inside = [for (final g in fences) if ((state.local[g.id]?.state ?? g.serverState) == Presence.inside) g];
    final checking = fences.any((g) => state.local[g.id]?.changing ?? false);
    final here = state.position == null ? null : GeoPoint(state.position!.latitude, state.position!.longitude);
    MyGeofence? nearest;
    double? nearestD;
    if (here != null) {
      for (final g in fences) {
        final d = g.distanceFrom(here);
        if (nearestD == null || d < nearestD) {
          nearest = g;
          nearestD = d;
        }
      }
    }

    final (Tone tone, IconData icon, String title, String sub) = switch (true) {
      _ when fences.isEmpty => (Tone.neutral, AppIcons.mapPin, 'No work sites assigned', 'Nothing is being tracked.'),
      _ when inside.isNotEmpty => (
          inside.any((g) => g.restricted) ? Tone.danger : Tone.success,
          AppIcons.checkCircle,
          inside.any((g) => g.restricted) ? 'In a restricted area' : 'At ${inside.first.name}',
          inside.length > 1 ? 'Also inside ${inside.skip(1).map((g) => g.name).join(', ')}' : (inside.first.since != null ? 'Since ${Dates.time(inside.first.since!.toLocal())}' : 'Inside the boundary'),
        ),
      _ when nearest != null && nearestD != null => (Tone.warning, AppIcons.mapPin, 'Away from your work sites', '${_distance(nearestD)} from ${nearest.name}'),
      _ => (Tone.neutral, AppIcons.hourglass, 'Finding your location…', 'Status appears after the first GPS reading.'),
    };

    return AppCard(
      color: tone.bg,
      borderColor: tone.line,
      elevated: false,
      child: Row(children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.tile, border: Border.all(color: tone.line)), child: Icon(icon, color: tone.fg)),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.headline.copyWith(color: Color.lerp(tone.fg, AppColors.textPrimary, 0.3))),
            const SizedBox(height: 2),
            Text(sub, style: AppText.secondary),
          ]),
        ),
        if (checking) const Tooltip(message: 'Confirming with another reading', child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
      ]),
    );
  }
}

String _distance(double m) {
  final a = m.abs();
  return a >= 1000 ? '${(a / 1000).toStringAsFixed(a >= 10000 ? 0 : 1)} km' : '${a.round()} m';
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({required this.state, required this.onEnable, required this.onStop});
  final TrackerState state;
  final VoidCallback onEnable;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final p = state.position;
    final perm = state.permission;
    final permText = switch (perm) {
      LocationPermission.always => 'Allowed all the time',
      LocationPermission.whileInUse => 'Only while using the app',
      LocationPermission.denied => 'Not allowed',
      LocationPermission.deniedForever => 'Blocked in Settings',
      _ => 'Not asked yet',
    };
    final (Tone tone, String label) = switch (state.phase) {
      TrackerPhase.running => (Tone.success, 'On'),
      TrackerPhase.starting => (Tone.info, 'Starting'),
      TrackerPhase.notAssigned => (Tone.neutral, 'Not needed'),
      TrackerPhase.needsPermission => (Tone.warning, 'Needs permission'),
      TrackerPhase.servicesOff => (Tone.warning, 'GPS is off'),
      TrackerPhase.error => (Tone.danger, 'Problem'),
      TrackerPhase.idle => (Tone.neutral, 'Off'),
    };
    final accuracyTone = p == null ? null : (p.accuracy <= 30 ? Tone.success : p.accuracy <= (state.overview?.config.rules.maxAccuracy ?? 100) ? Tone.warning : Tone.danger);

    return SectionCard(
      title: 'Tracking',
      icon: AppIcons.gauge,
      trailing: Padding(padding: const EdgeInsets.only(right: AppSpace.md), child: StatusBadge('', label: label, tone: tone, dense: true)),
      children: [
        KeyValueRow('Location permission', permText),
        KeyValueRow('GPS', state.servicesEnabled ? 'On' : 'Off'),
        KeyValueRow('GPS accuracy', p == null ? '—' : '±${p.accuracy.round()} m', valueStyle: accuracyTone == null ? null : AppText.bodyStrong.copyWith(color: accuracyTone.fg)),
        KeyValueRow('Last location', p == null ? '—' : Dates.relative(p.timestamp.toLocal())),
        KeyValueRow('Last sent to HR', state.lastSyncAt == null ? (state.overview?.lastSyncAt == null ? 'Never' : Dates.relative(state.overview!.lastSyncAt)) : Dates.relative(state.lastSyncAt)),
        if (state.pending > 0) KeyValueRow('Waiting to send', '${state.pending} reading${state.pending == 1 ? '' : 's'}'),
        if (state.lastSyncError != null) ...[
          const SizedBox(height: AppSpace.xs),
          InfoBanner(message: state.lastSyncError!, icon: AppIcons.offline, color: AppColors.warning, background: AppColors.warningBg, line: AppColors.warningLine),
        ],
        if (state.phase == TrackerPhase.running && perm == LocationPermission.whileInUse) ...[
          const SizedBox(height: AppSpace.sm),
          InfoBanner(
            title: 'Allow all the time',
            message: 'Tracking keeps working while NEXORA runs in the background, but Android may stop it if the app is closed. "Allow all the time" makes it more reliable.',
            color: AppColors.info,
            onTap: onEnable,
          ),
        ],
        const SizedBox(height: AppSpace.md),
        if (state.phase == TrackerPhase.needsPermission || (state.phase == TrackerPhase.idle && state.overview?.config.tracked == true))
          AppButton(label: 'Turn on location', icon: AppIcons.mapPin, expand: true, onPressed: onEnable)
        else if (state.phase == TrackerPhase.servicesOff)
          AppButton(label: 'Open location settings', icon: AppIcons.settings, expand: true, onPressed: () => GeofenceTrackerActions.openLocation(context))
        else if (state.phase == TrackerPhase.running)
          AppButton.ghost(label: 'Stop tracking', expand: true, onPressed: onStop),
      ],
    );
  }
}

abstract final class GeofenceTrackerActions {
  static Future<void> openLocation(BuildContext context) => Geolocator.openLocationSettings();
}

class _FenceRow extends StatelessWidget {
  const _FenceRow({required this.g, required this.local, required this.here});
  final MyGeofence g;
  final LocalPresence? local;
  final Position? here;

  @override
  Widget build(BuildContext context) {
    final s = local?.state ?? g.serverState;
    final d = here == null ? g.serverDistance : g.distanceFrom(GeoPoint(here!.latitude, here!.longitude));
    final (Tone tone, String label) = switch (s) {
      Presence.inside => (g.restricted ? Tone.danger : Tone.success, 'Inside'),
      Presence.outside => (Tone.neutral, 'Outside'),
      Presence.unknown => (Tone.neutral, 'Not known'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: g.restricted ? AppColors.dangerBg : AppColors.primarySoft, borderRadius: AppRadius.tile),
          child: Icon(g.restricted ? AppIcons.shield : AppIcons.building, size: AppIconSize.md, color: g.restricted ? AppColors.danger : AppColors.primary),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.name, style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              [
                g.restricted ? 'Restricted area' : (g.isCircle ? '${_distance(g.radius)} radius' : 'Site boundary'),
                if (g.schedule != null) g.schedule!.label,
                if (d != null && s != Presence.inside) '${_distance(d)} away',
              ].join(' · '),
              style: AppText.caption,
              maxLines: 2,
            ),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        StatusBadge('', label: label, tone: tone, dense: true),
      ]),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.e});
  final GeofenceEventItem e;

  @override
  Widget build(BuildContext context) {
    final tone = e.entry ? Tone.success : Tone.warning;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
      child: Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: tone.fg, shape: BoxShape.circle)),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${e.entry ? 'Arrived at' : 'Left'} ${e.geofenceName}', style: AppText.body),
            if (e.initial || e.delayed) Text([if (e.initial) 'when tracking started', if (e.delayed) 'sent later (offline)'].join(' · '), style: AppText.caption),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(Dates.time(e.at), style: AppText.figureSmall),
          Text(Dates.dayShort(e.at), style: AppText.caption),
        ]),
      ]),
    );
  }
}

class _HistorySheet extends ConsumerStatefulWidget {
  const _HistorySheet();

  @override
  ConsumerState<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends ConsumerState<_HistorySheet> {
  final _items = <GeofenceEventItem>[];
  int _page = 0;
  int _total = -1;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || (_total >= 0 && _items.length >= _total)) return;
    setState(() => _loading = true);
    try {
      final r = await ref.read(geofenceRepositoryProvider).events(page: _page + 1);
      setState(() {
        _page += 1;
        _total = r.total;
        _items.addAll(r.items);
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.md), child: Row(children: [const Expanded(child: Text('Arrivals & departures', style: AppText.title)), if (_total >= 0) Text('$_total', style: AppText.caption)])),
        const Divider(height: 1),
        Expanded(
          child: _error != null && _items.isEmpty
              ? ErrorState(error: _error!, onRetry: _more)
              : _items.isEmpty && !_loading
                  ? const EmptyState(icon: AppIcons.history, title: 'Nothing recorded yet')
                  : NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (n.metrics.pixels > n.metrics.maxScrollExtent - 200) _more();
                        return false;
                      },
                      child: ListView.separated(
                        itemCount: _items.length + (_loading ? 1 : 0),
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) => i >= _items.length ? const Padding(padding: EdgeInsets.all(AppSpace.lg), child: Center(child: CircularProgressIndicator())) : _EventRow(e: _items[i]),
                      ),
                    ),
        ),
      ]),
    );
  }
}

/// Shows the disclosure, asks for location (then "Allow all the time") and
/// starts tracking. Used by the Turn on location button and at app start.
Future<void> enableWorkLocation(BuildContext context, WidgetRef ref) async {
  final go = await _disclosure(context);
  if (!go || !context.mounted) return;
  final t = ref.read(geofenceTrackerProvider.notifier);
  final perm = await t.requestPermissions(background: true);
  if (!context.mounted) return;
  if (perm == LocationPermission.deniedForever) {
    Toast.show(context, 'Location is blocked for NEXORA. Allow it in Settings.', tone: Tone.warning);
    await t.openSettings();
    return;
  }
  if (perm == LocationPermission.denied) {
    Toast.show(context, 'Without location, arrivals and departures can\'t be recorded.', tone: Tone.warning);
    return;
  }
  await t.start();
}

/// App start: an employee with a work site whose location isn't allowed yet
/// is asked once per launch (disclosure first, as Play requires). Blocked in
/// Settings: Android won't ask again, so say where to allow it instead.
Future<void> promptWorkLocationOnLaunch(BuildContext context, WidgetRef ref) async {
  final t = ref.read(geofenceTrackerProvider.notifier);
  final st = ref.read(geofenceTrackerProvider);
  if (st.running || st.phase == TrackerPhase.starting) return;
  await t.start(); // never prompts: works out whether this person is tracked
  if (!context.mounted) return;
  final now = ref.read(geofenceTrackerProvider);
  // Just allowed on the location screen: an assigned employee still has to be asked for "Allow all the time".
  final askBackground = ref.read(locationGateProvider.notifier).takeJustAllowed() && now.running && !now.backgroundAllowed;
  if (now.phase != TrackerPhase.needsPermission && !askBackground) return;
  if (await Geolocator.checkPermission() == LocationPermission.deniedForever) {
    if (context.mounted) Toast.show(context, 'Location is blocked for NEXORA. Allow it in Settings so your work site arrivals are recorded.', tone: Tone.warning);
    return;
  }
  if (context.mounted) await enableWorkLocation(context, ref);
}

/// The prominent disclosure Google Play and Apple require before asking for
/// location (and background location): what, when, why, who sees it.
Future<bool> _disclosure(BuildContext context) async {
  final ok = await showAppSheet<bool>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(width: 48, height: 48, decoration: const BoxDecoration(color: AppColors.primarySoft, borderRadius: AppRadius.tile), child: const Icon(AppIcons.mapPin, color: AppColors.primary)),
        ),
        const SizedBox(height: AppSpace.md),
        const Text('Use your location for work sites', style: AppText.title),
        const SizedBox(height: AppSpace.sm),
        const Text(
          'NEXORA collects your location, including when the app is closed or not in use, to record when you arrive at and leave the work sites your employer assigned to you.',
          style: AppText.body,
        ),
        const SizedBox(height: AppSpace.md),
        for (final (icon, text) in const [
          (AppIcons.building, 'Only your assigned sites are watched. Entries and exits are checked by your company\'s server.'),
          (AppIcons.eye, 'HR sees your last position while tracking is on. The trail is deleted after your company\'s retention period.'),
          (AppIcons.bell, 'Android shows a notification while tracking runs. You can stop it here at any time (HR is told).'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: AppIconSize.sm, color: AppColors.textTertiary),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(text, style: AppText.secondary)),
            ]),
          ),
        const SizedBox(height: AppSpace.sm),
        const Text('On the next screens choose "While using the app", then "Allow all the time" so tracking keeps working in the background.', style: AppText.caption),
        const SizedBox(height: AppSpace.xl),
        AppButton(label: 'Continue', expand: true, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: AppSpace.sm),
        AppButton.ghost(label: 'Not now', expand: true, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    ),
  );
  return ok ?? false;
}
