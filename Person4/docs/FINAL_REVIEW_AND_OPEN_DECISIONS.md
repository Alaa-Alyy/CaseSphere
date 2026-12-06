# CaseSphere Person 4 — Final Review and Open Decisions

**Date:** 2026-12-06  
**Scope:** Person 4 only (`Person4/`). No Person 1/2/3 files changed. No schema redesign. No security control weakened.

---

## 1. Independently executed results (current final)

| Item | Result | Evidence |
|---|---|---|
| Current final full suite (fresh DB `casesphere_p4_final_v5`, V-01..V-10 remediated) | **179/179 PASS, 0 FAIL** (ACCESS 21, NEGATIVE 35, POSITIVE 12, SECURITY 89, STRUCTURE 22); all 6 test logins `NOLOGIN`, no password | `evidence/final_v5_summary.txt`, `evidence/final_v5_01_schema.log` … `evidence/final_v5_08_final_security_regression_tests.log` (start `2026-12-06 13:07:27 UTC`, end `13:07:30 UTC`) |
| Current final reproducibility (fresh DB `casesphere_p4_final_v5_repro2`) | **179/179 PASS, 0 FAIL**, 12 RLS policies, `role_access` 21 (WITNESS PUBLIC only), all 6 test logins `NOLOGIN` | `evidence/final_v5_reproducibility.log` (start `2026-12-06 13:07:30 UTC`, end `13:07:32 UTC`) |
| Prior v4 BOM-remediated run (fresh DB `casesphere_p4_final_v4` & `casesphere_p4_final_v4_repro2`) | **179/179 PASS, 0 FAIL** | `evidence/final_v4_summary.txt` (`2026-12-06 11:40:18 UTC`–`11:40:21 UTC`), `evidence/final_v4_reproducibility.log` (`11:41:10 UTC`–`11:41:13 UTC`) |
| PostgreSQL version | PostgreSQL 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1) x86_64 | `evidence/final_v5_summary.txt`, `evidence/final_v4_summary.txt` |
| Script sequence used | `01_schema.sql`, `02_seed_reference.sql`, `00_test_harness.sql`, `03_positive_tests.sql`, `04_negative_tests.sql`, `05_access_control_tests.sql`, `06_validation_queries.sql`, `07_identity_security_tests.sql`, `08_final_security_regression_tests.sql` (`ON_ERROR_STOP=1`) | `evidence/final_v5_summary.txt` |

## 2. Existing historical evidence (preserved)

| Historical Milestone | Result | Evidence |
|---|---:|---|
| Pre-BOM-fix WITNESS-corrected run (v3, historical) | 179/179 PASS (`casesphere_p4_final_v3` / `casesphere_p4_final_v3_repro2`, `2026-12-06 10:27:05 UTC`–`10:27:09 UTC`) | `evidence/final_v3_summary.txt`, `evidence/final_v3_reproducibility.log` |
| Pre-correction final (v2, historical) | 170/170 PASS (fresh DB `casesphere_p4_final_v2`) / repro 170/170 (`casesphere_p4_final_v2_repro2`) | `evidence/final_v2_summary.txt`, `evidence/final_v2_reproducibility.log` |
| Original clean-room run | 88/88 PASS | `evidence/full_test_run.log` |
| Post-hardening run (identity fix) | 116/116 PASS | `evidence/full_test_run_after_security.log`, `evidence/identity_security_tests.log`, `evidence/after_security_inventory.log` |
| Earlier reproducibility (schema+seed inventory) | inventory snapshot (historical; 2 RLS policies at that time) | `evidence/reproducibility.log` (preserved, not overwritten) |

## 3. Static/code-review findings (verified)

- All 27 public tables remain unchanged (same model). Inventory: 27 tables, 27 PK, 38 FK, 22 UNIQUE, 17 CHECK, 74 indexes, 24 triggers, 12 RLS policies. (`evidence/final_v2_reproducibility.log`, `evidence/final_v2_table_inventory.log`)
- 12 RLS policies exist and match the protected-table set in `docs/confidentiality_matrix.md`. (`evidence/final_v2_rls_policies.log`)
- `casesphere_app` has SELECT on public tables only; no public-function EXECUTE for `casesphere_app` or `PUBLIC`; only `security.session_*` wrappers executable by `casesphere_app`; `security.bind_person_login()` not executable by app. (`evidence/final_v2_function_privileges.log`, `evidence/final_v2_app_table_privileges.log`)
- `bind_person_login()` enforces LOGIN / non-superuser / non-bypassrls / non-createrole / non-service / non-admin-member / non-recursive-privileged-member and one-login-per-person.
- Person 5 scope is documented as **Data + Queries + Logging** only (`PERSON5_HANDOFF.md`, `TEAM_HANDOFF.md`).

## 4. Team-Approved Decisions (D1–D10)

> **Status:** **TEAM-APPROVED** (D1–D10).  
> **Approval provenance:** Team approval confirmed by the project representative. Individual signatures and approval timestamps were not independently collected in this audit.

### D1 — Panel / panel_member visibility — **TEAM-APPROVED**
**Approved policy (implemented):**
- `panel` / `panel_member` are visible when the panel is linked to an accessible case through `hearing` or `ruling`, OR when the panel is structurally unused (no hearings/rulings).
- A panel shared by an accessible case and an inaccessible case is visible because of the accessible-case linkage; the inaccessible case's own rows (`court_case`, `hearing`, `ruling`, `case_participant`, `document`, etc.) remain hidden.

### D2 — Registry/profile table confidentiality — **TEAM-APPROVED**
**Approved policy (implemented):** `person`, `organization`, `party`, `judge`, `lawyer` (and structural/reference tables `court`, `chamber`, lookups) are SELECT-readable by `casesphere_app` with no RLS under the BR11 scope decision. Case linkage remains protected via RLS on the 12 case-related tables.

### D3 — BR7 / BR9 interpretations — **TEAM-APPROVED**
- **BR7:** Issuing panel must have at least one hearing of the same case+panel (any hearing status counts, as implemented).
- **BR9:** Actor traceability is enforced where the schema provides actor linkage (judge on a panel that heard/ruled a case cannot be a participant in that case).

### D4 — BR10 merge/split cycle interpretation — **TEAM-APPROVED**
- Current implementation (`trg_case_link_br10` recursive-CTE cycle check on MERGE/SPLIT links) is approved.

### D5 — BR2 panel readiness interpretation — **TEAM-APPROVED**
- Current implementation (panel must have a presiding judge before use in `hearing` or `ruling`, and cannot lose its last presiding judge while used) is approved.

### D6 — BR8 date constraints interpretation — **TEAM-APPROVED**
- Current implementation (participant `start_date`/`end_date` inside case `filing_date`/`closed_date`, plus `hearing_postponement` `new_date > postponed_from`) is approved.

### D7 — LAWYER participation in RQ1 — **TEAM-APPROVED**
- Current RQ1/reporting scope (no schema change by Person 4) is approved.

### D8 — Postponement chain semantics — **TEAM-APPROVED**
- Actual schema (`hearing_postponement`: `hearing_id`, `postponement_no`, `postponed_from` timestamptz, `new_date` timestamptz, `reason` text, `decision_date` date; PK `(hearing_id, postponement_no)`; `postponement_no > 0`; `new_date > postponed_from`) is approved.

### D9 — Candidate/alternate key approval — **TEAM-APPROVED**
- Current PK/UK/FK/CK set (27/22/38/17) is approved.

### D10 — WITNESS matrix correction — **TEAM-APPROVED**
- P2 v1.3 WITNESS `PUBLIC` only (`role_access` = 21 rows, no `WITNESS -> RESTRICTED`) is implemented, regression-tested (179/179), and **TEAM-APPROVED**.
- **Scope note (BR11 matrix vs. D10):** D10 confirms the WITNESS `PUBLIC`-only correction (and the sourced `JUDGE`/`LAWYER` `SEALED` facts from Analysis v4 §1.2). The remaining grants in the 21-row `role_access` table are a working policy in `sql/02_seed_reference.sql` that can be updated via seed/policy data without DDL changes. Upstream `D-O` identifiers outside D1–D10 are not silently marked approved.

## 5. Limitations not resolved (implementation facts vs. pending team decisions)

### Implementation facts (current schema & security behavior)
- **RLS without `FORCE ROW LEVEL SECURITY` (owner-bypass design):** RLS is enabled (`ENABLE ROW LEVEL SECURITY`) on the 12 intended case-related tables, **not** `FORCE ROW LEVEL SECURITY`. Therefore, table owners (e.g., `postgres` or the DDL owner role) and `BYPASSRLS` roles bypass ordinary RLS policies by design. Application queries run as `casesphere_app` (non-owner, non-superuser, `NOBYPASSRLS`), so RLS is enforced for all application/test sessions under `casesphere_app`. Administration and data-loading connections must not be used for end-user application reads.
- **`ALTER DEFAULT PRIVILEGES` not added:** `sql/01_schema.sql` revokes/grants privileges on the shipped objects explicitly, and does **not** execute `ALTER DEFAULT PRIVILEGES`. Future objects added to `public` or `security` in deployment will follow PostgreSQL defaults unless the deployment/DBA team sets explicit default privileges for the owning role.
- **R2 / R4 / R23 minimum-cardinality limitations (acknowledged, handled by application/operational workflow):**
  - **R2 (Court and Chamber):** The schema does not enforce at commit time that every `court` has at least one `chamber`.
  - **R4 (Panel and Panel Membership):** The schema enforces at most one presiding judge per panel (`uq_panel_member_one_presiding`) and BR2 requires a presiding judge before a panel is used in a `hearing` or `ruling`, but does not guarantee that every `panel` has at least one `panel_member` or a presiding member at all times.
  - **R23 (Document and Document Version):** The schema does not enforce at commit time that every `document` has at least one `document_version`.
- **`casesphere.person_id` GUC:** Remains a non-authoritative legacy surface (ignored by the hardened `security.current_person_id()` path).
- **Real TCP login tests:** Depend on a local password-auth test window; `07_identity_security_tests.sql` and `08_final_security_regression_tests.sql` set temporary throwaway passwords on `p4_login_omar`, `p4_login_karim`, and `p4_login_unmapped` and return all six test login roles (`p4_login_omar`, `p4_login_sara`, `p4_login_karim`, `p4_login_judge`, `p4_login_nadia`, `p4_login_unmapped`) to `NOLOGIN PASSWORD NULL` at completion.
- **External archive untouched:** The attached `CaseSphere-main.zip` was not modified; this audit/remediation was applied to the workspace `Person4/` folder.

### Deployment considerations (non-blocking)
- **Ownership & default privileges:** Whether deployment should add `ALTER DEFAULT PRIVILEGES` or `FORCE ROW LEVEL SECURITY` for a dedicated owner role remains a deployment/ownership choice.
- **Approved decisions:** D1–D10 are **TEAM-APPROVED** (see Section 4).

## 6. Final quality-check summary

- 27 public tables unchanged: **yes**.
- 27 PK / 38 FK / 22 UNIQUE / 17 CHECK / 74 indexes / 24 triggers: **confirmed**.
- 12 RLS policies exist and match matrix: **confirmed**.
- Function grants match least-privilege model: **confirmed**.
- Person 5 scope = Data + Queries + Logging: **confirmed**.
- Referenced paths/files exist (docs/evidence/scripts): **confirmed** (including this file and `final_v2_reproducibility.log`).
- No files outside `Person4/` changed: **confirmed**.
