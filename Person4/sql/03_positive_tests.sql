-- =====================================================================
-- CaseSphere — Person 4 positive tests
-- File: 03_positive_tests.sql
--
-- Builds one coherent dataset that satisfies BR1-BR11 (under the stated
-- working interpretations) and records positive evidence.  A failure here
-- aborts the script; the dataset is then reused by 04 and 05.
-- =====================================================================

SET client_min_messages = warning;
SET TIME ZONE 'UTC';

DO $$
DECLARE
    -- court levels
    v_lvl1 integer;
    v_lvl2 integer;
    v_lvl3 integer;
    -- confidentiality
    v_public      integer;
    v_restricted  integer;
    v_confidential integer;
    v_sealed      integer;
    -- role types
    v_plaintiff   integer;
    v_defendant   integer;
    v_appellant   integer;
    v_respondent  integer;
    v_witness     integer;
    -- lookups
    v_case_commercial integer;
    v_case_civil      integer;
    v_case_criminal   integer;
    v_doc_contract    integer;
    v_doc_pleading    integer;
    v_ruling_final    integer;
    v_ruling_appeal   integer;
    v_ruling_costs    integer;
    v_out_granted     integer;
    v_out_dismissed   integer;
    v_out_reserved    integer;
    -- courts / chambers
    v_c1 integer;
    v_c2 integer;
    v_c3 integer;
    v_ch1 integer;
    v_ch2 integer;
    v_ch3 integer;
    v_ch4 integer;
    -- panels
    v_p1 integer;
    v_p2 integer;
    v_p3 integer;
    v_p4 integer;
    v_p5 integer;
    v_p6 integer;
    -- parties
    v_omar  integer;
    v_sara  integer;
    v_nadia integer;
    v_karim integer;
    v_j1 integer;
    v_j2 integer;
    v_j3 integer;
    v_j4 integer;
    v_nile  integer;
    v_firm  integer;
    -- cases
    v_a integer;
    v_b integer;
    v_c integer;
    v_d integer;
    v_e integer;
    v_f integer;
    v_g integer;
    -- participants
    v_cp_omar_a   integer;
    v_cp_omar_w   integer;
    v_cp_nile_a   integer;
    v_cp_nile_b   integer;
    v_cp_karim_c  integer;
    v_cp_nile_d   integer;
    v_cp_omar_d   integer;
    v_cp_hani_e   integer;
    v_cp_nadia_e  integer;
    v_cp_nile_f   integer;
    -- hearings
    v_h1 integer;
    v_h2 integer;
    v_h3 integer;
    v_h5 integer;
    -- documents / rulings
    v_d1 integer;
    v_d2 integer;
    v_r1 integer;
    v_r2 integer;
    v_r3 integer;
    -- counts
    v_count integer;
BEGIN
    -- -----------------------------------------------------------------
    -- Reference lookups (seeded by 02_seed_reference.sql)
    -- -----------------------------------------------------------------
    SELECT court_level_id INTO v_lvl1 FROM court_level WHERE rank_no = 1;
    SELECT court_level_id INTO v_lvl2 FROM court_level WHERE rank_no = 2;
    SELECT court_level_id INTO v_lvl3 FROM court_level WHERE rank_no = 3;

    SELECT confidentiality_level_id INTO v_public       FROM confidentiality_level WHERE level_code = 'PUBLIC';
    SELECT confidentiality_level_id INTO v_restricted   FROM confidentiality_level WHERE level_code = 'RESTRICTED';
    SELECT confidentiality_level_id INTO v_confidential FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL';
    SELECT confidentiality_level_id INTO v_sealed       FROM confidentiality_level WHERE level_code = 'SEALED';

    SELECT role_type_id INTO v_plaintiff  FROM role_type WHERE role_code = 'PLAINTIFF';
    SELECT role_type_id INTO v_defendant  FROM role_type WHERE role_code = 'DEFENDANT';
    SELECT role_type_id INTO v_appellant  FROM role_type WHERE role_code = 'APPELLANT';
    SELECT role_type_id INTO v_respondent FROM role_type WHERE role_code = 'RESPONDENT';
    SELECT role_type_id INTO v_witness    FROM role_type WHERE role_code = 'WITNESS';

    SELECT case_type_id INTO v_case_commercial FROM case_type WHERE type_code = 'COMMERCIAL';
    SELECT case_type_id INTO v_case_civil      FROM case_type WHERE type_code = 'CIVIL';
    SELECT case_type_id INTO v_case_criminal   FROM case_type WHERE type_code = 'CRIMINAL';

    SELECT document_type_id INTO v_doc_contract FROM document_type WHERE type_code = 'CONTRACT';
    SELECT document_type_id INTO v_doc_pleading FROM document_type WHERE type_code = 'PLEADING';

    SELECT ruling_type_id INTO v_ruling_final  FROM ruling_type WHERE type_code = 'FINAL';
    SELECT ruling_type_id INTO v_ruling_appeal FROM ruling_type WHERE type_code = 'APPEAL_DECISION';
    SELECT ruling_type_id INTO v_ruling_costs  FROM ruling_type WHERE type_code = 'COSTS';

    SELECT hearing_outcome_id INTO v_out_granted   FROM hearing_outcome WHERE outcome_code = 'GRANTED';
    SELECT hearing_outcome_id INTO v_out_dismissed FROM hearing_outcome WHERE outcome_code = 'DISMISSED';
    SELECT hearing_outcome_id INTO v_out_reserved  FROM hearing_outcome WHERE outcome_code = 'RESERVED';

    -- -----------------------------------------------------------------
    -- Courts and chambers (R1, R2)
    -- -----------------------------------------------------------------
    INSERT INTO court (court_level_id, court_name)
    VALUES (v_lvl1, 'P4 First Instance Court') RETURNING court_id INTO v_c1;
    INSERT INTO court (court_level_id, court_name)
    VALUES (v_lvl2, 'P4 Appeal Court') RETURNING court_id INTO v_c2;
    INSERT INTO court (court_level_id, court_name)
    VALUES (v_lvl3, 'P4 Supreme Court') RETURNING court_id INTO v_c3;

    INSERT INTO chamber (court_id, chamber_name, specialization)
    VALUES (v_c1, 'Commercial Division', 'Commercial') RETURNING chamber_id INTO v_ch1;
    INSERT INTO chamber (court_id, chamber_name, specialization)
    VALUES (v_c1, 'Civil Division', 'Civil') RETURNING chamber_id INTO v_ch2;
    INSERT INTO chamber (court_id, chamber_name, specialization)
    VALUES (v_c2, 'Appeal Division', 'Appeals') RETURNING chamber_id INTO v_ch3;
    INSERT INTO chamber (court_id, chamber_name, specialization)
    VALUES (v_c3, 'Supreme Division', 'Cassation') RETURNING chamber_id INTO v_ch4;

    -- -----------------------------------------------------------------
    -- Parties, persons, judges, lawyers, organizations (R9-R12)
    -- -----------------------------------------------------------------
    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_omar;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_omar, 'P4-NID-001', 'Omar Fathy');

    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_sara;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_sara, 'P4-NID-002', 'Sara Nabil');

    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_nadia;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_nadia, 'P4-NID-003', 'Nadia Samir');

    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_karim;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_karim, 'P4-NID-004', 'Karim Adel');

    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_j1;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_j1, 'P4-NID-J1', 'Hani Youssef');
    INSERT INTO judge (party_id, judge_code, appointed_on)
    VALUES (v_j1, 'P4-JDG-1', '2010-01-01');

    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_j2;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_j2, 'P4-NID-J2', 'Mona Kamal');
    INSERT INTO judge (party_id, judge_code, appointed_on)
    VALUES (v_j2, 'P4-JDG-2', '2012-01-01');

    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_j3;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_j3, 'P4-NID-J3', 'Adel Mostafa');
    INSERT INTO judge (party_id, judge_code, appointed_on)
    VALUES (v_j3, 'P4-JDG-3', '2014-01-01');

    INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id INTO v_j4;
    INSERT INTO person (party_id, national_id, full_name)
    VALUES (v_j4, 'P4-NID-J4', 'Rania Fouad');
    INSERT INTO judge (party_id, judge_code, appointed_on)
    VALUES (v_j4, 'P4-JDG-4', '2016-01-01');

    INSERT INTO party (party_kind) VALUES ('O') RETURNING party_id INTO v_firm;
    INSERT INTO organization (party_id, registration_no, org_name)
    VALUES (v_firm, 'P4-REG-002', 'Nile Legal Firm');

    INSERT INTO party (party_kind) VALUES ('O') RETURNING party_id INTO v_nile;
    INSERT INTO organization (party_id, registration_no, org_name)
    VALUES (v_nile, 'P4-REG-001', 'Nile Trading Co.');

    INSERT INTO lawyer (party_id, bar_no, firm_party_id)
    VALUES (v_sara, 'P4-BAR-001', v_firm);

    PERFORM p4test.record('R9', 'POSITIVE',
        'Every party was inserted with exactly one subtype (total and disjoint)',
        true, '10 parties: 8 persons, 2 organizations');

    -- -----------------------------------------------------------------
    -- Panels and members (R3-R5, BR2)
    -- -----------------------------------------------------------------
    INSERT INTO panel (chamber_id, panel_no, formed_on)
    VALUES (v_ch1, 1, '2024-01-01') RETURNING panel_id INTO v_p1;
    INSERT INTO panel (chamber_id, panel_no, formed_on)
    VALUES (v_ch3, 1, '2024-01-01') RETURNING panel_id INTO v_p2;
    INSERT INTO panel (chamber_id, panel_no, formed_on)
    VALUES (v_ch1, 2, '2024-01-01') RETURNING panel_id INTO v_p3;
    INSERT INTO panel (chamber_id, panel_no, formed_on)
    VALUES (v_ch1, 3, '2024-01-01') RETURNING panel_id INTO v_p4;
    INSERT INTO panel (chamber_id, panel_no, formed_on)
    VALUES (v_ch2, 1, '2024-01-01') RETURNING panel_id INTO v_p5;
    INSERT INTO panel (chamber_id, panel_no, formed_on)
    VALUES (v_ch2, 2, '2024-01-01') RETURNING panel_id INTO v_p6;

    INSERT INTO panel_member (panel_id, judge_id, is_presiding)
    VALUES (v_p1, v_j1, true), (v_p1, v_j2, false);
    INSERT INTO panel_member (panel_id, judge_id, is_presiding)
    VALUES (v_p2, v_j3, true), (v_p2, v_j4, false);
    INSERT INTO panel_member (panel_id, judge_id, is_presiding)
    VALUES (v_p3, v_j2, true);
    INSERT INTO panel_member (panel_id, judge_id, is_presiding)
    VALUES (v_p4, v_j4, true);
    INSERT INTO panel_member (panel_id, judge_id, is_presiding)
    VALUES (v_p6, v_j2, false);

    PERFORM p4test.record('BR2', 'POSITIVE',
        'Used panels have exactly one presiding judge (P1, P2, P3)',
        true, 'Partial unique index plus readiness trigger');

    -- -----------------------------------------------------------------
    -- Cases (R6, R30, L1)
    -- -----------------------------------------------------------------
    INSERT INTO court_case
        (case_number, chamber_id, case_type_id, confidentiality_level_id,
         title, filing_date, closed_date)
    VALUES ('P4-COM-101', v_ch1, v_case_commercial, v_confidential,
            'Omar Fathy v Nile Trading Co.', '2024-01-10', NULL)
    RETURNING case_id INTO v_a;

    INSERT INTO court_case
        (case_number, chamber_id, case_type_id, confidentiality_level_id,
         title, filing_date, closed_date)
    VALUES ('P4-COM-102', v_ch1, v_case_commercial, v_restricted,
            'Second claim against Nile Trading Co.', '2024-02-01', NULL)
    RETURNING case_id INTO v_b;

    INSERT INTO court_case
        (case_number, chamber_id, case_type_id, confidentiality_level_id,
         title, filing_date, closed_date)
    VALUES ('P4-COM-103', v_ch1, v_case_commercial, v_public,
            'Closed commercial matter', '2024-03-01', '2024-06-01')
    RETURNING case_id INTO v_c;

    INSERT INTO court_case
        (case_number, chamber_id, case_type_id, confidentiality_level_id,
         title, filing_date, closed_date)
    VALUES ('P4-APP-050', v_ch3, v_case_commercial, v_confidential,
            'Nile Trading Co. appeal', '2024-05-01', NULL)
    RETURNING case_id INTO v_d;

    INSERT INTO court_case
        (case_number, chamber_id, case_type_id, confidentiality_level_id,
         title, filing_date, closed_date)
    VALUES ('P4-CIV-077', v_ch2, v_case_civil, v_public,
            'Unrelated tenancy case', '2023-01-01', NULL)
    RETURNING case_id INTO v_e;

    INSERT INTO court_case
        (case_number, chamber_id, case_type_id, confidentiality_level_id,
         title, filing_date, closed_date)
    VALUES ('P4-SUP-001', v_ch4, v_case_criminal, v_sealed,
            'Sealed supreme matter', '2024-07-01', NULL)
    RETURNING case_id INTO v_f;

    INSERT INTO court_case
        (case_number, chamber_id, case_type_id, confidentiality_level_id,
         title, filing_date, closed_date)
    VALUES ('P4-COM-104', v_ch1, v_case_commercial, v_public,
            'Split-off commercial matter', '2024-03-05', NULL)
    RETURNING case_id INTO v_g;

    -- -----------------------------------------------------------------
    -- Case participants (R13-R15, BR4, BR8)
    -- -----------------------------------------------------------------
    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_a, v_omar, v_plaintiff, '2024-01-10', NULL)
    RETURNING participant_id INTO v_cp_omar_a;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_a, v_omar, v_witness, '2024-02-01', NULL)
    RETURNING participant_id INTO v_cp_omar_w;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_a, v_nile, v_defendant, '2024-01-10', NULL)
    RETURNING participant_id INTO v_cp_nile_a;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_b, v_nile, v_plaintiff, '2024-02-01', NULL)
    RETURNING participant_id INTO v_cp_nile_b;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_c, v_karim, v_plaintiff, '2024-03-01', '2024-06-01')
    RETURNING participant_id INTO v_cp_karim_c;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_d, v_nile, v_appellant, '2024-05-01', NULL)
    RETURNING participant_id INTO v_cp_nile_d;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_d, v_omar, v_respondent, '2024-05-01', NULL)
    RETURNING participant_id INTO v_cp_omar_d;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_e, v_j1, v_plaintiff, '2023-01-01', NULL)
    RETURNING participant_id INTO v_cp_hani_e;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_e, v_nadia, v_witness, '2023-01-02', NULL)
    RETURNING participant_id INTO v_cp_nadia_e;

    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date, end_date)
    VALUES (v_f, v_nile, v_defendant, '2024-07-01', NULL)
    RETURNING participant_id INTO v_cp_nile_f;

    PERFORM p4test.record('BR4', 'POSITIVE',
        'Party roles inserted as Case Participant roles',
        true, 'PLAINTIFF, DEFENDANT, APPELLANT, RESPONDENT and WITNESS are all PARTY category');
    PERFORM p4test.record('BR8', 'POSITIVE',
        'Participant dates inside the life of the case',
        true, 'Case P4-COM-103 participant ends on the closed date');
    PERFORM p4test.record('BR9', 'POSITIVE',
        'A judge may be a participant in an unrelated case',
        true, 'Judge Hani is PLAINTIFF in P4-CIV-077, a case his panels never heard');

    -- -----------------------------------------------------------------
    -- Representation (R16, R17)
    -- -----------------------------------------------------------------
    INSERT INTO representation (participant_id, lawyer_id, start_date, end_date)
    VALUES (v_cp_nile_a, v_sara, '2024-01-10', NULL);

    -- -----------------------------------------------------------------
    -- Hearings (R18, R19, BR2, BR3, BR9)
    -- -----------------------------------------------------------------
    INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
    VALUES (v_a, v_p1, '2024-03-10 09:00+00', 'HELD', v_out_granted)
    RETURNING hearing_id INTO v_h1;

    INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
    VALUES (v_d, v_p2, '2024-06-10 09:00+00', 'HELD', v_out_dismissed)
    RETURNING hearing_id INTO v_h2;

    INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
    VALUES (v_e, v_p3, '2023-02-01 09:00+00', 'HELD', v_out_reserved)
    RETURNING hearing_id INTO v_h3;

    INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id)
    VALUES (v_c, v_p1, '2024-04-01 09:00+00', 'SCHEDULED', NULL)
    RETURNING hearing_id INTO v_h5;

    PERFORM p4test.record('BR3', 'POSITIVE',
        'HELD hearings have an outcome and SCHEDULED hearings have none',
        true, 'CHECK ((status = HELD) = (outcome IS NOT NULL))');

    -- -----------------------------------------------------------------
    -- Postponements (R20)
    -- -----------------------------------------------------------------
    INSERT INTO hearing_postponement
        (hearing_id, postponement_no, postponed_from, new_date, reason, decision_date)
    VALUES
        (v_h5, 1, '2024-04-01 09:00+00', '2024-04-10 09:00+00',
         'Missing documents', '2024-03-25'),
        (v_h5, 2, '2024-04-10 09:00+00', '2024-04-20 09:00+00',
         'Change of lawyer', '2024-04-05'),
        (v_h5, 3, '2024-04-20 09:00+00', '2024-05-05 09:00+00',
         'Court holiday', '2024-04-15');

    -- -----------------------------------------------------------------
    -- Documents and versions (R21-R24, BR5)
    -- -----------------------------------------------------------------
    INSERT INTO document
        (case_id, document_no, title, document_type_id,
         confidentiality_level_id, filed_by_participant_id)
    VALUES (v_a, 'DOC-1', 'Supply contract', v_doc_contract,
            v_sealed, v_cp_omar_a)
    RETURNING document_id INTO v_d1;

    INSERT INTO document
        (case_id, document_no, title, document_type_id,
         confidentiality_level_id, filed_by_participant_id)
    VALUES (v_a, 'DOC-2', 'Statement of claim', v_doc_pleading,
            v_public, v_cp_nile_a)
    RETURNING document_id INTO v_d2;

    INSERT INTO document_version (document_id, version_no, created_by_person_id)
    VALUES (v_d1, 1, v_omar), (v_d1, 2, v_sara);

    PERFORM p4test.record('BR5', 'POSITIVE',
        'Document filer belongs to the same case',
        true, 'Composite FK (filed_by_participant_id, case_id)');

    -- -----------------------------------------------------------------
    -- Rulings and ruling actions (R25-R29, BR7)
    -- -----------------------------------------------------------------
    INSERT INTO ruling (case_id, panel_id, ruling_type_id, summary, document_id)
    VALUES (v_a, v_p1, v_ruling_final,
            'Ruling in favour of the plaintiff', v_d1)
    RETURNING ruling_id INTO v_r1;

    INSERT INTO ruling (case_id, panel_id, ruling_type_id, summary, document_id)
    VALUES (v_d, v_p2, v_ruling_appeal,
            'Appeal allowed', NULL)
    RETURNING ruling_id INTO v_r2;

    INSERT INTO ruling (case_id, panel_id, ruling_type_id, summary, document_id)
    VALUES (v_d, v_p2, v_ruling_costs,
            'Costs order corrected', NULL)
    RETURNING ruling_id INTO v_r3;

    INSERT INTO ruling_action (target_ruling_id, by_ruling_id, action_type, action_date)
    VALUES (v_r1, v_r2, 'OVERTURNS', '2024-06-20'),
           (v_r2, v_r3, 'AMENDS', '2024-06-25');

    PERFORM p4test.record('BR7', 'POSITIVE',
        'Ruling panel held a hearing of the same case',
        true, 'P1 heard P4-COM-101 before issuing R1; P2 heard P4-APP-050 before R2/R3');

    -- -----------------------------------------------------------------
    -- Case links (R7, R8, BR1, BR6, BR10)
    -- -----------------------------------------------------------------
    INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
    VALUES (v_b, v_a, 'MERGE', '2024-02-15');

    INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
    VALUES (v_a, v_d, 'APPEAL', '2024-05-01');

    INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
    VALUES (v_c, v_g, 'SPLIT', '2024-03-10');

    INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date)
    VALUES (v_e, v_a, 'RETRIAL', '2024-04-01');

    PERFORM p4test.record('BR1', 'POSITIVE',
        'Appeal source rank 1, target rank 2', true, 'P4-COM-101 -> P4-APP-050');
    PERFORM p4test.record('BR6', 'POSITIVE',
        'Case links connect two different cases', true, 'All four links have source <> target');
    PERFORM p4test.record('BR10', 'POSITIVE',
        'Acyclic MERGE/SPLIT graph accepted', true, 'MERGE B->A and SPLIT C->G create no cycle');

    -- -----------------------------------------------------------------
    -- Dataset size assertions
    -- -----------------------------------------------------------------
    SELECT count(*) INTO v_count FROM court;       IF v_count <> 3 THEN RAISE EXCEPTION 'court count % (expected 3)', v_count; END IF;
    SELECT count(*) INTO v_count FROM chamber;     IF v_count <> 4 THEN RAISE EXCEPTION 'chamber count % (expected 4)', v_count; END IF;
    SELECT count(*) INTO v_count FROM panel;       IF v_count <> 6 THEN RAISE EXCEPTION 'panel count % (expected 6)', v_count; END IF;
    SELECT count(*) INTO v_count FROM party;       IF v_count <> 10 THEN RAISE EXCEPTION 'party count % (expected 10)', v_count; END IF;
    SELECT count(*) INTO v_count FROM person;      IF v_count <> 8 THEN RAISE EXCEPTION 'person count % (expected 8)', v_count; END IF;
    SELECT count(*) INTO v_count FROM organization;IF v_count <> 2 THEN RAISE EXCEPTION 'organization count % (expected 2)', v_count; END IF;
    SELECT count(*) INTO v_count FROM court_case;  IF v_count <> 7 THEN RAISE EXCEPTION 'case count % (expected 7)', v_count; END IF;
    SELECT count(*) INTO v_count FROM case_participant; IF v_count <> 10 THEN RAISE EXCEPTION 'participant count % (expected 10)', v_count; END IF;
    SELECT count(*) INTO v_count FROM hearing;     IF v_count <> 4 THEN RAISE EXCEPTION 'hearing count % (expected 4)', v_count; END IF;
    SELECT count(*) INTO v_count FROM hearing_postponement; IF v_count <> 3 THEN RAISE EXCEPTION 'postponement count % (expected 3)', v_count; END IF;
    SELECT count(*) INTO v_count FROM document;    IF v_count <> 2 THEN RAISE EXCEPTION 'document count % (expected 2)', v_count; END IF;
    SELECT count(*) INTO v_count FROM document_version; IF v_count <> 2 THEN RAISE EXCEPTION 'document_version count % (expected 2)', v_count; END IF;
    SELECT count(*) INTO v_count FROM ruling;      IF v_count <> 3 THEN RAISE EXCEPTION 'ruling count % (expected 3)', v_count; END IF;
    SELECT count(*) INTO v_count FROM ruling_action; IF v_count <> 2 THEN RAISE EXCEPTION 'ruling_action count % (expected 2)', v_count; END IF;
    SELECT count(*) INTO v_count FROM case_link;   IF v_count <> 4 THEN RAISE EXCEPTION 'case_link count % (expected 4)', v_count; END IF;

    PERFORM p4test.record('DATASET', 'POSITIVE',
        'Coherent positive dataset built',
        true,
        '3 courts, 4 chambers, 6 panels, 10 parties, 7 cases, 10 participants, 4 hearings, 3 postponements, 2 documents, 3 rulings, 4 links');
END;
$$;

\echo 'Positive dataset and positive business-rule evidence recorded.'
