# Flutter migration (React → Flutter for Android, iOS and Web)

Branch: `feature/flutter-migration` (from `026f98f`, the Phase 6 commit). The React app in
`frontend/` is untouched and still runs; the Flutter app lives in `flutter_app/`. The backend,
database, Prisma migrations and AI service are **unchanged** (no backend code was modified).

## 1. Decisions (approved by the owner, 2026-11-26)

| Decision | Choice | Why |
|---|---|---|
| Git history | Imported the 10 commits of `~/road-damage-fyp`, branch from `026f98f` | Keeps history and rollback |
| Native authentication | **Option A**: keep the httpOnly cookie session; phones keep the cookies in a Keychain/Keystore-backed cookie jar | No change to security-sensitive backend code; same CSRF, rotation and reuse detection |
| Folder | `flutter_app/` next to `frontend/`; swap only after parity | React keeps running during migration |
| Toolchain | Flutter 3.50.1 / Dart 3.14, JDK 21, Android SDK, all user-space under `~/opt` | No sudo on the WSL machine |

## 2. Architecture

```text
flutter_app/lib/
├── main.dart, app.dart        platform session transport + ApiClient → ProviderScope → MaterialApp.router
├── config/app_config.dart     API_BASE_URL / WEB_ORIGIN from --dart-define (no secrets in the app)
├── core/
│   ├── api/                   ApiClient (the only HTTP client), ApiError, CSRF, single-flight refresh,
│   │                          session_transport_{web,io}.dart (browser cookies vs secure cookie jar)
│   ├── auth/                  AuthController (Riverpod): GET /auth/me on start, logout, session end
│   ├── realtime/              ChatSocketClient (port of chatSocket.ts) + platform WebSocket connect
│   ├── routing/app_router.dart go_router with the React URLs and the React guards (pure authRedirect)
│   ├── platform/              location (geolocator), file export (web download / share sheet)
│   ├── format/                labels and wording, severity explainer (explains stored scores only)
│   └── theme/                 Civic Ink tokens, light + dark semantic colours
├── data/models, data/api      typed models (strict parsing) and one repository per API area
├── shared/widgets, layout     Civic Ink components, report widgets, maps, adaptive shell
└── features/                  auth, public, profile, citizen, admin, engineer, chat, notifications
```

- **State:** Riverpod for app-wide state and dependency injection (API client, auth, unread count);
  screens keep their own form/page state (like the React pages), which keeps them easy to read.
- **Routing:** go_router with path URLs (`/admin/reports?status=SUBMITTED` etc., same as React), so
  bookmarks and shared links keep working. The web server must fall back to `index.html` for unknown
  paths (see `tool/serve_web.py`; nginx: `try_files $uri /index.html`).
- **Material library:** Flutter 3.50 deprecates `package:flutter/material.dart` in favour of the
  `material_ui` package; the app uses `material_ui` (as do go_router and Riverpod).

## 3. Authentication and security (Option A in detail)

| | Web | Android / iOS |
|---|---|---|
| Where the session lives | Browser httpOnly cookies (unchanged) | `cookie_jar` persisted in `flutter_secure_storage` (iOS Keychain, Android Keystore-backed encryption) |
| How requests carry it | `BrowserHttpClientAdapter(withCredentials: true)` | `dio_cookie_manager` sends the cookies like a browser (domain, path, expiry, `Secure` only over HTTPS) |
| CSRF | Token from `GET /auth/csrf` kept in memory, sent as `X-CSRF-Token` | Same |
| Refresh | One single-flight refresh + retry on 401; Web Locks API across tabs (same lock name as React) | One single-flight refresh + retry on 401 |
| Chat WebSocket | Browser sends cookie + Origin itself | `Cookie` header from the jar + `Origin: WEB_ORIGIN` (an origin in the backend's CORS allow-list). The Origin check protects *browsers*; the JWT is still fully verified |
| Tokens readable by app code | Never | Only by the cookie manager inside the secure store; never logged or shown |

Other rules kept: no `localStorage` for tokens; photos only through authorised API calls and cached
**per logged-in user** (the cache is cleared when the account changes); chat text is plain text;
engineers never receive citizen identity or EXIF data (the backend leaves them out and the app has no
field for them); the login return path accepts only in-app paths (no open redirect).

Development networking:
- Web dev: `flutter run -d web-server --web-port 5173 --dart-define=API_BASE_URL=http://localhost:3000`
  (5173 is already in the backend's default CORS allow-list; `localhost:5173 → localhost:3000` is
  same-site, so the SameSite=Lax cookies are sent).
- Android emulator: the backend is `http://10.0.2.2:3000` (default for debug builds). Plain HTTP is
  allowed **only in debug builds** (`src/debug/AndroidManifest.xml`); iOS allows HTTP only for local
  networking (`NSAllowsLocalNetworking`). Production must use HTTPS (cookies are `Secure` there).

## 4. Feature parity checklist (React → Flutter)

Legend — **E2E**: real API + AI service (`tool/run_e2e.sh`); **Web**: scripted browser check of the
Flutter web build (headless Chrome over CDP, API on 3100, `app_test`); **W**: widget/unit test;
**Built**: implemented and compiled, not exercised by an automated check. Nothing here was tested on
a physical phone or on iOS.

| React route / feature | Flutter | Verified by |
|---|---|---|
| `/` landing page, redirect by role | `LandingScreen`, router | Web (390 px), W (guards) |
| `/login` (wrong password, unverified → OTP, return path) | `LoginScreen` | Web, W, E2E |
| `/register` + `/verify` (6-digit OTP, resend cooldown) | `RegisterScreen`, `VerifyOtpScreen`, `OtpInput` | E2E (API flow); screens **Built** |
| `/change-password` (forced temporary password) | `ChangePasswordScreen` | E2E (API), W (guard) |
| `/profile` (name, password change) for all roles | `ProfileScreen` | Web (open + logout) |
| `/notifications`, bell dropdown, mark read/all | `notifications/` | Web (phone), W, E2E |
| Citizen `/reports` (counts, chips, sort, list/map, pagination) | `CitizenDashboardScreen` | Web (390 + 1280 px), W (load error) |
| `/reports/new` gallery upload + map pick, EXIF kept | `NewReportScreen`, `GalleryPicker` | Web (file chooser + map tap + real analysis), E2E (EXIF VERIFIED) |
| `/reports/new` live camera + GPS (best reading of 30 s) | `LiveCameraCapture` | **Built only** (needs a real camera/GPS) |
| `/reports/:id` detections, estimated severity, location, reason, progress | `ReportDetailScreen` | Web, W, E2E |
| `/admin` dashboard (pipeline, map, attention, severity, recent), AI status | `AdminDashboardScreen`, `AiStatusPill` | Web |
| `/admin/reports` quick views, search, filters, sort in URL, deep-link reload | `AdminReportsScreen` | Web |
| `/admin/reports/:id` review, accept/reject/delay (reasons), keep delayed, severity, assign/reassign, needs more work, confirm, retry analysis, duplicates, 409 banner | `AdminReportDetailScreen` | Web (review/accept/assign), W (allowed actions, confirm attempt, reject reason), E2E (all actions except reject/delay/retry) |
| `/admin/map` | `AdminMapScreen` | Web |
| `/admin/analytics` + CSV export | `AdminAnalyticsScreen` | Web (charts + CSV download), E2E (counts) |
| `/admin/engineers`, `/admin/engineers/:id` (create, edit, (de)activate, jobs) | `EngineersScreen`, `EngineerDetailScreen` | Web (list, rename), E2E (create) |
| `/engineer` jobs (list/map), `/engineer/jobs/:id` (start, photos, complete, reopen, notes), `/engineer/history` | `engineer/` | Web (start work), W (photo rule, attempt), E2E (attempts 1 + 2, history) |
| Engineers never see citizen identity / EXIF | backend views + no fields in app | Web, W, E2E |
| `/chat` live messages, reconnect, idempotent resend, plain text | `ChatScreen`, `ChatSocketClient` | Web (both ways, HTML as text), E2E (native handshake), W (reconnect/backoff/4001/4003) |
| Session: httpOnly cookies, CSRF, silent refresh with rotation, logout | `ApiClient` + transports | Web (cookies httpOnly, nothing in web storage, logout), E2E (native jar, rotation), W |
| Role-based access | router + backend | Web (citizen/engineer redirected), E2E (403s) |

Not verified by any automated check (implemented): reject/delay dialogs end to end in a browser,
reassignment in the UI, retry of a failed analysis in the UI, OTP screens in a browser, live camera.

## 5. Test results (2026-11-27)

| Check | Result |
|---|---|
| `flutter analyze` | no issues |
| `flutter test` (unit + widget, no network) | 54 / 54 pass |
| `tool/run_e2e.sh` (real API + AI + PostgreSQL `app_test`) | 14 / 14 pass |
| Web browser check (21 checks, 3 roles, 390 / 1280 / 1366 px) | 21 / 21 pass, no JavaScript errors |
| Backend `npm run typecheck` + `NODE_OPTIONS=--throw-deprecation npm test` | 224 / 224 pass (backend unchanged) |
| AI service `pytest` | 15 / 15 pass |
| `flutter build web --release` | succeeds |
| `flutter build apk --debug` | succeeds (`build/app/outputs/flutter-apk/app-debug.apk`) |
| `flutter build apk --release` | succeeds (`app-release.apk`, 62.7 MB, debug-key signed). On the ~3.9 GB WSL VM the first attempt was OOM-killed; it passed with a lower Gradle heap (1.5 GB), one worker and in-process Kotlin compilation, set temporarily in `~/.gradle/gradle.properties` |

Bugs found and fixed by these checks: report reference crash on short ids; invalid map container in
cards; text fields without accessible labels; logout transition error; unread-count listener disposed
twice; citizen dashboard crash when the first load failed; landing header overflow on narrow phones;
chat messages invisible to screen readers; duplicate list alignment.

## 6. Platform limitations (honest status)

- **iOS:** configured (permissions, icons, ATS), **not built or run** — needs macOS + Xcode.
- **Android:** builds; **not run on an emulator or a phone** here (no device; WSL2). Camera, GPS,
  photo picker EXIF behaviour (Android 10+ may redact photo location) and the secure cookie store
  need a manual test on a real device.
- **Web:** tested in headless Chrome on Windows; not tested in Safari or Firefox, or on a phone browser.
- **Gallery EXIF on phones:** the app uploads picked files unchanged, but the platform pickers may
  strip location (Android Photo Picker, iOS) or return HEIC (refused by the backend). Such reports are
  flagged `NO_METADATA` for an admin, never rejected.
- **Release signing:** Android release builds still use the debug key (template); set up signing before publishing.
