# Person 4 — Final Report

**Project:** CaseSphere — Court Case Registry
**Role:** Person 4 — PostgreSQL database implementation and BR1–BR11 enforcement
**Date:** 6 December 2026
**Database:** PostgreSQL 16.15
**Overall result:** **Current final (v5, V-01..V-10 remediated; v4 BOM-remediated also 179/179) — 179/179 executed checks passed on fresh DB (`casesphere_p4_final_v5`) with 0 failures; reproducibility 179/179 on second fresh DB (`casesphere_p4_final_v5_repro2`).** Historical milestones preserved: 88/88 original, 116/116 post-hardening, 170/170 pre-WITNESS-correction (v2), 179/179 pre-BOM-fix (v3). Final state: 12 RLS policies, 21 `role_access` grants (WITNESS PUBLIC only), login-bound identity, one-login-per-person, no PUBLIC/casesphere_app EXECUTE on public functions, all 6 test logins returned to `NOLOGIN`.

---

## 1. Executive summary

Person 4 implemented the complete physical database for the CaseSphere court
registry on PostgreSQL 16. The schema contains exactly the **27 relations** of
Person 3's logical model, with **27 primary keys, 38 foreign keys, 22 unique
constraints, 17 check constraints, 74 indexes and 24 triggers**. All eleven
business rules (BR1–BR11) and the R9 party supertype rule are enforced inside
the database, including row-level security for confidentiality.

A fresh database was built from `template0`, loaded, and tested in a single
clean-room run. **All 88 checks passed with zero failures**: 12 positive,
35 negative, 21 access-control and 22 structure checks in the current v3 final run (historical runs: 20 structure in pre-correction). A second fresh database
reproduced the schema and reference seed with an identical catalog inventory.

A later focused security review of BR11 found that the original session identity
(`casesphere.person_id`) was **spoofable**: the application role could impersonate
another person and read a CONFIDENTIAL case and a SEALED document. A PostgreSQL
parameter ACL was tested and rejected. Identity was rebound to the PostgreSQL
login (`session_user`) through a new `security` schema, the original 88 checks
were preserved, and a 28-check security suite was added. The full suite was rerun
from scratch at that milestone: **116/116 passed, 0 failed**. Historical pre-correction remediation run: 170/170 passed (`evidence/final_v2_summary.txt`). **Current final (v3, P2 v1.3 WITNESS correction): 179/179 passed, 0 failed** (`evidence/final_v3_summary.txt`, `evidence/final_v3_reproducibility.log`).

The implementation is faithful to the sources and does not modify Person 1, 2 or
3 files. The remaining open items are business approvals (BR7, BR9, BR10, the
BR11 matrix and the per-person login provisioning model) and application work for
Person 5, not unfinished database deliverables.

---

## 2. Sources inspected

The source documents were read directly, not summarized from earlier chat.

| Source | Used for |
|---|---|
| `Court Registry - Analysis v4.docx` | BR1–BR11 wording, R1–R33, L1–L4, decisions D-1–D-8 and D-O1–D-O12 |
| `Person3/Person3_Logical_Model_and_Normalization_Final.docx` | The authoritative 27 relations, attributes, PK/FK/UQ/CHECK, nullability convention |
| `Person2/Handoff_v1.3_and_Change_Log.md` | Working interpretations for BR2/BR7/BR9/BR10/BR11 and recorded source conflicts |
| `Person2/docs/Person2_Conceptual_ER_Handoff.docx` | Conceptual decision register, entity register, validation notes |
| `Person2/review/v1.3_handoff/court_registry_conceptual_er.drawio` | Diagram XML labels and entity/attribute inventory |
| `Person2/diagrams/er_model.py`, build scripts | Consistency reference only; Person 3 is authoritative for DDL |
| `README.md` files | Scope and handoff notes |

**Missing from the archive:** `Information-Modelling-Project.docx` (official
brief, required queries, grading) and `Court-Registry-Team-Plan.pdf` (team
contract, original BR wording). This is a source limitation, recorded in the
audit and repeated here. The PNG/PDF diagram exports could not be rendered in
this environment; their `.drawio` source was inspected instead.

The full inspection record, including 24 decision records (D-01–D-24), is in
`Person4/docs/PERSON4_INITIAL_AUDIT.md`.

---

## 3. The 27 relations

Person 3 defines 23 conceptual entities plus 4 classification lookups. The count
was verified by enumerating the document, not assumed.

| # | Relation | Kind |
|---:|---|---|
| 1 | `court_level` | Lookup / hierarchy |
| 2 | `court` | Entity |
| 3 | `chamber` | Entity |
| 4 | `panel` | Entity |
| 5 | `panel_member` | Association |
| 6 | `party` | Supertype |
| 7 | `person` | Subtype |
| 8 | `organization` | Subtype |
| 9 | `judge` | Role entity |
| 10 | `lawyer` | Role entity |
| 11 | `role_type` | Lookup |
| 12 | `case_type` | Lookup (L1) |
| 13 | `court_case` | Entity |
| 14 | `case_link` | Association |
| 15 | `case_participant` | Association |
| 16 | `representation` | Association |
| 17 | `hearing_outcome` | Lookup (L2) |
| 18 | `hearing` | Entity |
| 19 | `hearing_postponement` | Entity |
| 20 | `document_type` | Lookup (L3) |
| 21 | `document` | Entity |
| 22 | `document_version` | Entity |
| 23 | `ruling_type` | Lookup (L4) |
| 24 | `ruling` | Entity |
| 25 | `ruling_action` | Association |
| 26 | `confidentiality_level` | Lookup |
| 27 | `role_access` | Permission fact |

No entity, attribute or relationship was added, removed or renamed. The schema's
final assertion aborts if the count is anything other than 27.

---

## 4. Implementation

### 4.1 Physical design

- **Keys:** identity `integer` surrogate keys except where Person 3 specifies a
  natural/composite key. Seven tables have composite primary keys:
  `panel_member`, `case_link`, `representation`, `hearing_postponement`,
  `document_version`, `ruling_action`, `role_access`.
- **Nullability:** Person 3's convention (“a nullable attribute is marked NULL”)
  is applied. Only eight columns are nullable; everything else is NOT NULL.
- **Types:** `varchar` for codes/names/numbers, `date` for calendar dates,
  `timestamptz` for hearing instants, `boolean` for `is_presiding`, `text` for
  long free text. No type is fixed by Person 3; the choices are documented.
- **Naming exceptions:** role-named FKs use `judge_id`, `from_case_id`,
  `to_case_id`, `target_ruling_id`, `by_ruling_id`, as in Person 3.
- **Indexes:** 74 total, including primary/unique backends and explicit indexes
  for every foreign-key/relationship path. The FK coverage check proves all 38
  FKs are covered by an index prefix.
- **BR2 index:** `uq_panel_member_one_presiding` is a partial unique index on
  `panel_member(panel_id) WHERE is_presiding`.

### 4.2 Business rules

| Rule | Implementation | Objects |
|---|---|---|
| BR1 | Appeal target must be at a strictly higher court level; hierarchy updates re-validate | `trg_case_link_br1`, `trg_court_case_br1_guard`, `trg_court_br1_guard`, `trg_chamber_br1_guard`, `fn_assert_appeal_level` |
| BR2 | At most one presiding judge; exactly one before panel use; last one cannot be removed from a used panel | `uq_panel_member_one_presiding`, `trg_hearing_panel_ready`, `trg_ruling_panel_ready`, `trg_panel_member_presiding_guard`, `fn_assert_panel_ready` |
| BR3 | Outcome present iff status = HELD | `ck_hearing_outcome_iff_held` |
| BR4 | Only PARTY-category roles in `case_participant`; lookup cannot be changed into JUDICIAL/LEGAL while used | `trg_case_participant_br4`, `trg_role_type_category_guard`, `fn_assert_party_role` |
| BR5 | Document filer must be a participant of the same case | Composite FK `fk_document_filer_same_case` |
| BR6 | A case cannot link to itself | `ck_case_link_distinct` |
| BR7 | Ruling panel must have held a hearing of the same case; last supporting hearing protected | `trg_ruling_br7`, `trg_hearing_br7_guard`, `fn_assert_hearing_for_ruling` |
| BR8 | Participant dates inside filing/closed dates; case-date changes re-validate | `trg_case_participant_br8`, `trg_court_case_br8_guard`, `fn_assert_participant_dates` |
| BR9 | Judge cannot be a participant in a case they heard/ruled; four creation paths guarded | `trg_case_participant_br9`, `trg_panel_member_br9`, `trg_hearing_br9`, `trg_ruling_br9` |
| BR10 | No MERGE/SPLIT cycle | Recursive-CTE `trg_case_link_br10` |
| BR11 | Role-based confidentiality with per-role access, never merged; RLS on 12 case-related tables; identity bound to the PostgreSQL login | `security.person_login`, `security.current_person_id`, session wrappers, `fn_person_case_roles`, `fn_can_access_case`, `fn_can_access_document`, `v_accessible_cases`, `v_accessible_documents`, 12 RLS policies |
| R9 | Party is total and disjoint over person/organization | `ck_party_kind`, subtype guards, 3 deferred constraint triggers |

All cross-table triggers acquire the transaction-scoped advisory lock
`pg_advisory_xact_lock(731001)` so concurrent transactions cannot each validate
against stale state. The lock is released at transaction end.

Business-rule errors use SQLSTATE `23514` with messages beginning
`BRn violated:` or `R9 violated:`; declarative constraints return their natural
SQLSTATE (`23514`, `23505`, `23503`, `23502`). The negative tests assert the
specific code, so a rule cannot “pass” by failing for an unrelated reason.

### 4.3 Reference data

`02_seed_reference.sql` seeds only reference data:

- 3 court levels (First Instance, Appeal, Supreme/Cassation);
- 4 confidentiality levels (PUBLIC 0 … SEALED 3);
- 7 role types (5 PARTY, 1 JUDICIAL, 1 LEGAL);
- 5 case types, 6 document types, 5 hearing outcomes, 5 ruling types;
- 21 `role_access` grants (WITNESS PUBLIC only, corrected per P2 v1.3 from an earlier 22-grant draft).

The access matrix is explicitly labelled **working policy pending team approval**.
The only sourced facts are that JUDGE and LAWYER may see SEALED and WITNESS may
not (Analysis v4 §1.2). The rest is a minimal, internally consistent policy so
BR11 can be exercised. Replacing the matrix requires no DDL change.

### 4.4 Access control and trusted identity

- `casesphere_app` is `NOLOGIN`, non-superuser, non-`BYPASSRLS`, and does not own
  the tables.
- RLS is enabled on 12 case-related tables (`court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`) with one `SELECT` policy each (12 policies total; historical Run A/B baseline had 2 policies).
- The session wrappers resolve the acting person from `session_user` via
  `security.person_login`, then call the existing helpers. The helpers are
  `SECURITY DEFINER` with `search_path = pg_catalog` and fully qualified names,
  avoiding both policy recursion and search-path hijacking.
- `casesphere.person_id` is **ignored**. `casesphere.role_type_id` is a client
  hint that is validated against the roles the person actually holds in the case.
- `PUBLIC` lost its default function `EXECUTE`; `casesphere_app` cannot call the
  person-parameterised helpers, read or write `security.person_login`, or assume
  `casesphere_admin`. Provisioning is restricted to the owner/`casesphere_admin`.
- Authorized views are `security_invoker` and expose the acting role.
- The table owner bypasses RLS by design; tests use `SET ROLE casesphere_app`.

The original design trusted a custom GUC and was proven spoofable. The exploit,
the rejected parameter-ACL mitigation, the hardened design and the 28 security
tests are documented in `docs/BR11_SECURITY_REVIEW.md`.

---

## 5. Files delivered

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

The specifically required files are all present:

- `Person4/sql/01_schema.sql`
- `Person4/sql/04_negative_tests.sql`
- `Person4/docs/PERSON4_INITIAL_AUDIT.md`
- `Person4/docs/business_rules_implementation.md`
- `Person4/docs/test_results.md`
- `Person4/docs/execution_report.md`
- `Person4/PERSON5_HANDOFF.md`
- `Person4/README.md`
- `Person4/docs/PERSON4_FINAL_REPORT.md` (this file)

No Person 1, 2 or 3 file was created, edited, moved or deleted. The archive root
and those folders remain untouched.

---

## 6. Object counts (actual, from the clean run)

| Object | Count |
|---|---:|
| Base tables in `public` | **27** |
| Primary keys | **27** |
| Foreign keys | **38** |
| Unique constraints | **22** |
| Check constraints | **17** |
| Indexes | **74** |
| Non-internal triggers | **24** |
| RLS policies | **2** |

Supporting details:

- 38 FKs = 37 single-column FKs + 1 composite FK (`document → case_participant`
  for BR5). The composite FK is backed by `uq_case_participant_id_case`.
- 24 triggers include **3 deferred constraint triggers** for R9
  (`trg_party_subtype_totality`, `trg_person_delete_totality`,
  `trg_organization_delete_totality`).
- 37 functions = 15 helper functions + 22 trigger functions.
- The 27-table count is re-asserted at the end of `01_schema.sql`, so a partial
  or over-broad schema fails immediately.
- The FK-index validation checks set equality between the index key prefix and
  each FK's `conkey`; result: **0 unindexed foreign keys**.
- No constraint is `NOT VALID`.

### 6.1 Security objects and roles (outside `public`)

The 27-table `public` model is unchanged. Trusted identity adds:

| Object | Count / value |
|---|---:|
| `security` schema | 1 |
| Tables in `security` | 1 (`person_login`) |
| Indexes in `security` | 2 (primary key + supporting index) |
| Functions in `security` | 6 (5 `SECURITY DEFINER`, 1 invoker) |
| Production roles | `casesphere_app`, `casesphere_admin` (both `NOLOGIN`) |
| `casesphere_app` access to identity mapping | none |
| `casesphere_app` raw access helpers | revoked |
| `casesphere_admin` provisioning functions | 2 (`bind`/`unbind`) |

Grant changes from the original delivery:

| Privilege | Before | After |
|---|---|---|
| `PUBLIC` `EXECUTE` on public functions | default (all) | revoked |
| `casesphere_app` `EXECUTE` on `fn_can_access_*` / `fn_person_case_roles` | granted | revoked |
| `casesphere_app` `EXECUTE` on session wrappers | not applicable | granted (4 functions) |
| `casesphere_app` access to identity mapping | not applicable | none |
| `casesphere_admin` provisioning functions | not applicable | granted (2 functions) |
| RLS policy expression | person GUC | `security.session_can_access_*` (login-bound) |

---

## 7. Actual test results

### 7.1 Clean-room run

| Field | Value |
|---|---|
| Database | `casesphere_p4_verify`, created from `template0`, UTF-8, locale C |
| Server | PostgreSQL 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1) |
| Execution | `psql -X -q -v ON_ERROR_STOP=1`, scripts 01 → 02 → 00 → 03 → 04 → 05 → 06 |
| Script exits | all 7 scripts exited 0 |
| Result | **88 / 88 passed, 0 failed** |
| Failures query | 0 rows |
| Log | `Person4/evidence/full_test_run.log` |

```
 category  | total | passed | failed
-----------+-------+--------+--------
 ACCESS    |    21 |     21 |      0
 NEGATIVE  |    35 |     35 |      0
 POSITIVE  |    12 |     12 |      0
 STRUCTURE |    20 |     20 |      0

 total_checks | passed | failed
--------------+--------+--------
           88 |     88 |      0
```

### 7.2 Results by rule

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

### 7.3 What the negative tests prove

Every forbidden operation was attempted and rejected with the expected SQLSTATE:

- **BR1:** equal-level appeal, downward appeal, moving a source up, raising a
  court level under an existing appeal — all `23514`.
- **BR2:** empty panel, no presiding judge, removing the last presiding judge
  (`23514`), second presiding judge (`23505`).
- **BR3:** HELD without outcome and non-HELD with outcome — `23514`.
- **BR4:** JUDICIAL and LEGAL participant roles, and changing a used role to
  JUDICIAL — `23514`.
- **BR5:** filer from another case — `23503`.
- **BR6:** self-link — `23514`.
- **BR7:** panel that never heard the case, deleting the last supporting hearing
  — `23514`.
- **BR8:** start before filing, end after closing, and both case-date moves —
  `23514`.
- **BR9:** all four conflict paths — `23514`.
- **BR10:** SPLIT link closing a cycle — `23514`.
- **R9:** wrong subtype, double subtype, bare party at commit, deleting the only
  subtype — `23514`.
- **General:** NOT NULL (`23502`), UNIQUE (`23505`), FK (`23503`), CHECK
  (`23514`).

### 7.4 What the access tests prove

21 checks under `SET ROLE casesphere_app`:

- PLAINTIFF sees its CONFIDENTIAL case but not a SEALED case.
- WITNESS does not see CONFIDENTIAL, and permissions are never merged with
  PLAINTIFF's.
- Document access requires both the document level and the case level.
- Derived LAWYER and JUDGE roles see the cases they represent/heard, including
  SEALED documents.
- A role the person does not hold in the case yields zero rows.
- No session identity yields zero rows.
- The owner sees all 7 cases (documented bypass).
- `fn_can_access_case`, `fn_can_access_document`, `v_accessible_cases` and
  `v_accessible_documents` agree with RLS.

### 7.5 Reproducibility

A second fresh database `casesphere_p4_repro` was created from `template0` and
loaded with only `01_schema.sql` and `02_seed_reference.sql`. It reproduced:

| Object | Count |
|---|---:|
| Base tables | 27 |
| Primary keys | 27 |
| Foreign keys | 38 |
| Unique constraints | 22 |
| Check constraints | 17 |
| Indexes | 74 |
| Triggers | 24 |
| RLS policies | 2 |

Seed rows reproduced: 3 court levels, 4 confidentiality levels, 7 role types,
21 role-access grants (P2 v1.3 corrected; WITNESS PUBLIC only), 6 document types, 5 hearing outcomes, 5 ruling types,
5 case types. The temporary database was dropped. Log:
`Person4/evidence/reproducibility.log`.

---

### 7.6 Post-hardening run B (116/116) — historical milestone

A fresh database `casesphere_p4_after_security` was created and every script was
run with `ON_ERROR_STOP=1`; `07` used `PGPASSWORD` for its temporary real-login
tests.

| Field | Value |
|---|---|
| Database | `casesphere_p4_after_security`, created fresh |
| Server | PostgreSQL 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1) |
| Execution | `01 → 02 → 00 → 03 → 04 → 05 → 06 → 07` |
| Result | **116 / 116 passed, 0 failed** |
| Original 88 | All preserved; 21 ACCESS labels unchanged |
| New SECURITY | 28 / 28 |
| Failures query | 0 rows |
| Logs | `evidence/full_test_run_after_security.log`, `evidence/identity_security_tests.log` |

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

Security checks:

| ID | Scenario | Result |
|---|---|---|
| SEC-01 | Authorized PLAINTIFF sees CONFIDENTIAL case | PASS |
| SEC-02 | Unauthorized person cannot see the case | PASS |
| SEC-03 | Tamper `casesphere.person_id`: case stays hidden | PASS |
| SEC-04 | Tampered person GUC cannot expose a document | PASS |
| SEC-05 | Same tamper through the authorized view | PASS |
| SEC-06 | Tampered role GUC to an unheld role (JUDGE) | PASS |
| SEC-07 | Tampered role GUC to APPELLANT not held in the case | PASS |
| SEC-08 | App cannot call `bind_person_login` (`42501`) | PASS |
| SEC-09 | App cannot call `fn_can_access_case` (`42501`) | PASS |
| SEC-10 | App cannot call `fn_can_access_document` (`42501`) | PASS |
| SEC-11 | App cannot insert into `security.person_login` (`42501`) | PASS |
| SEC-12 | App cannot read `security.person_login` (`42501`) | PASS |
| SEC-13 | Unmapped login sees no cases | PASS |
| SEC-14 | Missing active-role context sees no rows | PASS |
| SEC-15 | Non-numeric role treated as no role | PASS |
| SEC-16 | Unknown numeric role rejected | PASS |
| SEC-17 | Unknown person GUC ignored; login identity applies | PASS |
| SEC-18 | App cannot create a shadow object in `public` (`42501`) | PASS |
| SEC-19 | App cannot assume `casesphere_admin` (`42501`) | PASS |
| SEC-20 | Authorized LAWYER still sees a SEALED document | PASS |
| SEC-21 | Authorized derived JUDGE still sees the heard case | PASS |
| SEC-22 | Real login cannot `SET SESSION AUTHORIZATION` to another person (`42501`) | PASS |
| SEC-23 | Real login `RESET SESSION AUTHORIZATION` does not escalate | PASS |
| SEC-24 | `DISCARD ALL` does not adopt a tampered person GUC | PASS |
| SEC-25 | Real login cannot assume `casesphere_admin` (`42501`) | PASS |
| SEC-26 | Real Omar ignores a person GUC set to Karim | PASS |
| SEC-27 | Real Omar `RESET SESSION AUTHORIZATION` preserves identity | PASS |
| SEC-28 | Real unmapped login sees no cases even with a valid role hint | PASS |

The exploit proof, rejected parameter-ACL experiment and residual risks are in
`docs/BR11_SECURITY_REVIEW.md`.

---

## 8. PostgreSQL status

| Item | Status |
|---|---|
| Target major version | PostgreSQL 16 |
| Server used | PostgreSQL 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1) in WSL Ubuntu 24.04 |
| Cluster | `16/main`, port 5432, **online** |
| Windows PostgreSQL 18 | Client tools only; no `initdb`/`pg_ctl` server binaries, so not used |
| Test database retained | `casesphere_p4_test` — seeded schema, positive dataset and recorded results |
| Original clean-room database | `casesphere_p4_verify` — 88/88 results, preserved |
| Post-hardening database | `casesphere_p4_after_security` — 116/116 results, including 28 SECURITY checks |
| Exploit-proof database | `casesphere_p4_sec` — retained for inspection |
| Reproducibility database | `casesphere_p4_repro` — created, checked, dropped |
| Other databases touched | None |
| `casesphere_app` | Exists; NOLOGIN, non-superuser, non-BYPASSRLS, does not own tables |
| `casesphere_admin` | Exists; NOLOGIN provisioning role, no table ownership, no `BYPASSRLS` |
| Identity mappings | `security.person_login`, provisioned by owner/`casesphere_admin` |

At handoff the server is running and both retained databases are queryable. The
Person 4 work created only its own databases; it did not alter any pre-existing
user database.

---

## 9. Business-rule status and open interpretations

| Rule | Implemented | Tested | Approval status |
|---|---|---|---|
| BR1 appeal level | Yes | 6 checks | Clear in source |
| BR2 presiding judge | Yes | 6 checks | Working interpretation: complete before use (D-O7) |
| BR3 outcome iff HELD | Yes | 4 checks | Clear in source |
| BR4 JUDICIAL/LEGAL excluded | Yes | 5 checks | Clear; LEGAL extension comes from Person 2 |
| BR5 filer same case | Yes | 3 checks | Clear in source |
| BR6 no self-link | Yes | 3 checks | Clear in source |
| BR7 panel-case connection | Yes | 4 checks | **Pending approval (D-O1)** |
| BR8 participant dates | Yes | 6 checks | Clear in source |
| BR9 judge conflict | Yes | 6 checks | **Client-unconfirmed (CQ3/D-O4)** |
| BR10 no MERGE/SPLIT cycle | Yes | 3 checks | **Proposed rule (D-O9)** |
| BR11 confidentiality | Yes | 23 original + 28 security checks | **Matrix pending approval (D-O3); identity hardened after review** |
| R9 party totality | Yes | 6 checks | Person 3 requirement |

### 9.1 Unresolved issues

1. **BR7 meaning.** The implementation requires the ruling panel to have held at
   least one hearing of the same case. This is the only concrete interpretation
   in Person 2 v1.3 (D-O1); it is not client-approved.
2. **BR9 existence.** The client has not confirmed that the judge-conflict rule
   exists (CQ3/D-O4). It is implemented as a working rule.
3. **BR10 status.** Cycle rejection is a proposed rule (D-O9), implemented at
   write time.
4. **BR11 matrix.** No access matrix was drawn or approved (D-O3). The seed has
   21 grants (corrected per P2 v1.3 so WITNESS has PUBLIC only): sourced facts plus a labelled working policy. This is policy
   data, not a schema shortcoming. The BR11 **mechanism** is now identity-hardened
   and security-tested; only the policy values remain unapproved.
5. **Per-person login provisioning.** Identity is bound to the PostgreSQL login.
   One login per person is required; a shared login is a shared identity. Who may
   call `security.bind_person_login`, and how bindings are reviewed, is an
   operational decision.
6. **Missing official brief and team plan.** Grading criteria and the original
   BR wording could not be verified.
7. **Postponement chain.** Only `new_date > postponed_from` is enforced; a strict
   chain was left open by Person 3 and is not invented (D-15).
8. **No ruling date.** Person 3's `RULING` has no date, so
   `RULING_ACTION.action_date` cannot be compared with the ruling it acts on
   (D-13). No column was invented.
9. **Mandatory “one or more” ends.** Chambers, panel members and document
   versions are not forced to be non-empty except where BR2 requires a panel
   before use (D-16).
10. **Ruling document case.** R27 does not require the ruling's document to be in
    the same case (D-14). No extra trigger was added.
11. **RLS scope.** Policies exist on all 12 case-related tables (`court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`; expanded from the historical 2-table Run A/B baseline). Registry/profile tables remain readable under D2.
12. **Concurrency.** The advisory lock is safe but not benchmarked under load.
13. **Diagram rendering.** PNG/PDF exports could not be visually rendered; the
    `.drawio` XML was inspected and matched the Person 2 registers.

None of these prevents the schema from being used. Each is either policy data, a
documented logical-model gap, or a single isolated trigger that can be changed
without touching the 27-relation structure.

---

## 10. Person 5 readiness

The database is ready to be consumed by the application layer.

**Provided to Person 5:**

- a complete, reproducible schema;
- a documented error contract;
- a non-login application role, a provisioning role, and RLS policies;
- login-bound trusted identity with restricted provisioning;
- authorized views for the common access path;
- reference data and a replaceable policy matrix;
- insert-order recipes for party/subtype, panels, cases, documents and rulings;
- a regression suite (**116 checks**) that can be rerun before integration changes.

**Person 5 must do:**

1. Provision **one PostgreSQL login per person**, bind it with
   `security.bind_person_login`, and grant it `casesphere_app`; run as the owner
   only for administration. Never share one login across different people.
2. Connect as that login, `SET ROLE casesphere_app`, and set only
   `casesphere.role_type_id` after authentication (`casesphere.person_id` is
   ignored).
3. Insert `party` + its subtype in **one transaction** (deferred R9).
4. Never insert `JUDGE`/`LAWYER` into `case_participant`.
5. Complete a panel (exactly one presiding judge) before hearings/rulings.
6. Create a hearing before a ruling for the same case/panel.
7. Keep participant dates inside filing/closed dates.
8. File documents only through a participant of the same case.
9. Handle `BRn violated:` errors specifically and `42501` as an authorization bug.
10. Treat the BR11 matrix as unapproved policy data.
11. Add write grants deliberately; `casesphere_app` currently has SELECT only.
12. Add separate migrations for any changes; do not edit `Person4/` files.

Details and examples are in `Person4/PERSON5_HANDOFF.md`.

---

## 11. Completion assessment

| Area | Assessment | Evidence |
|---|---|---|
| Source inspection | Complete; missing brief/plan documented | `docs/PERSON4_INITIAL_AUDIT.md` |
| 27-relation schema | Complete; exact inventory asserted | `sql/01_schema.sql`, clean-run log |
| Constraints and indexes | Complete (27/38/22/17/74) | Catalog snapshot |
| Triggers and functions | Complete (24 triggers, 37 functions) | Catalog snapshot |
| BR1–BR11 | Implemented and tested | 75 rule-specific checks |
| R9 | Implemented and tested | 6 checks |
| Access control | RLS, functions, views, roles, matrix, login-bound identity | 21 access + 2 structure + 28 security checks |
| Identity security | Exploit proven; parameter ACL rejected; login-bound fix tested | `docs/BR11_SECURITY_REVIEW.md` |
| Test evidence | Real execution: 88/88, 116/116, 170/170 preserved as historical milestones; **current final 179/179 fresh run + 179/179 repro** | `evidence/full_test_run.log`, `evidence/full_test_run_after_security.log`, `evidence/final_v2_summary.txt`, `evidence/final_v2_reproducibility.log`, `evidence/final_v3_summary.txt`, `evidence/final_v3_reproducibility.log` |
| Reproducibility | Identical inventory from scratch | `evidence/reproducibility.log` |
| Documentation | Audit, rule guide, security review, results, execution report, handoff, README, this report | `Person4/` |
| Person 1/2/3 integrity | No files modified | Only `Person4/` created |
| Person 5 readiness | Ready, with the obligations above | `PERSON5_HANDOFF.md` |

**Overall completion:** Person 4's database implementation and enforcement scope
is **complete**. The schema creates, enforces, tests and documents all 27
relations and all 11 business rules on PostgreSQL 16, with reproducible evidence.
The BR11 identity vulnerability found during review was fixed and retested. The
only remaining items are team/client approvals of the documented working
interpretations, per-person login provisioning, and Person 5's application
integration.

---

*Primary evidence: `Person4/evidence/full_test_run.log` (historical 88/88),
`Person4/evidence/full_test_run_after_security.log` (historical 116/116), `Person4/evidence/final_v2_summary.txt` (historical pre-correction 170/170), `Person4/evidence/final_v3_summary.txt` (historical pre-BOM-fix 179/179), `Person4/evidence/final_v4_summary.txt` (v4 BOM-remediated 179/179), and `Person4/evidence/final_v5_summary.txt` & `Person4/evidence/final_v5_reproducibility.log` (current final 179/179). Detailed rule mechanics:
`Person4/docs/business_rules_implementation.md`. Identity security:
`Person4/docs/BR11_SECURITY_REVIEW.md`. Detailed test evidence:
`Person4/docs/test_results.md`. Execution history and issues:
`Person4/docs/execution_report.md`.*


---

## Final remediation addendum (2026-12-06, post-review)

### Final outcome
Person 4 final remediation is complete on the fresh-run evidence below.

- Current final fresh suite (v5): **179/179 PASS, 0 FAIL** (`casesphere_p4_final_v5`; v4: `casesphere_p4_final_v4` = 179/179). Historical pre-correction: 170/170 (`casesphere_p4_final_v2`); historical pre-BOM-fix: 179/179 (`casesphere_p4_final_v3`).
- Current final reproducibility (v5): **179/179 PASS, 0 FAIL** (`casesphere_p4_final_v5_repro2`; v4: `casesphere_p4_final_v4_repro2` = 179/179). Historical pre-correction: 170/170 (`casesphere_p4_final_v2_repro2`).
- No files outside Person4/ modified.

### Security findings (before -> after)
| Finding | Before | After |
|---|---|---|
| ind_person_login() role validation | Checked existence/non-superuser/service role only | Rejects NOLOGIN/BYPASSRLS/CREATEROLE/admin-member/privileged-recursive-member/service roles; enforces one-login-per-person |
| Case-related table direct reads | Only court_case and document had RLS | RLS added for case_participant, hearing, hearing_postponement, 
uling, 
uling_action, 
epresentation, case_link, document_version, panel, panel_member (12 policies total) |
| Function privileges | Broad grant then revoke-3 pattern | Explicit allowlist: PUBLIC none, casesphere_app none on public functions; only security.session_* granted to app |
| Person 5 handoff scope | Contained app/integration wording | Corrected to Data + Queries + Logging; safe loading instructions separated from casesphere_app |

### Files changed (this remediation)
- sql/01_schema.sql
- sql/05_access_control_tests.sql (idempotent login-role setup for hardened bind)
- sql/06_validation_queries.sql (RLS policy count expectation = 12)
- sql/08_final_security_regression_tests.sql (new)
- docs/BR11_SECURITY_REVIEW.md
- docs/business_rules_implementation.md
- docs/test_results.md
- docs/execution_report.md
- docs/confidentiality_matrix.md (new)
- docs/PERSON4_FINAL_REPORT.md
- PERSON5_HANDOFF.md
- TEAM_HANDOFF.md (new)
- README.md
- evidence/final_v2_* (fresh logs/inventories)

### Unresolved / not hidden
- Registry tables remain readable under BR11 scope decision (documented in matrix).
- BR7/BR9 remain documented interpretations pending team approval.
- No sensitive case-related table was left directly readable without policy; direct-read tests passed.