# Testing progress checklist (audit started 2026-12-04)

Resume from the first unchecked item. Results are recorded in `docs/testing-results.md`.

## Phase 1 — Understand the project
- [x] Inspect repo, docs, manifests, routes, schema, auth, AI service, tests, env, git state

## Phase 2 — Baseline status
- [x] Feature inventory (in testing-strategy.md §2)
- [x] Baseline: backend typecheck PASS, test 224/224 PASS (build: final phase)
- [x] Baseline: AI pytest 15/15 PASS
- [x] Baseline: flutter analyze clean, flutter test 54/54 PASS
- [x] Baseline: Flutter e2e 14/14 PASS
- [ ] Baseline: flutter build web

## Phase 3 — Strategy
- [x] docs/testing-strategy.md

## Phase 4 — Automated tests + gap-filling tests
## Phase 5 — End-to-end scenarios 1–5
## Phase 6 — Browser (manual-style) testing
## Phase 7 — Fix + verify defects
## Phase 8 — Final verification
## Phase 9 — docs/testing-results.md + final report

## Log
- Browser tooling: Playwright 1.66 from ~/.npm/_npx/9833c18b2d85bc59 + Chromium 159 (~/.cache/ms-playwright/chromium-1255); missing libs (nspr, nss, asound) extracted to scratchpad chromelibs/root, use LD_LIBRARY_PATH. Scratchpad may be wiped: re-run apt-get download + dpkg -x.
- RDD val evaluation started (scratchpad rddval/, script scripts/evaluate.py); class mapping visually checked.
- Phase 4/5 assets (scratchpad e2e/): client.mjs (cookie+CSRF client), security.mjs (black-box probes), browser.mjs (Playwright helpers). Real RDD val photos per class in scratchpad photos/.
- NOTE: Ultralytics wrote a NEW file `Downloads/archive/RDD_Combined/labels/val.cache` (it resolved the symlink). Remove only that file after the eval; record in results.
- [x] RDD val evaluation done (mAP50 0.552, mAP50-95 0.282; pothole recall 0.26). Cache file removed from Downloads.
- [x] Builds: backend `npm run build` PASS, React `npm run build` PASS, Flutter web release PASS (needs `--no-wasm-dry-run` on this 3.7 GB VM; default dry run swapped for 20+ min).
- [x] Security/failure/AI black-box probes: 95/95 PASS (security.mjs + recheck.mjs). Login limiter 10/15 min per IP: restart own API between suites.
- Stack: API 3100/AI 8100 pgids in scratchpad stack/pids.txt; web server 5174 pid there; admin creds in stack/admin.env (test only).
- [ ] Browser scenarios (next)
- [x] DEFECT-1 (Medium, a11y) AppTextField: duplicate non-editable labelled text-field node; real field unnamed. FIXED in lib/shared/widgets/ui.dart (MergeSemantics + reveal button overlay). Regression test test/widgets/text_field_semantics_test.dart (fails on old code, passes now). flutter test 57/57.
- [x] DEFECT-2 (High, a11y) OtpInput: real field hidden by Opacity(0) semantics + non-editable wrapper → screen-reader/keyboard users cannot enter the code on web. FIXED lib/features/auth/otp_input.dart; regression test added (same file).
- [x] Browser citizen: register + OTP + login + empty state; gallery report EXIF VERIFIED; 4 real RDD photos (all 4 classes detected in-app); live camera (fake cam + emulated GPS) 12 m and 350 m (flagged). No console errors.
- [x] Browser admin: dashboard, list, search, quick view, filters, detail (duplicates, severity breakdown), accept, severity override, reject (empty reason blocked), delay → keep delayed → accept, create engineer, assign, reassign (attempt 2). DB verified via scratchpad q.sh (read-only, app_test).
- Observations (Low, not fixed): missing upload file → 500 generic; stale a11y value of search box after quick view (Flutter engine).
- [ ] Engineer scenario + rework + confirm + citizen completed view (next)
- [x] Browser engineer: forced password change, job page (no citizen data), start, no-photo block, note, photo, complete; admin "needs more work"; reopen attempt 2 (old photo does not count); complete; admin confirm; history; citizen Completed; previous engineer blocked ("no longer assigned"). DB verified (attempts, photos, updates, history, notifications, mock SMS).
- [x] Browser: AI down → FAILED saved honestly, AI offline pill, retry fails safely, retry succeeds after restart (status unchanged, no history row). Admin+engineer 390 px sweep 14 pages PASS; role redirects PASS. Citizen 390 sweep INVALID (script left network blocked) → redo.
- [x] DEFECT-3 (Medium, error handling) offline/5xx at start-up showed login form as if logged out. FIXED: ServerUnreachable auth state + retry page (auth_controller.dart, app_router.dart, ui.dart). Tests: test/widgets/server_unreachable_test.dart, router_test.dart (fails on old code).
- [x] Browser: fix-3 verified (offline start → retry page → recovers); network drop on list (error + retry recovers) and on submission (error; retry creates exactly 1 report); citizen 390 px sweep 5 pages; citizen→/admin redirect; chat live both ways (HTML as text); analytics desktop.
- Observations (Low): LinkText renders <a> without href (not announced as link; keyboard works); turnaround rounded to 0.1 h.
- [x] Phase 8 final verification: backend typecheck PASS, tests 224/224, build PASS; AI pytest 15/15; flutter analyze clean, flutter test 61/61, e2e 14/14, web release PASS, apk debug PASS. git status: only the expected 5 modified + 5 new files; no secrets/artifacts.
- [x] Phase 9: docs/testing-results.md written. Stack, web server and manual AI service stopped (ports 3100/8100/5174 free). AUDIT COMPLETE — nothing committed.
