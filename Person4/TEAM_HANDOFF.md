# CaseSphere — Team Handoff (Ready for Person 5)

**Project:** CaseSphere — Court Case Registry  
**Date:** 2026-12-06  
**Status:** Person 4 final security-hardened package (fresh DB verified)  
**Primary audience:** Person 5 (Data + Queries + Logging) and the full team

---

## 1. Current project status (by person)

| Person | Responsibility | Status | Handoff note |
|---|---|---|---|
| Person 1 | Requirements / Business Rules (BR1–BR11, glossary, decisions) | Source of truth | Do not weaken BRs. Any interpretation used by Person 4 is documented. |
| Person 2 | ERD / conceptual-logical handoff | Source of truth | Person 4 preserved the 27-table model and relationships. |
| Person 3 | Logical model / normalization / physical mapping baseline | Source of truth | Person 4 did not redesign tables/keys; enforcement added on top. |
| Person 4 | Physical PostgreSQL implementation + BR/R9 enforcement + access control + tests + evidence | **Complete (Final Release V6.6.2)** | V6.6.1 SQL & security preserved unchanged. Ephemeral-cluster full suite passed: **179/179** (`evidence/final_v6_6_summary.txt`, inherited from V6.6/V6.6.1); V6.6.2 safety & doc checks passed (`evidence/final_v6_6_2_safety_tests.log`). |
| Person 5 | **Data + Queries + Logging** | Next | Follow Section 4 exactly. Do not treat Person 5 as app/integration developer. |

---

## 2. What Person 4 delivered (final)

**Package root:** `Person4/`

- `sql/01_schema.sql` — full DDL (27 public tables, constraints, 24 triggers, 37 public functions, RLS policies, BR11 security functions/schema).
- `sql/02_seed_reference.sql` — reference/lookup seed data.
- `sql/00_test_harness.sql` — test harness (`p4test`).
- `sql/03_positive_tests.sql` — positive rule tests.
- `sql/04_negative_tests.sql` — negative rule tests.
- `sql/05_access_control_tests.sql` — BR11 access-control tests.
- `sql/06_validation_queries.sql` — structure/validation inventory.
- `sql/07_identity_security_tests.sql` — login-bound identity/security tests.
- `sql/08_final_security_regression_tests.sql` — final regression (bind-role validation, function privileges, direct table access, real TCP logins).
- `docs/` — business rules, security review, test results, execution report, final report, confidentiality matrix.
- `evidence/` — fresh logs and privilege/RLS inventories.
- `brief/` — project brief/team-plan images provided by the team.

**No files outside `Person4/` were modified by Person 4.**

---

## 3. Security model (must be preserved)

### 3.1 Identity and BR11
- BR11 identity is **bound to PostgreSQL login** (`session_user`) via `security.person_login`.
- `casesphere.person_id` is **not trusted** (legacy/spoofable). Client may set only `casesphere.role_type_id`.
- `security.bind_person_login()` validates: role exists, LOGIN, not SUPERUSER, not BYPASSRLS, not CREATEROLE, not service role (`casesphere_app`/`casesphere_admin`), not member of `casesphere_admin`, and not recursive member of any superuser/bypassrls/createrole role.
- **One-login-per-person** is enforced by `security.person_login.party_id` UNIQUE + function check.

### 3.2 Case/document confidentiality
- `casesphere_app` has **SELECT only** on public tables and **no EXECUTE** on public functions.
- RLS is enabled on case-related/confidential tables: `court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`.
- Sensitive access decisions use login-bound `security.session_*` functions.
- Reference/lookup tables remain readable (documented). Registry tables (`person`, `organization`, `judge`, `lawyer`, `party`, `court`, `chamber`) remain readable by BR11 scope decision; deployment may tighten if required.

### 3.3 Function privileges
- No broad `GRANT EXECUTE ON ALL FUNCTIONS`.
- `PUBLIC`: no EXECUTE on public functions.
- `casesphere_app`: no EXECUTE on public functions; only required `security.session_*` EXECUTE.
- `security.bind_person_login()` is not executable by `casesphere_app`.

---

## 4. Person 5 handoff (Data + Queries + Logging) — exact scope

Person 5 is responsible for **Data + Queries + Logging** only.

### 4.1 Required deliverables
1. `02_data.sql` (or Person 5 data script) with realistic data: **at least 15 rows in main tables**, including awkward/edge cases.
2. **At least 8 SQL queries** covering reporting/operational needs.
3. **Manual expected-result calculations** for the queries (show working, not just SQL).
4. **Saved query outputs** in `outputs/`.
5. Evidence that scripts/queries were executed from a **fresh database**.

### 4.2 Safe execution & integration workflows (three distinct tracks)
> **Cluster-isolation rule:** PostgreSQL roles (`casesphere_app`, `casesphere_admin`, `p4_login_*`) are **cluster-level objects**, not database-local objects. Running `createdb` inside an existing PostgreSQL cluster does **not** isolate roles. Never run role-creating or role-modifying scripts (`01_schema.sql`, `05`, `07`, `08`) against an uncontrolled or shared PostgreSQL cluster.

1. **Person 4 isolated regression testing (ephemeral cluster only):**
   ```bash
   bash scripts/run_p4_tests.sh --ephemeral-cluster casesphere_p4_verify
   # PowerShell: scripts/run_p4_tests.ps1 -DbName casesphere_p4_verify
   ```
   Direct execution of `05`, `07`, or `08` on a normal cluster is blocked by the SQL ephemeral guard.

2. **Person 5 data/query preparation (dedicated integration cluster):**
   - Use a **dedicated integration PostgreSQL cluster/environment** coordinated with the integration environment administrator (who controls cluster-level role provisioning for `casesphere_app` and `casesphere_admin`).
   - Using an authorized privileged owner/admin connection (never `casesphere_app`), initialize `sql/01_schema.sql`, `sql/02_seed_reference.sql`, and Person 5's `02_data.sql`, then run `05_queries.sql` and save outputs under `outputs/`.
   - **Never** run `00_test_harness.sql` or `03`–`08` against the integration dataset (`00_test_harness.sql` truncates all business tables).

3. **Final team integration testing:**
   - Performed on the dedicated team integration cluster with Person 5's dataset and queries, verifying read-only application behavior under `casesphere_app` without running destructive Person 4 harness scripts.

### 4.3 Safe DB loading rule (important)
- **Do not load data as `casesphere_app`.** `casesphere_app` is intentionally read-only / least-privilege.
- Load `02_data.sql` using a **privileged setup connection** (DB owner/admin/superuser in the controlled project environment), then run application-facing checks as `casesphere_app`.
- Do **not** grant broad DML or broad function EXECUTE to `casesphere_app` just to make loading easier.
- If a dedicated loader role is needed, create a separate constrained role (not `casesphere_app`) and document it.

### 4.4 Data/logging guidance for Person 5
- Include awkward cases: appeals (higher court only), retrials, merges, postponed hearings, canceled/heard outcomes, sealed/confidential/public cases, party/lawyer/judge overlaps, representation, ruling actions.
- Keep data consistent with BR1–BR11 and R9 (invalid rows should be rejected by design).
- Save query outputs with clear filenames in `outputs/` and include a short log of what was run, when, and on which fresh DB.

---

## 5. Evidence (fresh)

| Evidence | Result |
|---|---|
| Full suite (inherited from V6.6/V6.6.1; SQL unchanged in V6.6.2) | **179/179 PASS**, 0 FAIL (`evidence/final_v6_6_summary.txt`) |
| Category totals | ACCESS 21/21, NEGATIVE 35/35, POSITIVE 12/12, SECURITY 89/89, STRUCTURE 22/22 |
| Safety, doc & SQL hash checks (V6.6.2) | **20/20 PASS** (`evidence/final_v6_6_2_safety_tests.log`) + all 9 SQL SHA-256 hashes unchanged (`evidence/sql_sha256_manifest.txt`) |
| Historical V6 second-DB reproducibility | **179/179 PASS**, 0 FAIL (`evidence/final_v6_reproducibility.log`, historical V6) |
| Function privilege audit | `casesphere_app` and `PUBLIC` have no EXECUTE on public functions (`evidence/final_v2_function_privileges.log`) |
| Table privilege audit | `casesphere_app` has SELECT only on public tables (`evidence/final_v2_app_table_privileges.log`) |
| RLS policies | 12 policies on case-related tables (`evidence/final_v2_rls_policies.log`) |

---

## 6. Known limitations (not hidden)

- BR7 interpretation (“ruling requires at least one hearing of same case+panel; any hearing status counts”) is **TEAM-APPROVED** (D3).
- BR9 actor-traceability is enforced where schema provides actor linkage; it is not universal for every write path.
- Registry tables (`person`, `organization`, `judge`, `lawyer`, `party`, `court`, `chamber`) remain readable under BR11 scope decision; tighten with RLS/views if deployment policy requires directory confidentiality.
- `casesphere.person_id` GUC remains non-authoritative (ignored by hardened path) for compatibility; it should not be used as identity.
- Real-login TCP tests require password auth for test roles during the test window; scripts set temporary passwords and remove them, returning all six test roles (`p4_login_omar`, `p4_login_sara`, `p4_login_karim`, `p4_login_judge`, `p4_login_nadia`, `p4_login_unmapped`) to `NOLOGIN PASSWORD NULL` at the end.

---

## 7. Files to read first

1. `TEAM_HANDOFF.md` (this file)
2. `README.md`
3. `docs/confidentiality_matrix.md`
4. `docs/BR11_SECURITY_REVIEW.md`
5. `docs/test_results.md`
6. `docs/execution_report.md`
7. `PERSON5_HANDOFF.md` (Person 5 detailed checklist)
