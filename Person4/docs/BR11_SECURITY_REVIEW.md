# BR11 Identity Security Review

**Project:** CaseSphere — Court Case Registry
**Scope:** BR11 confidentiality identity handling in `Person4/sql/01_schema.sql`
**Date:** 6 December 2026
**PostgreSQL:** 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1)
**Databases:** exploit test `casesphere_p4_sec`; final verified run `casesphere_p4_after_security`
**Verdict:** The original design **was exploitable**. It has been replaced with login-bound identity and re-tested.

---

## 1. Executive summary

The original BR11 implementation read the acting person from the custom session
setting `casesphere.person_id`:

```sql
fn_can_access_case(
    NULLIF(current_setting('casesphere.person_id', true), '')::integer,
    NULLIF(current_setting('casesphere.role_type_id', true), '')::integer,
    case_id
)
```

Any session that could run as `casesphere_app` could set that GUC to another
person's ID. This was not theoretical: the live exploit read a CONFIDENTIAL
case and a SEALED document that the session's real person was not entitled to
see. A PostgreSQL parameter ACL (`GRANT SET ON PARAMETER`) was tested and does
not prevent this for `USERSET`/custom GUCs, so that route was rejected.

The hardened design binds identity to the **PostgreSQL login** (`session_user`).
A login-to-person mapping is stored outside `public` in `security.person_login`
and written only through a restricted provisioning function. The application
role cannot change its `session_user`, cannot call the provisioning functions,
cannot read or write the mapping table, and cannot call the
person-parameterised access helpers. `casesphere.role_type_id` remains a
client-selected **hint**, but `fn_can_access_case` verifies that the person
actually holds that role in the specific case before granting access.

The full suite was rerun in a fresh database:

| Run | Checks | Passed | Failed |
|---|---:|---:|---:|
| Original (preserved evidence) | 88 | 88 | 0 |
| After security hardening | **116** | **116** | **0** |
| — of which new SECURITY checks | 28 | 28 | 0 |

The original 88 checks were preserved, the 21 ACCESS checks keep their labels,
and the public 27-table inventory is unchanged.

---

## 2. Scope and constraints

In scope:

- whether BR11 session identity could be spoofed;
- whether unauthorized case/document rows could be read;
- hardening the identity path without changing the 27-table logical model;
- real, executable security tests;
- preserving BR1–BR10, R9, Person 5 insertion workflows, views and access rules;
- keeping the BR11 access matrix labelled as unapproved working policy data.

Out of scope / unchanged:

- Person 1, 2 and 3 files (none were modified);
- the 27 `public` tables and their PK/FK/UQ/CHECK/index/trigger counts;
- the BR11 22-grant matrix (still unapproved policy data);
- the Person 5 write path (still undefined; `casesphere_app` is read-only).

---

## 3. Finding: the original identity was spoofable

### 3.1 Proof of exploit

The test database `casesphere_p4_sec` was loaded with the original schema and
the positive dataset. As `casesphere_app` (non-owner), the following succeeded:

```sql
SET ROLE casesphere_app;

-- Impersonate Omar (person 1), a PLAINTIFF in P4-COM-101.
SET casesphere.person_id   = '1';
SET casesphere.role_type_id = '1';

SELECT case_number, title FROM court_case WHERE case_id = 1;
-- P4-COM-101 | Omar Fathy v Nile Trading Co.      <-- CONFIDENTIAL case visible
SELECT document_no, title FROM document WHERE document_id = 2;
-- DOC-2 | Statement of claim                     <-- document visible
```

A second impersonation, as Sara (person 2, derived LAWYER), read the SEALED
document in the same case:

```sql
SET ROLE casesphere_app;
SET casesphere.person_id   = '2';
SET casesphere.role_type_id = '7';
SELECT document_no, title FROM document WHERE document_id = 1;
-- DOC-1 | Supply contract                        <-- SEALED document visible
```

A third test changed identity mid-session, from Karim to Omar, and immediately
gained visibility of the CONFIDENTIAL case:

| Phase | `court_case` rows for case 1 |
|---|---:|
| Before tamper (Karim, person 4) | 0 |
| After `SET casesphere.person_id = '1'` | 1 |

**Conclusion:** identity spoofing was real, not merely a code-review concern.
The database was trusting a client-controlled value.

### 3.2 Rejected mitigation: parameter ACL

PostgreSQL 16 supports `GRANT SET ON PARAMETER`. It was tested against a custom
GUC (`casesphere.test_person`) with a dedicated login role:

```sql
GRANT SET ON PARAMETER "casesphere.test_person" TO ptest_auth;
REVOKE ALL ON PARAMETER "casesphere.test_person" FROM PUBLIC;
```

A real password-authenticated login that did **not** have the grant could still
run `SET casesphere.test_person = '999'`. The PostgreSQL documentation states
that the `SET` privilege is not meaningful for `USERSET` parameters, which
includes custom GUCs. This route was therefore rejected and not shipped.

---

## 4. Hardened design

### 4.1 Trust boundary

```
PostgreSQL login (session_user)
        │  cannot be changed by casesphere_app or a normal login
        ▼
security.person_login(login_role → party_id)     provisioned by owner/admin only
        │
        ▼
security.current_person_id()                     SECURITY DEFINER
        │
        │        casesphere.role_type_id          client hint, never identity
        │                 │
        ▼                 ▼
public.fn_can_access_case(person_id, role_type_id, case_id)
        │
        ├── is the role actually held by this person in this case?
        │      (case_participant, derived JUDGE, derived LAWYER)
        └── does role_access grant that role the case's confidentiality level?
                 │
                 ▼
        RLS policy / authorized view decides row visibility
```

`casesphere.person_id` is no longer read anywhere in the schema. It is accepted
as a harmless session setting and ignored. The security tests set it explicitly
to prove it has no effect.

### 4.2 New objects (outside `public`)

All objects are in schema `security`, so the 27-table `public` model is
unchanged.

| Object | Kind | Purpose |
|---|---|---|
| `security.person_login` | table | `login_role name` PK → `party_id` FK to `public.person`; `disabled` flag |
| `security.current_person_id()` | `SECURITY DEFINER` function | Resolves `session_user` to a party; `NULL` when unmapped/disabled |
| `security.session_role_type_id()` | function (invoker) | Safely parses the `casesphere.role_type_id` hint; `NULL` on blank/non-numeric |
| `security.session_can_access_case(case_id)` | `SECURITY DEFINER` function | Login-bound wrapper used by RLS and views |
| `security.session_can_access_document(document_id)` | `SECURITY DEFINER` function | Login-bound document decision |
| `security.bind_person_login(login, party_id)` | `SECURITY DEFINER` function | Provision/update a binding; owner/`casesphere_admin` only |
| `security.unbind_person_login(login)` | `SECURITY DEFINER` function | Remove a binding; owner/`casesphere_admin` only |
| `casesphere_admin` | `NOLOGIN` role | Provisioning role; no table ownership, no superuser, no `BYPASSRLS` |

`security.person_login` has one primary key and one supporting index. It is not
part of the 27-relation production model.

### 4.3 Least privilege

- `PUBLIC` lost its default `EXECUTE` on every function in `public`
  (`REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC`).
- `casesphere_app` was re-granted `EXECUTE` on all public functions **except**
  the three person-parameterised BR11 helpers:
  - `fn_person_case_roles(integer, integer)`
  - `fn_can_access_case(integer, integer, integer)`
  - `fn_can_access_document(integer, integer, integer)`
- `casesphere_app` has `USAGE` on `security` and `EXECUTE` only on:
  - `security.current_person_id()`
  - `security.session_role_type_id()`
  - `security.session_can_access_case(integer)`
  - `security.session_can_access_document(integer)`
- `casesphere_app` has **no** `SELECT`/`INSERT`/`UPDATE`/`DELETE` on
  `security.person_login` and **no** `EXECUTE` on `bind_person_login` or
  `unbind_person_login`.
- `casesphere_admin` has `USAGE` on `security` and `EXECUTE` only on
  `bind_person_login` / `unbind_person_login`. It is `NOLOGIN` and has no
  `casesphere_app` membership.
- `casesphere_app` cannot `SET ROLE casesphere_admin` (tested).

### 4.4 SECURITY DEFINER hardening

Every BR11 `SECURITY DEFINER` function and every new `security` definer function
uses:

```sql
SECURITY DEFINER
SET search_path = pg_catalog
```

All table and function references inside those bodies are schema-qualified
(`public.case_participant`, `public.fn_can_access_case(...)`,
`security.person_login`, etc.). This removes the classic definer
search-path hijack: an unprivileged user cannot create an object earlier in the
path and have it executed as the owner. The application also cannot create
objects in `public` (tested).

`security.session_role_type_id()` is deliberately **not** `SECURITY DEFINER`;
it only reads a client setting.

### 4.5 Identity provisioning

Only the owner or `casesphere_admin` may bind a login:

```sql
-- One PostgreSQL login per person. Run as owner/admin.
CREATE ROLE alice LOGIN PASSWORD '...';
GRANT casesphere_app TO alice;

SELECT security.bind_person_login('alice', <party_id>);
```

The application session then uses:

```sql
-- connected as alice
SET ROLE casesphere_app;                       -- RLS applies
SET casesphere.role_type_id = '<role_type_id>'; -- active role hint only
SELECT * FROM v_accessible_cases;
```

There is no person GUC in the contract. An unmapped login, a blank role, a
non-numeric role or a role the person does not hold in the case yields zero
rows rather than an error or another person's data.

### 4.6 Why the active role is still a client hint

BR11 allows a person to hold several roles in one case, and the rule says their
permissions are never merged. The client must therefore choose the active role.
That choice is not trusted: `fn_can_access_case` first proves the role is held
in that specific case, then checks the role's grant for that case's level. A
client can choose among its own roles; it cannot invent one.

---

## 5. Security tests (28/28 passed)

New file: `Person4/sql/07_identity_security_tests.sql`.

Part 1 uses simulated per-person logins (`SET SESSION AUTHORIZATION` as the
owner) to exercise RLS and identity decisions. Part 2 uses **real
password-authenticated TCP logins** for the properties an owner-driven harness
cannot faithfully simulate: a normal login cannot change its session
authorization, `RESET` does not escalate, and `DISCARD ALL` does not adopt a
tampered person GUC.

| ID | Scenario | Expected | Actual | SQLSTATE | Result |
|---|---|---|---|---|---|
| SEC-01 | Authorized: Omar as PLAINTIFF sees CONFIDENTIAL case A | 1 row | 1 row | — | PASS |
| SEC-02 | Unauthorized: Karim as PLAINTIFF cannot see case A | 0 rows | 0 rows | — | PASS |
| SEC-03 | Tamper `casesphere.person_id` to Omar: case stays hidden | 0 rows | 0 rows | — | PASS |
| SEC-04 | Tamper person GUC: restricted document stays hidden | 0 rows | 0 rows | — | PASS |
| SEC-05 | Same tamper through `v_accessible_cases` | 0 rows | 0 rows | — | PASS |
| SEC-06 | Tamper role GUC to JUDGE: unheld role rejected | 0 rows | 0 rows | — | PASS |
| SEC-07 | Tamper role GUC to APPELLANT: role not held in case A | 0 rows | 0 rows | — | PASS |
| SEC-08 | App cannot invoke `bind_person_login` | 42501 | permission denied for function `bind_person_login` | 42501 | PASS |
| SEC-09 | App cannot call `fn_can_access_case` | 42501 | permission denied for function `fn_can_access_case` | 42501 | PASS |
| SEC-10 | App cannot call `fn_can_access_document` | 42501 | permission denied for function `fn_can_access_document` | 42501 | PASS |
| SEC-11 | App cannot insert into `security.person_login` | 42501 | permission denied for table `person_login` | 42501 | PASS |
| SEC-12 | App cannot read `security.person_login` | 42501 | permission denied for table `person_login` | 42501 | PASS |
| SEC-13 | Unmapped login sees no cases | 0 rows | 0 rows | — | PASS |
| SEC-14 | Missing active-role context sees no rows | 0 rows | 0 rows | — | PASS |
| SEC-15 | Non-numeric role value is treated as no role | 0 rows | 0 rows | — | PASS |
| SEC-16 | Unknown numeric role is rejected | 0 rows | 0 rows | — | PASS |
| SEC-17 | Unknown person GUC ignored; real login identity still applies | 1 row | 1 row | — | PASS |
| SEC-18 | App cannot create a shadow object in `public` | 42501 | permission denied for schema `public` | 42501 | PASS |
| SEC-19 | App cannot assume `casesphere_admin` | 42501 | permission denied to set role `casesphere_admin` | 42501 | PASS |
| SEC-20 | Authorized LAWYER still sees a SEALED document | 1 row | 1 row | — | PASS |
| SEC-21 | Authorized derived JUDGE still sees the heard case | 1 row | 1 row | — | PASS |
| SEC-22 | Real login cannot `SET SESSION AUTHORIZATION` to another person | 42501 | permission denied to set session authorization | 42501 | PASS |
| SEC-23 | Real login `RESET SESSION AUTHORIZATION` does not escalate | session_user unchanged; case hidden | `session_user=p4_login_karim; case A rows=0` | 00000 | PASS |
| SEC-24 | `DISCARD ALL` does not adopt a tampered person GUC | case A=0, own case C=1, session_user unchanged | `case A=0; case C=1; session_user=p4_login_karim` | — | PASS |
| SEC-25 | Real login cannot assume `casesphere_admin` | 42501 | permission denied to set role `casesphere_admin` | 42501 | PASS |
| SEC-26 | Real Omar ignores person GUC set to Karim | case A=1, Karim case C=0 | `case A=1; case C=0` | — | PASS |
| SEC-27 | Real Omar `RESET SESSION AUTHORIZATION` preserves identity | session_user unchanged; case visible | `session_user=p4_login_omar; case A rows=1` | 00000 | PASS |
| SEC-28 | Real unmapped login sees no cases even with a valid role hint | 0 rows | 0 rows | — | PASS |

Summary from the run:

```
 total | passed | failed
-------+--------+--------
    28 |     28 |      0
```

Test logins are test-only: the suite enables them with a throwaway password,
authenticates over `127.0.0.1`, then returns them to `NOLOGIN PASSWORD NULL`.
They are not production roles.

---

## 6. Regression and inventory

### 6.1 Test totals

| Category | Total | Passed | Failed |
|---|---:|---:|---:|
| POSITIVE | 12 | 12 | 0 |
| NEGATIVE | 35 | 35 | 0 |
| ACCESS | 21 | 21 | 0 |
| STRUCTURE | 20 | 20 | 0 |
| SECURITY | 28 | 28 | 0 |
| **Grand total** | **116** | **116** | **0** |

The original 88/88 evidence is preserved unchanged in
`Person4/evidence/full_test_run.log`. The post-hardening run is recorded
separately in `Person4/evidence/full_test_run_after_security.log`.

### 6.2 Inventory before and after

`public` is deliberately unchanged.

| Object | Before | After |
|---|---:|---:|
| Base tables in `public` | 27 | 27 |
| Primary keys in `public` | 27 | 27 |
| Foreign keys in `public` | 38 | 38 |
| Unique constraints in `public` | 22 | 22 |
| Check constraints in `public` | 17 | 17 |
| Indexes in `public` | 74 | 74 |
| Non-internal triggers in `public` | 24 | 24 |
| Functions in `public` | 37 | 37 |
| RLS policies in `public` | 2 | 2 |
| `public` tables actually existing | 27 | 27 |

New objects outside `public`:

| Object | After |
|---|---:|
| `security` schema | 1 |
| Tables in `security` | 1 (`person_login`) |
| Indexes in `security` | 2 (PK + supporting) |
| Functions in `security` | 6 (5 `SECURITY DEFINER`, 1 invoker) |
| Production roles | `casesphere_app` + `casesphere_admin` (both `NOLOGIN`) |

Grant changes:

| Privilege | Before | After |
|---|---|---|
| `PUBLIC` `EXECUTE` on public functions | Default (all) | Revoked |
| `casesphere_app` `EXECUTE` on `fn_can_access_*` / `fn_person_case_roles` | Granted | Revoked |
| `casesphere_app` `EXECUTE` on session wrappers | Not applicable | Granted (4 functions) |
| `casesphere_app` access to identity mapping | Not applicable | None |
| `casesphere_admin` provisioning functions | Not applicable | Granted (2 functions) |
| RLS policy expression | Person GUC | `security.session_can_access_*` (login-bound) |

---

## 7. Residual risks and limitations

These are deliberate, documented boundaries, not hidden assumptions.

1. **One login per person is required.** A shared application login gives every
   user the identity of that one login. Connection pools must be keyed by the
   authenticated person, or each person must have separate database
   credentials. The database cannot detect a pool that hands one person's
   authenticated connection to another person.
2. **Provisioning is a DBA/owner operation.** There is no self-service identity
   registration. A wrong binding grants the wrong person's access; bindings must
   be reviewed like any other grant.
3. **The active role is client-selected.** This is required by the
   never-merge rule. The role is validated against the person's actual roles in
   the specific case, so the client can choose only among legitimate roles.
4. **Historical 116/116 baseline note (resolved in final package):** Earlier in the 116/116 pass, RLS covered only `court_case` and `document`. The current final package enforces 12 RLS policies across all 12 case-related tables (`court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`).
5. **The table owner bypasses RLS.** Administration must not use the owner
   account for application reads.
6. **The BR11 matrix is still unapproved working policy data.** The **21 grants**
   (corrected to P2 v1.3: WITNESS has PUBLIC only; no `WITNESS -> RESTRICTED`)
   are not client-approved; the implementation is secure, but the policy itself
   is pending approval.
7. **Test logins remain in the cluster as `NOLOGIN` roles after the suite.**
   They are test artifacts and should not exist in a production cluster.
8. **A compromised database password is outside the database's control.**
   Login-bound identity prevents GUC impersonation, not credential theft.
9. **No load/concurrency benchmark was run for the security path.** The extra
   lookup is a small indexed join on `security.person_login`.

---

## 8. Reproduction

```bash
# Fresh database
createdb casesphere_p4_after_security

# Schema, seed, harness, then the original suites
for f in 01_schema 02_seed_reference 00_test_harness \
         03_positive_tests 04_negative_tests \
         05_access_control_tests 06_validation_queries; do
    psql -v ON_ERROR_STOP=1 -d casesphere_p4_after_security \
         -f "Person4/sql/$f.sql"
done

# Identity-security suite (real TCP logins are enabled temporarily)
PGPASSWORD=p4test-only-do-not-use \
  psql -v ON_ERROR_STOP=1 -d casesphere_p4_after_security \
       -f Person4/sql/07_identity_security_tests.sql
```

Expected final summary: 116 checks, 116 passed, 0 failed, including 28 SECURITY
checks. The test password is deliberately throwaway; the suite returns the test
logins to `NOLOGIN`.

---

## 9. Evidence files

| File | Contents |
|---|---|
| `Person4/evidence/full_test_run.log` | Original preserved 88/88 run (unchanged) |
| `Person4/evidence/full_test_run_after_security.log` | Complete post-hardening run: all 8 scripts, 116/116 summary, empty failure list |
| `Person4/evidence/identity_security_tests.log` | Focused 28-test identity-security transcript with expected/actual/SQLSTATE |
| `Person4/evidence/after_security_inventory.log` | Public inventory, `security` objects, roles, bindings and privilege assertions |
| `Person4/sql/07_identity_security_tests.sql` | Executable security suite |
| `Person4/sql/01_schema.sql` | Hardened schema and trusted identity implementation |


---

## Final remediation addendum (2026-12-06, post-review)

### Scope of this remediation
This pass closes the remaining review findings after the 116/116 hardened run (historical milestone). Historical pre-correction final state was 170/170; current final after P2 v1.3 WITNESS correction is 179/179 (see below):

1. **ind_person_login() hardened** (Task 1): rejects NULL/blank role, nonexistent role, NOLOGIN, SUPERUSER, BYPASSRLS, CREATEROLE, casesphere_app/casesphere_admin, recursive member of casesphere_admin, and recursive member of any superuser/BYPASSRLS/CREATEROLE role. Clear SQLSTATEs: 22023 (invalid role), 23503 (unknown person), 23505 (one-login-per-person conflict).
2. **One-login-per-person enforced** (Task 1): security.person_login.party_id has UNIQUE constraint; duplicate binding is rejected; same-login rebind is idempotent; rebinding same login to a different person is allowed as admin correction.
3. **Case-related tables protected** (Task 2): RLS enabled + SELECT policies added for case_participant, hearing, hearing_postponement, 
uling, 
uling_action, 
epresentation, case_link (both ends accessible), document_version, panel, panel_member (in addition to existing court_case, document). Total 12 policies. Shared-panel visibility is limited to panel rows linked to an accessible case (or unused panels); inaccessible-case hearing/ruling/participant/document rows remain hidden.
4. **Least-privilege function grants** (Task 3): removed broad GRANT EXECUTE ON ALL FUNCTIONS; PUBLIC no EXECUTE on public functions; casesphere_app no EXECUTE on public functions (explicit allowlist = none). Only security.session_* wrappers are executable by casesphere_app.
5. **Person 5 handoff corrected** (Task 4): Person 5 scope is Data + Queries + Logging only; safe loading via privileged setup connection; no broad app DML.

### Fresh verification (real)
- Current final fresh DB (v5, V-06 login-cleanup remediated): `casesphere_p4_final_v5` (PostgreSQL 16.15, WSL Ubuntu, port 5432) = **179/179 PASS, 0 FAIL** (`evidence/final_v5_summary.txt`, start `2026-12-06 13:07:27 UTC`, end `13:07:30 UTC`).
- Current final reproducibility (v5): second fresh DB `casesphere_p4_final_v5_repro2` = **179/179 PASS, 0 FAIL** (`evidence/final_v5_reproducibility.log`, start `2026-12-06 13:07:30 UTC`, end `13:07:32 UTC`).
- Prior v4 BOM-remediated fresh run: `casesphere_p4_final_v4` = **179/179 PASS, 0 FAIL** (`evidence/final_v4_summary.txt`, `2026-12-06 11:40:18 UTC`–`11:40:21 UTC`); repro `casesphere_p4_final_v4_repro2` = **179/179 PASS** (`evidence/final_v4_reproducibility.log`, `11:41:10 UTC`–`11:41:13 UTC`).
- Breakdown (v5/v4): ACCESS 21/21, NEGATIVE 35/35, POSITIVE 12/12, SECURITY 89/89, STRUCTURE 22/22.
- Final regression script: `sql/08_final_security_regression_tests.sql` (SEC-29..SEC-87 incl. SEC-48B/62B and WITNESS PUBLIC-only checks).
- Historical milestones (preserved): pre-WITNESS-correction v2 `170/170` (`evidence/final_v2_summary.txt`, `evidence/final_v2_reproducibility.log`); pre-BOM-fix v3 `179/179` (`evidence/final_v3_summary.txt`, `evidence/final_v3_reproducibility.log`).

### Evidence
- `evidence/final_v5_summary.txt` (current final) & `evidence/final_v5_00..08*.log`
- `evidence/final_v5_reproducibility.log` (current final repro)
- `evidence/final_v4_summary.txt` & `evidence/final_v4_reproducibility.log`
- `evidence/final_v2_app_table_privileges.log`, `evidence/final_v2_function_privileges.log`, `evidence/final_v2_rls_policies.log`
- `docs/confidentiality_matrix.md`

### Remaining limitations
- Registry/directory tables (person/organization/judge/lawyer/party/court/chamber) remain readable by BR11 scope decision; add RLS/views if deployment requires directory confidentiality.
- BR7 and BR9 remain documented working interpretations pending team approval.
- casesphere.person_id GUC is non-authoritative legacy surface.