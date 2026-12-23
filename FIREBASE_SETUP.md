# Firebase & Security Setup Guide for GuardianTrack

GuardianTrack builds and runs immediately even without `google-services.json`. When Firebase is linked, the app automatically activates **Firebase Auth (anonymous session by default)**, **Cloud Firestore sync**, and optional **client-side AES-256-GCM E2EE**.

## 1. Create a Firebase Project
1. Go to [Firebase Console](https://console.firebase.google.com/) and create a project.
2. Enable **Authentication → Anonymous** (required by `firestore.rules`; you can upgrade to Email/Google sign-in later).
3. Enable **Cloud Firestore**.

## 2. Register the Android App
1. Add an Android app with package name:
   ```
   com.guardiantrack.guardian_track
   ```
2. Download **`google-services.json`** and place it at:
   ```
   android/app/google-services.json
   ```
3. Rebuild with `flutter build apk` — `android/app/build.gradle.kts` automatically detects the file and applies `com.google.gms.google-services`.

## 3. Deploy Hardened Firestore Rules
Deploy the included [firestore.rules](firestore.rules) file:
```bash
firebase deploy --only firestore:rules
```
It enforces:
- `request.auth != null` on all operations.
- Strict `memberUids` family-member access checks on `devices/{deviceId}` and its `history`, `messages`, and `events` subcollections.
- Default-deny for all other paths.

> **Important pairing note:** When both devices sign in with Firebase Auth, add the second device's UID to `devices/{deviceId}.memberUids` (or upgrade `AuthService` to shared family Email/Google accounts) before enabling strict production `memberUids` isolation across two separate phones.

## 4. End-to-End Encryption & Signed SMS Pairing
1. On the **Child / Tracker** phone, open **Pair QR** and copy the `guardiantrack://pair?data=...` code (or scan it).
2. On the **Parent / Viewer** phone, open **Viewer Settings → Import Pairing Code** and paste it.
3. Both phones now share a 256-bit key for:
   - **HMAC-SHA256 + RFC 6238 TOTP** signed offline SMS commands (`CMD:LOC:<epoch>:<totp6>:<hmac8>`) with replay protection and a 60-second cooldown.
   - **AES-256-GCM** client-side encryption for Firestore telemetry and emergency messages.

## 5. Web Parent / Viewer Dashboard (Firebase Hosting)
Pass your Firebase Web App credentials via `--dart-define` flags (so no project keys are committed to Git):
```powershell
flutter build web --release `
  --dart-define=FIREBASE_WEB_API_KEY=<YOUR_API_KEY> `
  --dart-define=FIREBASE_WEB_APP_ID=<YOUR_APP_ID> `
  --dart-define=FIREBASE_WEB_SENDER_ID=<YOUR_SENDER_ID> `
  --dart-define=FIREBASE_WEB_PROJECT_ID=<YOUR_PROJECT_ID> `
  --dart-define=FIREBASE_WEB_AUTH_DOMAIN=<YOUR_PROJECT_ID>.firebaseapp.com `
  --dart-define=FIREBASE_WEB_STORAGE_BUCKET=<YOUR_PROJECT_ID>.firebasestorage.app

npx -y firebase-tools@latest deploy --only hosting
```
Your live URL will be:
- `https://<YOUR_PROJECT_ID>.web.app`

> **Web Notes:**
> - Opening the web app lands directly in **Parent / Viewer Mode** with responsive desktop/mobile layout, live map, history path, E2EE decryption, pairing code import, and emergency alerts.
> - Because browsers cannot send/receive cellular SMS directly, **Generate Offline SMS Command** copies the signed `CMD:LOC:...` string (and tries launching `sms:` on phones). You can paste any `LOC:...` reply inside **Viewer Settings → Plot Pasted SMS Reply**.
> - Before sharing the web URL broadly, upgrade `AuthService` from Anonymous Auth to Email/Google Sign-In so only authorized family accounts can access `memberUids`.
