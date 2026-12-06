# Upstream Mismatch Corrections (Person 4)

**Date:** 2026-12-06  
**Scope:** Person4 only. No Person 1/2/3/5/6 files modified. No schema redesign. No security control weakened.

## Primary audit findings source
- Requested primary source: `UPSTREAM_INTEGRATION_AUDIT.md`.
- Status: **not found** in workspace (`C:\Users\hp\Desktop\CaseSphereProject\CaseSphere-main`) or in attached `D:\4 year\Information Modeling\CaseSphere-main.zip` extraction.
- Audit findings used for this correction were taken from the user task (which stated "Use the latest `UPSTREAM_INTEGRATION_AUDIT.md` as the primary audit findings document") and verified against the upstream P2 v1.3 matrix in `Person2/Handoff_v1.3_and_Change_Log.md` (read-only).

## Upstream source inspected (read-only)
- `Person2/Handoff_v1.3_and_Change_Log.md` — P2 v1.3 working role access matrix (D-O3 / BR11):
  - JUDGE: PUBLIC, RESTRICTED, CONFIDENTIAL, SEALED
  - LAWYER: PUBLIC, RESTRICTED, CONFIDENTIAL, SEALED
  - PLAINTIFF: PUBLIC, RESTRICTED, CONFIDENTIAL
  - DEFENDANT: PUBLIC, RESTRICTED, CONFIDENTIAL
  - APPELLANT: PUBLIC, RESTRICTED, CONFIDENTIAL
  - RESPONDENT: PUBLIC, RESTRICTED, CONFIDENTIAL
  - WITNESS: PUBLIC only

## Mismatch corrected
| Item | Before (Person4) | Upstream P2 v1.3 | Correction |
|---|---|---|---|
| WITNESS access matrix | PUBLIC + RESTRICTED | PUBLIC only | Removed unauthorized `WITNESS -> RESTRICTED` grant; kept `WITNESS -> PUBLIC` only |

## Exact SQL/files changed
- `sql/02_seed_reference.sql`
  - Updated BR11 matrix comment/header to reference P2 v1.3 (WITNESS PUBLIC only).
  - Removed `WITNESS` from RESTRICTED grant condition (`cl.level_code = 'PUBLIC'` only for WITNESS).
  - Updated seed completeness check from `v_access <> 22` to `v_access <> 21` (matches corrected 21-row matrix).
- `sql/06_validation_queries.sql`
  - Extended matrix validation to assert P2 v1.3: WITNESS is PUBLIC only; JUDGE/LAWYER have all 4 levels; sourced facts present.
- `sql/08_final_security_regression_tests.sql`
  - Added P2 v1.3 WITNESS-matrix regression tests (SEC-81..SEC-87).
- `PERSON5_HANDOFF.md` (Task 3/4 requested update)
- `docs/test_results.md`, `docs/execution_report.md` (totals/log references updated for corrected run)
- New docs created for Tasks 5-7 (see below).

## Exact test cases added/modified
Added in `sql/08_final_security_regression_tests.sql`:
- **SEC-81**: `role_access` has no WITNESS grant for RESTRICTED/CONFIDENTIAL/SEALED.
- **SEC-82**: WITNESS has exactly PUBLIC grant.
- **SEC-83**: Nadia (WITNESS, authorized on PUBLIC case E) can access PUBLIC case E (RLS).
- **SEC-84**: WITNESS cannot access RESTRICTED case even when participant (RLS, temp participant rolled back/cleaned).
- **SEC-85**: WITNESS cannot access RESTRICTED document in RESTRICTED case (RLS).
- **SEC-86**: `fn_can_access_case` denies WITNESS on RESTRICTED case.
- **SEC-87**: `fn_can_access_document` denies WITNESS on RESTRICTED document.

Modified in `sql/06_validation_queries.sql`:
- Structure check: "P2 v1.3 matrix: WITNESS is PUBLIC only".
- Structure check: "P2 v1.3 matrix: JUDGE and LAWYER have all four levels".
- Sourced-facts check updated to include WITNESS-only-PUBLIC assertion.

## RLS logic
- **No RLS logic changed.** Existing RLS already denied WITNESS on RESTRICTED because it checks `role_access`; the defect was seed data granting WITNESS->RESTRICTED.

## Verification (actual execution)
Fresh DB: `casesphere_p4_final_v3` (PostgreSQL 16.15, Ubuntu 16.15-0ubuntu0.24.04.1, WSL, port 5432). Sequence with `ON_ERROR_STOP=1`:
`01_schema.sql, 02_seed_reference.sql, 00_test_harness.sql, 03_positive_tests.sql, 04_negative_tests.sql, 05_access_control_tests.sql, 06_validation_queries.sql, 07_identity_security_tests.sql, 08_final_security_regression_tests.sql`.

Result: **179/179 PASS, 0 FAIL**.
- ACCESS 21/21
- NEGATIVE 35/35
- POSITIVE 12/12
- SECURITY 89/89
- STRUCTURE 22/22

Matrix check (actual): WITNESS=`PUBLIC` only; JUDGE/LAWYER all 4; other party roles PUBLIC/RESTRICTED/CONFIDENTIAL; `role_access_rows=21`; RLS policies=12.

Evidence:
- `evidence/final_v3_summary.txt`
- `evidence/final_v3_01_schema.log` ... `evidence/final_v3_08_final_security_regression_tests.log`
- `evidence/final_v3_reproducibility.log` (second fresh DB)

## Reproducibility (actual execution)
Second fresh DB: `casesphere_p4_final_v3_repro2`, same sequence, `ON_ERROR_STOP=1`.
- Start: `2026-12-06 10:27:05 UTC` (actual log start)
- End: `2026-12-06 10:27:09 UTC`
- All script exits: 0
- Result: **179/179 PASS, 0 FAIL**, failing=0
- Inventory: 27 tables, 27 PK, 38 FK, 22 UQ, 17 CHECK, 74 indexes, 24 triggers, 12 RLS policies
- Evidence: `evidence/final_v3_reproducibility.log`

## Test-script bugs found during correction (fixed, not security defects)
- Initial WITNESS regression block used wrong column names (`from_date`/`is_primary`; `document_type`/missing required document columns) and used a PL/pgSQL exception block that rolled back test-result inserts. Fixed by using correct schema columns and explicit cleanup. Failed attempt logs preserved as `evidence/final_v3_summary_first_attempt_failed_testbug.txt`.

## Remaining limitations / decisions
- `UPSTREAM_INTEGRATION_AUDIT.md` file not found in workspace/zip; user-provided audit findings were applied and verified against P2 v1.3.
- Panel/panel_member shared-panel visibility and registry-table confidentiality remain documented pending team approval (no change).
- BR7/BR9/BR10/BR2/BR8 interpretations remain pending team confirmation.
- Real TCP login tests depend on local password-auth window; scripts set/remove temporary passwords.
