# Person 4 — V6.1 Final Corrections Audit

**Date:** 2026-12-06  
**Scope:** `Person4/` only. No Person 1, 2, 3, 5, or 6 files modified. No SQL schema or security behavior modified.

---

## 1. Final Verdict

**Verdict: A — Fully verified and ready.**

## 2. What Changed (V6.1)

1. **Test Runner Safety Hardening (`scripts/run_p4_tests.sh`, `scripts/run_p4_tests.ps1`):**
   - Added mandatory disposable-cluster confirmation (`P4_DISPOSABLE_CLUSTER=1` in Bash; `-ConfirmDisposable` or `P4_DISPOSABLE_CLUSTER=1` in PowerShell). Refuses execution with exit code `2` if missing.
   - Added target-DB safety guard refusing `postgres`, `template0`, `template1`, and any `*p5*`, `*integration*`, or `*prod*` database name.
   - Added non-privileged provenance check (`NOT rolsuper AND NOT rolbypassrls AND NOT rolcreaterole`) before resetting any `p4_login_*` role to `NOLOGIN PASSWORD NULL`.
   - Reports `Cleanup status` separately from `Test exit status` while preserving non-zero test exit codes.
   - Documented `SIGKILL` and sudden power-loss limitations.
2. **Controlled Safety Tests (`scripts/test_runner_safety.sh`):**
   - Verified refusal on unconfirmed/unknown environment (`exit 2`).
   - Verified refusal on disallowed Person 5 / integration DB name (`exit 2`).
3. **`README.md` V6 Consistency:**
   - Updated current release to **V6** (`evidence/final_v6_summary.txt`, `evidence/final_v6_reproducibility.log`).
   - Preserved V2–V5 as historical evidence.
   - Removed stale `brief/` directory entry from the folder tree.
   - Updated runner commands (`P4_DISPOSABLE_CLUSTER=1 bash scripts/run_p4_tests.sh casesphere_p4` and `-ConfirmDisposable`), SHA-256 verification command, destructive harness warning, Workflow A vs. Workflow B, and D1–D10 **TEAM-APPROVED** status.

## 3. What Did Not Change

- All nine SQL scripts (`sql/00`–`sql/08`) are **unchanged** (verified by SHA-256).
- All V2–V6 historical evidence files are **preserved**.
- No files outside `Person4/` were modified.

## 4. Actual Execution & Verification Results

- **Runner safety guard tests (`scripts/test_runner_safety.sh`):** **PASS** (`unconfirmed_exit=2`, `disallowed_db_exit=2`).
- **SHA-256 manifest verification (`scripts/verify_sql_hashes.sh verify`):** **PASS** — all 9 SQL scripts (`00`–`08`) verified `OK` against `evidence/sql_sha256_manifest.txt`.
- **Fresh disposable DB (`casesphere_p4_final_v6_1`):** **PASS** — all 9 scripts exited `0`, 0 failing tests, all 6 `p4_login_*` roles reset to `NOLOGIN PASSWORD NULL`, `Cleanup status: SUCCESS`, `Test exit status: 0`.
- **Prior V6 fresh DB & reproducibility (`evidence/final_v6_summary.txt`, `evidence/final_v6_reproducibility.log`):** **179/179 PASS, 0 FAIL** on both runs.

## 5. D1–D10 Team Approval Status

All ten decisions **D1–D10** are **TEAM-APPROVED** (`docs/FINAL_REVIEW_AND_OPEN_DECISIONS.md` §4).  
*Approval provenance:* Team approval confirmed by the project representative. Individual signatures and approval timestamps were not independently collected in this audit.

## 6. Remaining Limitations

- Non-`FORCE` RLS (table owners bypass RLS; app runs as `casesphere_app`).
- No `ALTER DEFAULT PRIVILEGES` (deployment/ownership choice).
- R2/R23 minimum-cardinality not enforced beyond BR2.
- `casesphere.person_id` remains a non-authoritative legacy GUC.
- `trap ... EXIT` / `try/finally` cannot protect against `SIGKILL` or sudden power loss.
