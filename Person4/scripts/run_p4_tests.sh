#!/usr/bin/env bash
# CaseSphere Person 4 — Ephemeral-Cluster Test Runner (V6.6)
#
# Supported mode ONLY:
#   --ephemeral-cluster [db_name]  (default)
#   Initializes a fresh isolated PostgreSQL cluster via initdb in /tmp/p4_ephemeral_pg.XXXXXX/data,
#   writes a 0600 64-hex-char p4_ephemeral.token inside PGDATA, runs all 9 SQL scripts (01..08),
#   stops the server, and deletes the ephemeral directory only after confirming the server stopped.
#
# Existing-cluster execution (including --non-role-only) is DISABLED because 01_schema.sql
# creates cluster-level roles (casesphere_app, casesphere_admin) and 05/07/08 modify test roles.

set -u

DB_NAME="casesphere_p4_ephemeral"
if [ "${1:-}" = "--ephemeral-cluster" ]; then
  DB_NAME="${2:-casesphere_p4_ephemeral}"
elif [ -n "${1:-}" ]; then
  echo "REFUSED: Existing-cluster and --non-role-only modes are disabled in V6.6." >&2
  echo "         Only '--ephemeral-cluster [db_name]' is supported." >&2
  exit 2
fi

case "$DB_NAME" in
  postgres|template0|template1|*p5*|*integration*|*prod*)
    echo "REFUSED: Target DB '$DB_NAME' is not an allowed ephemeral database name." >&2
    exit 2
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
P4_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SQL_DIR="$P4_DIR/sql"

EPHEMERAL_DIR=""
EPHEMERAL_PORT="${P4_EPHEMERAL_PORT:-55432}"
PG_BIN=""
for d in /usr/lib/postgresql/*/bin; do
  if [ -x "$d/initdb" ] && [ -x "$d/pg_ctl" ]; then
    PG_BIN="$d"
    break
  fi
done
if [ -z "$PG_BIN" ]; then
  echo "ERROR: initdb/pg_ctl not found in /usr/lib/postgresql/*/bin" >&2
  exit 2
fi

cleanup() {
  local test_exit_code=$?
  if [ -n "$EPHEMERAL_DIR" ] && [ -d "$EPHEMERAL_DIR" ]; then
    if [ -d "$EPHEMERAL_DIR/data" ]; then
      "$PG_BIN/pg_ctl" -D "$EPHEMERAL_DIR/data" -m immediate stop >/dev/null 2>&1 || true
      if "$PG_BIN/pg_ctl" -D "$EPHEMERAL_DIR/data" status >/dev/null 2>&1; then
        echo "Cleanup status: FAILED (PostgreSQL still running; PGDATA preserved at $EPHEMERAL_DIR)" >&2
        echo "Test exit status: $test_exit_code"
        exit "$test_exit_code"
      fi
    fi
    rm -rf "$EPHEMERAL_DIR"
    echo "Cleanup status: EPHEMERAL CLUSTER STOPPED AND DESTROYED ($EPHEMERAL_DIR)"
  else
    echo "Cleanup status: NO EPHEMERAL DIR CREATED"
  fi
  echo "Test exit status: $test_exit_code"
  exit "$test_exit_code"
}

trap cleanup EXIT

export PGPASSWORD="${PGPASSWORD:-p4test-only-do-not-use}"

EPHEMERAL_DIR=$(mktemp -d /tmp/p4_ephemeral_pg.XXXXXX)
mkdir -p "$EPHEMERAL_DIR/data" "$EPHEMERAL_DIR/sock"
"$PG_BIN/initdb" -D "$EPHEMERAL_DIR/data" -U postgres -A trust --encoding=UTF8 --locale=C >/dev/null
head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$EPHEMERAL_DIR/data/p4_ephemeral.token"
chmod 0600 "$EPHEMERAL_DIR/data/p4_ephemeral.token"
"$PG_BIN/pg_ctl" -D "$EPHEMERAL_DIR/data" -l "$EPHEMERAL_DIR/pg.log" -o "-p $EPHEMERAL_PORT -k $EPHEMERAL_DIR/sock -h 127.0.0.1" start >/dev/null
psql -X -h "$EPHEMERAL_DIR/sock" -p "$EPHEMERAL_PORT" -U postgres -d postgres -v ON_ERROR_STOP=1 -c "CREATE DATABASE $DB_NAME TEMPLATE template0 ENCODING 'UTF8' LC_COLLATE 'C' LC_CTYPE 'C';" >/dev/null

PSQL_HOST_ARGS=(-h "$EPHEMERAL_DIR/sock" -p "$EPHEMERAL_PORT" -U postgres)
SCRIPTS=(
  "01_schema.sql"
  "02_seed_reference.sql"
  "00_test_harness.sql"
  "03_positive_tests.sql"
  "04_negative_tests.sql"
  "05_access_control_tests.sql"
  "06_validation_queries.sql"
  "07_identity_security_tests.sql"
  "08_final_security_regression_tests.sql"
)

echo "=== CaseSphere Person 4 Test Runner (V6.6 Ephemeral Cluster) ==="
echo "Ephemeral dir: $EPHEMERAL_DIR (port $EPHEMERAL_PORT, DB $DB_NAME)"

for s in "${SCRIPTS[@]}"; do
  echo "--- Running $s ---"
  psql -X "${PSQL_HOST_ARGS[@]}" -d "$DB_NAME" -v ON_ERROR_STOP=1 -f "$SQL_DIR/$s"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "ERROR: $s failed with exit code $rc" >&2
    exit "$rc"
  fi
  if [ "${P4_TEST_INJECT_SQL_FAILURE:-0}" = "1" ] && [ "$s" = "01_schema.sql" ]; then
    echo "--- Injecting controlled SQL failure after 01_schema.sql ---"
    psql -X "${PSQL_HOST_ARGS[@]}" -d "$DB_NAME" -v ON_ERROR_STOP=1 -c "SELECT 1/0;"
    exit $?
  fi
done

echo "=== All ${#SCRIPTS[@]} scripts completed successfully (exit 0) ==="
