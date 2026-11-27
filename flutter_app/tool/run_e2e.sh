#!/usr/bin/env bash
# End-to-end test of the Flutter data layer against the REAL backend and AI service.
#
# Safety:
#  - Starts its OWN API on port 3100 and AI service on port 8100, against the `app_test` schema
#    (the owner's dev stack usually runs on 3000/5173/8000 against `public`; it is never touched).
#  - Never prints .env values. Stops only the processes it started (by PID, never by port).
#
# Usage (from flutter_app/):  tool/run_e2e.sh
# Leaves the stack running with KEEP_RUNNING=1 (for browser checks); then stop it with the PIDs it prints.
# STACK_ONLY=1 only starts the API and AI service (implies KEEP_RUNNING=1); no admin, no tests.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
API_DIR="$ROOT/backend/api"
AI_DIR="$ROOT/backend/ai"
WORK="${E2E_WORK_DIR:-$(mktemp -d)}"
API_PORT="${E2E_API_PORT:-3100}"
AI_PORT="${E2E_AI_PORT:-8100}"
WEB_ORIGIN="${E2E_WEB_ORIGIN:-http://localhost:5174}"
mkdir -p "$WORK"

for port in "$API_PORT" "$AI_PORT"; do
  if ss -ltn "( sport = :$port )" | grep -q LISTEN; then
    echo "Port $port is already in use; refusing to start (it may be someone else's process)." >&2
    exit 1
  fi
done

# DATABASE_URL for the isolated test schema, derived from backend/api/.env without printing it.
DB_URL="$(grep -E '^DATABASE_URL=' "$API_DIR/.env" | head -1 | cut -d= -f2- | tr -d '"' | tr -d "'")"
if [[ -z "$DB_URL" ]]; then echo "DATABASE_URL missing in backend/api/.env" >&2; exit 1; fi
TEST_SCHEMA="${TEST_DATABASE_SCHEMA:-app_test}"
[[ "$TEST_SCHEMA" == *_test ]] || { echo "Test schema must end with _test" >&2; exit 1; }
if [[ "$DB_URL" == *"schema="* ]]; then
  DB_URL_TEST="$(printf '%s' "$DB_URL" | sed -E "s/schema=[^&]*/schema=$TEST_SCHEMA/")"
elif [[ "$DB_URL" == *"?"* ]]; then
  DB_URL_TEST="$DB_URL&schema=$TEST_SCHEMA"
else
  DB_URL_TEST="$DB_URL?schema=$TEST_SCHEMA"
fi

PIDS=()
cleanup() {
  if [[ "${KEEP_RUNNING:-0}" == "1" ]]; then
    echo "Stack left running. Stop it with: kill -- -${PIDS[0]} -${PIDS[1]}"
    return
  fi
  # Each service runs in its own process group (setsid): stop the whole group, so no child
  # (e.g. the node process under npx) is left holding a port.
  for pid in "${PIDS[@]}"; do kill -- "-$pid" 2>/dev/null || kill "$pid" 2>/dev/null || true; done
}
trap cleanup EXIT

echo "• Making sure the test schema has every migration"
(cd "$API_DIR" && DATABASE_URL="$DB_URL_TEST" npx prisma migrate deploy >"$WORK/migrate.log" 2>&1)

echo "• Starting the AI service on 127.0.0.1:$AI_PORT"
setsid bash -c 'cd "$0" && exec .venv/bin/python -m uvicorn --factory app.main:create_app --host 127.0.0.1 --port "$1" >"$2/ai.log" 2>&1' "$AI_DIR" "$AI_PORT" "$WORK" &
PIDS+=($!)

echo "• Starting the API on localhost:$API_PORT (schema $TEST_SCHEMA, CORS $WEB_ORIGIN)"
PORT="$API_PORT" DATABASE_URL="$DB_URL_TEST" CORS_ORIGIN="$WEB_ORIGIN" AI_SERVICE_URL="http://127.0.0.1:$AI_PORT" NODE_ENV=development \
  setsid bash -c 'cd "$0" && exec npx tsx src/index.ts >"$1/api.log" 2>&1' "$API_DIR" "$WORK" &
PIDS+=($!)

for _ in $(seq 1 120); do
  if curl -fs "http://localhost:$API_PORT/api/health" >/dev/null && curl -fs "http://127.0.0.1:$AI_PORT/health" >/dev/null; then break; fi
  sleep 1
done
curl -fs "http://localhost:$API_PORT/api/health/db" >/dev/null || { echo "API not healthy; see $WORK/api.log" >&2; exit 1; }

if [[ "${STACK_ONLY:-0}" == "1" ]]; then
  KEEP_RUNNING=1
  echo "• Stack ready (API http://localhost:$API_PORT, AI 127.0.0.1:$AI_PORT); logs in $WORK"
  exit 0
fi

echo "• Creating an admin account with the CLI (test schema)"
ADMIN_PASSWORD="admin-e2e-$RANDOM-pass"
ADMIN_MOBILE=""
# Fictional 202-555-01xx range; earlier runs may have used some numbers, so try others on a clash.
for _ in $(seq 1 40); do
  candidate="+120255501$(printf '%02d' $((RANDOM % 100)))"
  if printf 'E2E Admin\n%s\n%s\n%s\n' "$candidate" "$ADMIN_PASSWORD" "$ADMIN_PASSWORD" |
    (cd "$API_DIR" && DATABASE_URL="$DB_URL_TEST" npx tsx src/scripts/createAdmin.ts --additional >"$WORK/admin.log" 2>&1); then
    ADMIN_MOBILE="$candidate"; break
  fi
  grep -q "already exists" "$WORK/admin.log" || { echo "Admin creation failed; see $WORK/admin.log" >&2; exit 1; }
done
[[ -n "$ADMIN_MOBILE" ]] || { echo "No free test number for the admin" >&2; exit 1; }

echo "• Writing test photos"
"$AI_DIR/.venv/bin/python" -I "$ROOT/flutter_app/tool/make_test_photos.py" "$WORK"

echo "• Running the Flutter end-to-end tests"
cd "$ROOT/flutter_app"
E2E_API_BASE_URL="http://localhost:$API_PORT" E2E_API_LOG="$WORK/api.log" E2E_WEB_ORIGIN="$WEB_ORIGIN" \
E2E_ADMIN_MOBILE="$ADMIN_MOBILE" E2E_ADMIN_PASSWORD="$ADMIN_PASSWORD" \
E2E_ACCOUNTS_OUT="$WORK/accounts.json" E2E_PHOTO_EXIF="$WORK/exif.jpg" E2E_PHOTO_PLAIN="$WORK/plain.jpg" E2E_EXIF_LAT=31.5204 E2E_EXIF_LON=74.3587 \
  flutter test test/e2e --reporter expanded
echo "• Logs: $WORK"
