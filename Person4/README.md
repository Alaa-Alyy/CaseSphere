# Person 4 — PostgreSQL Implementation and Business-Rule Enforcement

**CaseSphere — Court Case Registry**  
**Database:** PostgreSQL 16.15  
**Status:** Final release **V6.6.2** (immediate baseline: **V6.6.1**). SQL & security unchanged from V6.6/V6.6.1 (**179/179 PASS, 0 FAIL** in isolated ephemeral PostgreSQL 16.15 cluster, `evidence/final_v6_6_summary.txt`), with `0600` 64-hex-char `p4_ephemeral.token` + `PGDATA` guards in `05`/`07`/`08`, D1–D10 **TEAM-APPROVED**, and SQL SHA-256 manifest. Historical milestones preserved: 88/88, 116/116, 170/170 (v2), and 179/179 (v3–v6.6).
**Date:** 2026-12-06

This folder contains Person 4's physical database implementation of the 27-relation logical model produced by Person 3. It creates the schema, enforces BR1–BR11 and R9, seeds reference data, hardens BR11 identity/access control, and proves the result with executed tests.

---

## Results at a glance (current final release: V6.6.2; SQL baseline: V6.6.1)

| Item | Result |
|---|---|
| Public relations | 27 / 27 |
| Primary keys | 27 |
| Foreign keys | 38 (including composite BR5 FK) |
| Unique constraints | 22 |
| Check constraints | 17 |
| Indexes | 74 |
| Triggers | 24 (3 deferred constraint triggers) |
| RLS-enabled tables | 12 |
| RLS policies | 12 |
| Public functions | 37 |
| `casesphere_app` public table privileges | SELECT only |
| `casesphere_app` / `PUBLIC` EXECUTE on public functions | none (explicit allowlist) |
| Final fresh full suite (inherited from V6.6/V6.6.1; SQL unchanged) | **179 / 179 PASS, 0 FAIL** (`evidence/final_v6_6_summary.txt`) |
| Safety & README regression suite (V6.6.2) | **20 / 20 PASS, 0 FAIL** (`evidence/final_v6_6_2_safety_tests.log`) |
| Historical V6 second-DB reproducibility | **179 / 179 PASS, 0 FAIL** (`evidence/final_v6_reproducibility.log`, historical V6) |
| Test login roles after full run | All 6 `NOLOGIN`, no password |
| Person 1/2/3 files changed | None |

```
ACCESS     21 / 21
NEGATIVE   35 / 35
POSITIVE   12 / 12
SECURITY   89 / 89
STRUCTURE  22 / 22
TOTAL     179 / 179
```

> Historical preserved baselines: original 88/88 (`evidence/full_test_run.log`), post-hardening 116/116 (`evidence/full_test_run_after_security.log`), pre-WITNESS-correction v2 170/170 (`evidence/final_v2_summary.txt`), and pre-BOM-fix v3 179/179 (`evidence/final_v3_summary.txt`).

---

## Folder layout

```text
Person4/
├── README.md
├── TEAM_HANDOFF.md                          # full team handoff (ready for Person 5)
├── PERSON5_HANDOFF.md                       # Person 5 scope: Data + Queries + Logging
├── PERSON4_INDEPENDENT_FINAL_AUDIT_V5.md    # V5 independent audit report
├── PERSON4_FINAL_RELEASE_AUDIT_V6.md        # V6 final release & GitHub readiness audit
├── PERSON4_FINAL_RELEASE_AUDIT_V6_1.md      # V6.1 historical runner & README audit
├── PERSON4_FINAL_RELEASE_AUDIT_V6_2.md      # V6.2 historical runner safety audit
├── PERSON4_FINAL_RELEASE_AUDIT_V6_3.md      # V6.3 historical cluster-level SQL audit
├── PERSON4_FINAL_RELEASE_AUDIT_V6_4.md      # V6.4 historical ephemeral closure audit
├── PERSON4_FINAL_RELEASE_AUDIT_V6_5.md      # V6.5 historical safety & documentation audit
├── PERSON4_FINAL_RELEASE_AUDIT_V6_6.md      # V6.6 final release documentation & execution closure
├── PERSON4_FINAL_RELEASE_AUDIT_V6_6_1.md    # V6.6.1 historical metadata cleanup audit
├── FINAL_RELEASE_REPORT_V6_6_2.md           # V6.6.2 final release report
├── scripts/
│   ├── run_p4_tests.sh                      # Bash ephemeral-cluster test runner (--ephemeral-cluster + trap EXIT)
│   ├── run_p4_tests.ps1                     # PowerShell runner (delegates to WSL ephemeral orchestrator)
│   ├── test_runner_safety.sh                # Controlled safety guard tests
│   ├── verify_sql_hashes.sh                 # Bash SHA-256 manifest generator/verifier
│   └── verify_sql_hashes.ps1                # PowerShell SHA-256 manifest generator/verifier
├── docs/
│   ├── PERSON4_INITIAL_AUDIT.md
│   ├── business_rules_implementation.md
│   ├── BR11_SECURITY_REVIEW.md
│   ├── confidentiality_matrix.md            # table-by-table confidentiality/privilege matrix
│   ├── test_results.md
│   ├── execution_report.md
│   ├── PERSON4_FINAL_REPORT.md
│   ├── FINAL_REVIEW_AND_OPEN_DECISIONS.md
│   ├── FINAL_TEAM_INTEGRATION_STATUS.md
│   ├── NAMING_EXCEPTIONS.md
│   ├── PERSON5_HANDOFF_VERIFICATION.md
│   ├── UPSTREAM_MISMATCH_CORRECTIONS.md
│   ├── PERSON4_FINAL_AUDIT_REMEDIATION.md     # v4 audit remediation (F-1..F-4)
│   └── PERSON4_FINAL_AUDIT_REMEDIATION_V5.md  # v5 audit remediation (V-01..V-10)
├── evidence/
│   ├── full_test_run.log                    # original 88/88 (preserved)
│   ├── full_test_run_after_security.log     # previous 116/116 (preserved)
│   ├── identity_security_tests.log          # previous 28 security checks (preserved)
│   ├── after_security_inventory.log         # previous inventory (preserved)
│   ├── reproducibility.log                  # previous repro (preserved)
│   ├── final_v2_summary.txt                 # historical pre-correction fresh run: 170/170
│   ├── final_v2_*                           # historical v2 logs & privilege/RLS snapshots
│   ├── final_v2_reproducibility.log         # historical pre-correction second fresh DB: 170/170
│   ├── final_v3_summary.txt                 # historical WITNESS-corrected pre-BOM-fix run: 179/179
│   ├── final_v3_*                           # historical v3 logs & repro
│   ├── final_v4_summary.txt                 # BOM-remediated fresh run: 179/179
│   ├── final_v4_*                           # v4 per-script logs & repro
│   ├── final_v5_summary.txt                 # historical V5 fresh run: 179/179
│   ├── final_v5_00..08*.log                 # historical V5 per-script logs
│   ├── final_v5_reproducibility.log         # historical V5 second fresh DB: 179/179
│   ├── final_v6_summary.txt                 # historical V6 fresh run: 179/179
│   ├── final_v6_reproducibility.log         # historical V6 second fresh DB: 179/179
│   ├── final_v6_2_summary.txt               # historical V6.2 fresh run: 179/179
│   ├── final_v6_2_safety_tests.log          # historical V6.2 runner safety tests
│   ├── final_v6_3_summary.txt               # historical V6.3 ephemeral run: 179/179
│   ├── final_v6_3_safety_tests.log          # historical V6.3 10-check safety suite
│   ├── final_v6_4_summary.txt               # historical V6.4 ephemeral run: 179/179
│   ├── final_v6_4_safety_tests.log          # historical V6.4 10-check safety suite
│   ├── final_v6_5_summary.txt               # historical V6.5 ephemeral run: 179/179
│   ├── final_v6_5_safety_tests.log          # historical V6.5 11-check safety suite
│   ├── final_v6_6_summary.txt               # V6.6/V6.6.1/V6.6.2 SQL full-suite run: 179/179
│   ├── final_v6_6_safety_tests.log          # historical V6.6 15-check safety suite
│   ├── final_v6_6_1_safety_tests.log        # historical V6.6.1 20-check safety suite
│   ├── final_v6_6_2_safety_tests.log        # CURRENT FINAL V6.6.2 20-check safety & doc suite
│   └── sql_sha256_manifest.txt              # SHA-256 integrity manifest for sql/00..08
└── sql/
    ├── 00_test_harness.sql
    ├── 01_schema.sql                        # required schema
    ├── 02_seed_reference.sql
    ├── 03_positive_tests.sql
    ├── 04_negative_tests.sql                # required negative tests
    ├── 05_access_control_tests.sql
    ├── 06_validation_queries.sql
    ├── 07_identity_security_tests.sql
    └── 08_final_security_regression_tests.sql
```

---

## Supported verification workflow (ephemeral cluster only)

> **Cluster-isolation rule:** A new database inside an existing PostgreSQL cluster is **not** an isolated cluster because PostgreSQL roles are cluster-wide. `01_schema.sql` creates cluster-level roles (`casesphere_app`, `casesphere_admin`), and `05`, `07`, and `08` create/alter cluster-level `p4_login_*` test roles. **Do not manually execute role-modifying scripts against shared or existing clusters.**

### Run full verification suite

```bash
# 1. Verify SQL integrity first:
bash scripts/verify_sql_hashes.sh verify

# 2. Run the full 9-script suite in an isolated ephemeral PostgreSQL cluster:
bash scripts/run_p4_tests.sh --ephemeral-cluster casesphere_p4_v6_6
```

- **PowerShell:** `scripts/run_p4_tests.ps1 -DbName casesphere_p4_v6_6` delegates exclusively to the WSL ephemeral-cluster orchestrator (`scripts/run_p4_tests.sh --ephemeral-cluster`).
- **SQL guard behavior (`05`, `07`, `08`):** Each role-modifying test script checks that `data_directory` matches `/tmp/p4_ephemeral_pg.%/data` and that `p4_ephemeral.token` exists in `PGDATA` as a non-directory file containing a 64-hex-char string (`0600` permissions set by `run_p4_tests.sh`). This is a safety guardrail against accidental/direct execution on normal clusters and unprivileged users; it is **not** cryptographic proof and does not defend against a local PostgreSQL OS owner or `root`.
- **Person 5 integration setup (separate from verification):** Person 5's integration database setup must be coordinated through the project owner on a dedicated integration environment using a privileged setup connection (never `casesphere_app`), and must **never** run `00_test_harness.sql` or `03`–`08` (`00_test_harness.sql` TRUNCATES all business tables and RESTARTS IDENTITY).

Expected final totals:

```text
 ACCESS    21/21
 NEGATIVE  35/35
 POSITIVE  12/12
 SECURITY  89/89
 STRUCTURE 22/22
 TOTAL    179/179  (current V6.6.2 final, inherited from V6.6/V6.6.1; 170/170 historical pre-correction)
```

---

## Security model (final)

- BR11 identity is login-bound (`session_user` -> `security.person_login`), not the spoofable `casesphere.person_id` GUC.
- `security.bind_person_login()` rejects nonexistent/NOLOGIN/superuser/bypassrls/createrole/service/admin-member/privileged-recursive-member roles.
- One-login-per-person is enforced (`security.person_login.party_id` UNIQUE).
- `casesphere_app` has SELECT-only on public tables and no EXECUTE on public functions.
- Case-related tables protected by RLS: `court_case`, `document`, `case_participant`, `hearing`, `hearing_postponement`, `ruling`, `ruling_action`, `representation`, `case_link`, `document_version`, `panel`, `panel_member`.
- **Team Decisions D1–D10:** All ten decisions (D1–D10) are **TEAM-APPROVED** (`docs/FINAL_REVIEW_AND_OPEN_DECISIONS.md` §4). *Approval provenance:* Team approval confirmed by the project representative. Individual signatures and approval timestamps were not independently collected in this audit.
- See `docs/confidentiality_matrix.md` and `docs/BR11_SECURITY_REVIEW.md`.

---

## Person 5 (next)

Person 5 owns **Data + Queries + Logging** only (`02_data.sql`, >=15 rows in main tables incl. awkward cases, >=8 SQL queries, manual expected-result calculations, saved outputs in `outputs/`, fresh DB execution).  
Do not load data as `casesphere_app`. Use a privileged setup connection for loading. See `TEAM_HANDOFF.md` and `PERSON5_HANDOFF.md`.
