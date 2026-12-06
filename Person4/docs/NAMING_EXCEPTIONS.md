# FK / Role-Named Column Naming Exceptions (Person 4)

**Purpose:** Person 6 consistency review.  
**Checked against:** Person 2 handoff (`Person2/Handoff_v1.3_and_Change_Log.md`, D-R4/C-8) and Person 4 schema (`sql/01_schema.sql`). Person 3 source is a DOCX (`Person3/Person3_Logical_Model_and_Normalization_Final.docx`) — not machine-diffed here; P2 confirms role-named exceptions for case_link/ruling_action.

| Column | Table | References | Why exception (justification) | P2/P4 source |
|---|---|---|---|---|
| `from_case_id` | `case_link` | `court_case(case_id)` | Role-specific name for source case in a link; generic `case_id` would be ambiguous because table references `court_case` twice. | P2 D-R4/C-8; `sql/01_schema.sql` comment + FK |
| `to_case_id` | `case_link` | `court_case(case_id)` | Role-specific name for target case in a link; distinguishes second `court_case` reference. | P2 D-R4/C-8; `sql/01_schema.sql` comment + FK |
| `target_ruling_id` | `ruling_action` | `ruling(ruling_id)` | Role-specific name for the earlier ruling being acted upon; two FKs to same table require disambiguation. | P2 D-R4/C-8; `sql/01_schema.sql` comment + FK |
| `by_ruling_id` | `ruling_action` | `ruling(ruling_id)` | Role-specific name for the later acting ruling; disambiguates second `ruling` FK. | P2 D-R4/C-8; `sql/01_schema.sql` comment + FK |
| `judge_id` | `panel_member` | `judge(party_id)` | Role/domain name makes it explicit this is a judge (subtype of party/person), not a generic person/party id; preserves readability in panel membership. | P4 schema (`fk_panel_member_judge`, comment "Role-named FK exception"). |
| `lawyer_id` | `representation` / `lawyer` context | `lawyer(party_id)` (representation.lawyer_id; lawyer.firm_party_id is separate) | Role/domain name makes the representing lawyer explicit; avoids ambiguity with participant/party ids in representation. | P4 schema (`fk_representation_lawyer`). |
| `firm_party_id` | `lawyer` | `organization(party_id)` | Domain-specific name indicates the firm is an organization party; avoids generic `organization_id`/`party_id` ambiguity in lawyer table. | P4 schema (`fk_lawyer_firm`). |
| `created_by_person_id` | `document_version` | `person(party_id)` | Actor-role name clarifies the person who created the version (audit/authorship), not a generic person reference. | P4 schema (`fk_document_version_author`). |
| `filed_by_participant_id` | `document` | `case_participant(participant_id, case_id)` composite FK | Role-specific name clarifies filer is a case participant; also part of composite FK enforcing same-case filer. | P4 schema (`fk_document_filer_same_case`, comment). |

## Notes
- These are intentional naming exceptions for clarity and disambiguation; they do not conflict with relational meaning.
- P2 explicitly documents the case_link and ruling_action role-named exceptions. The remaining names follow the same clarity principle and are documented here for Person 6 review.
- No naming changes applied (would require cross-team approval and script/reference updates).