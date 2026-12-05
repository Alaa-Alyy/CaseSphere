# Person 2 Handoff v1.3 and Change Log

**CaseSphere, Court Case Registry**
**Prepared 5 December 2026**
**Status: working baseline selected by the user for team review. No client interview or team vote is claimed.**

## What this file is

This handoff records the decisions and source clarifications used for the v1.3 proposed diagram. It supplements the detailed v1.1 handoff, which remains in `docs/`. The current diagram exports are in `review/v1.3_handoff/`.

The official assignment requirements remain the authority for what must be delivered. The choices below resolve ambiguities for a usable working model; assumptions are identified so the team can confirm or change them. Person 2's scope is the conceptual E-R diagram and its explanation. The relational model belongs to Person 3; DDL and cross-table enforcement belong to Person 4.

## Change log

| Change | Resolution in v1.3 | Impact |
| --- | --- | --- |
| Case/document confidentiality (D-O5) | Keep separate levels on Court Case and Document. Access to a document requires permission for both levels. | R30 and R31 remain separate; no new entity or relationship. |
| Relationship attributes (D-O6) | Keep Panel Membership and Ruling Action as entities. | Preserves `is_presiding`, `action_type`, and `action_date`. |
| Classification lookups (D-O8) | Show four classifications as attributes in the conceptual diagram; retain lookup tables in the logical model. | Diagram stays readable; Person 3 still creates four lookup tables. |
| Panel period (C-5) | Add `formed_on` and nullable `dissolved_on` to Panel. Assume its membership is fixed for that active period. | Adds two marked proposal attributes. If judges rotate, move the dates to Panel Membership and allow repeated membership periods. |
| Document number (C-6) | Add `document_no`, unique within its case; keep `document_id` as the primary key. | Adds a marked proposal attribute and `UNIQUE(case_id, document_no)`. |
| Judge registration number (C-4) | Use `judge_code` for Judge and `bar_no` for Lawyer. Treat the duplicate registration-number phrase in Analysis v4 as a wording error for this baseline. | Diagram has no second judge registration number. Person 1 should align the next analysis revision. |
| Hearing postponement dates (D-O10) | Preserve the original `scheduled_at`; each postponement records `postponed_from`, `new_date`, `reason`, and `decision_date`. | Keeps the original date and each rescheduling event. |
| Ruling action date (C-7) | Keep `action_date`. | Already present in v1.1 and v1.3; no new change. |
| Role-named foreign keys (C-8) | Preserve `from_case_id`, `to_case_id`, `target_ruling_id`, and `by_ruling_id` as documented naming exceptions. | No relationship change; Person 3 records the role names in the logical model. |
| Business uniqueness (D-O12) | Propose `UNIQUE(chamber_id, panel_no)`, `UNIQUE(case_id, party_id, role_type_id, start_date)`, `UNIQUE(case_id, scheduled_at)`, and `UNIQUE(case_id, document_no)`. | These are alternate business identifiers; surrogate primary keys remain. Person 4 adds approved constraints. |
| Case closing date (D-O2 / BR8) | Add nullable `closed_date` to Court Case. Require participant `start_date >= filing_date`; if `end_date` exists, it must be on or after `start_date`, and no later than `closed_date` when the case is closed. | Adds one marked proposal attribute and a cross-table rule. A null `closed_date` means the case remains open. Reopening is outside this iteration. |
| Judge and lawyer role categories (C-10 / BR4) | Set `JUDGE` to JUDICIAL and `LAWYER` to LEGAL. Neither may be stored as a Case Participant role; judges use Panel Membership and lawyers use Representation. | Person 4's trigger must block both categories. RQ1 can still count LAWYER through Representation. |

## Working Role Access matrix (D-O3 / BR11)

This classroom matrix is a working policy choice, not a statement about a real court. Permissions apply only in the case where the person holds the active role. `PUBLIC` means the least restricted level for a case-linked role; it does not create anonymous access.

| Role code | PUBLIC | RESTRICTED | CONFIDENTIAL | SEALED |
| --- | :---: | :---: | :---: | :---: |
| JUDGE | ✓ | ✓ | ✓ | ✓ |
| LAWYER | ✓ | ✓ | ✓ | ✓ |
| PLAINTIFF | ✓ | ✓ | ✓ | — |
| DEFENDANT | ✓ | ✓ | ✓ | — |
| APPELLANT | ✓ | ✓ | ✓ | — |
| RESPONDENT | ✓ | ✓ | ✓ | — |
| WITNESS | ✓ | — | — | — |

JUDGE and LAWYER are Role Type codes used for access, not Case Participant roles. The person's permissions are checked against the role they are acting in; permissions from multiple roles are never merged. A document is visible only when that role is permitted for both the case's level and the document's level. The Role Access table stores these grants; actual filtering/enforcement (views or row-level security) is a later database/application task and is not implemented by the E-R diagram.

## Working resolutions for business rules

| Rule | Selected working interpretation | Owner for implementation |
| --- | --- | --- |
| BR1, appeal level | An APPEAL target must be at a strictly higher court level than its source. Keep the reported trigger and recheck it against sample data. | Person 4 |
| BR2, presiding judge | Each panel has one or more members, exactly one marked presiding. Require this before the panel is first used for a hearing or ruling; the current SQL's at-most-one index alone is insufficient. | Person 4 |
| BR3, hearing outcome | Outcome is present if and only if status is HELD. | Person 4; CHECK |
| BR4, participant role | Block both JUDICIAL and LEGAL role categories from Case Participant. | Person 4; trigger |
| BR5, filer | A document filer must be a participant in the same case. | Person 4; composite FK |
| BR6, self-link | A case cannot link to itself. | Person 4; CHECK |
| BR7, ruling panel | The panel issuing a ruling must have held at least one hearing of the same case. | Person 4; cross-table trigger |
| BR8, participant dates | Apply the date rule in the change log using `filing_date` and nullable `closed_date`; also require `end_date >= start_date`. | Person 3 models the date; Person 4 enforces it |
| BR9, judge conflict | A person who sits as judge in a case cannot be a Case Participant in that same case. They may hold roles in other cases. | Person 4; checks on participant and panel/ruling assignments |
| BR10, merge/split cycles | Reject a MERGE or SPLIT link if it creates a path back to its source. Keep a visited-path guard in recursive queries only as a secondary safeguard. | Person 4, then Person 5 |
| BR11, confidentiality | Use the matrix above and require permission for both case and document levels. Do not combine a person's separate role permissions. | Person 4 / application layer; matrix data supplied by Person 3 |

For RQ1, count LAWYER as a role because the assignment asks generally which people held more than one role. Derive it through Lawyer → Representation → Case Participant → Court Case, and count distinct role codes per person.

## Source conflicts and resolutions

| Conflict | Resolution recorded here |
| --- | --- |
| Old automatic Mermaid sketch omits details and relationships included in Analysis v4. | Use the later Analysis v4 relationship reference for R1-R33; the old sketch is a superseded starting point. |
| Team plan says `may have one or more`; Analysis v4 clarifies optionality as `may have zero or more`. | Use Analysis v4's explicit must/may interpretation for the diagram. |
| Team plan combines case and document confidentiality; Analysis v4 defines separate R30 and R31. | Use the two separate relationships. |
| Analysis v4 lists a registration number for both Judge and Lawyer, while the plan's role descriptions associate it with Lawyer. | For this working baseline use Judge `judge_code` and Lawyer `bar_no`; Person 1 should correct the Judge business-identifier sentence in a later revision. |
| Panel is described as formed for a period, but the entity list had no dates. | Add `formed_on` and `dissolved_on` to Panel; assume fixed panel membership during that period. |
| Document has a stated business document number but the draft table listed only `document_id`. | Add `document_no`, unique within a case. |
| Analysis v4 says each ruling action has a date, but the draft table omitted it. | Keep `action_date`; it is in the diagram. |
| Generic FK naming conflicts with two role-specific references to the same entity. | Preserve the source/target and acting/target names and document them as naming exceptions. |
| LAWYER was not clearly classified for the Case Participant prohibition. | Classify LAWYER as LEGAL and block LEGAL and JUDICIAL categories from Case Participant. |

## Person 3 handoff

Use the v1.3 proposed diagram and this record as the working specification for the logical model:

1. Keep the 23 entities and R1-R33 relationships; no relationship or cardinality changed in v1.3.
2. Add `formed_on`, `dissolved_on`, `document_no`, and `closed_date` as shown, preserving their documented assumptions.
3. Build the four lookup tables for L1-L4 even though they appear as attributes in the conceptual diagram.
4. Keep `action_date` and all four postponement-history attributes.
5. Keep the four role-named FK exceptions and the alternate unique-key proposals; identify each as proposed until the team confirms it.
6. Normalize the access matrix as `role_access(role_type_id, confidentiality_level_id)` and load the listed grants only after the team accepts the working matrix.
7. Pass BR1-BR11 to Person 4 as implementation requirements; the E-R diagram does not enforce cross-table rules.

## References and status

- Official instructions: `Information-Modelling-Project.docx`, Idea 2, required models, queries, deliverables, and AI/source rule.
- Team task plan: `Court-Registry-Team-Plan.pdf`, Person 2 role, shared draft, and change-request rules.
- Analysis baseline: `Court Registry - Analysis v4.docx`, entities, relationships, business rules, and open decisions. C-4 is explicitly superseded by the working choice above until Person 1 updates the source.
- Previous Person 2 baseline: `docs/Person2_Conceptual_ER_Handoff.docx` and v1.1 diagram.

Prepared with the help of ChatGPT for review and change tracking. These are selected working defaults made at the user's request; the team should discuss and record any changes before calling the project model team-approved. No database SQL, trigger, or access-control enforcement is claimed as completed.
