# RoadWatch — Testing strategy (audit of 2026-12-04)

Scope: branch `feature/flutter-migration` (HEAD `840e9c1`, clean tree at the start). Results are in
[`testing-results.md`](testing-results.md); the resumable checklist is in
[`testing-progress.md`](testing-progress.md).

## 1. Architecture overview (as verified in the code)

```text
 Flutter app (Web / Android / iOS)  ──HTTPS + cookies──►  Main backend (Node 24, Express 5, TS)  ──Prisma──►  PostgreSQL 18
 React app (frontend/, retained)    ──WebSocket /api/v1/chat/ws──►      │
                                                                       └──HTTP + X-AI-Service-Key──►  AI service (FastAPI, YOLOv8 best.pt)
```

| Layer | Implementation (verified) |
|---|---|
| **Flutter frontend** | `flutter_app/lib`: `ApiClient` (dio; the only HTTP client: CSRF header, single-flight refresh + one retry on 401), platform session transport (web: browser cookies `withCredentials`; native: `cookie_jar` persisted in `flutter_secure_storage`), Riverpod `AuthController` (`GET /auth/me` on start), go_router with a pure `authRedirect` guard (role per path, forced password change, safe `from` return path), `ChatSocketClient` (reconnect/backoff, idempotent resend), feature screens per role. |
| **React frontend** | `frontend/` (React 19 + Vite) — retained until parity is approved; same API. |
| **Main backend** | `backend/api/src`: route → controller → service → Prisma; zod validation for every body/params/query; Helmet, strict CORS allow-list, signed double-submit CSRF, httpOnly cookie JWT (15 min) + rotating refresh token (7 days, family revocation on reuse), Argon2id, per-request account re-check, `requireRole`, `requirePasswordChanged`, rate limits, structured JSON logs with request ids. |
| **AI service** | `backend/ai/app`: FastAPI, model loaded once at startup (missing weights → startup error), `POST /v1/detect` (service key checked before the body is read; Pillow decode with pixel limits; inference in a worker thread behind a lock), `GET /health`. Class names read from the model. |
| **Database** | PostgreSQL via Prisma 7 (`PrismaPg` adapter). Tables: users, otp_codes, refresh_tokens, reports, report_images, ai_detections, report_status_history, report_assignments, repair_updates, repair_photos, conversations, chat_messages, notifications. Tests use the isolated schema `app_test`. |
| **Authentication flow** | Register (name, E.164 mobile, password) → OTP by SMS (mock in development; HMAC-hashed, 10 min, 5 attempts, 60 s resend cooldown, 5/hour) → ACTIVE → login → cookies `access_token` (`/api`), `refresh_token` (`/api/v1/auth`), `csrf_token`. Admins only by CLI; engineers by admins with a temporary password that must be changed. |
| **Image upload / processing** | multer (memory, 10 MB) after auth + role + CSRF + rate limit → magic-byte type check (JPEG/PNG) → private original (EXIF kept) + sharp display copy (oriented, metadata stripped) → random UUID keys, mode 0600 → served only through authorised endpoints. |
| **AI inference workflow** | Backend sends the display copy to the AI service; the response is zod-validated (shape, class list, boxes inside the image, size match). Any failure → report saved with `aiStatus=FAILED`, no detections, no severity. Severity is computed in the backend: Σ areaFraction × confidence × classWeight → LOW/MEDIUM/HIGH; no detections → none. Admins can retry a failed analysis. |
| **Admin / engineer workflows** | Report status `SUBMITTED → UNDER_REVIEW → ACCEPTED/REJECTED/DELAYED`, `DELAYED → …`, `ACCEPTED → COMPLETED` only by admin confirmation; repair status `PENDING → WORKING → COMPLETED` (≥ 1 photo of the current attempt), reopen → new attempt; (re)assignment → new attempt; "needs more work" note; `expectedAttempt` guards stale actions (409). |
| **External integrations** | SMS: provider-agnostic interface, **mock only** (production refuses to start). Maps: OpenStreetMap tiles. No other external services. |

## 2. Feature inventory (status at the start of the audit)

Legend: **V** implemented and verified by existing automated tests; **I** implemented, not covered by
an automated check; **P** partially implemented; **M** missing; **C** cannot verify here.

| Feature | Status | Evidence |
|---|---|---|
| Citizen registration + OTP (API) | V | `auth.test.ts`, Flutter e2e |
| Registration / OTP **screens** in a browser | I | migration doc: "screens Built" — to be tested in this audit |
| Login / logout / session restore / refresh rotation | V | `auth.test.ts`, `api_client_test.dart`, e2e |
| Role-based access (backend) | V | admin/report/engineer/chat tests |
| Role guards (Flutter) | V | `router_test.dart` |
| Gallery report + map pick + EXIF verification | V | `reports.test.ts`, e2e, previous web check |
| Live camera + GPS | I / C | needs a real camera and GPS (cannot be fully verified here) |
| AI detection + severity (real model) | V (pothole only) | manual run in Phase 3; crack classes never exercised in the app |
| AI failure → FAILED, no fake results | V | `reports.test.ts`, browser check Phase 6 (React) |
| Admin dashboard, list, search, filters, sort | V (API) / partially in Flutter web | `adminReports.test.ts`, previous web check |
| Review / accept / severity / assign in Flutter | V | previous web check, e2e |
| **Reject / delay / keep delayed in the Flutter UI** | I | not exercised in a browser — to be tested |
| **Reassignment in the Flutter UI** | I | to be tested |
| **Retry failed analysis in the Flutter UI** | I | to be tested |
| Engineer start / photo / complete / reopen / notes | V | `engineerJobs.test.ts`, e2e |
| Admin feedback + confirmation | V | backend tests, e2e |
| Engineers never see citizen identity / EXIF | V | backend tests, e2e |
| Chat (WebSocket) | V | `chat.test.ts`, `chat_socket_test.dart`, previous web check |
| In-app notifications | V | `notifications.test.ts`, widget tests |
| Analytics, map, CSV | V | `analytics.test.ts`, e2e |
| SMS to citizens | P | mock provider only; no real provider (by decision) |
| Priority, duplicate-merge, chat extras | M | not in scope (CLAUDE.md) |
| Android on a device/emulator, iOS | C | no device, no macOS |
| Model evaluation on RDD2022 | M → attempted in this audit | owner's data found in `Downloads/archive/RDD_Combined` |

## 3. Strategy per layer

### A. Flutter app
1. Static analysis (`flutter analyze`), unit + widget tests (`flutter test test/core test/data test/widgets`).
2. Real-backend data-layer e2e (`tool/run_e2e.sh`: own API 3100 + AI 8100, schema `app_test`).
3. **Browser tests of the release web build** with Playwright (Chromium 159, Linux headless), driven
   through Flutter's semantics tree (accessible roles/labels), against the real API + AI service +
   `app_test`. Desktop (1366×900) and phone (390×844) viewports; console errors and failed network
   requests are collected; Flutter's overflow messages are caught from the console.
4. Android: `flutter build apk --debug` only (no emulator/device in WSL2).

### B. Backend API
1. `npm run typecheck`, `NODE_OPTIONS=--throw-deprecation npm test` (224 tests, `app_test`), `npm run build`.
2. Black-box HTTP probes against the running test API (security scenario 4): unauthenticated access,
   cross-role access, IDOR on reports/images, CSRF missing/forged, malformed ids/payloads, invalid
   coordinates, disguised files, stale `expectedAttempt`, duplicate/concurrent actions.

### C. AI service
1. `pytest` (15 tests incl. the real model load).
2. Black-box probes of the running service: health, missing/wrong key, empty/non-image/unsupported
   formats, oversized pixels, class mapping, box validity on real road images.
3. Offline validation of `best.pt` on the owner's RDD val split (1,805 images, read-only, labels
   copied to the scratchpad; mapping checked visually). Reported with its limits — the split may be
   the one used for model selection during training, so it is **not** an independent test set.

### D. Database
Covered by the backend suite (isolated `app_test` schema, truncated between tests) plus direct
read-only SQL checks of `app_test` after the browser workflows (status history, attempts, photos,
assignments, notifications consistent with what the UI showed). The `public` schema is never touched.

## 4. Safety rules for this audit
- Only `app_test`; own ports (API 3100, AI 8100, web 5174); never stop processes not started here.
- Test accounts use fictional `+1 202-555-01xx` numbers; test records are created only in `app_test`.
- No schema changes, no migrations beyond `migrate deploy` of committed ones to `app_test`, no
  commits, no pushes, no new project dependencies (Playwright and the Chromium libraries live in the
  session scratchpad only).
