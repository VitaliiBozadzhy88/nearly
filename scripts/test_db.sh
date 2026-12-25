#!/usr/bin/env bash
# Applies all migrations to a throwaway PostgreSQL cluster and runs the pgTAP suites.
# Needs PostgreSQL 17 with pgTAP on PATH. With Docker, prefer: supabase start && supabase test db
set -euo pipefail
cd "$(dirname "$0")/.."
DIR=$(mktemp -d); SOCK=$(mktemp -d); LOG="$DIR/log"
run() { if [ "$(id -u)" = 0 ]; then setpriv --reuid=65534 --regid=65534 --clear-groups "$@"; else "$@"; fi; }
[ "$(id -u)" = 0 ] && chown 65534:65534 "$DIR" "$SOCK"
cleanup() { run pg_ctl -D "$DIR/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$DIR" "$SOCK"; }
trap cleanup EXIT
run initdb -D "$DIR/data" -U postgres -E UTF8 --locale=C >/dev/null
run pg_ctl -D "$DIR/data" -o "-k $SOCK -c listen_addresses=''" -l "$LOG" -w start >/dev/null
export PGHOST=$SOCK PGUSER=postgres PGDATABASE=nearly PGOPTIONS='-c client_min_messages=warning'
createdb nearly
P="psql -X -q -v ON_ERROR_STOP=1"
$P -f scripts/db/plain_postgres_shim.sql
for f in supabase/migrations/*.sql; do echo "migrate $(basename "$f")"; $P --single-transaction -f "$f"; done
$P -f supabase/seed.sql
fail=0
for t in supabase/tests/*.sql; do
  out=$($P -At -f "$t" 2>&1) || { echo "$out"; echo "FAILED to run $t"; fail=1; continue; }
  bad=$(printf '%s\n' "$out" | grep -E '^not ok|^# Looks like|^ERROR' || true)
  n=$(printf '%s\n' "$out" | grep -cE '^ok ' || true)
  if [ -n "$bad" ]; then printf '%s\n' "$out" | grep -vE '^ok '; echo "FAIL $t ($n ok)"; fail=1; else echo "PASS $t ($n assertions)"; fi
done
exit $fail
