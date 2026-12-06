-- =====================================================================
-- CaseSphere — Court Case Registry
-- Person 4 — Reference data seed (NOT sample case data)
-- File: 02_seed_reference.sql
--
-- Run after 01_schema.sql against the same database.
--
-- This file seeds only:
--   * the four lookup families named by Person 3 (L1-L4),
--   * the ranked court levels,
--   * the four confidentiality levels,
--   * the seven role types and their categories,
--   * the role_access matrix used by BR11.
--
-- WORKING DATA, NOT CLIENT-APPROVED POLICY
-- ---------------------------------------------------------------------
-- Person 3 fixes the seven role codes, the four confidentiality levels and
-- the PARTY/JUDICIAL/LEGAL categories. It does not supply the remaining
-- business codes.
--
-- The access matrix below follows the P2 v1.3 working matrix (D-O3 / BR11):
-- JUDGE/LAWYER all 4 levels; PLAINTIFF/DEFENDANT/APPELLANT/RESPONDENT up to
-- CONFIDENTIAL; WITNESS PUBLIC only. Sourced facts from Analysis v4 section 1.2
-- (JUDGE/LAWYER may see SEALED; WITNESS may not) are satisfied.
-- Any remaining policy choice is still subject to team approval.
-- =====================================================================

SET client_min_messages = warning;

BEGIN;

-- ---------------------------------------------------------------------
-- Court levels (rank_no drives BR1: an appeal target must have a
-- strictly greater rank than its source).
-- ---------------------------------------------------------------------
INSERT INTO court_level (rank_no, level_name) VALUES
    (1, 'First Instance'),
    (2, 'Appeal'),
    (3, 'Supreme / Cassation');

-- ---------------------------------------------------------------------
-- Confidentiality levels: fixed by Analysis v4 / Person 2 (rank 0..3).
-- ---------------------------------------------------------------------
INSERT INTO confidentiality_level (level_code, rank_no) VALUES
    ('PUBLIC',       0),
    ('RESTRICTED',   1),
    ('CONFIDENTIAL', 2),
    ('SEALED',       3);

-- ---------------------------------------------------------------------
-- Role types: codes and categories fixed by Person 3 §3.
-- ---------------------------------------------------------------------
INSERT INTO role_type (role_code, role_category) VALUES
    ('PLAINTIFF',  'PARTY'),
    ('DEFENDANT',  'PARTY'),
    ('APPELLANT',  'PARTY'),
    ('RESPONDENT', 'PARTY'),
    ('WITNESS',    'PARTY'),
    ('JUDGE',      'JUDICIAL'),
    ('LAWYER',     'LEGAL');

-- ---------------------------------------------------------------------
-- L1-L4 classification lookups.  Working values only; no source fixes
-- the complete code lists (audit D-17).
-- ---------------------------------------------------------------------
INSERT INTO case_type (type_code, type_name) VALUES
    ('CIVIL',          'Civil'),
    ('COMMERCIAL',     'Commercial'),
    ('CRIMINAL',       'Criminal'),
    ('ADMINISTRATIVE', 'Administrative'),
    ('FAMILY',         'Family');

INSERT INTO hearing_outcome (outcome_code, outcome_name) VALUES
    ('GRANTED',         'Granted'),
    ('PARTLY_GRANTED',  'Partly granted'),
    ('DISMISSED',       'Dismissed'),
    ('SETTLED',         'Settled'),
    ('RESERVED',        'Decision reserved');

INSERT INTO document_type (type_code, type_name) VALUES
    ('PLEADING',     'Pleading'),
    ('CONTRACT',     'Contract'),
    ('EVIDENCE',     'Evidence'),
    ('EXPERT_REPORT','Expert report'),
    ('CORRESPONDENCE','Correspondence'),
    ('JUDGMENT',     'Judgment');

INSERT INTO ruling_type (type_code, type_name) VALUES
    ('INTERIM',        'Interim ruling'),
    ('FINAL',          'Final ruling'),
    ('COSTS',          'Costs ruling'),
    ('DEFAULT',        'Default ruling'),
    ('APPEAL_DECISION','Appeal decision');

-- ---------------------------------------------------------------------
-- BR11 access matrix (P2 v1.3 D-O3 / BR11 working matrix; see handoff).
--
--   role          PUBLIC RESTRICTED CONFIDENTIAL SEALED
--   PLAINTIFF        Y       Y          Y          N
--   DEFENDANT        Y       Y          Y          N
--   APPELLANT        Y       Y          Y          N
--   RESPONDENT       Y       Y          Y          N
--   WITNESS          Y       N          N          N
--   JUDGE            Y       Y          Y          Y
--   LAWYER           Y       Y          Y          Y
-- ---------------------------------------------------------------------
INSERT INTO role_access (role_type_id, confidentiality_level_id)
SELECT rt.role_type_id, cl.confidentiality_level_id
FROM role_type rt
JOIN confidentiality_level cl
  ON (rt.role_code IN ('PLAINTIFF', 'DEFENDANT', 'APPELLANT', 'RESPONDENT')
      AND cl.level_code IN ('PUBLIC', 'RESTRICTED', 'CONFIDENTIAL'))
  OR (rt.role_code = 'WITNESS'
      AND cl.level_code = 'PUBLIC')
  OR (rt.role_code IN ('JUDGE', 'LAWYER')
      AND cl.level_code IN ('PUBLIC', 'RESTRICTED', 'CONFIDENTIAL', 'SEALED'));

-- ---------------------------------------------------------------------
-- Seed validation: fail loudly if a lookup family is incomplete.
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_levels     integer;
    v_roles      integer;
    v_party      integer;
    v_judicial   integer;
    v_legal      integer;
    v_access     integer;
    v_courts     integer;
    v_cases      integer;
    v_outcomes   integer;
    v_documents  integer;
    v_rulings    integer;
BEGIN
    SELECT count(*) INTO v_levels    FROM confidentiality_level;
    SELECT count(*) INTO v_roles     FROM role_type;
    SELECT count(*) INTO v_party     FROM role_type WHERE role_category = 'PARTY';
    SELECT count(*) INTO v_judicial  FROM role_type WHERE role_category = 'JUDICIAL';
    SELECT count(*) INTO v_legal     FROM role_type WHERE role_category = 'LEGAL';
    SELECT count(*) INTO v_access    FROM role_access;
    SELECT count(*) INTO v_courts    FROM court_level;
    SELECT count(*) INTO v_cases     FROM case_type;
    SELECT count(*) INTO v_outcomes  FROM hearing_outcome;
    SELECT count(*) INTO v_documents FROM document_type;
    SELECT count(*) INTO v_rulings   FROM ruling_type;

    IF v_levels <> 4 OR v_roles <> 7 OR v_party <> 5
       OR v_judicial <> 1 OR v_legal <> 1 OR v_access <> 21
       OR v_courts <> 3 OR v_cases < 1 OR v_outcomes < 1
       OR v_documents < 1 OR v_rulings < 1
    THEN
        RAISE EXCEPTION
            'Reference seed incomplete: levels=%, roles=% (party %, judicial %, legal %), access=%, court_levels=%, case_types=%, outcomes=%, document_types=%, ruling_types=%',
            v_levels, v_roles, v_party, v_judicial, v_legal, v_access,
            v_courts, v_cases, v_outcomes, v_documents, v_rulings;
    END IF;

    RAISE NOTICE 'Reference seed loaded: % levels, % roles, % role_access grants.',
        v_levels, v_roles, v_access;
END;
$$;

COMMIT;
