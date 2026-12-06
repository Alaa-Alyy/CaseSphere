# Person 4 — Initial Audit (Phase 1)

**Project:** CaseSphere — Court Case Registry
**Scope:** Database implementation and business-rule enforcement (Person 4)
**Audit date:** 6 December 2026
**Status:** Audit complete. Implementation follows the Person 3 logical model and the Person 2 v1.3 working baseline, with every unresolved point recorded below.

---

## 1. Project structure inspected

The supplied archive was extracted to:

`C:\Users\hp\Desktop\CaseSphereProject\CaseSphere-main`

```
CaseSphere-main/
├── README.md
├── Court Registry - Analysis v4.docx                  ← Person 1
├── Person2/
│   ├── README.md
│   ├── Handoff_v1.3_and_Change_Log.md
│   ├── diagrams/
│   │   ├── court_registry_conceptual_er.drawio
│   │   ├── court_registry_conceptual_er.pdf
│   │   ├── court_registry_conceptual_er.png
│   │   ├── er_model.py
│   │   └── build_diagram.py
│   ├── docs/
│   │   ├── Person2_Conceptual_ER_Handoff.docx
│   │   ├── Person2_Conceptual_ER_Handoff.pdf
│   │   └── build_handoff_doc.py
│   └── review/
│       ├── v1.2_proposed/
│       └── v1.3_handoff/                               ← current Person 2 baseline
└── Person3/
    ├── README.md
    └── Person3_Logical_Model_and_Normalization_Final.docx
```

There is no `Person4/` or `Person5/` folder in the source archive. This audit creates `Person4/` only and does not modify Person 1, 2 or 3 files.

### Documents actually read

| Source | What was extracted |
|---|---|
| `Court Registry - Analysis v4.docx` | Full text, entity definitions, R1–R33, L1–L4, BR1–BR11, decisions D-1–D-8 and D-O1–D-O12, handoff notes. |
| `Person3/Person3_Logical_Model_and_Normalization_Final.docx` | Full text, 27 relations, keys, checks, 3NF review, R1–R33 crosswalk, handoff notes. |
| `Person2/Handoff_v1.3_and_Change_Log.md` | v1.3 decisions, working role-access matrix, working BR interpretations, source conflicts. |
| `Person2/docs/Person2_Conceptual_ER_Handoff.docx` | Full decision register, entity register, R1–R33 verification, validation report, handoff to Person 3. |
| `Person2/review/v1.3_handoff/court_registry_conceptual_er.drawio` | Diagram XML labels and entity/attribute inventory. |
| `Person2/diagrams/er_model.py` and build scripts | Reference only; the logical model is authoritative for DDL. |
| `README.md` files | Project handoff and scope notes. |

The PNG and PDF diagram exports could not be visually rendered in this environment. Their underlying `.drawio` source was inspected directly; its labels match the Person 2 registers in the handoff DOCX.

### Missing project sources

The following documents are referenced repeatedly but are **not inside the archive**:

- `Information-Modelling-Project.docx` — official assignment brief, Idea 2, required queries RQ1–RQ4, deliverables, grading table, Project Rules 1–3.
- `Court-Registry-Team-Plan.pdf` — team contract, draft tables, original BR wording and reported rejection tests.

Consequence: grading criteria, exact submission format and the original team-plan wording could not be independently checked. The implementation therefore follows the latest available sources: **Analysis v4**, **Person 2 v1.3**, and **Person 3 Final**. This limitation is repeated in the final report.

---

## 2. Exact 27-relation inventory from Person 3

Person 3 defines **23 conceptual entities + 4 classification lookups = 27 relations**. The count is confirmed by enumerating the relations in the Person 3 document:

1. `COURT_LEVEL`
2. `COURT`
3. `CHAMBER`
4. `PANEL`
5. `PANEL_MEMBER`
6. `PARTY`
7. `PERSON`
8. `ORGANIZATION`
9. `JUDGE`
10. `LAWYER`
11. `ROLE_TYPE`
12. `CASE_TYPE`
13. `COURT_CASE`
14. `CASE_LINK`
15. `CASE_PARTICIPANT`
16. `REPRESENTATION`
17. `HEARING_OUTCOME`
18. `HEARING`
19. `HEARING_POSTPONEMENT`
20. `DOCUMENT_TYPE`
21. `DOCUMENT`
22. `DOCUMENT_VERSION`
23. `RULING_TYPE`
24. `RULING`
25. `RULING_ACTION`
26. `CONFIDENTIALITY_LEVEL`
27. `ROLE_ACCESS`

### 2.1 Attributes, primary keys and foreign keys

Notation: **PK** primary key, **FK** foreign key, **UQ** unique/alternate key, **NULL** nullable. All attributes not marked NULL are non-null in the logical model (Person 3 §2 says “A nullable attribute is marked NULL”).

| # | Relation | Attributes | PK | FKs / UQ / CHECK |
|---|---|---|---|---|
| 1 | `COURT_LEVEL` | court_level_id, rank_no, level_name | court_level_id | UQ(rank_no), UQ(level_name) |
| 2 | `COURT` | court_id, court_level_id, court_name | court_id | FK court_level_id → COURT_LEVEL; UQ(court_name) |
| 3 | `CHAMBER` | chamber_id, court_id, chamber_name, specialization | chamber_id | FK court_id → COURT; UQ(court_id, chamber_name) |
| 4 | `PANEL` | panel_id, chamber_id, panel_no, formed_on, dissolved_on NULL | panel_id | FK chamber_id → CHAMBER; UQ(chamber_id, panel_no); CHECK dissolved_on ≥ formed_on |
| 5 | `PANEL_MEMBER` | panel_id, judge_id, is_presiding | (panel_id, judge_id) | FK panel_id → PANEL; FK judge_id → JUDGE; BR2 presiding rule |
| 6 | `PARTY` | party_id, party_kind | party_id | CHECK party_kind IN ('P','O'); subtype totality/disjointness beyond table |
| 7 | `PERSON` | party_id, national_id, full_name | party_id | PK/FK party_id → PARTY; UQ(national_id) |
| 8 | `ORGANIZATION` | party_id, registration_no, org_name | party_id | PK/FK party_id → PARTY; UQ(registration_no) |
| 9 | `JUDGE` | party_id, judge_code, appointed_on, retired_on NULL | party_id | PK/FK party_id → PERSON; UQ(judge_code); CHECK retired_on > appointed_on |
| 10 | `LAWYER` | party_id, bar_no, firm_party_id NULL | party_id | PK/FK party_id → PERSON; FK firm_party_id → ORGANIZATION; UQ(bar_no) |
| 11 | `ROLE_TYPE` | role_type_id, role_code, role_category | role_type_id | UQ(role_code); CHECK role_category IN ('PARTY','JUDICIAL','LEGAL') |
| 12 | `CASE_TYPE` | case_type_id, type_code, type_name | case_type_id | UQ(type_code) |
| 13 | `COURT_CASE` | case_id, case_number, chamber_id, case_type_id, confidentiality_level_id, title, filing_date, closed_date NULL | case_id | FK chamber_id → CHAMBER; FK case_type_id → CASE_TYPE; FK confidentiality_level_id → CONFIDENTIALITY_LEVEL; UQ(case_number); CHECK closed_date ≥ filing_date |
| 14 | `CASE_LINK` | from_case_id, to_case_id, link_type, link_date | (from_case_id, to_case_id, link_type) | FK from_case_id → COURT_CASE; FK to_case_id → COURT_CASE; CHECK link_type IN ('APPEAL','RETRIAL','MERGE','SPLIT'); CHECK from_case_id <> to_case_id |
| 15 | `CASE_PARTICIPANT` | participant_id, case_id, party_id, role_type_id, start_date, end_date NULL | participant_id | FK case_id → COURT_CASE; FK party_id → PARTY; FK role_type_id → ROLE_TYPE; UQ(case_id, party_id, role_type_id, start_date); UQ(participant_id, case_id) for composite filer FK; CHECK end_date ≥ start_date |
| 16 | `REPRESENTATION` | participant_id, lawyer_id, start_date, end_date NULL | (participant_id, lawyer_id, start_date) | FK participant_id → CASE_PARTICIPANT; FK lawyer_id → LAWYER; CHECK end_date ≥ start_date |
| 17 | `HEARING_OUTCOME` | hearing_outcome_id, outcome_code, outcome_name | hearing_outcome_id | UQ(outcome_code) |
| 18 | `HEARING` | hearing_id, case_id, panel_id, scheduled_at, status, hearing_outcome_id NULL | hearing_id | FK case_id → COURT_CASE; FK panel_id → PANEL; FK hearing_outcome_id → HEARING_OUTCOME; UQ(case_id, scheduled_at); CHECK status IN ('SCHEDULED','HELD','CANCELLED'); CHECK ((status='HELD') = (hearing_outcome_id IS NOT NULL)) |
| 19 | `HEARING_POSTPONEMENT` | hearing_id, postponement_no, postponed_from, new_date, reason, decision_date | (hearing_id, postponement_no) | FK hearing_id → HEARING |
| 20 | `DOCUMENT_TYPE` | document_type_id, type_code, type_name | document_type_id | UQ(type_code) |
| 21 | `DOCUMENT` | document_id, case_id, document_no, title, document_type_id, confidentiality_level_id, filed_by_participant_id | document_id | FK case_id → COURT_CASE; FK document_type_id → DOCUMENT_TYPE; FK confidentiality_level_id → CONFIDENTIALITY_LEVEL; UQ(case_id, document_no); composite FK (filed_by_participant_id, case_id) → CASE_PARTICIPANT(participant_id, case_id) |
| 22 | `DOCUMENT_VERSION` | document_id, version_no, created_by_person_id | (document_id, version_no) | FK document_id → DOCUMENT; FK created_by_person_id → PERSON |
| 23 | `RULING_TYPE` | ruling_type_id, type_code, type_name | ruling_type_id | UQ(type_code) |
| 24 | `RULING` | ruling_id, case_id, panel_id, ruling_type_id, summary, document_id NULL | ruling_id | FK case_id → COURT_CASE; FK panel_id → PANEL; FK ruling_type_id → RULING_TYPE; FK document_id → DOCUMENT; UQ(document_id) (optional one-to-one) |
| 25 | `RULING_ACTION` | target_ruling_id, by_ruling_id, action_type, action_date | (target_ruling_id, by_ruling_id) | FK target_ruling_id → RULING; FK by_ruling_id → RULING; CHECK action_type IN ('AMENDS','OVERTURNS'); CHECK target_ruling_id <> by_ruling_id |
| 26 | `CONFIDENTIALITY_LEVEL` | confidentiality_level_id, level_code, rank_no | confidentiality_level_id | UQ(level_code), UQ(rank_no); CHECK rank_no BETWEEN 0 AND 3 |
| 27 | `ROLE_ACCESS` | role_type_id, confidentiality_level_id | (role_type_id, confidentiality_level_id) | FK role_type_id → ROLE_TYPE; FK confidentiality_level_id → CONFIDENTIALITY_LEVEL |

### 2.2 Relationship mapping summary

- R1–R8, R10–R33 are implemented by the foreign keys above.
- R9 is the shared-key Party supertype; `person.party_id` and `organization.party_id` are PK/FK to `party`.
- R14 attaches `case_participant` to `party`, so a person and an organization participate identically.
- R22 is the composite FK on `document`; `UQ(participant_id, case_id)` on `case_participant` exists only to support it.
- R27 is the nullable unique `ruling.document_id`.
- R28/R29 use the role-specific names `target_ruling_id` and `by_ruling_id`; R7/R8 use `from_case_id` and `to_case_id`. These are documented naming exceptions (C-8).

---

## 3. Business rules BR1–BR11 as written in Analysis v4

| ID | Original requirement (Analysis v4 §4.3) | Person 2 v1.3 working interpretation |
|---|---|---|
| BR1 | An appeal case must be heard at a strictly higher court level than its original case. | APPEAL target must be at a strictly higher court level than its source. Person 4 trigger. |
| BR2 | Each panel has exactly one presiding judge. | One or more members, exactly one presiding; require before the panel is first used for a hearing or ruling. At-most-one index alone is insufficient. |
| BR3 | A hearing has an outcome if and only if its status is HELD. | Outcome present iff status = HELD. CHECK. |
| BR4 | A role type in the JUDICIAL category cannot be a case participant's role. Judges reach a case through Panel Membership; lawyers through Representation. | Block both JUDICIAL and LEGAL categories from Case Participant. |
| BR5 | A document must be filed by a participant of the same case. | Composite FK. |
| BR6 | A case cannot be linked to itself. | CHECK. |
| BR7 | A ruling must be issued by a panel connected to the same case. | Working meaning D-O1: the issuing panel held at least one hearing of the same case. Cross-table trigger. |
| BR8 | A participant's dates must fall within the life of the case. | `start_date >= filing_date`; if `end_date` exists, `end_date <= closed_date` when closed. Person 3 models dates; Person 4 enforces. |
| BR9 | A person must not be a participant in a case on which they sit as a judge. | Person 4 trigger; unconfirmed by client (CQ3/D-O4). |
| BR10 | No chain of MERGE and SPLIT links may lead from a case back to itself. | Trigger on case_link; reject a MERGE/SPLIT link that creates a path back to its source. |
| BR11 | A role may see a case only if Role Access allows the case level; a document only if Role Access allows both the case and document levels; permissions of several roles are never merged. | Working access matrix in Person 2 v1.3; implementation by Person 4/application layer. |

---

## 4. Design inconsistencies, ambiguities and missing information

These are recorded rather than silently resolved. Where a decision is necessary for DDL, the decision and its justification are repeated in `Person4/docs/business_rules_implementation.md`.

### D-01 — Target PostgreSQL version
The task specifies PostgreSQL 16. The Windows installation found during inspection has only the client (`psql` 18) and a data directory, with no `initdb`/`pg_ctl` server binaries. An isolated PostgreSQL **16.15** cluster was available in WSL Ubuntu 24.04 and will be used. The SQL avoids features newer than PostgreSQL 16.

### D-02 — Missing official brief and team plan
The archive does not include `Information-Modelling-Project.docx` or `Court-Registry-Team-Plan.pdf`. Grading weights and the original team-plan BR wording cannot be verified. Latest available documents are used.

### D-03 — “Exactly one presiding judge” has two halves
At-most-one is enforceable with a partial unique index. At-least-one cannot be a row CHECK. Person 2 D-O7 says to require it before first use. Implementation: partial unique index + trigger on hearing/ruling + trigger preventing removal of the last presiding member from a panel already in use. A panel with no members may exist before use.

### D-04 — BR7 meaning is not approved
D-O1 proposes “the issuing panel held at least one hearing of the same case”. This is implemented because it is the only concrete working interpretation in the handoff. The weaker alternatives (“panel belongs to the case's chamber” or no enforcement) are not implemented. The choice is flagged as pending team approval.

### D-05 — BR9 is unconfirmed by the client
CQ3/D-O4 record that the client has not confirmed the judge-conflict rule. The database implements the working interpretation: a person who is a judge on a panel that held a hearing or issued a ruling in a case may not be a Case Participant in that same case. It is documented as an unapproved working rule.

### D-06 — BR10 is a proposed rule
D-O9 proposes rejecting MERGE/SPLIT cycles at write time. The trigger is implemented. A read-time guard is not sufficient and is not used as the primary mechanism.

### D-07 — BR11 matrix is a working policy, not an approved court policy
This audit originally said that a v1.3 matrix would be seeded “exactly as written”. On re-checking the sources, Person 2 v1.3 states that **no access matrix was drawn or approved** (D-O3); Person 3 only repeats that “working access grants are in the v1.3 handoff matrix”. The only concrete statements are the illustrative facts in Analysis v4 §1.2: JUDGE and LAWYER may see SEALED, WITNESS may not.
The seed therefore contains those sourced facts plus a clearly labelled, minimal working policy for the remaining role/level pairs. It is explicitly marked “working policy pending team approval”; it is not presented as client-approved. The schema stores the facts; row-level security and helper functions enforce whatever matrix is loaded, so replacing the seed does not change the DDL. No claim is made that a real court approved this matrix.

### D-08 — Party totality/disjointness
Person 3 says the party subtype totality and disjointness rule “spans tables; Person 4 must implement their enforcement.” The logical model has no single-table constraint for this. Implementation:
- `party_kind` must match the subtype (`P` → `person`, `O` → `organization`).
- A party cannot have both subtype rows.
- A deferred constraint trigger checks at commit that every party has exactly one subtype.
- Consequence: a bare `party` insert must be followed by its subtype in the same transaction. This is intentional and is documented for Person 5.

### D-09 — Nullability of unmarked attributes
Person 3 §2 states that nullable attributes are marked NULL. Therefore every unmarked attribute is treated as NOT NULL. This affects `document.document_no`, `document.filed_by_participant_id`, `ruling.summary`, `panel_member.is_presiding` (also given a default), `hearing_postponement.reason`, and similar fields.

### D-10 — Data types are not specified
Person 3 gives no SQL types. Selected types: `integer` identity surrogate keys; `varchar` for codes, names and numbers; `date` for calendar dates; `timestamptz` for scheduled/postponed date-times; `boolean` for `is_presiding`; `text` for long free text. Formats (for example `document_no`) are not fixed by any source; `varchar(50)` is used as a broad business identifier.

### D-11 — `document_no` is a business number but its type/format is undefined
C-6 adds `document_no` unique within a case. No format is given. It is implemented as a non-null `varchar(50)` with `UQ(case_id, document_no)`. It is distinct from the surrogate `document_id`.

### D-12 — `filed_by_participant_id` nullability
Person 3 writes the composite FK but does not mark the column NULL. R22 says each document must be filed by exactly one participant of the same case, so the column is NOT NULL.

### D-13 — Ruling has no ruling date
`RULING` has no date attribute, although `RULING_ACTION.action_date` exists. Therefore the database cannot compare an action date with the date of the target/acting ruling. This is a design gap, not a Person 4 omission. No date column is invented.

### D-14 — Ruling text document is not required to be in the same case
R27 allows a ruling to reference one document. The logical model does not require that document to belong to the ruling's case. No extra trigger is added; the gap is documented for team review.

### D-15 — Postponement date-chain policy is open
Person 3 §3 explicitly leaves it to Person 4 whether `postponed_from` must equal the original `scheduled_at` or the previous postponement's `new_date`. A strict chain rule is **not** imposed because the team has not approved it. Only the row-local `new_date > postponed_from` check is added as a data-quality rule. The open policy is documented.

### D-16 — Mandatory “one or more” ends are not fully enforceable by FKs
R2 (court has chambers), R4 (panel has members) and R23 (document has versions) are “one or more” relationships. Ordinary foreign keys enforce the many side but not the “at least one” side. BR2 handles the panel case before use. The others remain documented limitations; deferred constraint triggers for every mandatory end would complicate legitimate staged data entry and are outside BR1–BR11.

### D-17 — Reference values are not fully specified
The model names four levels, seven role codes and four lookup families but does not list all business codes. The seed uses clearly labeled working values. They are reference data, not new entities. Person 5 may extend them.

### D-18 — Working matrix grants `JUDGE`/`LAWYER` but those are not Case Participant roles
BR11 access is computed from the role the person is acting in. Judge access is derived through `panel_member → panel → hearing/ruling`. Lawyer access is derived through `lawyer → representation → case_participant`. They must not be inserted into `case_participant`; BR4 blocks that.

### D-19 — Appeal maintenance
BR1 is not only an insert-time check. Changing a case's chamber, a chamber's court, or a court's level can invalidate an existing appeal. Triggers on those updates re-validate affected appeal links. Without them, a valid schema could be made invalid by an ordinary update.

### D-20 — BR7 maintenance
Deleting or moving the last hearing that supports a ruling would break BR7 after the fact. A guard on hearing update/delete is included.

### D-21 — BR9 maintenance
A conflict can be created from either side: adding a participant, adding a panel member, or connecting a panel to a case through a hearing/ruling. Triggers exist on all four paths.

### D-22 — Concurrency
Cross-table rules can be defeated by concurrent transactions that each see the other's old state. The implementation uses a single transaction-scoped advisory lock for business-rule triggers. This serializes cross-table integrity changes. It is a pragmatic classroom-scale choice; it is documented rather than hidden.

### D-23 — RLS identity assumptions
Row-level security uses session settings `casesphere.person_id` and `casesphere.role_type_id`. The application must set these after authenticating the person and choosing the active role. A user who can set arbitrary session GUCs could impersonate another person; this is a known limitation of a classroom RLS demonstration. The helper functions still verify that the person actually holds the role in the case.

### D-24 — Diagram vs logical model detail
The conceptual diagram labels some attributes only at a high level and does not show every FK column (for example `filed_by_participant_id`). Person 3's logical document is authoritative for attributes and keys. No conceptual relationship is changed.

---

## 5. Implementation risks

| Risk | Impact | Mitigation |
|---|---|---|
| Trigger ordering and recursion | A trigger may read a row another trigger is about to change; recursive DML could loop. | Trigger functions only SELECT and RAISE; no trigger performs DML on the same tables. A global advisory lock serializes cross-table checks. |
| Deferred party totality | A bare party row fails at commit, which can surprise autocommit scripts. | Documented in Person 5 handoff; party and subtype are inserted in one transaction. |
| RLS bypass by table owner | `postgres` sees all rows; a demo might look as if RLS is not working. | RLS tests use `SET ROLE casesphere_app`; owner bypass is documented. |
| Unapproved BR7/BR9/BR10/BR11 interpretations | The implementation may not match the client's final intent. | Each is flagged as a working interpretation with its source decision ID. |
| Missing official brief/team plan | Cannot verify grading or original BR wording. | Documented as a source limitation; latest available documents used. |
| Reference seed values | The team may use different codes. | Seed data is isolated in `02_seed_reference.sql` and easy to replace; no structural dependency on code spelling except the access matrix and role categories. |
| Surrogate ID assumptions | `integer` identities are sufficient for a university dataset. | If scale requires, change to `bigint`; documented as a physical choice. |
| Date/time semantics | `timestamptz` depends on session time zone for display. | Stored as absolute instants; tests use explicit timestamps. |
| Update cascades | Changing a case chamber or court level can invalidate appeals. | Maintenance triggers re-check BR1. |
| Deleting supporting hearings | BR7 would be broken after the fact. | Hearing guard blocks deletion/move of the last supporting hearing. |
| Mandatory “one or more” ends | Some empty parents are legal in the database. | Documented; BR2 covers the panel-use case. |

---

## 6. PostgreSQL environment availability

| Item | Finding |
|---|---|
| Windows PostgreSQL 18 installation | Client tools present at `C:\Program Files\PostgreSQL\18\bin\psql.exe`; `initdb.exe`, `pg_ctl.exe` and server service are absent. No running server on port 5432. |
| WSL Ubuntu 24.04 | Available. |
| PostgreSQL server in WSL | Installed for this task: **PostgreSQL 16.15** (`Ubuntu 16.15-0ubuntu0.24.04.1`), cluster `16/main`, port 5432, online. |
| Target version | PostgreSQL 16. The test server matches the target major version. |
| Isolated test database | `casesphere_p4_test`, created only for Person 4 validation. No existing user database is touched. |
| Client access | `psql` inside WSL, using the `postgres` OS user for peer authentication. Project files are read from `/mnt/c/Users/hp/Desktop/...`. |

The schema was executed from an empty database and re-created from scratch in a second clean database (`casesphere_p4_repro`) to prove reproducibility. The reproduced catalog matched the documented inventory exactly (27 tables, 27 PK, 38 FK, 22 UQ, 17 CHECK, 74 indexes, 24 triggers, 2 RLS policies); see `Person4/evidence/reproducibility.log`.

---

## 7. Implementation plan

1. **Schema** — `Person4/sql/01_schema.sql`
   - 27 tables in dependency order.
   - Named PK, FK, UQ and CHECK constraints.
   - Identity surrogate keys, selected types, secondary indexes.
   - No invented entities or removed attributes.
2. **Reference data** — `Person4/sql/02_seed_reference.sql`
   - Court levels, confidentiality levels, role types, four lookup families, working role-access matrix.
3. **Business rules** — triggers and functions in `01_schema.sql`
   - BR1 appeal hierarchy and maintenance.
   - BR2 presiding judge (at most one, at least one before use, no removal while in use).
   - BR3 outcome CHECK.
   - BR4 JUDICIAL/LEGAL participant block and role-category update guard.
   - BR5 composite filer FK.
   - BR6 self-link CHECK.
   - BR7 same-case panel hearing rule and hearing guard.
   - BR8 participant date bounds and case-date maintenance.
   - BR9 judge conflict on participant, panel member, hearing and ruling paths.
   - BR10 MERGE/SPLIT cycle rejection.
   - BR11 access functions, authorized views and RLS.
   - R9 party totality/disjointness.
4. **Access control** — Sections 10.10 and 11 of `01_schema.sql`
   - Non-login application role, grants, RLS policies on case and document.
5. **Tests** — `03_positive_tests.sql`, `04_negative_tests.sql`, `05_access_control_tests.sql`
   - Real psql execution in the isolated database.
   - Expected failures verified by SQLSTATE and message.
   - Positive paths verified.
6. **Validation** — `06_validation_queries.sql`
   - Table count, constraint count, index count, trigger/function count, duplicate/missing checks.
7. **Documentation**
   - `business_rules_implementation.md`
   - `test_results.md`
   - `execution_report.md`
   - `PERSON5_HANDOFF.md`
   - `README.md`
   - `PERSON4_FINAL_REPORT.md`

---

## 8. Audit conclusion

The 27-relation model is complete enough to implement. The main non-structural gaps are the unapproved BR7/BR9/BR10/BR11 interpretations, the missing official brief/team plan, the missing ruling date, and the open postponement-chain policy. None of these prevents a faithful implementation of Person 3's logical model. They are recorded, implemented with the documented working interpretation where necessary, and flagged for team approval.
