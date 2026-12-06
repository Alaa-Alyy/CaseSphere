# CaseSphere — Person 5 Handoff (Data + Queries + Logging)

**From:** Person 4 (DB implementation / BR enforcement / security hardening)  
**To:** Person 5 (Data + Queries + Logging)  
**Date:** 2026-12-06  
**Status:** Final release **V6.6.2** (immediate baseline: V6.6.1). SQL & security unchanged from V6.6/V6.6.1 (**179/179 tests PASS, 0 FAIL**, `evidence/final_v6_6_summary.txt`; 21 `role_access` rows; 12 RLS policies). Historical milestones preserved: 88/88, 116/116, 170/170 (v2), and 179/179 (v3–v6.6).

> This handoff replaces earlier Person 5 notes. Person 5 is **not** responsible for application/integration development. Person 5 is responsible for **Data + Queries + Logging**.

---

## 1. Person 5 scope (official)

Person 5 delivers:

1. **`02_data.sql`** (realistic data load) — at least **15 rows in main tables**, including awkward/edge cases.
2. **At least 8 SQL queries** (reporting/operational).
3. **Manual expected-result calculations** for those queries.
4. **Saved query outputs** in `outputs/`.
5. Execution evidence from a **fresh database**.

Do not include app/backend/frontend code in this scope.

---

## 2. What Person 4 already provides

- `sql/01_schema.sql` — schema, constraints, triggers, BR/R9 enforcement, BR11 security model.
- `sql/02_seed_reference.sql` — reference/lookup data.
- Test/validation scripts (`00`, `03`–`08`) and evidence.
- Security docs, confidentiality matrix, and team handoff (`TEAM_HANDOFF.md`).

Person 5 should build on this schema; do not redesign tables or weaken rules.

---

## 3. Execution workflows (SEPARATED — read before running)

### WARNING (destructive)
`sql/00_test_harness.sql` calls `p4test.reset_business_data()`, which **TRUNCATES all business tables** (`ruling_action, ruling, document_version, document, hearing_postponement, hearing, representation, case_participant, case_link, panel_member, judge, lawyer, organization, person, party, chamber, court_case, court`) and **RESTARTS IDENTITY**. Reference/lookup tables are not truncated.
**NEVER run `00_test_harness.sql` (or any Person 4 test script that depends on it) against the database containing Person 5 final project data.**

### Cluster-isolation rule (critical)
PostgreSQL roles (`casesphere_app`, `casesphere_admin`, `p4_login_*`) are **cluster-level objects**, not database-local objects. Running `createdb` inside an existing PostgreSQL cluster does **not** isolate roles.
- **Do NOT** run role-creating/modifying scripts (`01_schema.sql`, `05`, `07`, `08`) against a shared or uncontrolled PostgreSQL cluster.
- Role provisioning must be controlled and coordinated with the integration environment administrator.

### Track 1 — Person 4 isolated regression testing (ephemeral cluster only)
Person 4's full 9-script test suite runs **only** through the dedicated ephemeral PostgreSQL cluster orchestrator:
```bash
bash scripts/run_p4_tests.sh --ephemeral-cluster casesphere_p4_verify
# PowerShell: scripts/run_p4_tests.ps1 -DbName casesphere_p4_verify
```
Direct `psql -f` execution of `05`, `07`, or `08` on a normal cluster is refused by the SQL ephemeral guard.

### Track 2 — Person 5 data/query preparation & Track 3 — Team integration (dedicated integration cluster)
Use a **dedicated integration PostgreSQL cluster/environment** coordinated with the integration environment administrator. **Never run `00_test_harness.sql` or `03`–`08` against the integration dataset.**

```bash
# On the dedicated integration cluster (coordinated with the environment administrator):
# 1. Initialize schema & reference data using a privileged owner/admin connection (NOT casesphere_app):
psql -p 5432 -d casesphere_p5_integration -v ON_ERROR_STOP=1 -f sql/01_schema.sql
psql -p 5432 -d casesphere_p5_integration -v ON_ERROR_STOP=1 -f sql/02_seed_reference.sql
# 2. Load Person 5 realistic data (privileged connection, NOT casesphere_app):
psql -p 5432 -d casesphere_p5_integration -v ON_ERROR_STOP=1 -f sql/02_data.sql
# 3. Run Person 5 queries and save outputs under outputs/:
psql -p 5432 -d casesphere_p5_integration -v ON_ERROR_STOP=1 -f sql/05_queries.sql
```

Save query outputs in `outputs/`. Final team integration testing validates Person 5's dataset and queries (including read-only checks under `casesphere_app`) without running Person 4's destructive harness.

---

## 4. Safe loading (critical)

- **Load data using a privileged setup connection** (DB owner/admin/superuser in local controlled environment).
- **Do NOT load data as `casesphere_app`.**
- `casesphere_app` is intentionally least-privilege: SELECT on public tables, no DML, no EXECUTE on public functions.
- Do not grant broad DML or broad function EXECUTE to `casesphere_app` to simplify loading.
- If needed, use a separate, documented loader role with only the required DML privileges; keep `casesphere_app` read-only.

---

## 5. Data requirements (make it testable)

Include at least 15 rows in main tables and cover awkward cases:

- Appeal to a **higher** court level (BR1 valid) and keep invalid appeal cases out.
- Linked cases (`RETRIAL`/`MERGE`/`SPLIT`/`APPEAL`) with valid dates/constraints.
- Case participants with PARTY roles only (no JUDGE/LAWYER in `case_participant`).
- Representation rows (lawyer represents participant) and panel membership.
- Hearings with valid BR3 combinations (`HELD` + outcome; non-held + no outcome).
- At least one postponed hearing and one ruling.
- Ruling actions (UPHOLDS/OVERTURNS/MODIFIES) where target is `JUDGMENT` (BR10).
- Cases/documents across confidentiality levels (PUBLIC/RESTRICTED/CONFIDENTIAL/SEALED).
- Person/org/judge/lawyer subtype rows consistent with R9.

Main tables to prioritize (>=15 rows where realistic): `party`, `person`, `court_case`, `case_participant`, `hearing`, `document`, `document_version`, `ruling` (or as many as schema/data realism allows); reference tables already seeded.

---

## 6. Minimum 8 queries (suggested set)

Person 5 may choose equivalent queries, but cover these intents:

1. Case list with court/chamber/level/confidentiality.
2. Upcoming or recent hearings by case/court.
3. Participants and roles per case.
4. Lawyer representation per case participant.
5. Documents and latest version per case.
6. Rulings and ruling actions (appeal/overturn/modify chain).
7. Cases with postponements / hearing outcome summary.
8. Confidentiality/BR11-relevant report (e.g., cases by confidentiality level; who can access what should be explained, not bypassed).

For each query: include SQL, manual expected result calculation, and saved output in `outputs/`.

---

## 7. BR11/access notes for Person 5

- BR11 uses login-bound identity (`security.person_login` + `session_user`), not `casesphere.person_id`.
- For normal data loading, use owner/admin connection.
- For BR11 read checks, use a provisioned PostgreSQL login mapped via `security.bind_person_login()` (admin/owner only), then:

```sql
SET ROLE casesphere_app;
SELECT set_config('casesphere.role_type_id', '<role_type_id>', false);
SELECT * FROM v_accessible_cases;
```

- `casesphere_app` cannot call `security.bind_person_login()` and cannot execute public helper functions.

---

## 8. Known limitations (do not hide)

- BR7 interpretation (ruling requires hearing for same case+panel; any hearing status counts) is **TEAM-APPROVED** (D3).
- BR9 actor traceability is partial where schema lacks universal actor linkage.
- Registry tables may be readable under current BR11 scope decision; case/document-derived tables are protected by RLS.
- `casesphere.person_id` GUC is non-authoritative/legacy.
- Upstream P2 v1.3 WITNESS matrix correction applied in Person4: WITNESS has PUBLIC only (no RESTRICTED/CONFIDENTIAL/SEALED). Do not re-add WITNESS->RESTRICTED.

---

## 9. Person 5 compatibility notes (must follow)

### 9.1 `GENERATED ALWAYS AS IDENTITY` (explicit IDs)
- Many PKs are `GENERATED ALWAYS AS IDENTITY` (e.g., `party.party_id`, `court.court_id`, `court_case.case_id`, `document.document_id`, `ruling.ruling_id`, lookup IDs). **Not all PKs are identity**: subtype/associative tables use PKs that are also FKs (e.g., `person.party_id` is PK/FK to `party`, not identity; `case_link`/`ruling_action`/`panel_member`/`representation` use composite PKs).
- **Preferred:** omit identity columns and let PostgreSQL generate them; capture IDs with `RETURNING` or by natural keys.
- If explicit IDs are required for deterministic loading, use `OVERRIDING SYSTEM VALUE` on the actual identity table and then align the sequence.

Safe example (actual identity table: `court`):
```sql
INSERT INTO court (court_id, court_name, court_level_id)
OVERRIDING SYSTEM VALUE
VALUES (9001, 'P5 Test Court', (SELECT court_level_id FROM court_level WHERE rank_no = 1));

SELECT setval(
  pg_get_serial_sequence('court', 'court_id'),
  (SELECT MAX(court_id) FROM court),
  true
);
```

**Person/party note (R9):** `person` is a subtype of `party`. `person.party_id` is **not** an identity column; it is a PK/FK referencing `party.party_id`. To insert a person with explicit IDs, insert the `party` row first (identity) with `party_kind='P'`, then insert the `person` row using that same `party_id`:
```sql
BEGIN;
INSERT INTO party (party_id, party_kind) OVERRIDING SYSTEM VALUE VALUES (9001, 'P');
INSERT INTO person (party_id, national_id, full_name) VALUES (9001, 'P5-NID-001', 'Test Person');
SELECT setval(pg_get_serial_sequence('party','party_id'), (SELECT MAX(party_id) FROM party), true);
COMMIT;
```
Use only columns that exist in the actual schema (`person` has `party_id`, `national_id`, `full_name`; it has no `date_of_birth`).

### 9.2 `chamber.specialization` is NOT NULL
- `chamber.specialization` is required. Do not insert NULL and do not relax the constraint.
- Provide a concrete specialization value for every chamber row.

### 9.3 Postponement (`hearing_postponement`) required fields / restrictions (actual schema)
Actual columns (all NOT NULL):
- `hearing_id` (integer, NOT NULL, FK to `hearing.hearing_id`) — required.
- `postponement_no` (integer, NOT NULL) — required sequence number for that hearing.
- `postponed_from` (`timestamptz`, NOT NULL) — original scheduled timestamp.
- `new_date` (`timestamptz`, NOT NULL) — new scheduled timestamp.
- `reason` (`text`, NOT NULL) — postponement reason (free text).
- `decision_date` (`date`, NOT NULL) — decision date.

Actual constraints (schema-verified):
- Composite PK: `(hearing_id, postponement_no)`.
- FK: `hearing_id -> hearing(hearing_id)`.
- `ck_hearing_postponement_no`: `postponement_no > 0`.
- `ck_hearing_postponement_dates`: `new_date > postponed_from`.

Not present in schema (do not assume): `reason_code`, enumerated reason-code list, `new_hearing_id`, `ck_postponement_not_self`.

### 9.4 `document_version.created_by_person_id` is NOT NULL
- Every `document_version` row must reference a valid existing `person.party_id`.
- Use a real person id (seeded or loaded earlier in the same transaction/script).

### 9.5 Timestamps use `timestamptz` (schema-verified)
Actual `timestamptz` columns in Person4 schema:
- `hearing.scheduled_at` (`timestamptz`, NOT NULL)
- `hearing_postponement.postponed_from` (`timestamptz`, NOT NULL)
- `hearing_postponement.new_date` (`timestamptz`, NOT NULL)

Other date/time columns are `date` (schema-verified in `sql/01_schema.sql`):
- `court_case.filing_date`, `court_case.closed_date` (`date`)
- `case_link.link_date` (`date`)
- `case_participant.start_date`, `case_participant.end_date` (`date`)
- `representation.start_date`, `representation.end_date` (`date`)
- `judge.appointed_on`, `judge.retired_on` (`date`)
- `panel.formed_on`, `panel.dissolved_on` (`date`)
- `hearing_postponement.decision_date` (`date`)
- `ruling_action.action_date` (`date`)

Note: `document_version` has no `uploaded_at` or date column (columns: `document_id`, `version_no`, `created_by_person_id`), and `ruling` has no `ruling_date` column (columns: `ruling_id`, `case_id`, `panel_id`, `ruling_type_id`, `summary`, `document_id`). Use the actual type for each column.
- Use timezone-aware values for `timestamptz` (ISO-8601 with offset or `TIMESTAMPTZ` literals), e.g. `'2026-05-01 10:00:00+02'`.
- Do not rely on ambiguous local timestamps for `timestamptz` columns.

---

## 10. Script naming and execution contract (Person 4 vs Person 5)

### Person 4 actual script order (DB/security implementation + tests)
1. `sql/01_schema.sql` — schema/constraints/triggers/RLS/security functions (setup).
2. `sql/02_seed_reference.sql` — reference/lookup seed (setup).
3. `sql/00_test_harness.sql` — test harness (test support).
4. `sql/03_positive_tests.sql` — positive tests.
5. `sql/04_negative_tests.sql` — negative tests (expects/contains failing statements inside controlled blocks; **not** a standalone project rehearsal script).
6. `sql/05_access_control_tests.sql` — BR11 access-control tests.
7. `sql/06_validation_queries.sql` — structure/validation checks.
8. `sql/07_identity_security_tests.sql` — identity/TCP security checks.
9. `sql/08_final_security_regression_tests.sql` — final security regression.

### Person 5 expected deliverable names (official team plan)
- `sql/02_data.sql` — Person 5 realistic project data (main deliverable; >=15 rows in main tables).
- `sql/05_queries.sql` (or equivalent agreed name) — Person 5 query/report script(s).
- `outputs/` — saved query outputs + manual expected-result calculations.

> Naming collision note: Person 4 already uses `04_negative_tests.sql` for DB negative tests. Do **not** rename existing Person 4 scripts (references/logs depend on them). Person 5 should keep its data file as `02_data.sql` and use a non-conflicting query filename (recommended: `05_queries.sql`) unless the team explicitly agrees otherwise.

### One unambiguous end-to-end rule (team)
- **Do NOT run Person 4 verification tests and Person 5 final data loading in the same PostgreSQL cluster or database.**
- **Track 1 (Person 4 isolated regression testing):** run `bash scripts/run_p4_tests.sh --ephemeral-cluster` (creates a temporary `initdb` cluster, runs `01,02,00,03,04,05,06,07,08`, and destroys it).
- **Track 2 & 3 (Person 5 preparation & team integration):** on a dedicated integration cluster coordinated with the environment administrator, load `01_schema.sql`, `02_seed_reference.sql`, and `02_data.sql` using a privileged setup connection (never `casesphere_app`), then run Person 5 queries (`05_queries.sql`) and save outputs in `outputs/`. Never run `00_test_harness.sql` or `03`–`08` here.

---

## 11. Files to read first

1. `TEAM_HANDOFF.md`
2. `docs/confidentiality_matrix.md`
3. `docs/BR11_SECURITY_REVIEW.md`
4. `docs/test_results.md`
5. `docs/execution_report.md`
