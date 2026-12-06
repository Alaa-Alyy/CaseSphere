-- =====================================================================
-- CaseSphere — Person 4 negative tests
-- File: 04_negative_tests.sql
--
-- Every test expects a specific SQLSTATE.  The attempted change is rolled
-- back by the PL/pgSQL exception block, so the positive dataset survives
-- and later tests still see the same baseline.
--
-- Run after 03_positive_tests.sql.
-- =====================================================================

SET client_min_messages = warning;
SET TIME ZONE 'UTC';

-- =====================================================================
-- BR1 — appeal target must be at a strictly higher court level
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_b integer; v_d integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT case_id INTO v_b FROM court_case WHERE case_number = 'P4-COM-102';
    SELECT case_id INTO v_d FROM court_case WHERE case_number = 'P4-APP-050';

    BEGIN
        INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
        VALUES (v_b, v_a, 'APPEAL', '2024-06-01');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR1', 'NEGATIVE',
        'Appeal between two first-instance cases is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
        VALUES (v_d, v_a, 'APPEAL', '2024-06-01');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR1', 'NEGATIVE',
        'Appeal from appeal court down to first instance is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- Maintenance path: moving the source case into the appeal court makes
-- its existing appeal target no longer strictly higher.
DO $$
DECLARE
    v_a integer; v_ch3 integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT chamber_id INTO v_ch3 FROM chamber WHERE chamber_name = 'Appeal Division';

    BEGIN
        UPDATE court_case SET chamber_id = v_ch3 WHERE case_id = v_a;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR1', 'NEGATIVE',
        'Moving an appeal source to the appeal level is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'UPDATE succeeded unexpectedly'));
END;
$$;

-- Maintenance path: raising a court level can invalidate an existing appeal.
DO $$
DECLARE
    v_c1 integer; v_lvl2 integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT court_id INTO v_c1 FROM court WHERE court_name = 'P4 First Instance Court';
    SELECT court_level_id INTO v_lvl2 FROM court_level WHERE rank_no = 2;

    BEGIN
        UPDATE court SET court_level_id = v_lvl2 WHERE court_id = v_c1;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR1', 'NEGATIVE',
        'Raising a court level cannot break an existing appeal', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'UPDATE succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR2 — a used panel must have exactly one presiding judge
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_p5 integer; v_p6 integer; v_p1 integer; v_j1 integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT panel_id INTO v_p5 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Civil Division' AND p.panel_no = 1;
    SELECT panel_id INTO v_p6 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Civil Division' AND p.panel_no = 2;
    SELECT panel_id INTO v_p1 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Commercial Division' AND p.panel_no = 1;
    SELECT party_id INTO v_j1 FROM judge WHERE judge_code = 'P4-JDG-1';

    BEGIN
        INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
        VALUES (v_a, v_p5, '2024-08-01 09:00+00', 'SCHEDULED', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR2', 'NEGATIVE',
        'Panel with no members cannot be used for a hearing', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
        VALUES (v_a, v_p6, '2024-08-02 09:00+00', 'SCHEDULED', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR2', 'NEGATIVE',
        'Panel with members but no presiding judge cannot be used', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        DELETE FROM panel_member WHERE panel_id = v_p1 AND judge_id = v_j1;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR2', 'NEGATIVE',
        'Removing the last presiding judge from a used panel is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'DELETE succeeded unexpectedly'));
END;
$$;

-- At-most-one presiding judge (partial unique index).
DO $$
DECLARE
    v_p1 integer; v_j3 integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT panel_id INTO v_p1 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Commercial Division' AND p.panel_no = 1;
    SELECT party_id INTO v_j3 FROM judge WHERE judge_code = 'P4-JDG-3';

    BEGIN
        INSERT INTO panel_member (panel_id, judge_id, is_presiding)
        VALUES (v_p1, v_j3, true);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23505');
    END;
    PERFORM p4test.record('BR2', 'NEGATIVE',
        'A second presiding judge on one panel is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR3 — outcome present iff the hearing was held
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_p1 integer; v_out integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT panel_id INTO v_p1 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Commercial Division' AND p.panel_no = 1;
    SELECT hearing_outcome_id INTO v_out FROM hearing_outcome WHERE outcome_code = 'GRANTED';

    BEGIN
        INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
        VALUES (v_a, v_p1, '2024-08-03 09:00+00', 'HELD', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR3', 'NEGATIVE',
        'HELD hearing without an outcome is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
        VALUES (v_a, v_p1, '2024-08-04 09:00+00', 'SCHEDULED', v_out);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR3', 'NEGATIVE',
        'Non-HELD hearing with an outcome is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR4 — JUDICIAL and LEGAL roles cannot be Case Participant roles
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_omar integer; v_judge_role integer; v_lawyer_role integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT party_id INTO v_omar FROM person WHERE national_id = 'P4-NID-001';
    SELECT role_type_id INTO v_judge_role FROM role_type WHERE role_code = 'JUDGE';
    SELECT role_type_id INTO v_lawyer_role FROM role_type WHERE role_code = 'LAWYER';

    BEGIN
        INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
        VALUES (v_a, v_omar, v_judge_role, '2024-01-10', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR4', 'NEGATIVE',
        'JUDICIAL role cannot be a Case Participant role', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
        VALUES (v_a, v_omar, v_lawyer_role, '2024-01-10', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR4', 'NEGATIVE',
        'LEGAL role cannot be a Case Participant role', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    -- A used role type cannot be recategorised away from PARTY.
    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        UPDATE role_type SET role_category = 'JUDICIAL' WHERE role_code = 'WITNESS';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR4', 'NEGATIVE',
        'A role type used by participants cannot become JUDICIAL', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'UPDATE succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR5 — document filer must belong to the same case
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_cp_other integer; v_doc_type integer; v_level integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT cp.participant_id INTO v_cp_other
    FROM case_participant cp JOIN court_case cc ON cc.case_id = cp.case_id
    WHERE cc.case_number = 'P4-COM-102';
    SELECT document_type_id INTO v_doc_type FROM document_type WHERE type_code = 'PLEADING';
    SELECT confidentiality_level_id INTO v_level FROM confidentiality_level WHERE level_code = 'PUBLIC';

    BEGIN
        INSERT INTO document
            (case_id, document_no, title, document_type_id,
             confidentiality_level_id, filed_by_participant_id)
        VALUES (v_a, 'DOC-BAD-FILER', 'Cross-case filing', v_doc_type,
                v_level, v_cp_other);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23503');
    END;
    PERFORM p4test.record('BR5', 'NEGATIVE',
        'Document filed by a participant of another case is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR6 — a case cannot link to itself
-- =====================================================================
DO $$
DECLARE
    v_a integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';

    BEGIN
        INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
        VALUES (v_a, v_a, 'RETRIAL', '2024-08-01');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR6', 'NEGATIVE',
        'A case linked to itself is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR7 — ruling panel must have held a hearing of the same case
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_p4 integer; v_ruling_type integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT panel_id INTO v_p4 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Commercial Division' AND p.panel_no = 3;
    SELECT ruling_type_id INTO v_ruling_type FROM ruling_type WHERE type_code = 'FINAL';

    BEGIN
        INSERT INTO ruling (case_id, panel_id, ruling_type_id, summary, document_id)
        VALUES (v_a, v_p4, v_ruling_type, 'Ruling without a hearing', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR7', 'NEGATIVE',
        'Panel that never heard the case cannot issue a ruling', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- BR7 maintenance: deleting the last supporting hearing is rejected.
DO $$
DECLARE
    v_h1 integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT h.hearing_id INTO v_h1
    FROM hearing h JOIN court_case cc ON cc.case_id = h.case_id
    WHERE cc.case_number = 'P4-COM-101'
      AND h.scheduled_at = '2024-03-10 09:00+00';

    BEGIN
        DELETE FROM hearing WHERE hearing_id = v_h1;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR7', 'NEGATIVE',
        'Deleting the last hearing that supports a ruling is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'DELETE succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR8 — participant dates within the life of the case
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_c integer; v_omar integer; v_karim integer;
    v_role integer; v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT case_id INTO v_c FROM court_case WHERE case_number = 'P4-COM-103';
    SELECT party_id INTO v_omar FROM person WHERE national_id = 'P4-NID-001';
    SELECT party_id INTO v_karim FROM person WHERE national_id = 'P4-NID-004';
    SELECT role_type_id INTO v_role FROM role_type WHERE role_code = 'PLAINTIFF';

    BEGIN
        INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
        VALUES (v_a, v_omar, v_role, '2024-01-01', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR8', 'NEGATIVE',
        'Participant starting before the filing date is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
        VALUES (v_c, v_karim, v_role, '2024-03-02', '2024-06-02');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR8', 'NEGATIVE',
        'Participant ending after the closed date is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    -- Maintenance: moving the filing date later cannot strand participants.
    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        UPDATE court_case SET filing_date = '2024-02-01' WHERE case_id = v_a;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR8', 'NEGATIVE',
        'Changing the filing date cannot leave a participant before it', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'UPDATE succeeded unexpectedly'));

    -- Maintenance: closing earlier cannot strand a participant after it.
    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        UPDATE court_case SET closed_date = '2024-05-01' WHERE case_id = v_c;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR8', 'NEGATIVE',
        'Changing the closed date cannot leave a participant after it', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'UPDATE succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR9 — a judge cannot be a participant in a case they judge
-- =====================================================================
DO $$
DECLARE
    v_a integer; v_e integer; v_j1 integer; v_p1 integer; v_p3 integer;
    v_role integer; v_cp integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT case_id INTO v_e FROM court_case WHERE case_number = 'P4-CIV-077';
    SELECT party_id INTO v_j1 FROM judge WHERE judge_code = 'P4-JDG-1';
    SELECT panel_id INTO v_p1 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Commercial Division' AND p.panel_no = 1;
    SELECT panel_id INTO v_p3 FROM panel p JOIN chamber c ON c.chamber_id = p.chamber_id
        WHERE c.chamber_name = 'Commercial Division' AND p.panel_no = 2;
    SELECT role_type_id INTO v_role FROM role_type WHERE role_code = 'PLAINTIFF';

    -- (1) judge as participant in a case the judge's panel has heard
    BEGIN
        INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
        VALUES (v_a, v_j1, v_role, '2024-01-10', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR9', 'NEGATIVE',
        'Judge cannot be added as a participant in a case heard by the judge', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    -- (2) adding a judge to a panel that already heard a case the judge is in
    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO panel_member (panel_id, judge_id, is_presiding)
        VALUES (v_p3, v_j1, false);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR9', 'NEGATIVE',
        'Judge cannot join a panel that heard a case the judge participates in', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    -- (3) using a panel with a conflicted member for a hearing
    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
        VALUES (v_e, v_p1, '2023-09-01 09:00+00', 'SCHEDULED', NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR9', 'NEGATIVE',
        'Panel with a member who is a participant in the case cannot hear it', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    -- (4) changing an existing participant into a conflicted judge
    v_state := NULL; v_msg := NULL; v_ok := false;
    SELECT cp.participant_id INTO v_cp
    FROM case_participant cp
    WHERE cp.case_id = v_a
      AND cp.party_id = (SELECT party_id FROM person WHERE national_id = 'P4-NID-001')
      AND cp.role_type_id = (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF')
    LIMIT 1;
    BEGIN
        UPDATE case_participant SET party_id = v_j1 WHERE participant_id = v_cp;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR9', 'NEGATIVE',
        'Updating a participant into a conflicted judge is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'UPDATE succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- BR10 — no MERGE/SPLIT cycle
-- =====================================================================
DO $$
DECLARE
    v_c integer; v_g integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT case_id INTO v_c FROM court_case WHERE case_number = 'P4-COM-103';
    SELECT case_id INTO v_g FROM court_case WHERE case_number = 'P4-COM-104';

    BEGIN
        INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
        VALUES (v_g, v_c, 'SPLIT', '2024-08-01');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('BR10', 'NEGATIVE',
        'A MERGE/SPLIT link that closes a cycle is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- R9 — party totality and disjointness
-- =====================================================================
DO $$
DECLARE
    v_p integer; v_person integer;
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_p;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_p, 'P4-NID-R9-1', 'R9 Person');

    BEGIN
        INSERT INTO organization (party_id, registration_no, org_name)
        VALUES (v_p, 'P4-REG-R9-1', 'R9 Organization');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('R9', 'NEGATIVE',
        'A party cannot be both a person and an organization', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO organization (party_id, registration_no, org_name)
        VALUES (v_p, 'P4-REG-R9-2', 'Wrong kind organization');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('R9', 'NEGATIVE',
        'Organization subtype on a kind-P party is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- Deferred totality: a bare party insert fails at commit-equivalent time.
DO $$
DECLARE
    v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SET CONSTRAINTS ALL IMMEDIATE;
    BEGIN
        INSERT INTO party (party_kind) VALUES ('O');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM p4test.record('R9', 'NEGATIVE',
        'A bare party with no subtype is rejected by the deferred totality trigger', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

-- Deleting the only subtype leaves a bare party and must fail.
DO $$
DECLARE
    v_p integer; v_state text; v_msg text; v_ok boolean := false;
BEGIN
    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_p;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_p, 'P4-NID-R9-3', 'Delete Me');

    SET CONSTRAINTS ALL IMMEDIATE;
    BEGIN
        DELETE FROM person WHERE party_id = v_p;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM p4test.record('R9', 'NEGATIVE',
        'Deleting the only subtype of a party is rejected', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'DELETE succeeded unexpectedly'));
END;
$$;

-- =====================================================================
-- Ordinary constraints: NOT NULL, UNIQUE, FK, CHECK
-- =====================================================================
DO $$
DECLARE
    v_level integer; v_state text; v_msg text; v_ok boolean := false;
BEGIN
    SELECT court_level_id INTO v_level FROM court_level WHERE rank_no = 1;

    BEGIN
        INSERT INTO court (court_level_id, court_name) VALUES (v_level, NULL);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23502');
    END;
    PERFORM p4test.record('CONSTRAINT', 'NEGATIVE',
        'NOT NULL on court.court_name', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO court (court_level_id, court_name)
        VALUES (v_level, 'P4 First Instance Court');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23505');
    END;
    PERFORM p4test.record('CONSTRAINT', 'NEGATIVE',
        'UNIQUE on court.court_name', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO chamber (court_id, chamber_name, specialization)
        VALUES (999999, 'Missing Court Division', 'None');
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23503');
    END;
    PERFORM p4test.record('CONSTRAINT', 'NEGATIVE',
        'FK from chamber to a missing court', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO confidentiality_level (level_code, rank_no) VALUES ('IMPOSSIBLE', 4);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('CONSTRAINT', 'NEGATIVE',
        'CHECK on confidentiality rank range', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));

    v_state := NULL; v_msg := NULL; v_ok := false;
    BEGIN
        INSERT INTO ruling_action (target_ruling_id, by_ruling_id, action_type, action_date)
        SELECT r.ruling_id, r.ruling_id, 'OVERTURNS', '2024-08-01'
        FROM ruling r LIMIT 1;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        v_ok := (v_state = '23514');
    END;
    PERFORM p4test.record('CONSTRAINT', 'NEGATIVE',
        'A ruling cannot amend or overturn itself', v_ok,
        COALESCE(v_state || ': ' || v_msg, 'INSERT succeeded unexpectedly'));
END;
$$;

\echo 'Negative tests complete.'
