# Person 4 — Business Rules Implementation (BR1–BR11 and R9)

**Project:** CaseSphere — Court Case Registry
**Author:** Person 4 (database implementation and business-rule enforcement)
**Date:** 6 December 2026
**Database:** PostgreSQL 16.15
**Status:** All 11 business rules and the R9 supertype rule are implemented and exercised by executed tests. Unapproved interpretations remain explicitly flagged. BR11 identity handling was security-reviewed after the first delivery, found to be spoofable, and hardened; see `docs/BR11_SECURITY_REVIEW.md`.

---

## 1. Purpose and sources

This document explains **how** each rule is enforced in `Person4/sql/01_schema.sql`, which database objects do the work, what the rule does at run time, and which tests prove it.

Authoritative sources, in order of precedence for this implementation:

1. **Person 1 — `Court Registry - Analysis v4.docx`**: BR1–BR11, R1–R33, L1–L4, decisions D-1–D-8 and D-O1–D-O12.
2. **Person 3 — `Person3_Logical_Model_and_Normalization_Final.docx`**: the 27 relations, keys, checks and the instruction that Person 4 enforces the cross-table rules.
3. **Person 2 — `Handoff_v1.3_and_Change_Log.md`**: working interpretations where the sources are ambiguous (BR7, BR9, BR10, BR11).

No rule was silently weakened or invented. Where the source leaves a choice open, the working interpretation is named, justified and marked **pending team approval**.

---

## 2. Enforcement strategy

The rules are enforced at the lowest layer that can enforce them correctly:

| Layer | Used for | Why |
|---|---|---|
| `NOT NULL`, `CHECK`, `UNIQUE`, `PRIMARY KEY` | Row-local rules: BR3, BR6, R9 kind check, value domains, dates within one row | Declarative, cannot be bypassed by application code |
| Foreign keys (including one composite FK) | BR5 and all relationship cardinalities | Referential integrity is a database responsibility |
| `BEFORE` row triggers | Cross-row / cross-table rules: BR1, BR2 (use), BR4, BR7, BR8, BR9, BR10 | Need to `SELECT` other tables and raise a precise error |
| `AFTER` maintenance triggers | Rules that can be broken by later updates: BR1 hierarchy changes, BR8 case-date changes, BR7 hearing removal, BR2 presiding removal | A valid row must not become invalid through an ordinary update |
| Deferred constraint triggers | R9 party totality at transaction end | A party and its subtype are two rows; checking at commit allows correct staged inserts |
| Unique partial index | BR2 “at most one presiding judge” | A row check cannot express “one among many” |
| RLS + `SECURITY DEFINER` functions | BR11 confidentiality | Access must hold for every `SELECT`, not only for chosen queries |

### 2.1 Error contract

Business-rule triggers raise SQLSTATE **`23514`** (`check_violation`) with a message beginning `BRn violated:` or `R9 violated:`. Declarative checks also return `23514`; uniqueness returns `23505`; foreign keys return `23503`; nulls return `23502`.

This contract is what the negative tests assert, so a rule cannot pass by failing for an unrelated reason.

### 2.2 Concurrency guard

Cross-table rules are checked with `SELECT`s. Two concurrent transactions could each fail to see the other's uncommitted change. Every cross-table trigger calls:

```sql
fn_acquire_integrity_lock()  -- pg_advisory_xact_lock(731001)
```

The lock is transaction-scoped and automatically released at commit or rollback. A single lock is used for the whole integrity domain to avoid deadlock ordering between different rules. This serializes business-rule writes and is a deliberate, documented choice for registry-scale data.

### 2.3 Trigger inventory

24 non-internal triggers on 12 relations:

| Relation | Triggers |
|---|---|
| `case_link` | `trg_case_link_br1`, `trg_case_link_br10` |
| `case_participant` | `trg_case_participant_br4`, `trg_case_participant_br8`, `trg_case_participant_br9` |
| `chamber` | `trg_chamber_br1_guard` |
| `court` | `trg_court_br1_guard` |
| `court_case` | `trg_court_case_br1_guard`, `trg_court_case_br8_guard` |
| `hearing` | `trg_hearing_br7_guard`, `trg_hearing_br9`, `trg_hearing_panel_ready` |
| `organization` | `trg_organization_delete_totality` (deferred), `trg_organization_subtype_guard` |
| `panel_member` | `trg_panel_member_br9`, `trg_panel_member_presiding_guard` |
| `party` | `trg_party_kind_guard`, `trg_party_subtype_totality` (deferred) |
| `person` | `trg_person_delete_totality` (deferred), `trg_person_subtype_guard` |
| `role_type` | `trg_role_type_category_guard` |
| `ruling` | `trg_ruling_br7`, `trg_ruling_br9`, `trg_ruling_panel_ready` |

---

## 3. BR1 — Appeal must go to a strictly higher court level

**Source requirement (Analysis v4 §4.3):** an appeal case must be heard at a strictly higher court level than its original case.

**Implemented interpretation:** for a `case_link` row with `link_type = 'APPEAL'`, the target case's court-level `rank_no` must be **strictly greater** than the source case's rank. Equal ranks and downward appeals are rejected. Ranks are resolved through `court_case → chamber → court → court_level`.

**Mechanism**

- `fn_case_court_rank(case_id)` returns the rank through the four-table join.
- `fn_assert_appeal_level(from_case_id, to_case_id)` raises `23514` when `target_rank <= source_rank`; missing cases are left to the foreign keys.
- `trg_case_link_br1` — `BEFORE INSERT OR UPDATE OF link_type, from_case_id, to_case_id` on `case_link`.
- Maintenance: `trg_court_case_br1_guard` (chamber change), `trg_court_br1_guard` (court-level change), `trg_chamber_br1_guard` (court change). Each re-validates every appeal touching the affected case or court. Without these, an ordinary hierarchy update could invalidate an existing appeal.

**Boundary behaviour**

- Only `APPEAL` is level-checked. `RETRIAL`, `MERGE` and `SPLIT` have their own rules (BR6/BR10).
- A non-appeal link between any two cases is allowed as far as BR1 is concerned.
- Deferred checking is not used: the check is immediate, so a bad link never exists inside a transaction.

**Tests:** 1 positive, 4 negative (equal-rank first instance, downward appeal, moving a source up to the appeal level, raising a court level under an existing appeal), 1 stored-data structure check.

---

## 4. BR2 — Exactly one presiding judge per panel

**Source requirement:** each panel has exactly one presiding judge. Person 2 D-O7 adds that an empty panel may exist before it is used, but must be complete before a hearing or ruling uses it.

**Implemented interpretation:** a panel may have zero members while it is being formed. Once any hearing or ruling references the panel, it must have **exactly one** `is_presiding = true` member. The last presiding member cannot be removed from a panel already in use.

**Mechanism**

- **At most one:** partial unique index `uq_panel_member_one_presiding ON panel_member (panel_id) WHERE is_presiding`. A second presiding member fails with `23505`.
- **At least one before use:** `fn_assert_panel_ready(panel_id)` counts presiding members; invoked by `trg_hearing_panel_ready` (hearing insert/panel change) and `trg_ruling_panel_ready` (ruling insert/panel change).
- **No later removal:** `trg_panel_member_presiding_guard` on update of `panel_id`/`is_presiding` and on delete. If the panel is already referenced by a hearing or ruling and no other presiding member remains, the change is rejected.
- A missing panel is ignored by the helper so the foreign key reports the real problem.

**Boundary behaviour**

- A panel with members but no presiding judge is legal until first use; this is intentional and directly follows D-O7.
- Dissolving a panel does not remove its members or rulings; the rule concerns use, not lifecycle.

**Tests:** 1 positive (used panels P1–P3 each have one presiding judge), 4 negative (no members, members but no presiding, removing the last presiding, second presiding), 1 structure check.

---

## 5. BR3 — A hearing has an outcome if and only if it was held

**Source requirement:** a hearing has an outcome if and only if its status is `HELD`.

**Mechanism:** table check on `hearing`:

```sql
CONSTRAINT ck_hearing_outcome_iff_held
    CHECK ((status = 'HELD') = (hearing_outcome_id IS NOT NULL))
```

`status` itself is restricted to `SCHEDULED`, `HELD`, `CANCELLED` by `ck_hearing_status`.

**Boundary behaviour**

- `HELD` without an outcome: rejected.
- `SCHEDULED` or `CANCELLED` with an outcome: rejected.
- The outcome must also exist in `hearing_outcome` (FK `fk_hearing_outcome`).

**Tests:** 1 positive, 2 negative (held without outcome, non-held with outcome), 1 structure check.

---

## 6. BR4 — JUDICIAL and LEGAL roles cannot be case participants

**Source requirement:** a role type in the `JUDICIAL` category cannot be a case participant's role. Judges reach a case through Panel Membership; lawyers through Representation. Person 2 extends this to `LEGAL` as well.

**Implemented interpretation:** only role types with `role_category = 'PARTY'` may appear in `case_participant`. `JUDGE` (`JUDICIAL`) and `LAWYER` (`LEGAL`) are blocked on insert and on role change.

**Mechanism**

- `fn_assert_party_role(role_type_id)` requires a `PARTY` role.
- `trg_case_participant_br4` — `BEFORE INSERT OR UPDATE OF role_type_id` on `case_participant`.
- Maintenance: `trg_role_type_category_guard` on `role_type.role_category` prevents changing a role that is already used by a participant into `JUDICIAL`/`LEGAL`. Without it, the rule could be broken from the lookup side.

**Boundary behaviour**

- Party roles (`PLAINTIFF`, `DEFENDANT`, `APPELLANT`, `RESPONDENT`, `WITNESS`) are allowed.
- Judges and lawyers still get case visibility through derivation in BR11, not through `case_participant`.

**Tests:** 1 positive, 3 negative (JUDICIAL role, LEGAL role, category change of a used role), 1 structure check.

---

## 7. BR5 — A document is filed by a participant of the same case

**Source requirement:** a document must be filed by a participant of the same case.

**Mechanism:** composite foreign key, not a trigger:

```sql
CONSTRAINT fk_document_filer_same_case
    FOREIGN KEY (filed_by_participant_id, case_id)
    REFERENCES case_participant (participant_id, case_id)
```

This requires a matching unique key `uq_case_participant_id_case (participant_id, case_id)`, which exists only to support this FK. Index `ix_document_filer (filed_by_participant_id, case_id)` covers the referencing side.

**Why not a trigger:** a composite FK is declarative, race-free, and cannot be forgotten by an application path. It also automatically prevents changing a document's case without changing its filer consistently.

**Boundary behaviour**

- A participant of another case is rejected with `23503`.
- `filed_by_participant_id` is `NOT NULL` (Person 3 does not mark it NULL and R22 requires exactly one filer; audit D-12).

**Tests:** 1 positive, 1 negative (participant from another case), 1 structure check.

---

## 8. BR6 — A case cannot be linked to itself

**Source requirement:** a case cannot be linked to itself.

**Mechanism:** check constraint on `case_link`:

```sql
CONSTRAINT ck_case_link_distinct CHECK (from_case_id <> to_case_id)
```

The check applies to every link type, including `MERGE` and `SPLIT`; BR10 additionally rejects cycles longer than one.

**Tests:** 1 positive (all four seeded links have distinct ends), 1 negative (self-link), 1 structure check.

---

## 9. BR7 — A ruling's panel must be connected to the same case

**Source requirement:** a ruling must be issued by a panel connected to the same case.

**Working interpretation — pending approval (Person 2 D-O1):** the issuing panel must have held **at least one hearing of the same case**. Weaker readings (“panel belongs to the case's chamber”, or no enforcement) are not implemented. This is the only concrete interpretation in the handoff and is flagged as unapproved.

**Mechanism**

- `fn_assert_hearing_for_ruling(case_id, panel_id)` requires an existing `hearing` row with the same case and panel.
- `trg_ruling_br7` — `BEFORE INSERT OR UPDATE OF case_id, panel_id` on `ruling`.
- Maintenance: `trg_hearing_br7_guard` — `BEFORE UPDATE OR DELETE` on `hearing`. It rejects deleting, or moving the case/panel of, the **last** hearing that supports an existing ruling for that case/panel. Without this guard, BR7 could be broken after the ruling was created.

**Boundary behaviour**

- Any hearing status counts as “held a hearing” under the literal interpretation; the rule does not require `status = 'HELD'`. This is a consequence of the working wording and is listed for approval.
- A ruling may reference a document (R27) without that document being checked against the ruling's case; that is a logical-model gap (audit D-14), not a BR7 omission.

**Tests:** 1 positive, 2 negative (panel that never heard the case, deleting the last supporting hearing), 1 structure check.

---

## 10. BR8 — Participant dates fall within the life of the case

**Source requirement:** a participant's dates must fall within the life of the case.

**Implemented interpretation**

- `start_date >= court_case.filing_date`.
- If `end_date` is present, `end_date >= start_date` and, when the case is closed, `end_date <= court_case.closed_date`.
- Open cases have no upper bound.

**Mechanism**

- `fn_assert_participant_dates(case_id, start_date, end_date)` resolves the case and raises `23514`.
- `trg_case_participant_br8` — `BEFORE INSERT OR UPDATE OF case_id, start_date, end_date`.
- Maintenance: `trg_court_case_br8_guard` on `court_case.filing_date`/`closed_date` re-validates every participant of that case. A filing date moved later, or a closed date moved earlier, cannot strand a participant outside the case.

**Boundary behaviour**

- Participant ending exactly on the closed date is valid (positive test).
- Closing a case does not require participants to have ended; `end_date NULL` remains valid for an ongoing role.
- Postponement chain semantics are separate and deliberately open (audit D-15).

**Tests:** 1 positive, 4 negative (start before filing, end after closing, filing moved later, closed date moved earlier), 1 structure check.

---

## 11. BR9 — A judge is not a participant in a case they judge

**Source requirement:** a person must not be a participant in a case on which they sit as a judge.

**Status: unconfirmed by the client (Person 2 CQ3 / D-O4).** The working rule is implemented and labelled unapproved.

**Implemented interpretation:** a person who is a member of a panel that held a hearing or issued a ruling in a case may not be a `case_participant` in that same case. A judge may still be a participant in an unrelated case (positive test).

**Mechanism — all four creation paths are guarded**

| Path | Trigger | Helper |
|---|---|---|
| Add a participant | `trg_case_participant_br9` (`case_id`, `party_id`) | `fn_is_judge_of_case` |
| Add a judge to a panel | `trg_panel_member_br9` (`panel_id`, `judge_id`) | `fn_panel_judge_has_participant` |
| Connect a panel to a case by hearing | `trg_hearing_br9` (`case_id`, `panel_id`) | `fn_panel_case_judge_conflict` |
| Connect a panel to a case by ruling | `trg_ruling_br9` (`case_id`, `panel_id`) | `fn_panel_case_judge_conflict` |

`fn_is_judge_of_case` treats a judge as judging a case only when the judge's panel has actually held a hearing or issued a ruling in it. Merely belonging to a panel is not enough.

**Boundary behaviour**

- The rule is about the same person (`party_id`); a law firm or organisation cannot be a judge because `judge` references `person`.
- Because the rule is symmetric, it can be violated from either side; all four triggers are needed.
- It is not a general conflict-of-interest system (no relatives, firms, etc.).

**Tests:** 1 positive (judge is a participant in an unrelated case), 4 negative (participant insert, panel-member insert, hearing connection, participant update), 1 structure check.

---

## 12. BR10 — No MERGE/SPLIT cycle

**Source requirement:** no chain of `MERGE` and `SPLIT` links may lead from a case back to itself.

**Status: proposed rule (Person 2 D-O9).** Implemented as a write-time rejection; a read-time guard would not be sufficient.

**Mechanism**

- `trg_case_link_br10` — `BEFORE INSERT OR UPDATE OF link_type, from_case_id, to_case_id` on `case_link`.
- For `MERGE`/`SPLIT`, a recursive CTE walks the existing `MERGE`/`SPLIT` graph from the new target. If the new source is reachable, the link would close a cycle and is rejected with `23514`.
- On update, the row being replaced is excluded from the graph walk.
- Self-links are left to `ck_case_link_distinct`, which gives a clearer constraint error.
- `APPEAL`/`RETRIAL` links are ignored by the cycle rule.

**Boundary behaviour**

- The trigger checks the new graph, not the old one; it does not need to re-validate the whole table.
- A chain such as `A → B → C` plus `C → A` is rejected; a diamond without a return path is allowed.

**Tests:** 1 positive (MERGE B→A and SPLIT C→G, no cycle), 1 negative (SPLIT closing a cycle), 1 structure check.

---

## 13. R9 — Party supertype totality and disjointness

**Source requirement (Person 3 §3):** `PARTY` is a total, disjoint supertype of `PERSON` and `ORGANIZATION`; Person 4 must enforce it.

**Implemented interpretation:** every `party` row must have **exactly one** subtype row, and the subtype must match `party_kind` (`P` → `person`, `O` → `organization`). No party may have both.

**Mechanism**

- `ck_party_kind CHECK (party_kind IN ('P','O'))`.
- `trg_person_subtype_guard` / `trg_organization_subtype_guard` (`trg_party_subtype_guard`):
  - the parent kind must match the subtype;
  - the opposite subtype must not already exist.
- `trg_party_kind_guard` prevents changing `party_kind` when the opposite subtype exists.
- `trg_party_subtype_totality` — deferred constraint trigger `AFTER INSERT OR UPDATE ON party`, checks at commit that the party has exactly one subtype.
- `trg_person_delete_totality` / `trg_organization_delete_totality` — deferred constraint triggers `AFTER DELETE`, reject deleting the only subtype while the party remains.
- Deleting the `party` row itself cascades to its subtype and is allowed.

**Operational consequence:** a bare `party` insert fails at commit unless the matching subtype is inserted in the **same transaction**. This is intentional and is repeated in the Person 5 handoff.

**Tests:** 1 positive (10 parties total and disjoint), 4 negative (wrong subtype, both subtypes, bare party at commit, delete the only subtype), 1 structure check.

---

## 14. BR11 — Confidentiality and role-based access

**Source requirement:** a role may see a case only if Role Access allows the case level; a document only if Role Access allows both the case and document levels; permissions of several roles are never merged.

**Status:** the mechanism is complete; the **matrix is a working policy pending approval**. Person 2 v1.3 states explicitly that no access matrix was drawn or approved (D-O3). The only sourced facts in Analysis v4 §1.2 are that `JUDGE` and `LAWYER` may see `SEALED` and `WITNESS` may not.

### 14.1 Stored policy

`role_access (role_type_id, confidentiality_level_id)` stores the permission fact. The seed loads **21 grants** (corrected from an earlier 22-grant draft that had `WITNESS -> RESTRICTED`):

| Role | PUBLIC | RESTRICTED | CONFIDENTIAL | SEALED |
|---|---|---|---|---|
| PLAINTIFF | yes | yes | yes | no |
| DEFENDANT | yes | yes | yes | no |
| APPELLANT | yes | yes | yes | no |
| RESPONDENT | yes | yes | yes | no |
| WITNESS | **yes** | **no** | **no** | **no** |
| JUDGE | yes | yes | yes | **yes** |
| LAWYER | yes | yes | yes | **yes** |

The sourced facts from Analysis v4 / P2 v1.3 are that `JUDGE` and `LAWYER` may see `SEALED` and `WITNESS` has `PUBLIC` only. The remaining grants are a minimal working policy, clearly labelled in `02_seed_reference.sql`; they are not presented as client-approved. Replacing the matrix does not require DDL changes.

### 14.2 Role derivation — permissions are never merged

`fn_person_case_roles(person_id, case_id)` returns the distinct roles the person **actually holds in that case**:

- **Party roles** from `case_participant`;
- **JUDGE** derived through `panel_member → panel → hearing/ruling` (the judge must have heard or ruled in the case);
- **LAWYER** derived through `lawyer → representation → case_participant`.

`fn_can_access_case(person_id, role_type_id, case_id)` returns true only when:

1. the person holds **that specific role** in that case, and
2. that role is granted the case's confidentiality level.

It never unions the grants of several roles. The access tests prove that a `PLAINTIFF` cannot use `JUDGE`-only visibility, and that a person with `PLAINTIFF` + `WITNESS` does not combine them into `CONFIDENTIAL` access.

`fn_can_access_document(person_id, role_type_id, document_id)` additionally requires the role to be granted the **document's own** level, on top of case access.

### 14.3 Row-level security

- Role `casesphere_app` is `NOLOGIN`, non-superuser, non-`BYPASSRLS`, and does **not** own the tables.
- RLS is enabled on **12** case-related tables (`court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`), with one `SELECT` policy each (12 policies total; historical Run A/B baseline had 2 policies on `court_case` and `document` only):
  - `pol_court_case_br11_select` → `security.session_can_access_case(case_id)`;
  - `pol_document_br11_select` → `security.session_can_access_document(document_id)`;
  - plus 10 child/related-table policies enforcing case-derived visibility (with `case_link` requiring both ends accessible, and `panel`/`panel_member` visible when linked to an accessible case or structurally unused).
- The session wrappers resolve the acting person from the PostgreSQL login and pass it to the existing `SECURITY DEFINER` helpers. The definer functions use `search_path = pg_catalog` and fully qualified names, so they can read the permission tables without policy recursion or search-path hijacking.
- Identity is **not** read from a client GUC. `casesphere.person_id` is ignored; a missing login binding yields no rows.

### 14.4 Authorized views

`v_accessible_cases` and `v_accessible_documents` are `security_invoker` views. They join the session's active role and apply the same login-bound functions explicitly, so callers get the same rule with the acting role exposed.

### 14.5 Trusted identity (security hardening)

The first implementation trusted `casesphere.person_id`, a custom GUC any session could set. A live test proved that `casesphere_app` could impersonate another person and read a CONFIDENTIAL case and a SEALED document. PostgreSQL's `GRANT SET ON PARAMETER` does not protect `USERSET`/custom GUCs, so it was rejected as a mitigation.

The shipped design binds identity to `session_user`:

- `security.person_login(login_role, party_id, disabled)` maps a provisioned PostgreSQL login to exactly one person.
- `security.current_person_id()` returns the mapped party for the current `session_user`, or `NULL` when unmapped/disabled.
- `security.session_role_type_id()` parses `casesphere.role_type_id` as a **hint only**. It never supplies identity.
- `security.bind_person_login` / `unbind_person_login` are `SECURITY DEFINER`, schema-qualified functions executable only by the owner or `casesphere_admin`; `casesphere_app` cannot read or write the mapping table.
- `PUBLIC` lost its default `EXECUTE` on public functions. `casesphere_app` cannot call the person-parameterised helpers (`fn_person_case_roles`, `fn_can_access_case`, `fn_can_access_document`) or assume `casesphere_admin`.

The 28-test security suite (`sql/07_identity_security_tests.sql`) proves authorized access still works, unauthorized and tampered sessions see nothing, provisioning is restricted, missing/invalid identity yields no rows, and real logins cannot change identity with `SET SESSION AUTHORIZATION`, `RESET SESSION AUTHORIZATION` or `DISCARD ALL`.

### 14.6 Documented limitations

- The table owner (`postgres`) bypasses RLS by design. Tests therefore use `SET ROLE casesphere_app`.
- Identity is only as strong as the login model: **one PostgreSQL login per person** is required. A shared application login carries one identity for every user of that connection, and a pool must not hand one person's authenticated connection to another person.
- Provisioning is a DBA/owner task; a wrong login-to-person binding is an access-control error, not a database error.
- The active role is client-selected because permissions are never merged. It can only be one the person actually holds in the case.
- RLS covers `SELECT` on all 12 case-related tables (`court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`); registry/profile tables (`person`, `organization`, `party`, `judge`, `lawyer`) and reference tables remain readable under the current BR11 scope decision (D2 pending).
- The access matrix is policy data, not structure. It must be reviewed before real use.

**Tests (current final v5 / v4):** 21 ACCESS, 35 NEGATIVE, 12 POSITIVE, 89 SECURITY, 22 STRUCTURE (**179/179 PASS, 0 FAIL**). Historical milestones: 88/88 (Run A), 116/116 (Run B), 170/170 (v2 pre-WITNESS correction: 21 ACCESS, 35 NEGATIVE, 12 POSITIVE, 82 SECURITY, 20 STRUCTURE). Full analysis: `docs/BR11_SECURITY_REVIEW.md` and `docs/confidentiality_matrix.md`.

---

## 15. Rule-to-object traceability

| Rule | Primary object(s) | Error source | Tests (P/N/S) |
|---|---|---|---|
| BR1 | `trg_case_link_br1` + 3 hierarchy guards | trigger `23514` | 1 / 4 / 1 |
| BR2 | `uq_panel_member_one_presiding`, `trg_*_panel_ready`, `trg_panel_member_presiding_guard` | index `23505`, trigger `23514` | 1 / 4 / 1 |
| BR3 | `ck_hearing_outcome_iff_held` | check `23514` | 1 / 2 / 1 |
| BR4 | `trg_case_participant_br4`, `trg_role_type_category_guard` | trigger `23514` | 1 / 3 / 1 |
| BR5 | `fk_document_filer_same_case` | FK `23503` | 1 / 1 / 1 |
| BR6 | `ck_case_link_distinct` | check `23514` | 1 / 1 / 1 |
| BR7 | `trg_ruling_br7`, `trg_hearing_br7_guard` | trigger `23514` | 1 / 2 / 1 |
| BR8 | `trg_case_participant_br8`, `trg_court_case_br8_guard` | trigger `23514` | 1 / 4 / 1 |
| BR9 | 4 triggers + 3 helpers | trigger `23514` | 1 / 4 / 1 |
| BR10 | `trg_case_link_br10` | trigger `23514` | 1 / 1 / 1 |
| BR11 | `fn_*_access_*`, session wrappers, views, RLS policies, `role_access` | function returns `false` / no rows; SQLSTATE `42501` for restricted objects | 0 / 0 / 2 + 21 ACCESS + 89 SECURITY (current v5/v4, incl. final regression) |
| R9 | kind check, subtype guards, 3 deferred constraint triggers | check/trigger `23514` | 1 / 4 / 1 |

P = positive checks, N = negative checks, S = stored-data structure checks. BR11’s 21 ACCESS checks are its positive/negative evidence: they assert both visibility and invisibility.

---

## 16. Open interpretations requiring team approval

| ID | Rule | Working interpretation | Source decision | Risk if wrong |
|---|---|---|---|---|
| I-1 | BR7 | Issuing panel held **at least one hearing** of the same case | Person 2 D-O1 | Rulings may be too permissive or too strict |
| I-2 | BR9 | Judge on a panel that heard/ruled a case cannot be a participant in it | Person 2 CQ3 / D-O4 | Whole rule may be out of scope |
| I-3 | BR10 | Reject MERGE/SPLIT cycles at write time | Person 2 D-O9 | Rule may be intended as read-only reporting |
| I-4 | BR11 | 21-grant working matrix (WITNESS PUBLIC only) | Person 2 D-O3; Analysis v4 §1.2 | Real access policy may differ |
| I-5 | Postponements | Only `new_date > postponed_from`; no strict chain | Person 3 §3; audit D-15 | Data may allow inconsistent chains |
| I-6 | Party entry | Party + subtype must be inserted in one transaction | Audit D-08 | Staged imports must respect this |

These are documented, not hidden. None prevents the schema from being used; each is isolated so that a changed decision affects policy data or a single trigger, not the 27-relation structure.

---

## 17. What Person 4 did **not** do

- No table, attribute or relationship was added, removed or renamed relative to Person 3.
- No official brief or team plan was available, so grading criteria were not verified.
- No ruling date was invented to make `ruling_action.action_date` comparable (audit D-13).
- No strict postponement chain was invented (audit D-15).
- No “at least one chamber/panel-member/document-version” deferred constraint was added; only BR2 enforces a mandatory end before use (audit D-16).
- No application/API layer, authentication or user interface was built; Person 5 consumes this schema.

---

*Companion evidence (preserved historical + current final): `evidence/full_test_run.log` (historical 88/88), `evidence/full_test_run_after_security.log` (historical 116/116), `evidence/final_v2_summary.txt` & `evidence/final_v2_reproducibility.log` (historical pre-correction 170/170), `evidence/final_v3_summary.txt` & `evidence/final_v3_reproducibility.log` (historical pre-BOM-fix 179/179), `evidence/final_v4_summary.txt` & `evidence/final_v4_reproducibility.log` (v4 BOM-remediated 179/179), `evidence/final_v5_summary.txt` & `evidence/final_v5_reproducibility.log` (current final v5 179/179), and `evidence/final_v2_*inventory*.log` / `docs/confidentiality_matrix.md` (privileges/RLS/table coverage).*

---

## 17. Final security remediation addendum (2026-12-06)

This addendum records the final post-review hardening applied after the 116/116 run.

### 17.1 Login-role validation (`security.bind_person_login`)
`bind_person_login()` now rejects: NULL/blank role, nonexistent role, NOLOGIN role, SUPERUSER, BYPASSRLS, CREATEROLE, service roles (`casesphere_app`, `casesphere_admin`), direct/recursive member of `casesphere_admin`, and direct/recursive member of any superuser/BYPASSRLS/CREATEROLE role. Invalid bindings raise `22023`; unknown person raises `23503`.

### 17.2 One-login-per-person
The project contract is **one login per person**. Enforced by `security.person_login.party_id UNIQUE` and an explicit conflict check (`23505`) for a second login bound to the same person. Rebinding the same login to the same person is idempotent; rebinding the same login to a different person is allowed as an admin correction.

### 17.3 Case-related table protection (RLS)
RLS SELECT policies were added for: `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link` (both ends must be accessible), `document_version`, `panel`, `panel_member`. Existing `court_case` and `document` policies remain. Total 12 RLS policies. This closes direct-read leakage paths through related tables.

### 17.4 Function privilege hardening
Broad public-function EXECUTE grants were removed. `PUBLIC` has no EXECUTE on public functions; `casesphere_app` has no EXECUTE on public functions (explicit allowlist = none). Only `security.session_*` wrappers needed by RLS/views are granted to `casesphere_app`. Trigger functions and person-parameterized BR11 helpers are not executable by the app role.

### 17.5 Verification
- Historical v2 pre-WITNESS-correction milestone: **170/170 PASS** (ACCESS 21, NEGATIVE 35, POSITIVE 12, SECURITY 82, STRUCTURE 20; `evidence/final_v2_summary.txt`, `evidence/final_v2_reproducibility.log`).
- Current final (v4 BOM-remediated and v5 V-06 login-cleanup-remediated): **179/179 PASS, 0 FAIL** (ACCESS 21, NEGATIVE 35, POSITIVE 12, SECURITY 89, STRUCTURE 22; `evidence/final_v4_summary.txt`, `evidence/final_v4_reproducibility.log`, `evidence/final_v5_summary.txt`, `evidence/final_v5_reproducibility.log`).