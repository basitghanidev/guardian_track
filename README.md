<div align="center">

<img src="assets/images/family_safety_hero.png" alt="GuardianTrack — Transparent Online & Offline Family Safety Overview" width="880" />

# GuardianTrack

**Transparent, consent-based family safety & location tracker — Online (Firebase + E2EE), Offline (SQLite + Cryptographic SMS), and Web Command Viewer.**

[![Flutter](https://img.shields.io/badge/Flutter-3.44+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.12+-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-SDK%2024--37-3DDC84?logo=android&logoColor=white)](https://developer.android.com)
[![Web Demo](https://img.shields.io/badge/Live%20Web%20Viewer-GitHub%20Pages-0B6E5B?logo=githubpages&logoColor=white)](https://basitghanidev.github.io/guardian_track/)
[![License: MIT](https://img.shields.io/badge/License-MIT-0D9488.svg)](LICENSE)

**[Open Live Web Command Viewer](https://basitghanidev.github.io/guardian_track/)** · **[Design System (`DESIGN.md`)](DESIGN.md)** · **[Firebase Setup](FIREBASE_SETUP.md)**

</div>

---

## Overview

**GuardianTrack** is a single-codebase, null-safe **Flutter + Native Kotlin** application designed for transparent, consent-based family safety on Android (including setup guidance for **Vivo / Funtouch OS**) paired with a responsive **Web Command Dashboard**.

> **Transparency & Privacy by Design:** GuardianTrack is **not** covert surveillance software. It always displays its launcher icon, requires explicit acknowledgment before tracking starts, keeps a visible foreground notification active while sharing location, posts a clear alert whenever an SMS location request is answered, logs every access event in an in-app **Audit Log**, and can be paused or uninstalled normally at any time.

---

## Key Features

### Dual-Mode Android App + Web Viewer
- **Child / Tracker Mode (Android):**
  - Persistent foreground location service (`FOREGROUND_SERVICE_LOCATION`) with a visible status notification.
  - Adaptive battery-aware sync: **2 min** / **≥20 m** move online; throttles on low battery (`<20%`).
  - **Offline SQLite queue:** caches points every **5 min** while offline, batch-uploads upon reconnect, and auto-prunes records older than **7 days**.
  - **Native Kotlin `SmsBroadcastReceiver`** (no deprecated `telephony` plugin!): answers authorized SMS pings even when the Flutter UI engine is closed, with a **60-second cooldown**.
  - **SOS Emergency Alert** & **"I'm Safe Check-in"** buttons.
  - **"Last Breath" Low-Battery Beacon:** sends a one-time urgent GPS alert at `≤10%` battery (resets above `15%`).
  - **Client-Side Safe-Zone Geofences:** evaluated locally on-device (`Home`, `School`, etc.) to emit enter/exit events.
  - **Vivo / Funtouch OS Setup Wizard:** direct Android intent buttons for *Allow Restricted Settings*, Battery Optimization exemption, Vivo iManager Autostart, and Recent Apps lock guidance.
- **Parent / Viewer Mode (Android & Web):**
  - Desktop command-center split view & responsive mobile layout.
  - **OpenStreetMap + 4 Free Keyless Map Layers:** `Street`, `Dark` (matte filtered OSM), `Satellite` (Esri World Imagery), and `Terrain` (OpenTopoMap).
  - **Animated pulsing live marker**, accuracy circle, double-glow route polyline, and floating glass HUD card.
  - **Route Playback Scrubber:** animate historical movement step-by-step with speed (`km/h`), distance (`km`), and timestamp.
  - **Timeline & CSV Export:** filter by `All` / `GPS` / `SMS` / `SOS`, click any point to fly the map, and copy full route CSV.
  - **Multi-Device Family Circle** switcher, **Emergency Message Composer**, **Offline SMS Command Generator**, and inline **Paste `LOC:` Reply** plotter.
  - **Interactive 2-Device Demo Fleet** built in so anyone can explore the UI without setting up Firebase first.

### Security & Cryptography (OWASP MASVS Aligned)
- **Signed Offline SMS Commands (`CMD:LOC:<epoch>:<totp6>:<hmac8>`):** Uses **HMAC-SHA256 + RFC 6238 TOTP** (30s step, ±1 drift window, ±120s timestamp window, constant-time equality, and replay-token deduplication) verified identically in both Dart (`SmsCrypto`) and native Kotlin (`SmsCommandAuth.kt`).
- **End-to-End Cloud Encryption (`AES-256-GCM`):** Optional client-side encryption for Firestore device telemetry, history points, and emergency messages so the cloud acts as a blind relay.
- **Secure QR Pairing (`guardiantrack://pair?data=...`):** Exchanges Device ID, display name, trigger keyword, and a 256-bit shared key out-of-band, with one-tap key rotation.
- **Backup Exclusion (`MASVS-STORAGE`):** `android:allowBackup="false"` plus explicit `backup_rules.xml` and `data_extraction_rules.xml` excluding SQLite databases and SharedPreferences from backups.
- **Hardened Firestore Rules:** Default-deny `firestore.rules` requiring `request.auth != null` and `memberUids` membership.
- **Joint-Oversight Audit Log:** Records accepted, rejected, and rate-limited SMS requests, geofence transitions, low-battery beacons, and security toggles right on the tracked phone.

---

## Showcase Gallery

| LinkedIn / Social Post | Mobile App UI Preview |
| :---: | :---: |
| ![GuardianTrack LinkedIn Post](assets/showcase/linkedin_post.png) | ![GuardianTrack Mobile UI Preview](assets/showcase/project_preview.png) |

![GuardianTrack Web Command Viewer Preview](assets/showcase/website_preview.png)

---

## Live Web Viewer (GitHub Pages)
The Parent / Viewer Command Dashboard is deployed automatically via [`.github/workflows/deploy-pages.yml`](.github/workflows/deploy-pages.yml):
- **URL:** `https://basitghanidev.github.io/guardian_track/`
- Works immediately with the **2-device interactive Demo Fleet**, **Route Playback**, **4 keyless map layers (Street / Dark / Satellite / Terrain)**, **CSV export**, and **Paste `LOC:` SMS Reply**.
- To connect live Firestore cloud sync on GitHub Pages, add the 6 `FIREBASE_WEB_*` values under **Repository Settings → Secrets and variables → Actions**.

---

## Architecture

```mermaid
flowchart LR
    subgraph Child["Child / Tracker Phone (Android)"]
        BG["Foreground Service\n(2m online / 5m offline)"]
        SQL["SQLite v2\n(Queue + Safe Zones + Audit)"]
        SMS_RX["Kotlin SmsBroadcastReceiver\n(HMAC-SHA256 + TOTP Guard)"]
        BG --> SQL
        SMS_RX --> SQL
    end

    subgraph Cloud["Firebase (Optional E2EE Relay)"]
        AUTH["Firebase Auth"]
        FS["Cloud Firestore\ndevices/{id}/history, messages"]
    end

    subgraph Parent["Parent / Viewer (Android & Web)"]
        MAP["Flutter Map + 4 Layers\n+ Route Playback"]
        ALERTS["Emergency Alerts\n+ Signed SMS Helper"]
    end

    BG -- "AES-256-GCM\n(Online)" --> FS
    FS -- "Live Stream" --> MAP
    ALERTS -- "CMD:LOC:epoch:totp:hmac8\n(Cellular, 0 Internet)" --> SMS_RX
    SMS_RX -- "LOC:lat,lng,bat%,ts\n+ Maps Link" --> ALERTS
    AUTH --- FS
```

---

## Project Structure

```text
lib/
├── main.dart                         # App entry, ThemeMode toggle, kIsWeb routing
├── firebase_options_web.dart         # --dart-define Web Firebase config (no secrets committed)
├── core/
│   ├── constants/app_constants.dart  # Channels, intervals, retention, Firestore paths
│   ├── security/
│   │   ├── sms_crypto.dart           # HMAC-SHA256 + RFC 6238 TOTP builder/verifier
│   │   ├── e2ee_crypto_service.dart  # AES-256-GCM client-side encryption
│   │   └── pairing_payload.dart      # guardiantrack://pair QR payload codec
│   ├── theme/app_theme.dart          # Material 3 Light & Dark themes
│   └── utils/                        # SMS reply parser & Haversine/time formatters
├── models/                           # DeviceStatus, LocationRecord, EmergencyMessage, SafeZone, AuditLogEntry
├── services/                         # FirebaseSync, Auth, LocalDb (SQLite v2), BackgroundTracker, Location, SMS bridge
├── controllers/                      # TrackerController & ViewerController (ChangeNotifier)
├── widgets/                          # Pulsing marker, map styles, brand mark, badges, alert dialog
└── screens/
    ├── role_selection_screen.dart    # Dual-mode onboarding screen
    ├── tracker/                      # Consent, Home, Vivo Checklist, QR Pairing, Safe Zones, Audit Log, Settings
    └── viewer/                       # Command Dashboard, History Timeline, Settings

android/app/src/main/kotlin/com/guardiantrack/guardian_track/
├── MainActivity.kt                   # MethodChannel + EventChannel bridge & Vivo intents
├── SmsBroadcastReceiver.kt           # Background SMS trigger + reply parser (BROADCAST_SMS protected)
├── SmsCommandAuth.kt                 # Native Kotlin HMAC-SHA256 + TOTP verifier
├── BootCompletedReceiver.kt          # Safe reboot / app-update resume handling
├── SmsEventBus.kt                    # Native-to-Flutter live SMS dispatcher
└── TrackingPreferences.kt            # SharedPreferences helper, cooldown, replay guard, audit queue
```

---

## Step-by-Step Setup Guide

### 1. Prerequisites
- **Flutter SDK** `3.44+` (Dart `3.12+`)
- **Android Studio / SDK** (project compiles with `compileSdk 37`, `minSdk 24`, `targetSdk 34`, AGP `9.1.0`, Gradle `9.3.1`)
- **Node.js** `20+` (for Firebase CLI via `npx firebase-tools`)
- *(Optional)* A free **Firebase Spark** project for online cloud sync & Web Hosting

### 2. Clone & Install Dependencies
```bash
git clone https://github.com/basitghanidev/guardian_track.git
cd guardian_track
flutter pub get
```

### 3. Verify Immediately (Works Without Firebase!)
GuardianTrack gracefully runs in **Local SQLite + Offline SMS + Demo Fleet** mode even before Firebase is configured:
```bash
flutter analyze
flutter test
flutter run -d chrome      # Preview the Web Command Viewer (click "Demo")
```

### 4. Configure Firebase (Optional — For Live Online Sync)
See [FIREBASE_SETUP.md](FIREBASE_SETUP.md) for full details:
1. Create a free **Spark** project in [Firebase Console](https://console.firebase.google.com/).
2. Enable **Authentication → Anonymous** (or upgrade to Email/Google Sign-In for production) and **Cloud Firestore** (Production mode, `(default)` database).
3. Register an Android app with package name **`com.guardiantrack.guardian_track`**.
4. Place the downloaded `google-services.json` at:
   ```text
   android/app/google-services.json
   ```
   *(Already gitignored — never commit it to a public repo!)*
5. Deploy the hardened rules:
   ```bash
   npx -y firebase-tools@latest login
   npx -y firebase-tools@latest use --add
   npx -y firebase-tools@latest deploy --only firestore:rules
   ```

### 5. Build & Install the Android APK
```bash
flutter build apk --release
```
Install on both phones via USB (`adb`) or file transfer:
```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```
- **Child / Tracker Phone:** Choose *Child / Tracker Mode* → accept consent notice → grant Location (*Allow all the time*), SMS, and Notifications → complete the **Vivo / Funtouch OS Checklist** (Allow Restricted Settings, Battery Exemption, Autostart, High Background Power Usage, Lock in Recent Apps) → tap **Start Sharing** → open **Pair QR** to copy the pairing code.
- **Parent / Viewer Phone:** Choose *Parent / Viewer Mode* → Settings → **Import Pairing Code** → enter the Tracker phone number → add the Parent's Auth UID to `devices/<deviceId>.memberUids` in Firestore Console (for Anonymous Auth).
- Toggle **Strict HMAC-SHA256 + TOTP SMS** and **End-to-End Encrypt Cloud Data** ON on both devices once paired.

### 6. Build & Deploy the Web Command Viewer
Pass your Firebase Web App credentials via `--dart-define` flags (no secrets stored in code):
```bash
flutter build web --release \
  --dart-define=FIREBASE_WEB_API_KEY=<YOUR_API_KEY> \
  --dart-define=FIREBASE_WEB_APP_ID=<YOUR_APP_ID> \
  --dart-define=FIREBASE_WEB_SENDER_ID=<YOUR_SENDER_ID> \
  --dart-define=FIREBASE_WEB_PROJECT_ID=<YOUR_PROJECT_ID> \
  --dart-define=FIREBASE_WEB_AUTH_DOMAIN=<YOUR_PROJECT_ID>.firebaseapp.com \
  --dart-define=FIREBASE_WEB_STORAGE_BUCKET=<YOUR_PROJECT_ID>.firebasestorage.app

npx -y firebase-tools@latest deploy --only hosting
```

---

## Testing
```bash
flutter analyze
flutter test
```
Tests cover:
- `SmsCrypto` (HMAC-SHA256 + RFC 6238 TOTP generation, drift window, tamper/expiry/replay/wrong-key rejection)
- `E2eeCryptoService` (AES-256-GCM round-trip encryption & wrong-key rejection)
- `PairingPayload` (QR URI encoding/decoding & validation)
- `SmsParser` & `TimeFormatter` (compact reply formatting, parsing, Haversine distance)
- `GeofenceEvaluator` (client-side safe-zone enter/exit detection)
- `LocationRecord`, `DeviceStatus`, `EmergencyMessage` serialization
- `RoleSelectionScreen` widget interactions

---

## Security & Responsible Use
- Only install GuardianTrack on devices you own or have **explicit, informed consent** to monitor (such as a family member who agrees to transparent safety sharing or a minor child under lawful guardian care).
- Never commit `android/app/google-services.json`, `.firebaserc`, keystores (`*.jks` / `*.keystore`), or shared pairing keys.
- Before deploying beyond personal family testing, configure a proper Android release signing keystore and upgrade `AuthService` from Anonymous Auth to Email/Password or Google Sign-In.

## License
Released under the [MIT License](LICENSE).
