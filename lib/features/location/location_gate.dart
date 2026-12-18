import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/auth/me.dart';
import '../../core/auth/session.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/app_button.dart';
import '../geofence/service/geofence_tracker.dart';
import '../hr/data/hr_repository.dart';

/// Employees who check in and out must have location on before the app opens.
/// Owners and HR logins without an employee record are not asked.
bool needsLocation(Me me) => me.isEmployee && me.access.canAny(const [SelfPerms.overview, SelfPerms.attendance]);

class LocationStatus {
  const LocationStatus({required this.servicesOn, required this.permission});
  final bool servicesOn;
  final LocationPermission permission;

  bool get allowed => permission == LocationPermission.whileInUse || permission == LocationPermission.always;
  bool get ok => servicesOn && allowed;
}

/// Null until first checked (again after signing out).
class LocationGate extends Notifier<LocationStatus?> {
  bool _justAllowed = false;

  @override
  LocationStatus? build() {
    ref.watch(sessionProvider.select((s) => s is SignedIn));
    return null;
  }

  Future<void> check() async {
    try {
      state = LocationStatus(servicesOn: await Geolocator.isLocationServiceEnabled(), permission: await Geolocator.checkPermission());
    } catch (e) {
      debugPrint('location check: $e');
      state = const LocationStatus(servicesOn: false, permission: LocationPermission.unableToDetermine);
    }
  }

  Future<void> allow() async {
    try {
      if (await Geolocator.checkPermission() == LocationPermission.denied) {
        await Geolocator.requestPermission();
        _justAllowed = true;
      }
    } catch (e) {
      debugPrint('location request: $e');
    }
    await check();
  }

  /// True once after permission was asked for here, so work-site tracking can
  /// go on to ask for "Allow all the time".
  bool takeJustAllowed() {
    final v = _justAllowed;
    _justAllowed = false;
    return v;
  }
}

final locationGateProvider = NotifierProvider<LocationGate, LocationStatus?>(LocationGate.new);

/// Shown instead of the app until location is on. The router leaves it by itself.
class LocationRequiredScreen extends ConsumerStatefulWidget {
  const LocationRequiredScreen({super.key});

  @override
  ConsumerState<LocationRequiredScreen> createState() => _LocationRequiredScreenState();
}

class _LocationRequiredScreenState extends ConsumerState<LocationRequiredScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(locationGateProvider.notifier).check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from Settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.read(locationGateProvider.notifier).check();
  }

  Future<void> _signOut() async {
    try {
      await ref.read(geofenceTrackerProvider.notifier).signOut();
    } catch (e) {
      debugPrint('tracker sign out: $e');
    }
    await ref.read(sessionProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(locationGateProvider);
    final gate = ref.read(locationGateProvider.notifier);
    if (status == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final blocked = status.permission == LocationPermission.deniedForever;
    final (title, label, action) = !status.servicesOn
        ? ('Turn on location', 'Open location settings', () async => Geolocator.openLocationSettings())
        : blocked
            ? ('Allow location in Settings', 'Open app settings', () async => Geolocator.openAppSettings())
            : ('Allow location to continue', 'Allow location', () => gate.allow());

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(AppIcons.mapPin, size: 48, color: AppColors.primary),
              const SizedBox(height: AppSpace.md),
              Text(title, style: AppText.title, textAlign: TextAlign.center),
              const SizedBox(height: AppSpace.sm),
              const Text(
                'Your company requires location. NEXORA records where you are when you check in and check out, and HR can see it. '
                'If your employer has assigned work sites to you, it also records your location for them, including when the app is closed or not in use.',
                style: AppText.body,
                textAlign: TextAlign.center,
              ),
              if (kIsWeb && (blocked || !status.servicesOn)) ...[
                const SizedBox(height: AppSpace.md),
                const Text('Allow location for this site from the browser\'s address bar, then tap "Check again".', style: AppText.secondary, textAlign: TextAlign.center),
              ],
              const SizedBox(height: AppSpace.xl),
              if (!kIsWeb || (status.servicesOn && !blocked)) ...[AppButton(label: label, expand: true, onPressed: action), const SizedBox(height: AppSpace.sm)],
              AppButton.ghost(label: 'Check again', expand: true, onPressed: gate.check),
              AppButton.ghost(label: 'Sign out', expand: true, onPressed: _signOut),
            ]),
          ),
        ),
      ),
    );
  }
}
