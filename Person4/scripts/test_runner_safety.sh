#!/usr/bin/env bash
# V6.5 Safety Regression Tests (including real runner failure-path integration test)
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
P4_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
RUNNER="$SCRIPT_DIR/run_p4_tests.sh"

pass=0
fail=0
check() {
  local name="$1"
  local cond="$2"
  if [ "$cond" = "1" ]; then
    echo "  [PASS] $name"
    pass=$((pass + 1))
  else
    echo "  [FAIL] $name" >&2
    fail=$((fail + 1))
  fi
}

echo "=== V6.6 Safety & Documentation Regression Tests ==="

# 1-3. Direct execution of 05, 07, 08 is refused on host cluster
for s in 05_access_control_tests.sql 07_identity_security_tests.sql 08_final_security_regression_tests.sql; do
  out=$(psql -X -p 5432 -d postgres -v ON_ERROR_STOP=1 -f "$P4_DIR/sql/$s" 2>&1)
  rc=$?
  has_guard=$(echo "$out" | grep -q "V6.5 security guard" && echo 1 || echo 0)
  check "Direct execution of $s refused on host cluster" "$([ "$rc" -ne 0 ] && [ "$has_guard" = "1" ] && echo 1 || echo 0)"
done

# 4. --non-role-only and existing-cluster modes are refused (exit 2)
bash "$RUNNER" --non-role-only casesphere_p4_existing >/dev/null 2>&1
check "4. --non-role-only mode refused (exit 2)" "$([ $? -eq 2 ] && echo 1 || echo 0)"

bash "$RUNNER" casesphere_p4_existing >/dev/null 2>&1
check "5. Existing-cluster mode refused (exit 2)" "$([ $? -eq 2 ] && echo 1 || echo 0)"

# 6. PowerShell has no -ConfirmDisposable and no -NonRoleOnly
has_obsolete=$(grep -E "ConfirmDisposable|NonRoleOnly" "$SCRIPT_DIR/run_p4_tests.ps1" || true)
check "6. PowerShell has no -ConfirmDisposable or -NonRoleOnly" "$([ -z "$has_obsolete" ] && echo 1 || echo 0)"

# 7. Real runner failure-path integration test (actual run_p4_tests.sh on port 55433)
roles_before=$(psql -X -p 5432 -d postgres -tAc "SELECT string_agg(rolname || ':' || rolcanlogin::text, ',' ORDER BY rolname) FROM pg_roles WHERE rolname NOT LIKE 'pg_%';")
fail_out=$(P4_EPHEMERAL_PORT=55433 P4_TEST_INJECT_SQL_FAILURE=1 bash "$RUNNER" --ephemeral-cluster casesphere_p4_failtest 2>&1)
rc_fail=$?
ephemeral_dir=$(echo "$fail_out" | sed -n 's/^Ephemeral dir: \([^ ]*\).*/\1/p')
port_open=$(pg_isready -h 127.0.0.1 -p 55433 >/dev/null 2>&1 && echo 1 || echo 0)
dir_exists=$([ -n "$ephemeral_dir" ] && [ -d "$ephemeral_dir" ] && echo 1 || echo 0)
roles_after=$(psql -X -p 5432 -d postgres -tAc "SELECT string_agg(rolname || ':' || rolcanlogin::text, ',' ORDER BY rolname) FROM pg_roles WHERE rolname NOT LIKE 'pg_%';")
has_destroyed=$(echo "$fail_out" | grep -q "Cleanup status: EPHEMERAL CLUSTER STOPPED AND DESTROYED" && echo 1 || echo 0)

check "7. Real runner failure preserves non-zero exit ($rc_fail)" "$([ "$rc_fail" -ne 0 ] && echo 1 || echo 0)"
check "8. Real runner failure stops PostgreSQL (port 55433 closed)" "$([ "$port_open" -eq 0 ] && echo 1 || echo 0)"
check "9. Real runner failure deletes ephemeral PGDATA ($ephemeral_dir)" "$([ "$dir_exists" -eq 0 ] && [ "$has_destroyed" = "1" ] && echo 1 || echo 0)"
check "10. Host cluster roles completely unchanged after real failure" "$([ "$roles_before" = "$roles_after" ] && echo 1 || echo 0)"

# 11. SQL role-DDL scan matches expected {01,05,07,08}
all_role_files=$(for f in "$P4_DIR/sql/"*.sql; do grep -vh '^\s*--' "$f" | grep -qiE '^\s*(CREATE|ALTER|DROP)\s+(ROLE|USER)\b|\bTHEN\s+(CREATE|ALTER|DROP)\s+(ROLE|USER)\b' && basename "$f"; done | sort | tr '\n' ',')
check "11. SQL role-DDL scan matches {01,05,07,08}" "$([ "$all_role_files" = "01_schema.sql,05_access_control_tests.sql,07_identity_security_tests.sql,08_final_security_regression_tests.sql," ] && echo 1 || echo 0)"

# 12-15. README documentation regression checks (V6.6)
README_FILE="$P4_DIR/README.md"
has_direct_01=$(grep -E 'psql.*-f sql/01_schema\.sql' "$README_FILE" || true)
check "12. README has no direct psql -f sql/01_schema.sql workflow" "$([ -z "$has_direct_01" ] && echo 1 || echo 0)"

has_workflow_a=$(grep -E 'Workflow A' "$README_FILE" || true)
check "13. README has no manual full-suite Workflow A" "$([ -z "$has_workflow_a" ] && echo 1 || echo 0)"

has_obsolete_flags=$(grep -E 'P4_DISPOSABLE_CLUSTER=1|-ConfirmDisposable' "$README_FILE" || true)
check "14. README has no obsolete P4_DISPOSABLE_CLUSTER=1 or -ConfirmDisposable" "$([ -z "$has_obsolete_flags" ] && echo 1 || echo 0)"

has_v662=$(grep -q 'Final release \*\*V6\.6\.2\*\*' "$README_FILE" && echo 1 || echo 0)
check "15. README identifies V6.6.2 as current release" "$has_v662"

# 16-20. V6.6.1 metadata & runner version consistency checks
bad_heading=$(grep -E 'current final release: V6\)' "$README_FILE" || true)
check "16. README does not say current final release: V6)" "$([ -z "$bad_heading" ] && echo 1 || echo 0)"

bad_v6_ref=$(grep -E 'Final fresh full suite.*final_v6_summary\.txt' "$README_FILE" || true)
check "17. README current full-suite does not point to final_v6_summary.txt" "$([ -z "$bad_v6_ref" ] && echo 1 || echo 0)"

has_v66_sum=$(grep -q 'final_v6_6_summary\.txt' "$README_FILE" && echo 1 || echo 0)
check "18. README references final_v6_6_summary.txt" "$has_v66_sum"

has_v66_safe=$(grep -q 'final_v6_6_safety_tests\.log' "$README_FILE" && echo 1 || echo 0)
check "19. README references final_v6_6_safety_tests.log" "$has_v66_safe"

stale_runner_v65=$(grep -E 'V6\.5' "$RUNNER" "$SCRIPT_DIR/run_p4_tests.ps1" || true)
check "20. Runners contain no stale V6.5 banners/comments" "$([ -z "$stale_runner_v65" ] && echo 1 || echo 0)"

echo "Summary: $pass passed, $fail failed"
[ "$fail" -eq 0 ] && exit 0 || exit 1
