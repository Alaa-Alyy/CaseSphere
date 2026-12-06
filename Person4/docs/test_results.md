# Person 4 — Test Results

**Project:** CaseSphere — Court Case Registry
**Scope:** Executed evidence for the Person 4 physical schema and BR1–BR11 enforcement
**Run date:** 6 December 2026 (original run; UTC log timestamps `2026-12-05 22:56–22:57`; security rerun later the same day)
**Databases under test:** PostgreSQL 16.15 — original `casesphere_p4_verify`, post-hardening rerun `casesphere_p4_after_security`
**Current final result (v5, post-V-06 login-cleanup remediation):** **179 / 179 checks passed, 0 failed** (`evidence/final_v5_summary.txt`, repro `evidence/final_v5_reproducibility.log`). Prior v4 post-BOM remediation: **179 / 179 PASS, 0 FAIL** (`evidence/final_v4_summary.txt`).
**Historical milestones (preserved):** **88 / 88** original (`evidence/full_test_run.log`), **116 / 116** post-hardening (`evidence/full_test_run_after_security.log`), **170 / 170** pre-WITNESS-correction (`evidence/final_v2_summary.txt`).

This document preserves the original executed evidence and records the later
BR11 identity-security rerun as a separate run. The original 88-check log is
untouched; the new run has its own log.

---

## 0. Two recorded runs

| Run | Database | Scope | Checks | Result | Evidence |
|---|---|---|---:|---|---|
| A — original | `casesphere_p4_verify` | 01, 02, 00, 03, 04, 05, 06 | 88 | 88 / 88 | `evidence/full_test_run.log` |
| B — after BR11 hardening | `casesphere_p4_after_security` | all of A + 07 identity-security | 116 | 116 / 116 | `evidence/full_test_run_after_security.log` |
| B — security detail | same | 07 only | 28 | 28 / 28 | `evidence/identity_security_tests.log` |

Run A is described in sections 1–10. Run B is described in section 11. The same
21 ACCESS labels were re-executed in Run B under login-bound identity, so the
access evidence is current as well as historically preserved.

---

## 1. Summary

| Category | Checks | Passed | Failed |
|---|---:|---:|---:|
| POSITIVE | 12 | 12 | 0 |
| NEGATIVE | 35 | 35 | 0 |
| ACCESS (BR11) | 21 | 21 | 0 |
| STRUCTURE | 20 | 20 | 0 |
| **Total** | **88** | **88** | **0** |

Supporting catalog snapshot from the same run:

| Object | Count |
|---|---:|
| Base tables in `public` | 27 |
| Primary keys | 27 |
| Foreign keys | 38 |
| Unique constraints | 22 |
| Check constraints | 17 |
| Indexes | 74 |
| Non-internal triggers | 24 |
| RLS policies | 2 |

Every script exited 0. The failures query returned **0 rows**.

---

## 2. How the tests were executed

Order (Run A; each file run with `psql -X -q -v ON_ERROR_STOP=1`):

1. `01_schema.sql` — DDL, triggers, functions, RLS, role, 27-table final check.
2. `02_seed_reference.sql` — lookups and working BR11 matrix.
3. `00_test_harness.sql` — `p4test` schema, results table, reset helper.
4. `03_positive_tests.sql` — coherent dataset plus positive checks.
5. `04_negative_tests.sql` — 35 rejection checks; each attempted change is rolled back by its PL/pgSQL exception block.
6. `05_access_control_tests.sql` — 21 BR11 checks under `SET ROLE casesphere_app`.
7. `06_validation_queries.sql` — catalog inventory, FK-index coverage, DB-level BR invariants, result summary.

Run B repeated the same seven files and appended:

8. `07_identity_security_tests.sql` — 28 identity-security checks. Part 1 uses simulated per-person logins; Part 2 uses real password-authenticated TCP logins to prove that `SET SESSION AUTHORIZATION`, `RESET SESSION AUTHORIZATION` and `DISCARD ALL` do not change a normal login's identity.

In Run B, `05` and `07` resolve the person from the PostgreSQL login
(`session_user`), not from `casesphere.person_id`; only
`casesphere.role_type_id` remains a client-selected hint. Run B's `07` requires
`PGPASSWORD` for the temporary real-login tests and returns those logins to
`NOLOGIN` at the end.

Negative tests do not merely assert that “something failed”; each captures `RETURNED_SQLSTATE` and compares it with the expected code:

- `23514` — business rule or `CHECK` violation;
- `23505` — uniqueness violation;
- `23503` — foreign-key violation;
- `23502` — not-null violation.

A test that fails for the wrong reason is recorded as failed. No test did.

The harness’s `reset_business_data()` truncates case data while preserving the
reference seed, and `RESTART IDENTITY` keeps repeated runs deterministic.

---

## 3. Results by rule

| Rule | Positive | Negative | Structure | Total | Passed |
|---|---:|---:|---:|---:|---:|
| BR1 | 1 | 4 | 1 | 6 | 6 |
| BR2 | 1 | 4 | 1 | 6 | 6 |
| BR3 | 1 | 2 | 1 | 4 | 4 |
| BR4 | 1 | 3 | 1 | 5 | 5 |
| BR5 | 1 | 1 | 1 | 3 | 3 |
| BR6 | 1 | 1 | 1 | 3 | 3 |
| BR7 | 1 | 2 | 1 | 4 | 4 |
| BR8 | 1 | 4 | 1 | 6 | 6 |
| BR9 | 1 | 4 | 1 | 6 | 6 |
| BR10 | 1 | 1 | 1 | 3 | 3 |
| BR11 | — | — | 2 | 2 (+21 ACCESS) | 23 |
| R9 | 1 | 4 | 1 | 6 | 6 |
| Schema/harness/constraints/dataset | 1 | 5 | 7 | 13 | 13 |
| **Total** | **12** | **35** | **20** | **88** | **88** |

BR11 has no separate POSITIVE/NEGATIVE category; its 21 ACCESS checks assert
both permitted visibility and forbidden invisibility, and its 2 STRUCTURE
checks assert matrix coverage and the sourced facts.

---

## 4. Positive evidence (12/12)

| # | Rule | Check | Evidence recorded |
|---:|---|---|---|
| 3 | R9 | Every party inserted with exactly one subtype | 10 parties: 8 persons, 2 organizations |
| 4 | BR2 | Used panels P1–P3 have exactly one presiding judge | Partial unique index plus readiness trigger |
| 5 | BR4 | Party roles accepted as Case Participant roles | PLAINTIFF, DEFENDANT, APPELLANT, RESPONDENT, WITNESS are all PARTY |
| 6 | BR8 | Participant dates inside case life | Participant ends on the closed date |
| 7 | BR9 | Judge may be a participant in an unrelated case | Judge Hani is PLAINTIFF in P4-CIV-077, never heard by his panels |
| 8 | BR3 | HELD has outcome, SCHEDULED does not | `CHECK ((status = HELD) = (outcome IS NOT NULL))` |
| 9 | BR5 | Document filer belongs to same case | Composite FK `(filed_by_participant_id, case_id)` |
| 10 | BR7 | Ruling panel held a hearing of the same case | P1 heard P4-COM-101 before R1; P2 heard P4-APP-050 before R2/R3 |
| 11 | BR1 | Appeal source rank 1, target rank 2 | P4-COM-101 → P4-APP-050 |
| 12 | BR6 | Links connect two different cases | All four links have source <> target |
| 13 | BR10 | Acyclic MERGE/SPLIT graph accepted | MERGE B→A and SPLIT C→G create no cycle |
| 14 | DATASET | Coherent dataset built | 3 courts, 4 chambers, 6 panels, 10 parties, 7 cases, 10 participants, 4 hearings, 3 postponements, 2 documents, 3 rulings, 4 links |

---

## 5. Negative evidence (35/35)

Each row is an attempted operation that **had to fail**. The SQLSTATE and message
are the error actually returned by PostgreSQL in the run.

### 5.1 BR1 — appeal hierarchy (4)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 15 | Appeal between two first-instance cases | 23514 | target case 1 (rank 1) must be strictly higher than source case 2 (rank 1) |
| 16 | Appeal from appeal court down to first instance | 23514 | target case 1 (rank 1) must be strictly higher than source case 4 (rank 2) |
| 17 | Move an appeal source up to the appeal level | 23514 | target case 4 (rank 2) must be strictly higher than source case 1 (rank 2) |
| 18 | Raise a court level, invalidating an existing appeal | 23514 | target case 4 (rank 2) must be strictly higher than source case 1 (rank 2) |

### 5.2 BR2 — presiding judge (4)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 19 | Use a panel with no members | 23514 | panel 5 must have exactly one presiding judge before it is used (found 0) |
| 20 | Use a panel with members but no presiding judge | 23514 | panel 6 must have exactly one presiding judge before it is used (found 0) |
| 21 | Remove the last presiding judge from a used panel | 23514 | panel 1 is already used and would be left without a presiding judge |
| 22 | Add a second presiding judge | 23505 | duplicate key violates `uq_panel_member_one_presiding` |

### 5.3 BR3 — hearing outcome (2)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 23 | HELD hearing without outcome | 23514 | violates check constraint `ck_hearing_outcome_iff_held` |
| 24 | Non-HELD hearing with outcome | 23514 | violates check constraint `ck_hearing_outcome_iff_held` |

### 5.4 BR4 — role category (3)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 25 | JUDICIAL role as participant | 23514 | role type 6 is not a PARTY role |
| 26 | LEGAL role as participant | 23514 | role type 7 is not a PARTY role |
| 27 | Change a used role type to JUDICIAL | 23514 | role type 5 is used by a Case Participant and cannot become JUDICIAL |

### 5.5 BR5 — document filer (1)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 28 | File a document by a participant of another case | 23503 | violates FK `fk_document_filer_same_case` |

### 5.6 BR6 — self-link (1)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 29 | Link a case to itself | 23514 | violates check constraint `ck_case_link_distinct` |

### 5.7 BR7 — ruling panel (2)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 30 | Panel that never heard the case issues a ruling | 23514 | panel 4 has not held a hearing of case 1 |
| 31 | Delete the last hearing supporting a ruling | 23514 | hearing 1 is the last hearing of case 1 before panel 1 and supports an existing ruling |

### 5.8 BR8 — participant dates (4)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 32 | Participant starts before filing | 23514 | start 2024-01-01 before filing 2024-01-10 |
| 33 | Participant ends after closing | 23514 | end 2024-06-02 after closed 2024-06-01 |
| 34 | Move filing date later than a participant start | 23514 | start 2024-01-10 before new filing 2024-02-01 |
| 35 | Move closed date earlier than a participant end | 23514 | end 2024-06-01 after new closed 2024-05-01 |

### 5.9 BR9 — judge conflict (4)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 36 | Add a judge as a participant in a case they heard | 23514 | party 5 is a judge on a panel that heard or ruled in case 1 |
| 37 | Add a judge to a panel that heard a case they participate in | 23514 | judge 5 is a Case Participant in a case already heard by panel 3 |
| 38 | Connect a conflicted panel to a case by hearing | 23514 | a member of panel 1 is a Case Participant in case 5 |
| 39 | Update a participant into a conflicted judge | 23514 | party 5 is a judge on a panel that heard or ruled in case 1 |

### 5.10 BR10 — cycle (1)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 40 | SPLIT link that closes a MERGE/SPLIT cycle | 23514 | SPLIT link from case 7 to case 3 would create a MERGE/SPLIT cycle |

### 5.11 R9 — party totality (4)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 41 | Organization subtype on a kind-P party | 23514 | party 11 has party_kind P but is being stored as an organization |
| 42 | Second, opposite subtype on the same party | 23514 | party 11 has party_kind P but is being stored as an organization |
| 43 | Bare party with no subtype at commit | 23514 | party 12 must have exactly one subtype, found 0 and 0 |
| 44 | Delete the only subtype of a party | 23514 | deleting this subtype would leave party 13 without exactly one subtype |

### 5.12 General constraints (5)

| # | Attempt | SQLSTATE | Message (actual) |
|---:|---|---|---|
| 45 | NULL `court.court_name` | 23502 | violates not-null constraint on `court_name` |
| 46 | Duplicate `court.court_name` | 23505 | violates `uq_court_name` |
| 47 | Chamber referencing a missing court | 23503 | violates FK `fk_chamber_court` |
| 48 | Confidentiality rank outside 0–3 | 23514 | violates `ck_confidentiality_level_rank` |
| 49 | Ruling action amending/overturning itself | 23514 | violates `ck_ruling_action_distinct` |

---

## 6. BR11 access-control evidence (21/21)

All checks run as `casesphere_app` (so RLS is active) except the explicit owner
bypass check. In **Run A** the session identity was set with
`casesphere.person_id` and `casesphere.role_type_id`; that identity path was
later found to be spoofable. The same 21 ACCESS labels were re-executed in
**Run B** with identity resolved from a provisioned PostgreSQL login
(`session_user`), and still pass 21/21. The table below remains the original
Run A record; the current mechanism is described in section 11 and in
`docs/BR11_SECURITY_REVIEW.md`.

| # | Check | Observed |
|---:|---|---|
| 50 | PLAINTIFF sees its CONFIDENTIAL case through RLS | 1 row |
| 51 | `v_accessible_cases` agrees with RLS for PLAINTIFF | 1 row |
| 52 | PLAINTIFF and WITNESS permissions are never merged | WITNESS sees 0 CONFIDENTIAL rows |
| 53 | SEALED document in CONFIDENTIAL case hidden from PLAINTIFF | 0 rows |
| 54 | PUBLIC document visible to PLAINTIFF when case level allowed | 1 row |
| 55 | PUBLIC document in CONFIDENTIAL case hidden from WITNESS | 0 rows |
| 56 | Derived LAWYER role sees represented case | 1 row |
| 57 | LAWYER may see a SEALED document | 1 row |
| 58 | Derived JUDGE role sees a case the panel heard | 1 row |
| 59 | JUDGE may see a SEALED document | 1 row |
| 60 | Judge not treated as JUDGE in a case where they are a party | 0 rows |
| 61 | Same person as PLAINTIFF sees the public case | 1 row |
| 62 | Party in another case sees nothing | 0 rows |
| 63 | Role not held in the case is rejected | 0 rows |
| 64 | PLAINTIFF cannot see a SEALED case | 0 rows |
| 65 | No session identity yields no rows | 0 rows |
| 66 | Owner bypasses RLS (documented) | owner sees 7 of 7 cases |
| 67 | `fn_can_access_case` matrix | six expected outcomes correct |
| 68 | `fn_can_access_document` requires both levels | PLAINTIFF SEALED=false/PUBLIC=true; LAWYER SEALED=true |
| 69 | `v_accessible_documents` applies both-levels rule | PLAINTIFF sees 1 of 2 |
| 70 | `v_accessible_documents` for LAWYER | LAWYER sees 2 of 2 |

The pair 50/64 and 53/54 demonstrate that access is decided per role and per
level, not by a global flag. Check 52 demonstrates the “never merged” clause:
the WITNESS grant is not combined with the PLAINTIFF grant.

---

## 7. Structure evidence (20/20)

| # | Check | Result |
|---:|---|---|
| 71 | Exactly the 27 Person 3 relations exist | tables=27, missing=none, extra=none |
| 72 | Every relation has a primary key | 0 without PK |
| 73 | Constraint and index inventory | PK=27, FK=38, UQ=22, CHECK=17, INDEX=74, TRIGGER=24, POLICY=2 |
| 74 | All constraints validated | no `NOT VALID` constraints |
| 75 | Every FK has a covering index | unindexed FKs = 0 |
| 76–85 | Stored data satisfies BR1–BR10 | violations = 0 for each |
| 86 | Stored parties are total and disjoint | violations = 0 |
| 87 | Every role type has an access grant | roles without grants = 0 |
| 88 | Sourced BR11 facts present | JUDGE/LAWYER SEALED=true, WITNESS SEALED=false |

The FK coverage check compares the index key prefix with each FK's `conkey`
using set equality, so a composite FK is counted only when an index covers the
whole referencing key.

---

## 8. Reproducibility evidence

A second, separate database `casesphere_p4_repro` was created from `template0`
and loaded with only `01_schema.sql` and `02_seed_reference.sql`
(`Person4/evidence/reproducibility.log`). It reproduced the same inventory:

| Object | Reproduced |
|---|---:|
| Base tables | 27 |
| Primary keys | 27 |
| Foreign keys | 38 |
| Unique constraints | 22 |
| Check constraints | 17 |
| Indexes | 74 |
| Triggers | 24 |
| RLS policies | 2 |

Reference rows reproduced: 3 court levels, 4 confidentiality levels, 7 role
types, 21 role-access grants (P2 v1.3 corrected; historical note: pre-correction run used 22), 6 document types, 5 hearing outcomes, 5 ruling
types, 5 case types. The temporary database was dropped after the check.

---

## 9. What the results do and do not prove

**Proved by execution:**

- The DDL creates exactly 27 relations and the documented constraint/index/trigger inventory from an empty database.
- All 35 forbidden operations are rejected with the expected SQLSTATE.
- All 12 positive paths succeed on one coherent dataset.
- BR11 RLS, functions and views return the expected rows under a non-owner role.
- Stored data satisfies every rule after the positive dataset is built.
- The schema and seed reproduce identically in a fresh database.
- The pre-hardening BR11 identity was **exploitable**: `casesphere_app` could set `casesphere.person_id` and read a CONFIDENTIAL case and a SEALED document it was not entitled to.
- After hardening, GUC tampering, `SET SESSION AUTHORIZATION`, `RESET SESSION AUTHORIZATION` and `DISCARD ALL` do not let a session adopt another person's identity.
- Restricted provisioning, the person-parameterised helpers and the identity mapping table are denied to `casesphere_app` with SQLSTATE `42501`.
- Authorized access is preserved: the 21 ACCESS checks still pass and the 28 SECURITY checks pass.

**Not proved / open:**

- The BR7, BR9, BR10 and BR11 interpretations are working interpretations pending team approval; the tests prove the implementation matches those interpretations, not that the client approved them.
- No performance or high-concurrency load test was run. The advisory-lock design is documented but not benchmarked.
- RLS in Run A (historical baseline) was tested on `court_case` and `document` only. The current final implementation enforces 12 RLS policies across `court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, and `panel_member`.
- Login-bound identity depends on correct provisioning and on **one database login per person**. The database cannot detect an application connection pool that hands one person's authenticated connection to another person. This is an application obligation documented in the handoff.
- The missing official brief/team plan means the grading criteria and original BR wording could not be verified.

---

## 10. Raw evidence

| File | Contents |
|---|---|
| `Person4/evidence/full_test_run.log` | Run A: full clean-room run, every script, final catalog snapshot, 88/88 summary, empty failure list (preserved unchanged) |
| `Person4/evidence/full_test_run_after_security.log` | Run B: all eight scripts, 116/116 summary, empty failure list, post-hardening inventory |
| `Person4/evidence/identity_security_tests.log` | Run B: focused 28-test security transcript with expected, actual and SQLSTATE |
| `Person4/evidence/after_security_inventory.log` | Public inventory, `security` schema objects, roles, bindings and privilege assertions |
| `Person4/evidence/reproducibility.log` | Fresh schema+seed run, reproduced inventory, seed counts, 27-table list, database drop |

All logs are plain text produced by the commands they describe.

---

## 11. Run B - after BR11 identity hardening (116/116) — historical milestone

### 11.1 Why a second run was required

The original BR11 identity came from `casesphere.person_id`. A live test proved
that `casesphere_app` could set it to another person and read a CONFIDENTIAL
case and a SEALED document. A PostgreSQL parameter ACL was tested and rejected:
it does not constrain `USERSET`/custom GUCs.

The schema now binds identity to the PostgreSQL login (`session_user`) through
`security.person_login`, keeps `casesphere.role_type_id` as a validated hint,
revokes the person-parameterised helpers from the application role, and
restricts provisioning to the owner/`casesphere_admin`. The full analysis is in
`docs/BR11_SECURITY_REVIEW.md`.

### 11.2 Run B summary

Database `casesphere_p4_after_security`, created fresh, PostgreSQL 16.15.
Every file ran with `ON_ERROR_STOP=1`; `07` used `PGPASSWORD` for its temporary
real-login tests.

```
 category  | total | passed | failed
-----------+-------+--------+--------
 ACCESS    |    21 |     21 |      0
 NEGATIVE  |    35 |     35 |      0
 POSITIVE  |    12 |     12 |      0
 SECURITY  |    28 |     28 |      0
 STRUCTURE |    20 |     20 |      0

 grand_total | passed | failed
-------------+--------+--------
         116 |    116 |      0
```

Failures query: **0 rows**. The original 88 checks are all still present; the 21
ACCESS labels are unchanged.

### 11.3 Security evidence (28/28)

| ID | Scenario | Expected | Actual | SQLSTATE | Result |
|---|---|---|---|---|---|
| SEC-01 | Authorized PLAINTIFF sees CONFIDENTIAL case | 1 row | 1 row | — | PASS |
| SEC-02 | Unauthorized person cannot see the case | 0 rows | 0 rows | — | PASS |
| SEC-03 | Tamper `casesphere.person_id` to another person | 0 rows | 0 rows | — | PASS |
| SEC-04 | Tampered person GUC cannot expose a document | 0 rows | 0 rows | — | PASS |
| SEC-05 | Tampered person GUC through the authorized view | 0 rows | 0 rows | — | PASS |
| SEC-06 | Tampered role GUC to an unheld role (JUDGE) | 0 rows | 0 rows | — | PASS |
| SEC-07 | Tampered role GUC to APPELLANT, not held in the case | 0 rows | 0 rows | — | PASS |
| SEC-08 | App cannot call `bind_person_login` | 42501 | permission denied for function | 42501 | PASS |
| SEC-09 | App cannot call `fn_can_access_case` | 42501 | permission denied for function | 42501 | PASS |
| SEC-10 | App cannot call `fn_can_access_document` | 42501 | permission denied for function | 42501 | PASS |
| SEC-11 | App cannot insert into `security.person_login` | 42501 | permission denied for table | 42501 | PASS |
| SEC-12 | App cannot read `security.person_login` | 42501 | permission denied for table | 42501 | PASS |
| SEC-13 | Unmapped login sees no cases | 0 rows | 0 rows | — | PASS |
| SEC-14 | Missing active-role context | 0 rows | 0 rows | — | PASS |
| SEC-15 | Non-numeric role value treated as no role | 0 rows | 0 rows | — | PASS |
| SEC-16 | Unknown numeric role rejected | 0 rows | 0 rows | — | PASS |
| SEC-17 | Unknown person GUC ignored; login identity still applies | 1 row | 1 row | — | PASS |
| SEC-18 | App cannot create a shadow object in `public` | 42501 | permission denied for schema | 42501 | PASS |
| SEC-19 | App cannot assume `casesphere_admin` | 42501 | permission denied to set role | 42501 | PASS |
| SEC-20 | Authorized LAWYER still sees a SEALED document | 1 row | 1 row | — | PASS |
| SEC-21 | Authorized derived JUDGE still sees the heard case | 1 row | 1 row | — | PASS |
| SEC-22 | Real login cannot switch session authorization to another person | 42501 | permission denied | 42501 | PASS |
| SEC-23 | Real login `RESET SESSION AUTHORIZATION` does not escalate | identity unchanged, case hidden | `session_user=p4_login_karim; case A rows=0` | 00000 | PASS |
| SEC-24 | `DISCARD ALL` does not adopt a tampered person GUC | case A=0, own case C=1 | `case A=0; case C=1; session_user=p4_login_karim` | — | PASS |
| SEC-25 | Real login cannot assume `casesphere_admin` | 42501 | permission denied to set role | 42501 | PASS |
| SEC-26 | Real Omar ignores person GUC set to Karim | case A=1, Karim case C=0 | `case A=1; case C=0` | — | PASS |
| SEC-27 | Real Omar `RESET SESSION AUTHORIZATION` preserves identity | identity unchanged, case visible | `session_user=p4_login_omar; case A rows=1` | 00000 | PASS |
| SEC-28 | Real unmapped login sees no cases even with a valid role hint | 0 rows | 0 rows | — | PASS |

### 11.4 Inventory after hardening

`public` is unchanged; the security objects are outside it.

| Object | Before | After |
|---|---:|---:|
| Tables / PK / FK / UQ / CHECK in `public` | 27 / 27 / 38 / 22 / 17 | 27 / 27 / 38 / 22 / 17 |
| Indexes / triggers / functions / policies in `public` | 74 / 24 / 37 / 2 | 74 / 24 / 37 / 2 |
| `security` schema | — | 1 |
| `security.person_login` | — | 1 table (PK + supporting index) |
| `security` functions | — | 6 (5 `SECURITY DEFINER`) |
| Production roles | `casesphere_app` | `casesphere_app` + `casesphere_admin` |

Application privileges after hardening:

| Privilege | Value |
|---|---|
| `casesphere_app` → `fn_can_access_case` | denied |
| `casesphere_app` → `fn_can_access_document` | denied |
| `casesphere_app` → `fn_person_case_roles` | denied |
| `casesphere_app` → `bind_person_login` | denied |
| `casesphere_app` → session access wrappers | allowed |
| `casesphere_app` → `security` schema usage | allowed |
| `casesphere_app` → `security.person_login` read/write | denied |

The detailed snapshot is in `evidence/after_security_inventory.log`.


---

## Final remediation addendum (2026-12-06, post-review)

### Historical pre-correction milestone (v2, 170/170)
- DB: `casesphere_p4_final_v2` (fresh, PostgreSQL 16.15)
- Command pattern: `psql -X -v ON_ERROR_STOP=1 -f sql/<script>.sql` in order 01,02,00,03,04,05,06,07,08
- Result (historical pre-correction milestone): **170/170 PASS, 0 FAIL** (`evidence/final_v2_summary.txt`)

| Category | Passed | Total |
|---|---:|---:|
| ACCESS | 21 | 21 |
| NEGATIVE | 35 | 35 |
| POSITIVE | 12 | 12 |
| SECURITY | 82 | 82 |
| STRUCTURE | 20 | 20 |
| **TOTAL (historical v2)** | **170** | **170** |

### New security regression coverage (sql/08_final_security_regression_tests.sql)
- SEC-29..SEC-36: ind_person_login() rejects nonexistent/NOLOGIN/BYPASSRLS/CREATEROLE/service roles/admin member/privileged recursive member.
- SEC-37..SEC-40: valid bind, idempotent rebind, admin correction rebind, one-login-per-person rejection.
- SEC-41..SEC-45: PUBLIC/app no EXECUTE on public functions; app cannot execute arbitrary-person helper or trigger function; security wrapper remains usable.
- SEC-46..SEC-73 (+48B/62B): direct table access checks across case-related tables for authorized, unauthorized, unmapped, multi-role, insufficient-level, and shared-panel cases.
- SEC-74..SEC-80: real TCP password-authenticated logins (Karim/Omar/unmapped) confirm direct table access behavior.

### Historical v2 reproducibility
- Second fresh DB: `casesphere_p4_final_v2_repro`
- Result (historical pre-correction milestone): **170/170 PASS, 0 FAIL** (`evidence/final_v2_reproducibility.log`)

### Current final v4 run (BOM-remediated, 179/179)
- DB: `casesphere_p4_final_v4` (fresh, PostgreSQL 16.15), start `2026-12-06 11:40:18 UTC`, end `2026-12-06 11:40:21 UTC` (`evidence/final_v4_summary.txt`)
- Second fresh DB: `casesphere_p4_final_v4_repro2`, start `2026-12-06 11:41:10 UTC`, end `2026-12-06 11:41:13 UTC` (`evidence/final_v4_reproducibility.log`)
- Result: **179/179 PASS, 0 FAIL**

| Category | Passed | Total |
|---|---:|---:|
| ACCESS | 21 | 21 |
| NEGATIVE | 35 | 35 |
| POSITIVE | 12 | 12 |
| SECURITY | 89 | 89 |
| STRUCTURE | 22 | 22 |
| **TOTAL** | **179** | **179** |

### Current final v5 run (V-06 login-cleanup remediation, 179/179)
- DB: `casesphere_p4_final_v5` (fresh, PostgreSQL 16.15), start `2026-12-06 13:07:27 UTC`, end `2026-12-06 13:07:30 UTC` (`evidence/final_v5_summary.txt`)
- Second fresh DB: `casesphere_p4_final_v5_repro2`, start `2026-12-06 13:07:30 UTC`, end `2026-12-06 13:07:32 UTC` (`evidence/final_v5_reproducibility.log`)
- Result: **179/179 PASS, 0 FAIL** (ACCESS 21, NEGATIVE 35, POSITIVE 12, SECURITY 89, STRUCTURE 22); all 6 test login roles verified `rolcanlogin = false` and `has_password = false` after completion; 21 `role_access` rows (WITNESS PUBLIC only); 12 RLS policies.

### Preserved baselines
- Original: 88/88 PASS (`evidence/full_test_run.log`).
- Previous hardening: 116/116 PASS (`evidence/full_test_run_after_security.log`).
- Historical v3 WITNESS-corrected (pre-BOM fix): 179/179 PASS (`evidence/final_v3_summary.txt`, `evidence/final_v3_reproducibility.log`).