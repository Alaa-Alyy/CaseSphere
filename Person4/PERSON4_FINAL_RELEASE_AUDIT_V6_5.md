# Person 4 — V6.5 Final Safety and Documentation Closure

**Date:** 2026-12-06  
**Scope:** `Person4/` only. No Person 1, 2, 3, 5, or 6 files modified. No schema redesign or BR11 weakening.

---

## 1. Final Verdict

**Verdict: READY**

## 2. V6.5 Remediation Summary

- **Disabled Existing-Cluster / `--non-role-only` Runner Modes:** Because `01_schema.sql` contains `CREATE ROLE casesphere_app` and `CREATE ROLE casesphere_admin`, both `scripts/run_p4_tests.sh` and `scripts/run_p4_tests.ps1` now support **only** the isolated ephemeral-cluster workflow (`--ephemeral-cluster`). Existing-cluster modes (`--non-role-only`, `-NonRoleOnly`, `P4_DISPOSABLE_CLUSTER=1`, `-ConfirmDisposable`) are removed/refused with exit `2`.
- **Strengthened Ephemeral Guard (`05`, `07`, `08`):** `run_p4_tests.sh` writes a `0600` 64-hex-char `p4_ephemeral.token` inside `/tmp/p4_ephemeral_pg.XXXXXX/data`. Scripts `05`, `07`, and `08` verify `data_directory LIKE '/tmp/p4_ephemeral_pg.%/data'`, `pg_stat_file('p4_ephemeral.token', true)` (non-dir, size >= 64), and `pg_read_file` matching `^[0-9a-f]{64}$`.
  - **Threat model (honest):** Blocks accidental or direct execution on normal/shared clusters and by unprivileged SQL users; does not claim to defend against OS root or a local `postgres` OS owner who intentionally creates a matching directory and `0600` hex token.
- **Safe Ephemeral Teardown:** `cleanup()` in `run_p4_tests.sh` stops PostgreSQL and checks `pg_ctl status` before deleting `PGDATA`. If the server is still running, `PGDATA` is preserved and `Cleanup status: FAILED` is reported.
- **Real Runner Failure-Path Integration Test:** `scripts/test_runner_safety.sh` invokes the actual `run_p4_tests.sh` with `P4_TEST_INJECT_SQL_FAILURE=1` on port `55433` and verifies non-zero exit preservation, server shutdown, `PGDATA` deletion, and unchanged host cluster roles.

## 3. Fresh Verification Results (V6.5)

- **11-Check Safety Regression Suite (`evidence/final_v6_5_safety_tests.log`):** **11 passed, 0 failed**.
- **Ephemeral Cluster Full Suite (`evidence/final_v6_5_summary.txt`):** PostgreSQL 16.15, all 9 scripts exit `0`, `SECURITY TOTAL` = `89/89`, failing tests = `0`, `Cleanup status: EPHEMERAL CLUSTER STOPPED AND DESTROYED`, host roles unchanged (9 roles before and after).
- **SHA-256 Manifest (`evidence/sql_sha256_manifest.txt`):** Regenerated and verified `OK` for all 9 SQL scripts (`00`–`08`).
- **D1–D10:** All ten decisions remain **TEAM-APPROVED** (team approval confirmed by the project representative; individual signatures and approval timestamps were not independently collected).

## 4. Remaining Limitations

- `trap cleanup EXIT` cannot protect against `SIGKILL` (`kill -9`) or sudden power loss.
- An OS-level root/superuser with write access to `PGDATA` could theoretically stage a matching `/tmp/p4_ephemeral_pg.*/data/p4_ephemeral.token`.
- Non-`FORCE` RLS (owner-bypass design; app runs as `casesphere_app`), no `ALTER DEFAULT PRIVILEGES`, R2/R23 minimum-cardinality not enforced beyond BR2, and `casesphere.person_id` legacy GUC remain documented.
