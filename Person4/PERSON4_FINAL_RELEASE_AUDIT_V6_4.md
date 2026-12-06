# Person 4 — V6.4 Final Security Closure Audit

**Date:** 2026-12-06  
**Scope:** `Person4/` only. No Person 1, 2, 3, 5, or 6 files modified. No schema redesign or BR11 weakening.

---

## 1. Final Verdict

**Verdict: READY**

## 2. V6.4 Security Closure Architecture

- **Non-Spoofable Ephemeral Guard (`05`, `07`, `08`):** Replaced the user-settable GUC check with a server-enforced check using `current_setting('data_directory') LIKE '/tmp/p4_ephemeral_pg.%/data'` (internal/read-only server setting, cannot be set via `PGOPTIONS` or `SET`) and `pg_stat_file('p4_ephemeral.token', true)` (file created inside `PGDATA` only by `scripts/run_p4_tests.sh --ephemeral-cluster`). Direct invocation of `05`, `07`, or `08` on any existing/shared cluster immediately fails with `V6.4 security guard`.
- **Unsafe Existing-DB Full-Suite Mode Removed:** `scripts/run_p4_tests.sh` refuses existing-cluster execution of `05`/`07`/`08` (supports `--ephemeral-cluster` for the full suite and `--non-role-only` for `01, 02, 00, 03, 04, 06`).
- **PowerShell Parity (`scripts/run_p4_tests.ps1`):** Removed `-ConfirmDisposable`; full-suite execution delegates to the WSL ephemeral-cluster orchestrator, or `-NonRoleOnly` runs only `01, 02, 00, 03, 04, 06`.

## 3. Role Lifecycle Documentation

- `01_schema.sql`: creates `casesphere_app` and `casesphere_admin` (`NOLOGIN`).
- `05_access_control_tests.sql`: creates/binds `p4_login_omar`, `p4_login_sara`, `p4_login_karim`, `p4_login_judge`, `p4_login_nadia`, `p4_login_unmapped` inside the ephemeral cluster only, then resets to `NOLOGIN PASSWORD NULL`.
- `07_identity_security_tests.sql` & `08_final_security_regression_tests.sql`: temporarily enable `LOGIN` + throwaway password for TCP `\c` tests inside the ephemeral cluster only, then reset to `NOLOGIN PASSWORD NULL`.
- **On failure or interruption:** `scripts/run_p4_tests.sh` stops and deletes the entire `/tmp/p4_ephemeral_pg.XXXXXX` cluster directory via `trap cleanup EXIT`. Host/shared-cluster roles are never touched.

## 4. Fresh Verification Results

- **10-Check Safety Regression Suite (`evidence/final_v6_4_safety_tests.log`):** **10 passed, 0 failed** (including live refusal of direct `05`, `07`, and `08` execution on the host cluster).
- **Ephemeral Cluster Full Suite (`evidence/final_v6_4_summary.txt`):** PostgreSQL 16.15, port `55432`, DB `casesphere_p4_v6_4`, all 9 scripts exit `0`, `SECURITY TOTAL` = `89/89`, failing tests = `0`, `Cleanup status: EPHEMERAL CLUSTER DESTROYED`, host roles unchanged (9 roles before and after).
- **SHA-256 Manifest (`evidence/sql_sha256_manifest.txt`):** Regenerated and verified `OK` for all 9 SQL scripts (`00`–`08`).
- **D1–D10:** All ten decisions remain **TEAM-APPROVED** (team approval confirmed by the project representative; individual signatures and approval timestamps were not independently collected).
