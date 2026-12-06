# Person 5 Handoff Verification

**Date:** 2026-12-06  
**Scope:** Person4 documentation/handoff verification only.

## Verified updates in `PERSON5_HANDOFF.md`
- Status updated to current final run: **179/179 PASS, 0 FAIL** on fresh DB (`casesphere_p4_final_v5`, `evidence/final_v5_summary.txt`; prior v4: `casesphere_p4_final_v4`), second fresh DB reproducibility passed (`casesphere_p4_final_v5_repro2`, `evidence/final_v5_reproducibility.log`), WITNESS matrix corrected to P2 v1.3 (PUBLIC only), 21 `role_access` rows, 12 RLS policies, all 6 test logins `NOLOGIN`. Historical v3 (`final_v3_*`) preserved.
- Person 5 scope remains **Data + Queries + Logging** (no app/integration role; no broad DML/EXECUTE for `casesphere_app`).
- Added compatibility notes (Task 3):
  - **Identity columns:** `GENERATED ALWAYS AS IDENTITY`; prefer generated IDs; explicit IDs require `OVERRIDING SYSTEM VALUE` + sequence alignment (safe example included).
  - **`chamber.specialization` NOT NULL:** required on insert; do not relax constraint.
  - **`hearing_postponement` required fields/restrictions (actual schema):** all NOT NULL: `hearing_id`, `postponement_no`, `postponed_from` (timestamptz), `new_date` (timestamptz), `reason` (text), `decision_date` (date). Constraints: PK `(hearing_id, postponement_no)`, FK to hearing, `postponement_no > 0`, `new_date > postponed_from`. No `reason_code`, no `new_hearing_id`.
  - **`document_version.created_by_person_id` NOT NULL:** must reference existing `person.party_id`.
  - **`timestamptz`:** timezone-aware values required/expected.
- Added script naming & execution contract (Task 4): Person4 actual test order listed; Person5 expected `02_data.sql` / query script name (`05_queries.sql` recommended) and `outputs/`; clarified `04_negative_tests.sql` is a DB negative-test script (not standalone rehearsal script); provided one unambiguous end-to-end sequence.
- Added safe loading rule: load as privileged owner/admin connection; not `casesphere_app`.

## Compatibility notes confirmed against schema
- Identity columns present (`GENERATED ALWAYS AS IDENTITY`) in schema tables. (`sql/01_schema.sql`)
- `chamber.specialization ... NOT NULL` confirmed. (`sql/01_schema.sql`)
- `hearing_postponement` actual schema confirmed: 6 NOT NULL columns (`hearing_id, postponement_no, postponed_from timestamptz, new_date timestamptz, reason text, decision_date date`); PK `(hearing_id, postponement_no)`; CHECKs `postponement_no > 0`, `new_date > postponed_from`. No `reason_code`/`new_hearing_id`. (`sql/01_schema.sql`)
- `document_version.created_by_person_id integer NOT NULL` confirmed. (`sql/01_schema.sql`)
- `timestamptz` used for timestamp fields as defined in schema. (`sql/01_schema.sql`)

## Residual handoff notes (must remain visible)
- D1–D10 are **TEAM-APPROVED** (see `docs/FINAL_REVIEW_AND_OPEN_DECISIONS.md` §4; team approval confirmed by the project representative).
- Person 5 must not use `casesphere_app` for data load.
- If Person 5 uses explicit IDs, they must handle identity override + sequence alignment.

## Evidence
- `PERSON5_HANDOFF.md`
- `docs/UPSTREAM_MISMATCH_CORRECTIONS.md`
- `evidence/final_v5_summary.txt` (current final) & `evidence/final_v5_reproducibility.log`
- `evidence/final_v4_summary.txt` & `evidence/final_v4_reproducibility.log`
- `evidence/final_v3_summary.txt` & `evidence/final_v3_reproducibility.log` (historical)