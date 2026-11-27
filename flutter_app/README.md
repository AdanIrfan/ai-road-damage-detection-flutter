# RoadWatch Flutter app (`flutter_app/`)

One Flutter codebase for **Android, iOS and Web** that replaces the React frontend in
`frontend/`. It talks only to the existing Node.js main backend (`backend/api/`) through the same
`/api/v1` endpoints, the same cookie-based session (with CSRF and refresh-token rotation) and the
same chat WebSocket. The backend, database and AI service are unchanged.

Design, security model and the React → Flutter feature map: [`docs/flutter-migration.md`](../docs/flutter-migration.md).

## 1. Toolchain

| Tool | Version used | Notes |
|---|---|---|
| Flutter / Dart | 3.50.1 / 3.14.0 | stable channel |
| JDK | Temurin 21 | Android builds |
| Android SDK | command-line tools + platform-tools; Gradle installs the platform, build-tools and NDK it needs | licences must be accepted (`sdkmanager --licenses`) |
| Xcode + CocoaPods/SwiftPM | **macOS only** | required for iOS builds |

On the development WSL machine everything is installed in user space under `~/opt`; load it with:

```bash
. ~/opt/flutter-env.sh      # sets PATH, JAVA_HOME, ANDROID_HOME
```

## 2. Configuration (`--dart-define`)

| Name | Default | Purpose |
|---|---|---|
| `API_BASE_URL` | web: the page's own origin; Android: `http://10.0.2.2:3000`; iOS: `http://localhost:3000` | Origin of the main backend |
| `WEB_ORIGIN` | `http://localhost:5173` | Native apps only: the `Origin` sent with the chat WebSocket handshake. Must be listed in the backend's `CORS_ORIGIN` |

The app contains no secrets. Never put keys or passwords in `--dart-define`.

## 3. Run

Start the backend and AI service as described in the main [README](../README.md) (API on
`http://localhost:3000`). Then, from `flutter_app/`:

```bash
flutter pub get

# Web (Chrome) – port 5173 is already in the backend's default CORS allow-list
flutter run -d web-server --web-port 5173 --dart-define=API_BASE_URL=http://localhost:3000

# Android emulator (debug builds allow http:// to the dev machine)
flutter run -d emulator-5554                      # uses http://10.0.2.2:3000

# Android phone on the same Wi-Fi (backend must listen on the LAN and be reachable)
flutter run -d <device-id> --dart-define=API_BASE_URL=http://<your-pc-lan-ip>:3000 --dart-define=WEB_ORIGIN=http://localhost:5173

# iOS simulator / device (macOS only)
flutter run -d <ios-device> --dart-define=API_BASE_URL=http://<your-mac-or-server>:3000
```

> **WSL note:** a phone cannot reach a backend inside WSL2 directly. Use Windows port forwarding
> (`netsh interface portproxy`) or WSL "mirrored" networking, or run the backend on a reachable host.

## 4. Build

```bash
flutter build web --release --dart-define=API_BASE_URL=https://api.example.org   # → build/web
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.org   # → build/app/outputs/flutter-apk/
flutter build ipa --dart-define=API_BASE_URL=https://api.example.org             # macOS + Apple developer account
```

- **Web hosting:** serve `build/web` with a single-page-app fallback (`try_files $uri /index.html`)
  so deep links such as `/admin/reports?status=SUBMITTED` survive a reload. Best: the same origin
  as `/api` behind one reverse proxy (then leave `API_BASE_URL` empty). Local test server:
  `python3 tool/serve_web.py 5174 build/web`.
- **Release signing:** Android release builds are still signed with the debug key (Flutter
  template); create an upload key before publishing. iOS needs a signing team in Xcode.
- **Production:** HTTPS only (session cookies are `Secure` in production). Debug-only cleartext is
  configured in `android/app/src/debug/AndroidManifest.xml`; iOS allows HTTP only for local networking.

## 5. Tests

```bash
flutter analyze
flutter test                         # unit + widget tests (no network)
tool/run_e2e.sh                      # real backend + AI service on ports 3100/8100, app_test schema
```

`tool/run_e2e.sh` refuses to start if its ports are busy, uses only the `app_test` schema, creates a
throw-away admin with the CLI and runs `test/e2e/` (the app's own API client, repositories and chat
client against the real backend, with the native cookie-jar session).

## 6. Platform permissions

| Platform | Permissions / settings |
|---|---|
| Android | `INTERNET`, `CAMERA`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` (camera and GPS hardware optional) |
| iOS | `NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSMicrophoneUsageDescription` (no audio is recorded) |
| Web | camera and location need HTTPS or `localhost` and the user's permission |
