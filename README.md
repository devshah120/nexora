# NEXORA for Android

The Android app for **NEXORA ERP + HRMS** by BondByte (`com.bondbyte.nexora`), available on Google Play.

The app has no server of its own. It talks to the NEXORA Next.js backend (the `ERP` repo next to this folder). Every figure, tax split, workflow step, permission and approval rule comes from the backend's API, so the app and the website always agree.

- Flutter 3.47 / Dart 3.13, Material 3 with a custom light design system (Inter font)
- Android 8.0+ (minSdk 26), portrait
- Riverpod 3 (state), go_router 18 (navigation), dio 5 (HTTP)

See [docs/AUDIT_AND_PLAN.md](docs/AUDIT_AND_PLAN.md) for the backend audit, the API map and the phase plan.

---

## Contents

1. [What the app does](#1-what-the-app-does)
2. [Run it](#2-run-it)
3. [How the app talks to the backend](#3-how-the-app-talks-to-the-backend)
4. [Forms come from the website](#4-forms-come-from-the-website)
5. [Project layout](#5-project-layout)
6. [Quality checks](#6-quality-checks)
7. [Release build](#7-release-build)
8. [Store listing assets](#8-store-listing-assets)

---

## 1. What the app does

People sign in with the account their company gave them. They see only the products (ERP, HRMS) and actions their role allows.

| Area | Screens |
|---|---|
| **Home** | Business dashboard with key figures and trends, an HR dashboard, notifications |
| **Sales & purchase** | Lists, details and create/edit for quotations, orders, dispatch notes, invoices, returns and credit/debit notes. You can move a document through its workflow |
| **Money** | Money received and paid, business expenses, journal vouchers |
| **Masters** | Buyers, vendors, products and the other masters: list, view, create and edit |
| **Stock** | Stock levels by warehouse, stock audits, and a camera barcode scanner that finds an item |
| **Store counter** | POS bills from the counters |
| **Approvals** | The approval queue and detail. You can approve, reject, send back, withdraw or resubmit leave, claims, advances, attendance corrections, payroll runs, sales and purchase documents and held changes |
| **HR** | Employee directory and profile, daily attendance sheet, leave requests and balances, attendance corrections, loans and advances, expense claims and settlement, assets, full & final |
| **Payroll** | Payroll runs and payslips (PDFs open on the phone), variable pay, salary holds, labour wages |
| **Self-service** | Punch in and out, view your attendance, apply for leave, download payslips, raise claims and request advances. Reporting managers see and decide their team's requests |
| **Reports** | The report catalogue, with filters |
| **Admin** | Team members, roles & permissions, approval user groups, financial years, activity log |

---

## 2. Run it

1. Start the backend: run `npm run dev` in the ERP repo, with its MongoDB replica set running.
2. Start an emulator, or connect a phone with USB or wireless debugging.
3. From this folder:

```bash
flutter pub get
# Emulator → the host machine's `next dev`
flutter run --dart-define=NEXORA_API_URL=http://10.0.2.2:3000
# Phone on the same Wi-Fi → your PC's LAN address
flutter run --dart-define=NEXORA_API_URL=http://192.168.1.20:3000
```

`NEXORA_API_URL` fixes the server address for each build. The app has no in-app server picker, so don't add one. Without the define, the app uses `http://10.0.2.2:3000`.

Debug builds allow plain `http://` so a local `next dev` works. **Release builds are HTTPS-only.**

**Debug builds install beside the Play Store app.** They use the package `com.bondbyte.nexora.dev` and show as **"NEXORA Dev"**. A phone that has the Play build keeps it. Don't uninstall the Play build to test: a locally built release can't update it, because Google signs Play builds.

**Wireless debugging:** if `adb` can't find the phone, set `ADB_MDNS_OPENSCREEN=1`, restart adb (`adb kill-server`), then run `adb mdns services`.

> The backend marks its cookies `Secure` when `NODE_ENV=production` (or `COOKIE_SECURE=true`). Point release builds at an HTTPS server.

> **Careful with data.** The backend's development database may be MongoDB Atlas with real data. Don't create test accounts or records there. Use a throwaway local database for anything that writes.

---

## 3. How the app talks to the backend

| Concern | How |
|---|---|
| Sign-in | `POST /api/auth/login` (email + password) sets the backend's httpOnly cookies. The app keeps them in an encrypted cookie jar (Android Keystore via `flutter_secure_storage`) |
| Session refresh | On a 401, the client calls `POST /api/auth/refresh` once (shared by concurrent requests) and replays the request. If the refresh fails, the user is signed out with a notice |
| "Keep me signed in" off | Sent as `rememberMe: false`. The cookies are wiped the next time the app starts |
| Stale rights | `GET /api/auth/me` returns `stale: true` after a role or product change. The app then rotates the token and reloads, like the web |
| Temporary password | `PASSWORD_CHANGE_REQUIRED` routes to the change-password screen |
| Money | Always the server's decimal strings. The app only regroups digits (`Money.format`). It never parses money into `double` or computes totals |
| Permissions | Menus and buttons follow the permissions and products from `/api/auth/me` (a mirror of the backend's `products.ts`). The server re-checks every call |
| Approvals | Buttons come from the server's `canAct` / `canSendBack` / `canWithdraw` / `canResubmit`. A 202 reply means the change is held for approval, and the app says so |

**Changing the backend:** the app's DTOs in `lib/features/*/data` (and the repositories beside the screens) read the backend's JSON. When an API response shape changes in the ERP repo, update them too.

---

## 4. Forms come from the website

The create and edit screens for masters, documents and settings are built from `assets/forms/forms.json`. The ERP repo generates this file from the website's own form definitions, so the app has the same fields, choices and rights as the website.

After a form changes on the website, regenerate the file and rebuild the app. From the ERP repo:

```bash
node scripts/export-app-forms.mjs ../Nexora
```

Don't edit `forms.json` by hand. The next export overwrites it.

---

## 5. Project layout

```
lib/
  core/        config (AppConfig), network (ApiClient, errors, paging), auth (session, me),
               permissions, storage, routing (router, deep links), theme (tokens, type, AppIcons),
               widgets (design-system components: cards, states, motion), utils
  shared/      module catalog, brand, components (KPI tile, charts, animated mark),
               forms (form catalog and renderer), pickers, date field
  features/    splash, onboarding, auth, shell, dashboard, approvals, notifications,
               erp (module hub), documents, masters, payments, payroll, reports,
               inventory, pos, hr, ops (list/detail screens for HR, payroll, finance,
               admin and self-service operations), settings, profile
assets/        brand/ (logo, mark), fonts/ (Inter, and Lucide icons as one font: use `AppIcons`, never `Icons`), forms/ (generated, see above)
test/          core/, features/, widgets/ (unit + widget tests), live/ (see below)
tool/          make_icon.py, make_store_graphics.py
store/         Play listing text and graphics
store_assets/  store screenshots (rendered from HTML)
releases/      one folder per shipped version (see below)
```

---

## 6. Quality checks

```bash
flutter analyze   # strict-casts + strict-raw-types; must report no issues
flutter test      # unit + widget tests
```

**Live tests** (`test/live/`) sign in to a real NEXORA server and create masters and operations through the API. This checks that the forms in `forms.json` are accepted by the server. **They write data**, so they run only against a server on this computer (`localhost`, `127.0.0.1` or `10.0.2.2`) with a throwaway database. Without `NEXORA_LIVE_URL` they are skipped.

```bash
NEXORA_LIVE_URL=http://localhost:3111 NEXORA_LIVE_EMAIL=… NEXORA_LIVE_PASSWORD=… flutter test test/live
```

---

## 7. Release build

1. **Upload key.** The key lives outside the project in `C:/Users/dev shah/.nexora-keys/`: `nexora-upload.jks` plus a `key.properties` backup. Back that folder up, because Play only accepts updates signed with the same key. To create a new key (only for a new app listing):
   ```bash
   keytool -genkey -v -keystore nexora-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias nexora
   ```
2. **Create `android/key.properties`** (git-ignored):
   ```properties
   storeFile=C:/Users/dev shah/.nexora-keys/nexora-upload.jks
   storePassword=...
   keyAlias=nexora
   keyPassword=...
   ```
   Without this file, a release build is signed with the debug key. That is fine for internal testing, but Play won't accept it.
3. **Bump the version.** Update `version:` in `pubspec.yaml` and `AppConfig.version` in `lib/core/config/app_config.dart`. Raise the build number (after the `+`) for every upload.
4. **Build against production** (`https://nexora.bondbyte.in`):
   ```bash
   D="--dart-define=NEXORA_API_URL=https://nexora.bondbyte.in --obfuscate --split-debug-info=build/symbols"
   flutter build appbundle --release $D   # Play Store: build/app/outputs/bundle/release/app-release.aab
   flutter build apk --release $D         # direct install: build/app/outputs/flutter-apk/app-release.apk
   ```
   Release builds are also minified and resource-shrunk by Gradle.
5. **Archive it.** Copy the `.aab` / `.apk`, `build/symbols/` and a `release-notes.txt` into `releases/<version>/` (for example `releases/1.1.0+3/`). `flutter symbolize` needs that release's symbols to read obfuscated crash stack traces, and the next build overwrites `build/symbols/`.

---

## 8. Store listing assets

| What | Where | How to regenerate |
|---|---|---|
| Launcher icon and `assets/brand/nexora_mark.png` | `android/app/src/main/res/`, `assets/brand/` | `python tool/make_icon.py` (needs Pillow) |
| Play icon (512×512) and feature graphic (1024×500) | `store/` | `python tool/make_store_graphics.py` |
| Screenshots: Play (1080×1920) and App Store (1290×2796) | `store_assets/screenshots/` | `bash store_assets/render.sh` (headless Chrome, from `store_assets/src/shots.html`) |
| Short and full description | `store/short-description.txt`, `store/full-description.txt` | Edit by hand |

Run the Python tools from the project root. The splash logo is drawn in Flutter (`lib/shared/components/animated_mark.dart`), not from an image.
