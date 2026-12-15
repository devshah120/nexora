# Geofencing in the NEXORA app

The screen is **Work location** (`/hr/me/geofence`): My Workspace › Work location. Notices with the link `/hr/me/geofence` open it too. It needs `hr-self-geofence.view`, which every employee portal role has after the backend's permission upgrade (v16). Server side: `ERP/docs/geofencing.md`.

## Files

- `lib/features/geofence/domain/geo.dart`, `detector.dart`: the server's geometry and hysteresis rules, used only to show the status live and to send readings early when a change looks likely.
- `data/geofence_models.dart`, `data/geofence_repository.dart`: the API and `ReadingQueue`, a JSON file in app support storage holding up to 3,000 readings.
- `service/geofence_tracker.dart`: `GeofenceTracker` (Riverpod), which runs the location stream, heartbeat, queue and sync.
- `presentation/geofence_screen.dart`: the map (flutter_map + OpenStreetMap), status, tracking health, assigned sites, history, and the permission disclosure.
- Hooks in existing files: at launch `AppShell` calls `promptWorkLocationOnLaunch()`: tracking starts for an assigned employee, and one whose location isn't allowed yet is shown the disclosure and asked (once per launch; blocked in Settings = a notice instead). On return to the app it only resumes, never prompts. Profile › Sign out tells the server tracking stopped and clears the queue. The router, `links.dart` and My Workspace have new entries.

## Dependencies added

`flutter_map ^8.4.0`, `latlong2 ^0.10.1`, `geolocator ^14.2.0`, `permission_handler ^12.0.1` (pinned: 13.x needs Android SDK platform 37). No Google Maps SDK or API is used; map tiles are OpenStreetMap's by default, and you can change them at build time: `--dart-define=NEXORA_MAP_TILE_URL=https://…/{z}/{x}/{y}.png`. The attribution is always on the map.

## How tracking runs

- Readings come from the OS location stream (high accuracy, distance filter from the server, default 20 m). A phone that isn't moving produces almost none.
- **Android**: the stream runs inside geolocator's foreground service (type `location`) with an ongoing "Work location is on" notification. It keeps working while the app is in the background, minimised, or the screen is off.
- **Heartbeat** (server setting, default 5 min): takes one reading if the stream was quiet and checks in, so the server can tell a phone that isn't moving from one that went silent.
- **Sending**: every reading is written to the queue first. A batch goes at once when a boundary change looks likely, or when 25 readings are waiting; otherwise at least once a minute. After a failure the wait doubles, up to 15 min. Every reading in a batch gets an answer (accepted, duplicate or refused), so none is sent twice. Batches carry the phone's clock (`sentAt`), so the server can correct a wrong phone time.
- **Offline**: readings keep their original times in the queue and go out in order when the network returns, 500 per batch. The server accepts them up to `maxOfflineHours` (default 72) old.
- **GPS off or permission withdrawn**: the tracker stops the stream and sends a status-only check-in. The server records "location off" and alerts the geofence's admins once.

## Platform limits

These are deliberately not hidden from users or admins.

- **App swiped away or force-stopped**: Android ends the process, and the foreground service with it. Tracking resumes the next time the app opens. Meanwhile the server marks the phone "No recent update", and after `trackingLostAfterMinutes` within working hours alerts admins "Location tracking unavailable".
- **Phone restart**: there is no autostart on boot. Tracking resumes when the app is opened. Making tracking survive termination and reboot would need native geofencing code with its own authenticated upload, which is not built.
- **"While using the app" only**: tracking continues in the background while the foreground service runs, but Android may stop it sooner. The screen asks for "Allow all the time".
- Battery savers on some makers' phones (Xiaomi, Oppo, Vivo, Samsung "deep sleep") can still kill the service. Ask employees to set NEXORA to "No restrictions" in battery settings.
- **No push notifications**: there is no FCM. Server alerts appear in the in-app Notifications inbox, and arrivals and departures show as a notice while the screen is open.

## Android configuration (`android/app/src/main/AndroidManifest.xml`)

Permissions added: `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION` (Android 14+), and `POST_NOTIFICATIONS` (Android 13+, for the tracking notification). Also `android.hardware.location.gps` with `required=false`. The service itself comes from geolocator's manifest.

Before asking for any of these, the app shows a prominent disclosure: what is collected, that it includes the background, why, and who sees it. Google Play requires this. For release, complete Play Console › App content › **Sensitive permissions › Location**, with the work-site purpose and a short video showing the disclosure and the feature. Without it, Play rejects background location.

## iOS

The project has no `ios/` folder (Android only), so nothing was configured. When iOS is added (`flutter create --platforms=ios .`):

1. In `Info.plist`, add `NSLocationWhenInUseUsageDescription` and `NSLocationAlwaysAndWhenInUseUsageDescription` (work-site arrivals and departures), and `UIBackgroundModes` → `location`.
2. In the `Podfile`, enable permission_handler's location and notification macros (`PERMISSION_LOCATION=1`, `PERMISSION_LOCATION_WHENINUSE=1`, `PERMISSION_NOTIFICATIONS=1`).
3. The tracker already uses `AppleSettings` with `allowBackgroundLocationUpdates` and `showBackgroundLocationIndicator`. iOS relaunches suspended apps only for region monitoring or significant-change updates, which are not implemented. After the app is force-quit, tracking resumes only when it is opened again.

## Device test checklist

Run these on real phones. They were not run during development: the Dart unit tests and `flutter analyze` pass, and a debug APK builds.

1. Fresh install: the disclosure, then "While using", then "Allow all the time", then the notification permission. The tracking notification appears.
2. Walk in and out of a 100 m circle: one arrival and one departure, on the web dashboard and in the app's history.
3. Stand at the boundary for 5 min: no flapping.
4. Overlapping circles: each is tracked on its own.
5. Airplane mode while crossing, then back online: the events arrive marked "sent later", at the right time.
6. Set the phone clock 2 h wrong: the event times are still right, and the log shows "Phone clock off by 120 min".
7. GPS off: the screen shows "GPS is off", and admins get one "Location tracking unavailable".
8. Deny permission, and later "Don't ask again": the screen offers Settings.
9. Screen off for 30 min while walking: readings continue (foreground service).
10. Swipe the app away: after `trackingLostAfterMinutes` within working hours, admins get the alert. Open the app again and tracking resumes.
11. Restart the phone: there is no tracking until the app is opened (expected).
12. Sign out: the server shows "Tracking switched off", and the queue is cleared.
