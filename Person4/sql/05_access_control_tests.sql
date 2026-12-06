-- =====================================================================
-- CaseSphere — BR11 access-control tests
-- File: 05_access_control_tests.sql
--
-- Run after 03_positive_tests.sql.  Each scenario switches the session
-- authorization to a simulated per-person login, then SET ROLE
-- casesphere_app so that row-level security is active.  The person identity
-- comes from session_user; only the active role is selected via
-- casesphere.role_type_id.  All result recording happens as the owner again.
-- =====================================================================

SET client_min_messages = warning;
SET TIME ZONE 'UTC';

-- ---------------------------------------------------------------------
-- Provision the test logins.  Production provisioning is a DBA/owner task;
-- casesphere_app cannot execute this function.
-- Roles are created/altered as LOGIN (required by bind_person_login hardening)
-- with no password; SET SESSION AUTHORIZATION is used by the harness as owner,
-- and all six test roles are reset to NOLOGIN PASSWORD NULL at the end.
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_data_dir text;
    v_token_stat record;
    v_token_val text;
BEGIN
    -- V6.5 ephemeral-cluster guard:
    -- Requires ephemeral PGDATA path + 0600 64-hex-char p4_ephemeral.token created by run_p4_tests.sh.
    -- Threat model: blocks accidental/direct execution on normal clusters; does not defend against OS root/superuser who controls PGDATA.
    v_data_dir := current_setting('data_directory');
    SELECT * INTO v_token_stat FROM pg_stat_file('p4_ephemeral.token', true);
    IF v_data_dir NOT LIKE '/tmp/p4_ephemeral_pg.%/data' OR v_token_stat.size IS NULL OR v_token_stat.isdir THEN
        RAISE EXCEPTION 'V6.5 security guard: 05_access_control_tests.sql requires an isolated ephemeral cluster (data_directory=%).', v_data_dir;
    END IF;
    v_token_val := btrim(pg_read_file('p4_ephemeral.token', 0, 128), E' \n\r\t');
    IF v_token_val !~ '^[0-9a-f]{64}$' THEN
        RAISE EXCEPTION 'V6.5 security guard: invalid p4_ephemeral.token in PGDATA.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p4_login_omar') THEN CREATE ROLE p4_login_omar LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p4_login_sara') THEN CREATE ROLE p4_login_sara LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p4_login_karim') THEN CREATE ROLE p4_login_karim LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p4_login_judge') THEN CREATE ROLE p4_login_judge LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p4_login_nadia') THEN CREATE ROLE p4_login_nadia LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p4_login_unmapped') THEN CREATE ROLE p4_login_unmapped LOGIN; END IF;
    -- Ensure required properties for bind_person_login (idempotent across runs).
    ALTER ROLE p4_login_omar LOGIN NOBYPASSRLS NOCREATEROLE NOSUPERUSER;
    ALTER ROLE p4_login_sara LOGIN NOBYPASSRLS NOCREATEROLE NOSUPERUSER;
    ALTER ROLE p4_login_karim LOGIN NOBYPASSRLS NOCREATEROLE NOSUPERUSER;
    ALTER ROLE p4_login_judge LOGIN NOBYPASSRLS NOCREATEROLE NOSUPERUSER;
    ALTER ROLE p4_login_nadia LOGIN NOBYPASSRLS NOCREATEROLE NOSUPERUSER;
    ALTER ROLE p4_login_unmapped LOGIN NOBYPASSRLS NOCREATEROLE NOSUPERUSER;

    PERFORM security.bind_person_login(v.login_role::name, p.party_id)
    FROM (VALUES
        ('p4_login_omar',  'P4-NID-001'),
        ('p4_login_sara',  'P4-NID-002'),
        ('p4_login_karim', 'P4-NID-004'),
        ('p4_login_judge', 'P4-NID-J1'),
        ('p4_login_nadia', 'P4-NID-003')
    ) AS v(login_role, national_id)
    JOIN person p ON p.national_id = v.national_id;
END;
$$;

-- =====================================================================
-- RLS and authorized views
-- =====================================================================
DO $$
DECLARE
    v_case_a integer; v_case_d integer; v_case_e integer; v_case_f integer;
    v_d1 integer; v_d2 integer;
    v_omar integer; v_sara integer; v_karim integer; v_j1 integer;
    v_plaintiff integer; v_witness integer; v_appellant integer;
    v_judge integer; v_lawyer integer;
    v_count integer;
    v_owner_count integer;
BEGIN
    SELECT case_id INTO v_case_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT case_id INTO v_case_d FROM court_case WHERE case_number = 'P4-APP-050';
    SELECT case_id INTO v_case_e FROM court_case WHERE case_number = 'P4-CIV-077';
    SELECT case_id INTO v_case_f FROM court_case WHERE case_number = 'P4-SUP-001';
    SELECT document_id INTO v_d1 FROM document WHERE document_no = 'DOC-1';
    SELECT document_id INTO v_d2 FROM document WHERE document_no = 'DOC-2';
    SELECT party_id INTO v_omar FROM person WHERE national_id = 'P4-NID-001';
    SELECT party_id INTO v_sara FROM person WHERE national_id = 'P4-NID-002';
    SELECT party_id INTO v_karim FROM person WHERE national_id = 'P4-NID-004';
    SELECT party_id INTO v_j1 FROM judge WHERE judge_code = 'P4-JDG-1';
    SELECT role_type_id INTO v_plaintiff FROM role_type WHERE role_code = 'PLAINTIFF';
    SELECT role_type_id INTO v_witness FROM role_type WHERE role_code = 'WITNESS';
    SELECT role_type_id INTO v_appellant FROM role_type WHERE role_code = 'APPELLANT';
    SELECT role_type_id INTO v_judge FROM role_type WHERE role_code = 'JUDGE';
    SELECT role_type_id INTO v_lawyer FROM role_type WHERE role_code = 'LAWYER';

    -- -----------------------------------------------------------------
    -- S1: Omar acting as PLAINTIFF sees the confidential case A.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'PLAINTIFF role sees its CONFIDENTIAL case through RLS', v_count = 1,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S2: the authorized view agrees with the base table under RLS.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM v_accessible_cases WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'v_accessible_cases agrees with RLS for PLAINTIFF', v_count = 1,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S3: the same person acting as WITNESS does not inherit PLAINTIFF.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_witness::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'Permissions of PLAINTIFF and WITNESS are never merged', v_count = 0,
        'WITNESS sees CONFIDENTIAL case? rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S4/S5/S6: document visibility requires both levels.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_d1;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'SEALED document in a CONFIDENTIAL case is hidden from PLAINTIFF', v_count = 0,
        'visible rows = ' || v_count);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_d2;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'PUBLIC document is visible to PLAINTIFF when the case level is allowed', v_count = 1,
        'visible rows = ' || v_count);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_witness::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_d2;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'PUBLIC document in a CONFIDENTIAL case stays hidden from WITNESS', v_count = 0,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S7/S8: Sara is a LAWYER only through Representation and may see SEALED.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_sara';
    PERFORM set_config('casesphere.role_type_id', v_lawyer::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'Derived LAWYER role sees the case it represents', v_count = 1,
        'visible rows = ' || v_count);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_sara';
    PERFORM set_config('casesphere.role_type_id', v_lawyer::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_d1;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'LAWYER role may see a SEALED document', v_count = 1,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S9/S10: a judge reaches the case through panels.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_judge';
    PERFORM set_config('casesphere.role_type_id', v_judge::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'Derived JUDGE role sees a case the judge panel heard', v_count = 1,
        'visible rows = ' || v_count);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_judge';
    PERFORM set_config('casesphere.role_type_id', v_judge::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_d1;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'JUDGE role may see a SEALED document', v_count = 1,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S11/S12: role-dependent access for the same person.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_judge';
    PERFORM set_config('casesphere.role_type_id', v_judge::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_e;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'Judge is not treated as JUDGE in a case where the judge is a party', v_count = 0,
        'JUDGE role on P4-CIV-077 rows = ' || v_count);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_judge';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_e;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'Same person as PLAINTIFF sees the public case', v_count = 1,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S13/S14/S15: no role, wrong role, and level too high.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'A party in another case sees nothing', v_count = 0,
        'visible rows = ' || v_count);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_appellant::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'A role the person does not hold in the case is rejected', v_count = 0,
        'Omar as APPELLANT in P4-COM-101 rows = ' || v_count);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_f;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'PLAINTIFF cannot see a SEALED case', v_count = 0,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S16: an unmapped login sees nothing even with a valid role hint.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_unmapped';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'No trusted login identity yields no rows', v_count = 0,
        'visible rows = ' || v_count);

    -- -----------------------------------------------------------------
    -- S17: the owner bypasses RLS (documented limitation, not a fail).
    -- -----------------------------------------------------------------
    SELECT count(*) INTO v_owner_count FROM court_case;
    PERFORM p4test.record('BR11', 'ACCESS',
        'Owner bypasses RLS (documented; tests run as casesphere_app)', v_owner_count = 7,
        'owner sees ' || v_owner_count || ' of 7 cases');

    -- -----------------------------------------------------------------
    -- S18/S19/S20/S21: direct function and view coverage.
    -- -----------------------------------------------------------------
    PERFORM p4test.record('BR11', 'ACCESS',
        'fn_can_access_case matrix',
        fn_can_access_case(v_omar, v_plaintiff, v_case_a) = true
        AND fn_can_access_case(v_omar, v_witness, v_case_a) = false
        AND fn_can_access_case(v_sara, v_lawyer, v_case_a) = true
        AND fn_can_access_case(v_j1, v_judge, v_case_a) = true
        AND fn_can_access_case(v_omar, v_plaintiff, v_case_f) = false
        AND fn_can_access_case(v_karim, v_plaintiff, v_case_a) = false,
        'six expected outcomes checked');

    PERFORM p4test.record('BR11', 'ACCESS',
        'fn_can_access_document requires both levels',
        fn_can_access_document(v_omar, v_plaintiff, v_d1) = false
        AND fn_can_access_document(v_omar, v_plaintiff, v_d2) = true
        AND fn_can_access_document(v_sara, v_lawyer, v_d1) = true,
        'PLAINTIFF SEALED=false, PUBLIC=true; LAWYER SEALED=true');

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM v_accessible_documents;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'v_accessible_documents applies the both-levels rule', v_count = 1,
        'Omar as PLAINTIFF sees ' || v_count || ' of 2 documents');

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_sara';
    PERFORM set_config('casesphere.role_type_id', v_lawyer::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM v_accessible_documents;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record('BR11', 'ACCESS',
        'v_accessible_documents shows both documents to a LAWYER', v_count = 2,
        'Sara as LAWYER sees ' || v_count || ' of 2 documents');
END;
$$;

-- Cleanup: disable all six test logins after binding & SET SESSION AUTHORIZATION tests.
ALTER ROLE p4_login_omar     NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_sara     NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_karim    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_judge    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_nadia    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_unmapped NOLOGIN PASSWORD NULL;

\echo 'Access-control tests complete.'
