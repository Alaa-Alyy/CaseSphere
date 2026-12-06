# Person 4 — Execution Report

**Project:** CaseSphere — Court Case Registry
**Scope:** PostgreSQL 16 physical implementation and BR1–BR11 enforcement
**Author:** Person 4
**Date:** 6 December 2026
**Status:** Complete (P2 v1.3 WITNESS-matrix + V-01..V-10 remediation verified). Historical milestones: 88/88, 116/116, 170/170 (pre-correction), 179/179 v3 (pre-BOM fix). **Current final fresh-run (v5): 179/179 PASS, 0 FAIL** (`casesphere_p4_final_v5`, `evidence/final_v5_summary.txt`); **second fresh DB reproducibility: 179/179 PASS** (`casesphere_p4_final_v5_repro2`, `evidence/final_v5_reproducibility.log`). Prior v4 BOM-remediated run also 179/179 (`evidence/final_v4_summary.txt`). WITNESS=PUBLIC only; `role_access_rows=21`; 12 RLS policies; all 6 test logins `NOLOGIN`.

---

## 1. Executive summary

Person 4 delivered a PostgreSQL 16 schema for exactly the 27 relations of the
Person 3 logical model, with primary keys, foreign keys (including the composite
BR5 key), unique constraints, check constraints, not-null constraints, indexes,
business-rule functions/triggers, BR11 row-level security, a non-login
application role, reference seed data, and an executable test suite.

| Item | Result |
|---|---|
| Relations implemented | **27 / 27** (23 conceptual entities + 4 lookups) |
| Primary keys | 27 |
| Foreign keys | 38 (37 single-column + 1 composite BR5 FK) |
| Unique constraints | 22 |
| Check constraints | 17 |
| Indexes | 74 |
| Non-internal triggers | 24 (including 3 deferred constraint triggers) |
| RLS policies | 12 (on 12 case-related tables; expanded from 2 in historical Run A/B) |
| Business rules | **BR1–BR11 implemented**, plus R9 party totality/disjointness |
| Executed checks | **179 / 179 passed, 0 failed** (current v5/v4; historical: 88 original, 116 post-hardening, 170 pre-correction) |
| Security review | BR11 identity was **spoofable**; hardened to login-bound identity, retested |
| Reproducibility | Fresh schema+seed reproduced identical inventory |
| Person 1/2/3 files modified | **None** |

The only caveats are documented interpretation and source gaps, not execution
failures: BR7, BR9, BR10 and the BR11 matrix are working interpretations pending
team approval, and the official assignment brief/team plan are absent from the
archive.

---

## 2. Environment

| Item | Value |
|---|---|
| Host platform | Windows, project at `C:\Users\hp\Desktop\CaseSphereProject\CaseSphere-main` |
| Execution environment | WSL 2, Ubuntu 24.04 |
| Database server | PostgreSQL **16.15** (`Ubuntu 16.15-0ubuntu0.24.04.1`) |
| Cluster | `16/main`, port 5432, status online |
| Server user | `postgres` (peer authentication) |
| Test databases | `casesphere_p4_test` (retained), `casesphere_p4_verify` (original clean-room run), `casesphere_p4_after_security` (post-hardening run), `casesphere_p4_repro` (temporary, dropped), `casesphere_p4_sec` (temporary exploit proof, retained for inspection) |
| Client | `psql` 16.15 inside WSL |
| Character set / locale | UTF-8, `C` locale for test databases |

### 2.1 Why WSL PostgreSQL 16

The Windows installation found during inspection had PostgreSQL **18 client
tools only** (`psql.exe`); `initdb`, `pg_ctl` and a running server were absent.
The task requires PostgreSQL 16, so an isolated PostgreSQL **16.15** cluster was
installed and started in WSL Ubuntu. No pre-existing user database was touched:
the Person 4 databases were created solely for this work.

### 2.2 Isolation

- All DDL and tests ran in databases created with `createdb -T template0`.
- `01_schema.sql` targets an empty database and ends with a hard assertion that
  `public` contains exactly 27 base tables.
- The reproducibility database was dropped after its log was written.
- No Person 1, 2 or 3 source file was edited. `Person4/` is the only directory
  created or modified.

---

## 3. Work performed

### 3.1 Phase 1 — source inspection and audit

Read the actual sources rather than relying on summaries:

- `Court Registry - Analysis v4.docx` — BR1–BR11, R1–R33, L1–L4, D-1–D-8, D-O1–D-O12.
- `Person3/Person3_Logical_Model_and_Normalization_Final.docx` — 27 relations, keys, checks, 3NF notes.
- `Person2/Handoff_v1.3_and_Change_Log.md` and the conceptual handoff DOCX.
- `Person2/review/v1.3_handoff/court_registry_conceptual_er.drawio` (XML labels) and the ER build scripts.
- All `README.md` files.

Findings and decisions were recorded in `Person4/docs/PERSON4_INITIAL_AUDIT.md`
(24 decision records, D-01–D-24). The archive contains no official brief or team
plan; this is recorded as a source limitation.

### 3.2 Phase 2 — schema

`Person4/sql/01_schema.sql` was written in dependency order:

1. Four lookup families and the ranked court/confidentiality levels.
2. Court → chamber → panel → panel member.
3. Party supertype and person/organization subtypes; judge and lawyer.
4. Case, case link, case participant, representation.
5. Hearing, hearing outcome, hearing postponement.
6. Document, document type, document version.
7. Ruling, ruling type, ruling action.
8. Role access.
9. Indexes, including the partial unique index for BR2.
10. Business-rule functions and triggers (BR1–BR11 and R9).
11. RLS role, grants, policies and authorized views.
12. Final 27-table assertion.

Named constraints were used throughout. Types follow the audit: identity
`integer` surrogate keys, `varchar` for codes/names/numbers, `date` for calendar
dates, `timestamptz` for hearing instants, `boolean` for `is_presiding`, `text`
for long free text. Person 3's convention that unmarked attributes are NOT NULL
was applied.

### 3.3 Phase 3 — reference data

`Person4/sql/02_seed_reference.sql` seeds only reference data:

- 3 court levels, 4 confidentiality levels, 7 role types;
- 5 case types, 6 document types, 5 hearing outcomes, 5 ruling types;
- 22 `role_access` grants forming the **working** BR11 matrix, clearly labelled
  as pending approval. Only the JUDGE/LAWYER-SEALED and WITNESS-not-SEALED facts
  are sourced from Analysis v4; the rest is a minimal working policy.

The seed validates its own row counts and fails loudly if a family is incomplete.

### 3.4 Phase 4 — tests

| File | Purpose |
|---|---|
| `00_test_harness.sql` | `p4test` schema, results table, `p4test.record`, `reset_business_data()` |
| `03_positive_tests.sql` | One coherent dataset satisfying all rules, plus 12 positive checks |
| `04_negative_tests.sql` | 35 rejection checks, each asserting a specific SQLSTATE |
| `05_access_control_tests.sql` | 21 RLS/view/function checks as `casesphere_app` |
| `06_validation_queries.sql` | Catalog inventory, FK-index coverage, DB-level BR invariants, summary |

The dataset covers 3 courts, 4 chambers, 6 panels, 10 parties, 7 cases,
10 participants, 4 hearings, 3 postponements, 2 documents, 3 rulings and 4 links.
It deliberately includes edge cases: a closed case, a public case, a confidential
case, a sealed document, a judge who is a party in an unrelated case, and a panel
used before/after formation.

### 3.5 Phase 5 — clean-room execution

A fresh database `casesphere_p4_verify` was created from `template0` and all
seven scripts were run in order with `ON_ERROR_STOP=1`. Every script exited 0;
the suite recorded 88/88 passes and the failure query returned no rows.

### 3.6 Phase 6 — reproducibility

A second fresh database `casesphere_p4_repro` was created and loaded with only
`01_schema.sql` and `02_seed_reference.sql`. The catalog inventory matched
exactly, the seed counts matched, all 27 tables were listed, and the temporary
database was dropped.

### 3.7 Phase 7 — BR11 identity security review and hardening

The delivered BR11 design read the acting person from the custom session setting
`casesphere.person_id`. This was treated as a possible vulnerability and tested,
not assumed:

1. A fresh database `casesphere_p4_sec` was loaded with the original schema.
2. As `casesphere_app`, `SET casesphere.person_id` and `SET casesphere.role_type_id`
   were pointed at another person. The session read a **CONFIDENTIAL** case and a
   **SEALED** document it was not entitled to see, and could switch person
   mid-session. The spoof was real.
3. `GRANT SET ON PARAMETER` was evaluated as a mitigation. A password-authenticated
   test login without the grant could still `SET` the custom GUC; PostgreSQL
   documents the `SET` privilege as not meaningful for `USERSET` parameters. The
   route was rejected and removed.
4. The schema was hardened to bind identity to the PostgreSQL login
   (`session_user`) through a new `security.person_login` mapping, with
   `security` wrappers and provision-only functions. `casesphere.person_id` is now
   ignored. `casesphere.role_type_id` is a client hint that is validated against
   the roles the person actually holds in the case. `SECURITY DEFINER` functions
   use `search_path = pg_catalog` with qualified names, `PUBLIC` lost default
   function `EXECUTE`, and `casesphere_app` lost the person-parameterised helpers
   and all access to the mapping table.
5. A new 28-check suite, `sql/07_identity_security_tests.sql`, was written and run.
   Part of it uses real password-authenticated TCP logins so that
   `SET SESSION AUTHORIZATION`, `RESET SESSION AUTHORIZATION` and `DISCARD ALL`
   are tested as a normal login, not simulated as the owner.
6. The **entire** suite was rerun in a fresh database
   `casesphere_p4_after_security`: **116/116 passed** (historical milestone; the original 88 plus the 28
   security checks), with the 21 ACCESS labels preserved and the `public`
   inventory unchanged.

Full analysis, exploit transcript, rejected mitigation and residual risks are in
`Person4/docs/BR11_SECURITY_REVIEW.md`.

---

## 4. Final results

### 4.1 Test totals (actual)

Original run (preserved evidence, database `casesphere_p4_verify`):

```
 category  | total | passed | failed
-----------+-------+--------+--------
 ACCESS    |    21 |     21 |      0
 NEGATIVE  |    35 |     35 |      0
 POSITIVE  |    12 |     12 |      0
 STRUCTURE |    20 |     20 |      0
(4 rows)

 total_checks | passed | failed
--------------+--------+--------
           88 |     88 |      0
```

Post-hardening run (database `casesphere_p4_after_security`):

```
 category  | total | passed | failed
-----------+-------+--------+--------
 ACCESS    |    21 |     21 |      0
 NEGATIVE  |    35 |     35 |      0
 POSITIVE  |    12 |     12 |      0
 SECURITY  |    28 |     28 |      0
 STRUCTURE |    20 |     20 |      0
(5 rows)

 grand_total | passed | failed
-------------+--------+--------
         116 |    116 |      0
```

The original 88-check log is preserved unchanged. The post-hardening run is a
separate log; the failure query returned 0 rows in both runs.

### 4.2 Catalog totals (actual, clean run)

```
 base_tables | primary_keys | foreign_keys | unique_constraints | check_constraints | indexes | triggers | rls_policies
-------------+--------------+--------------+--------------------+-------------------+---------+----------+--------------
          27 |           27 |           38 |                 22 |                17 |      74 |       24 |            2
```

### 4.3 Business-rule status

| Rule | Implemented | Tested | Approval status |
|---|---|---|---|
| BR1 appeal hierarchy | Yes | 6 checks | Source wording clear |
| BR2 presiding judge | Yes | 6 checks | Working interpretation (D-O7) |
| BR3 outcome iff HELD | Yes | 4 checks | Source wording clear |
| BR4 JUDICIAL/LEGAL excluded | Yes | 5 checks | Source wording clear (LEGAL extension from Person 2) |
| BR5 filer same case | Yes | 3 checks | Source wording clear |
| BR6 no self-link | Yes | 3 checks | Source wording clear |
| BR7 panel-case connection | Yes | 4 checks | **Pending approval (D-O1)** |
| BR8 participant dates | Yes | 6 checks | Source wording clear |
| BR9 judge conflict | Yes | 6 checks | **Client-unconfirmed (CQ3/D-O4)** |
| BR10 no MERGE/SPLIT cycle | Yes | 3 checks | **Proposed rule (D-O9)** |
| BR11 confidentiality | Yes | 23 original + 28 security checks | **Matrix pending approval (D-O3); identity hardened after review** |
| R9 party totality | Yes | 6 checks | Person 3 requirement |

### 4.4 Structural integrity checks

- Exactly the 27 expected relations; no missing or extra table.
- Every relation has a primary key.
- All 38 FKs have a covering index (set-equality check on key columns).
- No `NOT VALID` constraints.
- Zero stored-data violations for BR1–BR10, R9.
- Every role type has at least one access grant.
- The three sourced BR11 facts are present.

---

## 5. Problems encountered and resolutions

| # | Problem | Impact | Resolution |
|---:|---|---|---|
| 1 | Windows PostgreSQL 18 had client tools only; no server binaries/service | Could not use the Windows install for a PostgreSQL 16 target | Installed/started isolated PostgreSQL 16.15 in WSL Ubuntu 24.04 |
| 2 | WSL `/tmp` was cleared by a restart | An intermediate evidence file was lost | Evidence logs are now written directly to the Windows-mounted `Person4/evidence/` directory and regenerated from live runs |
| 3 | An earlier `cp && createdb` chain aborted, leaving `reproducibility.log` as an error stub | Invalid evidence file | Replaced with a complete scripted schema+seed run; log now records the reproduced inventory and successful drop |
| 4 | Table owner bypasses RLS, which can make RLS look broken | Access tests could pass/fail for the wrong reason | Tests use `SET ROLE casesphere_app` (non-owner, non-superuser, non-BYPASSRLS); owner bypass is itself tested and documented |
| 5 | Party + subtype are two rows, so a row trigger cannot enforce totality immediately | A bare party insert would otherwise be accepted | Deferred constraint triggers check at commit; the operational consequence is documented for Person 5 |
| 6 | Cross-table checks can race under concurrency | Two sessions could each miss the other's uncommitted row | All cross-table triggers take a transaction-scoped advisory lock (`731001`) |
| 7 | No official assignment brief or team plan in the archive | Grading criteria and original BR wording unverifiable | Recorded as a source limitation; latest available sources used |
| 8 | BR7/BR9/BR10/BR11 are ambiguous or unapproved | Implementation might not match final client intent | Each working interpretation is named, sourced to a Person 2 decision, tested against that interpretation, and flagged |
| 9 | BR11 identity was read from a client-controlled custom GUC | `casesphere_app` could impersonate another person and read a CONFIDENTIAL case and a SEALED document | Proven by live test, then replaced with login-bound identity (`session_user` → `security.person_login`) and retested |
| 10 | `GRANT SET ON PARAMETER` looked like a possible GUC fix | It does not constrain `USERSET`/custom GUCs; a real login could still `SET` the identity parameter | Experiment rejected and removed; the trusted path no longer reads a person GUC at all |

No test was skipped, weakened or marked passed without execution. A failed
attempt was fixed in the SQL or the test expectation, not hidden.

---

## 6. Deliverables

```
Person4/
├── README.md
├── PERSON5_HANDOFF.md
├── docs/
│   ├── PERSON4_INITIAL_AUDIT.md
│   ├── business_rules_implementation.md
│   ├── BR11_SECURITY_REVIEW.md
│   ├── test_results.md
│   ├── execution_report.md
│   └── PERSON4_FINAL_REPORT.md
├── evidence/
│   ├── full_test_run.log
│   ├── full_test_run_after_security.log
│   ├── identity_security_tests.log
│   ├── after_security_inventory.log
│   └── reproducibility.log
└── sql/
    ├── 00_test_harness.sql
    ├── 01_schema.sql
    ├── 02_seed_reference.sql
    ├── 03_positive_tests.sql
    ├── 04_negative_tests.sql
    ├── 05_access_control_tests.sql
    ├── 06_validation_queries.sql
    └── 07_identity_security_tests.sql
```

The required files `sql/01_schema.sql`, `sql/04_negative_tests.sql` and
`docs/PERSON4_INITIAL_AUDIT.md` are present, plus the supporting suite,
identity-security suite and documentation.

---

## 7. Reproduce from scratch

From WSL, with the project at
`/mnt/c/Users/hp/Desktop/CaseSphereProject/CaseSphere-main`:

```bash
cd /mnt/c/Users/hp/Desktop/CaseSphereProject/CaseSphere-main

dropdb --if-exists casesphere_p4_verify
createdb -T template0 -E UTF8 --locale=C -O postgres casesphere_p4_verify

for f in 01_schema.sql 02_seed_reference.sql 00_test_harness.sql \
         03_positive_tests.sql 04_negative_tests.sql \
         05_access_control_tests.sql 06_validation_queries.sql; do
    psql -X -q -v ON_ERROR_STOP=1 -d casesphere_p4_verify -f "Person4/sql/$f" || break
done
```

Expected final output: 88 checks, 88 passed, 0 failed, and a 27/27/38/22/17/74/24/2
catalog snapshot. To inspect results:

```bash
psql -d casesphere_p4_verify -c \
  "SELECT category, count(*), count(*) FILTER (WHERE passed) FROM p4test.results GROUP BY 1 ORDER BY 1;"
```

To reproduce the **current 116-check** run, use a fresh database and append the
identity-security suite. That suite temporarily enables six test logins over TCP
and needs `PGPASSWORD`; it returns them to `NOLOGIN` at the end:

```bash
createdb -T template0 -E UTF8 --locale=C -O postgres casesphere_p4_after_security
for f in 01_schema 02_seed_reference 00_test_harness 03_positive_tests \
         04_negative_tests 05_access_control_tests 06_validation_queries; do
    psql -X -q -v ON_ERROR_STOP=1 -d casesphere_p4_after_security \
         -f "Person4/sql/$f.sql" || break
done
PGPASSWORD=p4test-only-do-not-use psql -X -q -v ON_ERROR_STOP=1 \
    -d casesphere_p4_after_security \
    -f Person4/sql/07_identity_security_tests.sql
```

Expected: 116 checks, 116 passed, 0 failed (including 28 SECURITY checks). The
optional schema-only reproducibility check is `01_schema.sql` followed by
`02_seed_reference.sql` in another empty database.

---

## 8. Database state at handoff

| Database | State |
|---|---|
| `casesphere_p4_test` | Retained; contains the seeded schema, positive dataset and results for demonstration/inspection |
| `casesphere_p4_verify` | Original clean-room run database; 88/88 results, preserved for comparison |
| `casesphere_p4_after_security` | Post-hardening run database (historical); 116/116 results, including 28 SECURITY checks |
| `casesphere_p4_sec` | Exploit-proof database from the security review; retained for inspection |
| `casesphere_p4_repro` | Dropped after the reproducibility check |
| Cluster | PostgreSQL 16.15, `16/main`, online on port 5432 |

No pre-existing user database was created, altered or dropped.

---

## 9. Remaining work and risks

### 9.1 Requires the team/client, not more database work

1. Approve or replace the BR7 interpretation (panel held at least one hearing of the case).
2. Confirm or withdraw BR9 (judge conflict) as a business rule.
3. Confirm BR10 as a write-time rejection rule.
4. Approve the 22-grant BR11 matrix, or replace the seed; no DDL change is needed.
5. Decide whether postponements require a strict chain (current rule: only `new_date > postponed_from`).
6. Decide whether to add deferred “one or more” constraints for chambers, panel members and document versions beyond BR2.
7. Approve the login-provisioning model (one PostgreSQL login per person) and name who may call `security.bind_person_login`.

### 9.2 Known technical limitations

- The advisory lock serializes all business-rule writes; this is safe but not benchmarked.
- RLS covers `SELECT` on 12 case-related tables (`court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`); registry/profile tables remain readable under D2 (expanded from the historical 2-table Run A/B baseline).
- Login-bound identity requires **one PostgreSQL login per person** and correct
  provisioning. A shared application login gives every user of that connection the
  same identity, and the database cannot detect a pool that hands one person's
  authenticated connection to another person.
- There is no ruling date, so `ruling_action.action_date` cannot be compared with the ruling it acts on (Person 3 gap).
- A party and its subtype must be inserted in one transaction because of the deferred totality check.

### 9.3 Person 5 readiness

The schema is ready to be consumed by the application layer. The handoff document
specifies connection role, per-person login identity, provisioning, insert
ordering, RLS behaviour and the test harness. The main application-side
obligations are:

- provision **one PostgreSQL login per person**, bind it with
  `security.bind_person_login`, and grant it `casesphere_app`;
- connect as that login and `SET ROLE casesphere_app`; never share one login
  across different people in a connection pool;
- set only `casesphere.role_type_id` (the active-role hint) after authentication;
  `casesphere.person_id` is ignored;
- insert `party` and its subtype in one transaction;
- never insert `JUDGE`/`LAWYER` into `case_participant`;
- treat the access matrix as policy data to be approved.

---

## 10. Completion assessment

| Area | Assessment |
|---|---|
| Source inspection | Complete, with missing-source limitation documented |
| 27-relation schema | Complete and reproduced |
| Constraints and indexes | Complete (27 PK / 38 FK / 22 UQ / 17 CHECK / 74 indexes) |
| BR1–BR11 | Implemented and tested (unapproved interpretations flagged) |
| R9 | Implemented and tested |
| Access control | RLS, functions, views, role and matrix implemented and tested; identity hardened against GUC spoofing |
| Test evidence | Real execution: 88/88, 116/116, 170/170 preserved as historical milestones; current final 179/179 + repro 179/179 executed and logged (`evidence/final_v3_*`) |
| Security review | Exploit proven, parameter-ACL dead end documented, login-bound fix tested |
| Documentation | Audit, rule guide, security review, results, execution report, handoff, README, final report |
| Person 1/2/3 integrity | No files modified |
| Person 5 readiness | Ready, with the obligations above |

**Overall:** Person 4's implementation scope is complete. The remaining items are
business approvals, per-person login provisioning, and Person 5 application work,
not unfinished database deliverables.


---

## Final remediation addendum (2026-12-06, post-review)

### What was executed
- Hardened security.bind_person_login() role validation and one-login-per-person enforcement (sql/01_schema.sql).
- Added RLS to case-related tables and created 10 new policies (total 12) (sql/01_schema.sql).
- Replaced broad public-function grants with explicit allowlist (none for casesphere_app, none for PUBLIC) (sql/01_schema.sql).
- Added sql/08_final_security_regression_tests.sql (SEC-29..SEC-80 + SEC-48B/62B).
- Made 05/08 idempotent for login-role setup in fresh runs (test harness support).
- Fixed hardcoded reconnect in 08 Part D to use current DB/user dynamic conninfo.

### Fresh run (evidence)
- DB casesphere_p4_final_v2: 01,02,00,03,04,05,06,07,08 all ran with ON_ERROR_STOP=1.
- Final summary (historical pre-correction milestone): **170/170 PASS, 0 FAIL**. Log: evidence/final_v2_summary.txt. Current final is 179/179 (see v3 logs).

### Reproducibility
- DB casesphere_p4_final_v2_repro: same scripts, same order.
- Result (historical pre-correction milestone): **170/170 PASS, 0 FAIL**. Log: evidence/final_v2_reproducibility.log. Current final reproducibility is 179/179 (`evidence/final_v3_reproducibility.log`).

### Notes
- A first 08 draft exposed 3 test-design mismatches (bind tests used already-bound persons; panel-sharing assumption; missing document versions). The tests were corrected to match actual data/contract and the final run passed. No security control was weakened.