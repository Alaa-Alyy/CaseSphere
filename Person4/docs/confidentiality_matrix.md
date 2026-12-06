# CaseSphere Person 4 - Table-by-Table Confidentiality and Privilege Matrix

**Database:** PostgreSQL 16.15 (`casesphere_p4_final_v2`)  
**Scope:** All 27 public tables + `security.person_login` (identity binding table outside public)  
**Role audited:** `casesphere_app` (non-owner runtime role; RLS enforced)

## 1. Direct privilege summary (`casesphere_app`)

| Schema | Object type | Direct privileges granted to `casesphere_app` | Notes |
|---|---|---|---|
| public | 27 base tables | `SELECT` only | No INSERT/UPDATE/DELETE/TRUNCATE/REFERENCES/TRIGGER. Verified by `information_schema.role_table_grants` and `final_v2_app_table_privileges.log`. |
| public | functions (37) | **None** | Explicit allowlist = none. `PUBLIC` also has no EXECUTE. Verified by `final_v2_function_privileges.log`. |
| public | views (`v_accessible_cases`, `v_accessible_documents`) | `SELECT` (inherited via table/view grant path; views run as owner but apply BR11 predicates) | Views are convenience layer; base-table RLS remains the enforcement boundary. |
| security | `person_login` | None | No direct privileges to `casesphere_app`. |
| security | functions (`session_*`, `bind_person_login`) | `EXECUTE` on `session_*` wrappers only; **no EXECUTE** on `bind_person_login` | Wrappers are needed by RLS policies/views under `casesphere_app` identity. |

## 2. Table-by-table matrix (public schema)

| # | Table | Contains case-related/confidential data? | Direct `casesphere_app` table privileges | RLS enabled | RLS policy | Protection decision | Residual risk / note |
|---|---|---|---|---:|---|---|---|
| 1 | `case_link` | Yes (reveals case relationships) | SELECT | Yes | `pol_case_link_br11_select`: both ends must be accessible via `session_can_access_case` | RLS (both-end visibility) | A link is hidden unless both linked cases are accessible; prevents metadata leak about confidential case connections. |
| 2 | `case_participant` | Yes (who participates in which case/role) | SELECT | Yes | `pol_case_participant_br11_select`: case must be accessible | RLS by case access | Direct SELECT returns only rows for accessible cases. |
| 3 | `case_type` | No (reference lookup) | SELECT | No | none | Reference data readable by design | Low sensitivity; needed for UI/query context. Not case-instance data. |
| 4 | `chamber` | Indirect (court structure; not case-instance) | SELECT | No | none | Reference/structure readable by design | Reveals court structure only, not confidential case facts. |
| 5 | `confidentiality_level` | No (lookup) | SELECT | No | none | Reference data readable by design | Required for classification context. |
| 6 | `court` | Indirect (institution structure) | SELECT | No | none | Reference/structure readable by design | No case-instance confidential content. |
| 7 | `court_case` | Yes (core case record) | SELECT | Yes | `pol_court_case_br11_select` | RLS by case access | Primary BR11 boundary. |
| 8 | `court_level` | No (lookup) | SELECT | No | none | Reference data readable by design | No case-instance confidential content. |
| 9 | `document` | Yes (case document metadata) | SELECT | Yes | `pol_document_br11_select` | RLS by case+document level | Requires both case and document confidentiality access. |
| 10 | `document_type` | No (lookup) | SELECT | No | none | Reference data readable by design | No case-instance confidential content. |
| 11 | `document_version` | Yes (version/file metadata linked to document) | SELECT | Yes | `pol_document_version_br11_select` | RLS by document access | Prevents version/file metadata leak for inaccessible documents. |
| 12 | `hearing` | Yes (case schedule/outcome) | SELECT | Yes | `pol_hearing_br11_select` | RLS by case access | Direct SELECT blocked for inaccessible cases. |
| 13 | `hearing_outcome` | No (lookup) | SELECT | No | none | Reference data readable by design | No case-instance confidential content. |
| 14 | `hearing_postponement` | Yes (derived from hearing/case) | SELECT | Yes | `pol_hearing_postponement_br11_select` | RLS via parent hearing's case access | Prevents postponement metadata leak. |
| 15 | `judge` | Registry data (person role in system) | SELECT | No | none | Registry/profile table readable (documented decision) | Contains judge office/profile data, not case-level confidential facts. Case linkage is protected via panel_member/hearing/ruling/case tables. |
| 16 | `lawyer` | Registry data (person role in system) | SELECT | No | none | Registry/profile table readable (documented decision) | Contains lawyer profile data. Representation rows (case linkage) are protected. |
| 17 | `organization` | Party registry data | SELECT | No | none | Registry table readable (documented decision) | Organization identity may be sensitive in some deployments; not case-confidential by BR11 rule. Case linkage is protected via case_participant. |
| 18 | `panel` | Potentially case-related (used by hearings/rulings) | SELECT | Yes | `pol_panel_br11_select` | RLS by linked-case access / unused-panel visibility | Visible when linked to an accessible case or when structurally unused. Shared panels may be visible if any linked case is accessible; inaccessible case hearing/ruling rows remain hidden. |
| 19 | `panel_member` | Potentially case-related (judge-panel assignment) | SELECT | Yes | `pol_panel_member_br11_select` | RLS by linked-case access / unused-panel visibility | Same rule as panel; prevents exposing composition of panels used only by inaccessible cases. |
| 20 | `party` | Registry data | SELECT | No | none | Registry table readable (documented decision) | Generic party identity table; case involvement is protected via case_participant/representation. |
| 21 | `person` | Registry/profile data | SELECT | No | none | Registry table readable (documented decision) | Contains personal identity fields; BR11 as specified protects case/document access, not global person directory. Deployment may require stricter policy. |
| 22 | `representation` | Yes (lawyer-case participant linkage) | SELECT | Yes | `pol_representation_br11_select` | RLS via participant's case access | Prevents who-represents-whom leakage for inaccessible cases. |
| 23 | `role_access` | No (access matrix metadata) | SELECT | No | none | Policy metadata readable by design | Needed for transparency/testing; does not expose case-instance data. |
| 24 | `role_type` | No (lookup) | SELECT | No | none | Reference data readable by design | No case-instance confidential content. |
| 25 | `ruling` | Yes (case decision) | SELECT | Yes | `pol_ruling_br11_select` | RLS by case access | Direct SELECT blocked for inaccessible cases. |
| 26 | `ruling_action` | Yes (actions between rulings/cases) | SELECT | Yes | `pol_ruling_action_br11_select` | RLS by both target and acting ruling case access | Prevents leak through ruling-action linkage. |
| 27 | `ruling_type` | No (lookup) | SELECT | No | none | Reference data readable by design | No case-instance confidential content. |

## 3. Security schema

| Table | Sensitive? | `casesphere_app` direct access | Protection |
|---|---|---|---|
| `security.person_login` | Yes (identity mapping) | No table privileges | Outside public schema; no grants to app role. Written only by `security.bind_person_login()` (owner/admin execution path). |

## 4. Documented policy decisions / limitations

- **Protected by RLS (case/document-derived):** `court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`.
- **Left readable (reference/registry):** lookup tables (`case_type`, `confidentiality_level`, `court_level`, `document_type`, `hearing_outcome`, `role_type`, `ruling_type`, `role_access`) and structural/registry tables (`court`, `chamber`, `party`, `person`, `organization`, `judge`, `lawyer`).
- **Why registry tables remain readable:** BR11 (as specified) governs case/document confidentiality and role/level access; the schema does not define a separate person-directory confidentiality rule. This is a documented scope decision, not a hidden leak.
- **Deployment limitation:** if production policy requires hiding person/organization/judge/lawyer directories, add RLS or secure views for those tables before deployment.
- **Shared panel caveat:** a panel used by both accessible and inaccessible cases is visible because of the accessible-case linkage; however, hearings/rulings/case_participants/documents for the inaccessible case remain hidden. This was verified by tests (SEC-61/62/62B).
