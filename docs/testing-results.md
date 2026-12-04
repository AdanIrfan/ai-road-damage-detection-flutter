# RoadWatch — Testing results (audit of 2026-12-04)

Branch `feature/flutter-migration`, starting point `840e9c1` (clean tree). Strategy and architecture:
[`testing-strategy.md`](testing-strategy.md). Resumable checklist: [`testing-progress.md`](testing-progress.md).

Everything below was **executed** in this session unless it is marked NOT TESTED or BLOCKED. All
data-changing tests ran against the isolated `app_test` schema on the audit's own ports (API 3100,
AI 8100, web 5174). The `public` schema and the owner's dev stack were never touched. Nothing was
committed or pushed.

## 1. Summary

| Area | Tests executed | Passed | Failed | Not tested |
|---|---:|---:|---:|---:|
| Flutter (analyze + unit/widget + real-backend e2e) | 1 + 61 + 14 | 76 | 0 | iOS, Android device |
| Backend API (typecheck + `node:test` suite + build) | 1 + 224 + 1 | 226 | 0 | — |
| AI service (pytest + black-box probes + RDD val run) | 15 + 9 + 1 | 25 | 0 | — |
| Database (backend DB tests + direct SQL checks after browser runs) | covered in 224 + 13 | 13 SQL | 0 | — |
| Security (black-box HTTP probes + browser access checks) | 57 + 5 | 62 | 0 | — |
| End-to-end (black-box workflow/failure probes + browser workflows) | 29 + 43 | 72 | 0 | physical phones |
| Browser/UI (layout sweeps, chat, analytics) | 24 | 24 | 0 | Safari, Firefox |

"Passed" is the final state. During the audit **3 defects were found and fixed** (each with a
regression test that fails on the old code), and several of the audit's own scripts needed
corrections (wrong selectors, a rate limit hit by the probes themselves); those are not app failures
and are listed in §7.

**Overall status: PARTIALLY VERIFIED.** All automated suites pass and the whole citizen → admin →
engineer → admin → citizen workflow was verified in a real browser against the real API, AI service
and database. Not verified: Android/iOS on a device or emulator, real camera/GPS hardware, real SMS,
Safari/Firefox.

| Question | Answer |
|---|---|
| Full citizen-to-admin-to-engineer workflow verified? | **PASS** (browser, Flutter web release build, incl. rework attempt 2) |
| Flutter Web verified? | **PASS** (Chromium 159 headless, 1366 px and 390 px) — other browsers NOT TESTED |
| Android verified? | **PARTIALLY VERIFIED** — debug APK builds (§6); never run on a device/emulator |
| iOS verified? | **NOT TESTED** (needs macOS + Xcode) |
| Real AI inference verified? | **PASS** — real `best.pt` in the app flow for all four classes; offline RDD val run (§5) |
| Database persistence verified? | **PASS** — backend DB suite + direct read-only SQL after browser runs |

## 2. Commands executed and results

| # | Command (directory) | Result |
|---|---|---|
| 1 | `npm run typecheck` (backend/api) | PASS (baseline and final) |
| 2 | `NODE_OPTIONS=--throw-deprecation npm test` (backend/api) | **224/224 PASS, 0 skipped** (baseline and final) |
| 3 | `npm run build` (backend/api) | PASS |
| 4 | `.venv/bin/python -m pytest -q` (backend/ai) | **15/15 PASS** (baseline and final) |
| 5 | `flutter analyze` (flutter_app) | No issues (baseline and final) |
| 6 | `flutter test test/core test/data test/widgets` | baseline **54/54**, final **61/61** (7 new regression tests) |
| 7 | `tool/run_e2e.sh` (real API + AI + `app_test`) | **14/14 PASS** (baseline and final) |
| 8 | `flutter build web --release --no-wasm-dry-run` | PASS (≈ 83 s). See §6 for the Wasm dry-run note |
| 9 | `flutter build apk --debug` | PASS (93 s); not run on a device |
| 10 | `npm run build` (frontend, React) | PASS (chunk-size warning only) |
| 11 | `node security.mjs` + `recheck.mjs` (black-box probes, scratchpad) | **95/95 PASS** (3 first hit the 10/hour report limit, re-run with a fresh citizen) |
| 12 | Playwright browser scenarios (scratchpad scripts, see §4) | all PASS after fixes |
| 13 | Ultralytics `model.val` on the owner's RDD val split (scratchpad script) | completed, §5 |

Tooling note: Playwright 1.66 (already in the npm cache) with Playwright's Chromium 159. Three
system libraries it needs (nspr, nss, alsa) were extracted with `apt-get download` + `dpkg -x` into
the session scratchpad and loaded with `LD_LIBRARY_PATH` — no system change, no project dependency.

## 3. Defects found and fixed

| ID | Severity | Problem | Root cause | Fix | Regression test |
|---|---|---|---|---|---|
| D1 | Medium (accessibility) | Every form field appeared twice to assistive technology: a non-editable "text field" with the label (a disabled `<input aria-label="Password">` on the web) and the real, editable field with **no name**. Screen readers met an unlabelled password box (also affects TalkBack on Android). | `AppTextField` wrapped `TextField` in `Semantics(label:, textField: true)`, which creates its own text-field node. | `lib/shared/widgets/ui.dart`: `MergeSemantics` puts the label on the field's own node; the show/hide-password button is drawn over a reserved suffix space outside the merged subtree so it stays a separate button. Visually unchanged (screenshots compared). | `test/widgets/text_field_semantics_test.dart` (3 tests; all fail on the old code) |
| D2 | High (accessibility) | The 6-digit OTP field could not be used with a screen reader or keyboard on the web: it was exposed only as a **disabled** input and Tab skipped it — registration could not be completed with assistive technology. | `OtpInput` hid the real `TextField` with `Opacity(0)` (which drops its semantics by default) under a non-editable `Semantics(textField: true)` wrapper. | `lib/features/auth/otp_input.dart`: `Opacity(alwaysIncludeSemantics: true)`, label merged onto the real field, box-tap gesture excluded from semantics. Verified in the browser: code typed through the accessible field, auto-submits, account verified. | same file, OTP test (fails on old code: field disabled) |
| D3 | Medium (error handling) | Starting the app while the server was unreachable (offline phone, server down, 5xx) showed the **login form as if the user were logged out**, with no connectivity message; logging in then failed too. The session itself was still valid. (The React app behaves the same way.) | `AuthController` mapped every non-401 error of the start-up `GET /auth/me` to `Anonymous`. | New auth state `ServerUnreachable` (network error or 5xx) in `lib/core/auth/auth_controller.dart`; the router never redirects in that state (`app_router.dart`); both route gates show `ServerUnreachablePage` ("Cannot reach the server" + **Try again**, `ui.dart`). A real 401 still means logged out. Verified in the browser: offline start → retry page → stays while offline → recovers to "Your reports". | `test/widgets/server_unreachable_test.dart` (2), `test/core/router_test.dart` (+1) |

No backend, database, Prisma or AI-service code was changed.

## 4. End-to-end and browser results (real Flutter web build + real API + real AI + PostgreSQL `app_test`)

### Scenario 1 — Citizen (PASS)
- Registration validation (password mismatch message); registration → mock-SMS OTP typed into the OTP field → automatic verification → "Your mobile number is verified" → login → empty dashboard.
- Gallery report through the 3-step wizard (file chooser, "Go to my location", map tap): EXIF photo → **Photo location matches, 0 m** (VERIFIED).
- Four **real RDD road photos** (one per labelled class) submitted through the UI: the app showed *Pothole*, *Longitudinal crack*, *Alligator crack + Transverse crack*, *Transverse crack* with boxes, confidences and "Estimated low/medium" — first in-app exercise of the three crack classes. No EXIF → "No location in photo", flagged, not rejected.
- **Live camera + GPS** (Chromium fake camera, emulated position): ±12 m accepted; ±350 m shows the low-accuracy warning and is flagged for the admin (`location_needs_review = true`).
- Report detail and history; logout. No JavaScript errors.

### Scenario 2 — Admin (PASS)
- Dashboard (pipeline, attention queues, severity mix, recent), AI status pill, report list, search (4/4 expected matches), quick views, filters panel, report detail (citizen identity visible to admin, duplicate hints, severity breakdown 4.2 % × 51 % × 1.0 = 0.021 matches the formula).
- Start review → Accept; severity correction to High (estimate LOW kept, DB `admin_severity=HIGH`, `ai_severity=LOW`).
- Reject: empty reason blocked ("Reason is required.", nothing sent); reject with reason → REJECTED.
- Delay with reason → Keep delayed with a new reason (history DELAYED→DELAYED with the note) → Accept.
- Create engineer in the UI; assignment dialog ranks by open jobs, warns about the temporary password, omits the deactivated engineer; assign → attempt 1; **reassign → attempt 2** (DB: reason and previous engineer recorded).

### Scenario 3 — Engineer and rework (PASS)
Forced password change on first login → "My jobs" → job page (no citizen name, mobile or EXIF) →
Start work → "Mark completed" refused without a photo with the explanation → note → photo (1 of 5) →
completed → admin sees "awaiting confirmation" (report still Accepted) → **Needs more work** → the
engineer sees the request → **Reopen as attempt 2** → the attempt-1 photo does not count (0 of 5) →
photo → completed → admin **Confirm completion** → report Completed → job in engineer history →
citizen sees Completed without the engineer's name → the previous engineer of a reassigned job sees
"This job is not (or no longer) assigned to you" (API 404).
DB check: `repair_attempt=2`, one photo per attempt, 6 repair updates in order, history note "Repair
attempt 2 confirmed.", 16 notifications fanned out to the right roles (both admins), mock SMS only for
Accepted and Completed.

### Scenario 4 — Authentication and security (PASS, 62 checks)
Black-box HTTP (57): unauthenticated access (7 endpoints → 401); citizen/engineer on admin endpoints
(10 → 403) and on each other's APIs; IDOR on another citizen's report and photo (404), anonymous photo
(401), unassigned engineer (404); no storage keys/EXIF/hashes in citizen responses; CSRF missing,
forged, or from another session (403); foreign Origin (403); privilege escalation through extra
`role` fields (400); tampered JWT, re-signed role, `alg=none` (401); refresh rotation and **reuse
revokes the whole family**; refresh token dead after logout; identical response for wrong password
and unknown number; wrong OTP, 5-attempt lockout, unverified login (403), resend cooldown (429);
deactivation takes effect immediately; admin cannot change repair status; another engineer cannot
touch the job. Login (10/15 min per IP) and report (10/hour) rate limits both fired during the audit.
Browser (5): citizen → `/admin/*` and `/chat` redirected, engineer → `/admin/analytics` redirected,
admin → citizen pages redirected, previous engineer blocked.
Not black-box tested: OTP **expiry** and access-token **expiry** (need a 10/15-minute wait) — covered
by the backend suite with a test clock.

### Scenario 5 — Failure handling (PASS)
- AI service stopped: report still saved (`ai_status=FAILED`, `ai_error_code=unavailable`, 0 detections, no severity); citizen sees "Analysis unavailable"; admin pill "AI service offline"; Retry while down → "The automatic analysis failed again." (still FAILED); after restarting the AI → detections + LOW severity, report status unchanged, no status-history row (by design).
- Invalid input (black-box): latitude 91 / longitude −181 / "abc", missing location, missing image, text disguised as JPEG (415), GIF (415), truncated JPEG, live camera without accuracy, unknown capture method, 1001-character description, 10.5 MB file (413), malformed id, path traversal, SQL-like filter, invalid JSON, oversized page size — all refused with the documented codes and no internal details.
- Workflow integrity: decision before review (409), simultaneous double Accept (exactly one 200), PENDING→COMPLETED, wrong `expectedAttempt` (409), PENDING via API (400), completion without photo (409), non-image repair photo (415), confirm/feedback before completion (409), deactivated engineer not assignable.
- Network interruption in the browser: list load → "Cannot reach the server" + Try again recovers; submission → error, retry creates **exactly one** report; app start while offline → retry page (D3).

### Browser/UI (PASS)
390 × 844 sweep, no sideways scroll, no error views: citizen 5 pages, admin 9 (dashboard, reports,
detail, map, analytics, engineers, chat, notifications, profile), engineer 5. Desktop 1366 × 900:
all workflow screens above. Chat: admin → engineer live delivery, reply delivered live, `<b>` shown as
text. Analytics renders with real data. No JavaScript errors in any final run.
Not measurable in a release build: Flutter's RenderFlex overflow messages (debug-only); widget tests
cover several screens at 390 px instead.

## 5. AI model — offline validation on the owner's RDD data

- Data: `C:\Users\…\Downloads\archive\RDD_Combined`, `val` split, **1,805 images, 3,840 boxes** (read-only; labels copied to the scratchpad). The label ids were checked visually against the model's class order before running.
- Command: Ultralytics 8.4.212 `model.val(imgsz=640, conf=0.001, iou=0.7, device='cpu')` on `backend/ai/weights/best.pt` (SHA-256 prefix `676c82da`). CPU ≈ 206 ms/image.

| Class | Images | Boxes | Precision | Recall | mAP50 | mAP50-95 |
|---|---:|---:|---:|---:|---:|---:|
| all | 1805 | 3840 | 0.617 | 0.538 | **0.552** | **0.282** |
| longitudinal_crack | 394 | 547 | 0.639 | 0.559 | 0.596 | 0.317 |
| transverse_crack | 219 | 364 | 0.525 | 0.588 | 0.542 | 0.243 |
| alligator_crack | 672 | 849 | 0.688 | 0.746 | 0.762 | 0.447 |
| pothole | 849 | 2080 | 0.615 | **0.260** | 0.308 | 0.121 |

Limits (important for the FYP report): the checkpoint records training with `split: val` on a copy
at `/tmp/rdd640/data.yaml`; this val split is therefore very probably the split used for model
selection during training, **not an independent test set**, and the numbers may be optimistic. These
are standard COCO-style metrics from one run, not a field accuracy claim. The pothole recall (0.26)
stands out and is worth investigating later (many small/ambiguous boxes; 2,080 instances).
Side effect, reverted: Ultralytics resolved the symlink and wrote a new `labels/val.cache` into the
dataset folder; it was created by this run (15:33) and deleted afterwards. Nothing else was written there.

## 6. Build results

| Build | Result |
|---|---|
| Backend `npm run build` | PASS |
| React `npm run build` | PASS (chunk-size warning) |
| Flutter web release | PASS with `--no-wasm-dry-run`. The **default** build also runs a Wasm "dry run" that needed > 2.8 GB RAM and swapped for 20+ minutes on this 3.7 GB VM; it was stopped. Environment limitation, not an app defect. |
| Flutter APK debug | **PASS**: `flutter build apk --debug` built `app-debug.apk` (212 MB, 93 s, inside the git-ignored `build/`). It was never installed or run on a device or emulator. |

## 7. Audit-script issues (not app defects)
Wrong guessed button names, a cookie-header ordering bug in the probe client, a script that kept the
network blocked after a failed step (its citizen 390 px results were discarded and re-run), a saved
password written before the change succeeded, Chromium's emulated geolocation carrying a stale
timestamp (the app correctly ignores positions older than the camera step; the test re-issues a fresh
fix), and the login/report rate limits being hit by the probes (the test API was restarted to reset
its in-memory limiter).

## 8. Remaining issues (not fixed)

| Severity | Issue | Why not fixed / next step |
|---|---|---|
| Low (a11y) | `LinkText` renders `<a>` **without `href`** on the web, so screen readers announce "Create an account", "Try again" etc. as plain text (keyboard Tab + Enter works). | Shared widget used in 12+ places; giving navigation links a `linkUrl` and action links button semantics is a design-level change for the owner to approve. |
| Low (a11y) | After a quick view clears the search, the unfocused search field's accessibility value stays stale (the drawn field is empty). | Flutter web engine behaviour; no app logic error. |
| Low | A report photo whose stored file is missing returns a generic 500 (logged server-side, nothing leaked). Seen only for rows the backend test suite leaves in `app_test` after deleting its temporary upload folder. | Arguably correct for lost storage; could return 404 `IMAGE_NOT_FOUND` if preferred. |
| Low | Turnaround figures are rounded to 0.1 h (6 min), so minute-scale values look odd (e.g. median 12 min, average 6 min). | Irrelevant at real (hours/days) timescales. |
| Info | OSM public tile servers are used; flutter_map prints its usage-policy notice in debug. | Check the OSM tile policy before production. |
| Info | Android release builds use the debug signing key. | Known (migration doc). |

## 9. Not tested (and how to verify manually)

| Item | Reason | Manual steps |
|---|---|---|
| Android app on a phone/emulator | No device; WSL2 | `flutter run -d <device> --dart-define=API_BASE_URL=http://<PC-LAN-IP>:3000` (backend `CORS_ORIGIN` must include `WEB_ORIGIN`); log in as each role; submit a live-camera report outdoors (check accuracy ±m and that the camera preview works); submit a gallery photo with location (Android may strip GPS → expect "No location in photo"); kill and reopen the app (session must survive, secure cookie jar); switch on airplane mode and open the app (expect the new "Cannot reach the server" page, then Try again). Enable TalkBack and check the login and OTP fields are announced with their labels. |
| iOS | Needs macOS + Xcode | Same steps as Android on an iPhone. |
| Real camera/GPS hardware on the web | Headless browser | Open the web app on a phone over HTTPS (or `localhost` port-forward), use "Take a photo now" outdoors. |
| Real SMS | No provider selected (by decision) | — |
| Safari / Firefox | Not installed | Run Scenario 1–3 manually in each. |
| OTP/session expiry end to end | Would need 10–15 min waits | Request an OTP, wait 11 min, enter it → "expired"; stay idle 16 min on any page, then act → silent refresh keeps you signed in. |
| Screen-reader announcement (real NVDA/VoiceOver/TalkBack) | Only the semantics tree was checked | Turn on a screen reader and tab through login, registration, OTP and the report wizard. |
