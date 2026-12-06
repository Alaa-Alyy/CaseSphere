-- CaseSphere - final security regression tests (post-review remediation)
-- File: 08_final_security_regression_tests.sql
--
-- Covers:
--  - bind_person_login() role-property / membership / one-login-per-person validation
--  - explicit function privilege allowlist (no broad public EXECUTE)
--  - direct access to case-related tables under RLS as multiple real app logins
--
-- Run after 07_identity_security_tests.sql. Uses ON_ERROR_STOP=1 at psql level.
-- Real-login tests use temporary passwords and return test logins to NOLOGIN.

SET client_min_messages = warning;
SET TIME ZONE 'UTC';

DO $$
DECLARE
    v_data_dir text;
    v_token_stat record;
    v_token_val text;
BEGIN
    v_data_dir := current_setting('data_directory');
    SELECT * INTO v_token_stat FROM pg_stat_file('p4_ephemeral.token', true);
    IF v_data_dir NOT LIKE '/tmp/p4_ephemeral_pg.%/data' OR v_token_stat.size IS NULL OR v_token_stat.isdir THEN
        RAISE EXCEPTION 'V6.5 security guard: 08_final_security_regression_tests.sql requires an isolated ephemeral cluster (data_directory=%).', v_data_dir;
    END IF;
    v_token_val := btrim(pg_read_file('p4_ephemeral.token', 0, 128), E' \n\r\t');
    IF v_token_val !~ '^[0-9a-f]{64}$' THEN
        RAISE EXCEPTION 'V6.5 security guard: invalid p4_ephemeral.token in PGDATA.';
    END IF;
END;
$$;

-- ---------------------------------------------------------------------
-- Part A: bind_person_login() validation
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_state text; v_msg text;
    v_party_omar integer;
    v_party_karim integer;
BEGIN
    SELECT party_id INTO v_party_omar FROM public.person WHERE national_id = 'P4-NID-001';
    SELECT party_id INTO v_party_karim FROM public.person WHERE national_id = 'P4-NID-004';

    -- Clean up any leftovers from a previous failed run.
    DROP ROLE IF EXISTS p4_bind_nologin;
    DROP ROLE IF EXISTS p4_bind_bypass;
    DROP ROLE IF EXISTS p4_bind_createrole;
    DROP ROLE IF EXISTS p4_bind_adminmember;
    DROP ROLE IF EXISTS p4_bind_privmember;
    DROP ROLE IF EXISTS p4_bind_valid;
    DROP ROLE IF EXISTS p4_bind_valid2;
    DROP ROLE IF EXISTS p4_priv_parent;

    -- Create target roles with specific properties.
    CREATE ROLE p4_bind_nologin NOLOGIN;
    CREATE ROLE p4_bind_bypass LOGIN PASSWORD 'p4test-only-do-not-use' BYPASSRLS;
    CREATE ROLE p4_bind_createrole LOGIN PASSWORD 'p4test-only-do-not-use' CREATEROLE;
    CREATE ROLE p4_bind_adminmember LOGIN PASSWORD 'p4test-only-do-not-use';
    GRANT casesphere_admin TO p4_bind_adminmember;
    CREATE ROLE p4_priv_parent NOLOGIN CREATEROLE; -- privileged parent
    CREATE ROLE p4_bind_privmember LOGIN PASSWORD 'p4test-only-do-not-use';
    GRANT p4_priv_parent TO p4_bind_privmember;
    CREATE ROLE p4_bind_valid LOGIN PASSWORD 'p4test-only-do-not-use';
    CREATE ROLE p4_bind_valid2 LOGIN PASSWORD 'p4test-only-do-not-use';

    -- SEC-29: role does not exist
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_no_such_role_xyz', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-29',
        'bind_person_login rejects a role that does not exist',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- SEC-30: NOLOGIN role
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_nologin', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-30',
        'bind_person_login rejects a NOLOGIN role',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- SEC-31: BYPASSRLS role
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_bypass', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-31',
        'bind_person_login rejects a role with BYPASSRLS',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- SEC-32: CREATEROLE role
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_createrole', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-32',
        'bind_person_login rejects a role with CREATEROLE',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- SEC-33: service role casesphere_app
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('casesphere_app', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-33',
        'bind_person_login rejects service role casesphere_app',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- SEC-34: service role casesphere_admin
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('casesphere_admin', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-34',
        'bind_person_login rejects service role casesphere_admin',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- SEC-35: member of casesphere_admin
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_adminmember', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-35',
        'bind_person_login rejects a role that is a member of casesphere_admin',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- SEC-36: recursive membership in privileged role
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_privmember', v_party_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-36',
        'bind_person_login rejects a role with recursive membership in a privileged role',
        'SQLSTATE 22023', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '22023', v_state);

    -- Use existing unbound seeded persons for bind tests (avoids totality-trigger complications).
    -- p4-NID-J2 (party 6) and P4-NID-J3 (party 7) are not bound by 05/07.
    v_party_omar := (SELECT party_id FROM public.person WHERE national_id = 'P4-NID-J2');
    v_party_karim := (SELECT party_id FROM public.person WHERE national_id = 'P4-NID-J3');

    -- SEC-37: valid login binding succeeds
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_valid', v_party_omar);
        v_state := '00000';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-37',
        'bind_person_login accepts a valid non-privileged LOGIN role',
        'SQLSTATE 00000', COALESCE(v_state,'NULL') || COALESCE(': '||v_msg,''),
        v_state = '00000', v_state);

    -- SEC-38: rebinding same login to same person is allowed (idempotent)
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_valid', v_party_omar);
        v_state := '00000';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-38',
        'bind_person_login allows idempotent rebind of same login to same person',
        'SQLSTATE 00000', COALESCE(v_state,'NULL') || COALESCE(': '||v_msg,''),
        v_state = '00000', v_state);

    -- SEC-39: rebinding same login to a different person is allowed (admin correction)
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_valid', v_party_karim);
        v_state := '00000';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-39',
        'bind_person_login allows rebinding same login to a different person (admin correction)',
        'SQLSTATE 00000 and mapping moved', COALESCE(v_state,'NULL') || COALESCE(': '||v_msg,''),
        v_state = '00000' AND EXISTS (SELECT 1 FROM security.person_login WHERE login_role='p4_bind_valid' AND party_id=v_party_karim),
        v_state);

    -- SEC-40: one-login-per-person enforced (second login cannot bind same person)
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_bind_valid2', v_party_karim);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-40',
        'bind_person_login enforces one-login-per-person (rejects second login for same party)',
        'SQLSTATE 23505', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '23505', v_state);

    -- Cleanup temp bindings (persons remain as seeded).
    DELETE FROM security.person_login WHERE login_role IN ('p4_bind_valid','p4_bind_valid2');

    -- Cleanup test roles and binding rows.
    DELETE FROM security.person_login WHERE login_role IN ('p4_bind_nologin','p4_bind_bypass','p4_bind_createrole','p4_bind_adminmember','p4_bind_privmember');
    DROP ROLE IF EXISTS p4_bind_nologin;
    DROP ROLE IF EXISTS p4_bind_bypass;
    DROP ROLE IF EXISTS p4_bind_createrole;
    REVOKE casesphere_admin FROM p4_bind_adminmember;
    DROP ROLE IF EXISTS p4_bind_adminmember;
    REVOKE p4_priv_parent FROM p4_bind_privmember;
    DROP ROLE IF EXISTS p4_bind_privmember;
    DROP ROLE IF EXISTS p4_priv_parent;
    DROP ROLE IF EXISTS p4_bind_valid;
    DROP ROLE IF EXISTS p4_bind_valid2;
END;
$$;

-- ---------------------------------------------------------------------
-- Part B: function privilege audit (explicit allowlist)
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_state text; v_msg text;
    v_count integer;
    v_bad text;
BEGIN
    -- SEC-41: casesphere_app has no EXECUTE on any public-schema function
    SELECT string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ', ' ORDER BY p.proname)
    INTO v_bad
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND has_function_privilege('casesphere_app', p.oid, 'EXECUTE');

    PERFORM p4test.record_security('SEC-41',
        'casesphere_app has EXECUTE on no public-schema functions (explicit allowlist = none)',
        'no public functions executable',
        COALESCE(v_bad, 'none'),
        v_bad IS NULL,
        NULL);

    -- SEC-42: PUBLIC has no EXECUTE on any public-schema function
    SELECT string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ', ' ORDER BY p.proname)
    INTO v_bad
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND has_function_privilege('public', p.oid, 'EXECUTE');

    PERFORM p4test.record_security('SEC-42',
        'PUBLIC has EXECUTE on no public-schema functions',
        'no public functions executable by PUBLIC',
        COALESCE(v_bad, 'none'),
        v_bad IS NULL,
        NULL);

    -- SEC-43: app cannot call arbitrary-person BR11 helper (direct SQL)
    v_state := NULL; v_msg := NULL;
    BEGIN
        EXECUTE 'SET ROLE casesphere_app';
        PERFORM public.fn_can_access_case(1, 1, 1);
        EXECUTE 'RESET ROLE';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        EXECUTE 'RESET ROLE';
    END;
    PERFORM p4test.record_security('SEC-43',
        'casesphere_app cannot execute fn_can_access_case (arbitrary-person helper)',
        'SQLSTATE 42501', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '42501', v_state);

    -- SEC-44: app cannot execute a trigger function directly
    v_state := NULL; v_msg := NULL;
    BEGIN
        EXECUTE 'SET ROLE casesphere_app';
        EXECUTE 'SELECT public.trg_case_link_br1()';
        EXECUTE 'RESET ROLE';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        EXECUTE 'RESET ROLE';
    END;
    PERFORM p4test.record_security('SEC-44',
        'casesphere_app cannot execute a trigger function directly',
        'permission denied / SQLSTATE 42501', COALESCE(v_state,'NULL') || ': ' || COALESCE(v_msg,''),
        v_state = '42501', v_state);

    -- SEC-45: allowed security wrapper still works for bound login context
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', (SELECT role_type_id::text FROM role_type WHERE role_code='PLAINTIFF'), false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count
    FROM (SELECT security.session_can_access_case((SELECT case_id FROM court_case WHERE case_number='P4-COM-101')) AS ok) t
    WHERE t.ok;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-45',
        'Allowed security wrapper function remains executable for casesphere_app',
        'returns true (1 row)', v_count::text || ' row(s) true',
        v_count = 1, NULL);
END;
$$;

-- ---------------------------------------------------------------------
-- Part C: direct access to case-related tables (RLS)
-- Uses simulated per-person logins (SET SESSION AUTHORIZATION) for coverage.
-- Part D below repeats key checks with real password-authenticated TCP logins.
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_case_a integer; v_case_f integer;
    v_omar integer; v_karim integer; v_sara integer;
    v_plaintiff integer; v_witness integer; v_lawyer integer; v_judge_role integer;
    v_count integer;
    v_panel_a integer;
    v_hearing_a integer;
BEGIN
    SELECT case_id INTO v_case_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT case_id INTO v_case_f FROM court_case WHERE case_number = 'P4-SUP-001';
    SELECT party_id INTO v_omar FROM person WHERE national_id = 'P4-NID-001';
    SELECT party_id INTO v_karim FROM person WHERE national_id = 'P4-NID-004';
    SELECT party_id INTO v_sara FROM person WHERE national_id = 'P4-NID-002';
    SELECT role_type_id INTO v_plaintiff FROM role_type WHERE role_code = 'PLAINTIFF';
    SELECT role_type_id INTO v_witness FROM role_type WHERE role_code = 'WITNESS';
    SELECT role_type_id INTO v_lawyer FROM role_type WHERE role_code = 'LAWYER';
    SELECT role_type_id INTO v_judge_role FROM role_type WHERE role_code = 'JUDGE';
    SELECT panel_id INTO v_panel_a FROM hearing WHERE case_id = v_case_a LIMIT 1;
    SELECT hearing_id INTO v_hearing_a FROM hearing WHERE case_id = v_case_a LIMIT 1;

    -- Authorized person (Omar, PLAINTIFF) sees case A related rows
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM case_participant WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-46','Authorized Omar(PLAINTIFF) can read case_participant for case A','>0',v_count::text,v_count>0,NULL);
    SELECT count(*) INTO v_count FROM hearing WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-47','Authorized Omar(PLAINTIFF) can read hearing for case A','>0',v_count::text,v_count>0,NULL);
    -- Case A DOC-1 is SEALED (above PLAINTIFF ceiling) so document_version is correctly hidden from PLAINTIFF.
    SELECT count(*) INTO v_count FROM document_version dv
    WHERE dv.document_id = (SELECT document_id FROM document WHERE document_no='DOC-1');
    PERFORM p4test.record_security('SEC-48','Authorized Omar(PLAINTIFF) cannot read SEALED document_version in case A (document level enforced)','0',v_count::text,v_count=0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';
    -- Sara is lawyer on case A (representation) with SEALED access; should see DOC-1 versions.
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_sara';
    PERFORM set_config('casesphere.role_type_id', v_lawyer::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document_version dv
    WHERE dv.document_id = (SELECT document_id FROM document WHERE document_no='DOC-1');
    PERFORM p4test.record_security('SEC-48B','Authorized Sara(LAWYER, representation) can read SEALED document_version for case A','>0',v_count::text,v_count>0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';
    -- restore Omar context for following assertions
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM panel p WHERE p.panel_id = v_panel_a;
    PERFORM p4test.record_security('SEC-49','Authorized Omar(PLAINTIFF) can read panel used by case A','>0',v_count::text,v_count>0,NULL);
    SELECT count(*) INTO v_count FROM panel_member pm WHERE pm.panel_id = v_panel_a;
    PERFORM p4test.record_security('SEC-50','Authorized Omar(PLAINTIFF) can read panel_member for case A panel','>0',v_count::text,v_count>0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';

    -- Unauthorized person (Karim, not participant in case A) cannot read case A rows from any sensitive table
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-51','Unauthorized Karim cannot read court_case for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM case_participant WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-52','Unauthorized Karim cannot read case_participant for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM hearing WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-53','Unauthorized Karim cannot read hearing for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM hearing_postponement WHERE hearing_id = v_hearing_a;
    PERFORM p4test.record_security('SEC-54','Unauthorized Karim cannot read hearing_postponement for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM ruling WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-55','Unauthorized Karim cannot read ruling for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM ruling_action ra WHERE EXISTS (SELECT 1 FROM ruling r WHERE r.ruling_id=ra.target_ruling_id AND r.case_id=v_case_a);
    PERFORM p4test.record_security('SEC-56','Unauthorized Karim cannot read ruling_action for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM representation r WHERE EXISTS (SELECT 1 FROM case_participant cp WHERE cp.participant_id=r.participant_id AND cp.case_id=v_case_a);
    PERFORM p4test.record_security('SEC-57','Unauthorized Karim cannot read representation for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM case_link WHERE from_case_id = v_case_a OR to_case_id = v_case_a;
    PERFORM p4test.record_security('SEC-58','Unauthorized Karim cannot read case_link touching case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM document WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-59','Unauthorized Karim cannot read document for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM document_version dv WHERE EXISTS (SELECT 1 FROM document d WHERE d.document_id=dv.document_id AND d.case_id=v_case_a);
    PERFORM p4test.record_security('SEC-60','Unauthorized Karim cannot read document_version for case A','0',v_count::text,v_count=0,NULL);
    -- Panel 1 is shared by case A (inaccessible to Karim) and case C (accessible). Visibility via case C is legitimate;
    -- the case-A hearing/ruling rows remain hidden (SEC-53/55/56).
    SELECT count(*) INTO v_count FROM panel WHERE panel_id = (SELECT panel_id FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-APP-050') LIMIT 1);
    PERFORM p4test.record_security('SEC-61','Unauthorized Karim cannot read panel linked only to inaccessible case D','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM panel_member WHERE panel_id = (SELECT panel_id FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-APP-050') LIMIT 1);
    PERFORM p4test.record_security('SEC-62','Unauthorized Karim cannot read panel_member for panel linked only to inaccessible case D','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM panel WHERE panel_id = v_panel_a;
    PERFORM p4test.record_security('SEC-62B','Shared panel linked to accessible case C is visible but case-A linkage rows remain hidden','>0',v_count::text,v_count>0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';

    -- Unmapped login (p4_login_unmapped) cannot read case A related rows
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_unmapped';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM case_participant WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-63','Unmapped login cannot read case_participant for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM hearing WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-64','Unmapped login cannot read hearing for case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM document_version dv WHERE EXISTS (SELECT 1 FROM document d WHERE d.document_id=dv.document_id AND d.case_id=v_case_a);
    PERFORM p4test.record_security('SEC-65','Unmapped login cannot read document_version for case A','0',v_count::text,v_count=0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';

    -- Person with multiple roles (Omar is PLAINTIFF and WITNESS in case A). WITNESS role is insufficient for CONFIDENTIAL.
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_witness::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-66','Multi-role person (Omar) as WITNESS cannot see CONFIDENTIAL case A (insufficient level)','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM case_participant WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-67','Multi-role person (Omar) as WITNESS cannot read case_participant for CONFIDENTIAL case A','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM hearing WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-68','Multi-role person (Omar) as WITNESS cannot read hearing for CONFIDENTIAL case A','0',v_count::text,v_count=0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';

    -- Person with insufficient confidentiality level for SEALED case F (Omar not participant; no access)
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_f;
    PERFORM p4test.record_security('SEC-69','Insufficient role/level: Omar cannot read SEALED case F','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM ruling WHERE case_id = v_case_f;
    PERFORM p4test.record_security('SEC-70','Insufficient role/level: Omar cannot read ruling for SEALED case F','0',v_count::text,v_count=0,NULL);
    SELECT count(*) INTO v_count FROM case_participant WHERE case_id = v_case_f;
    PERFORM p4test.record_security('SEC-71','Insufficient role/level: Omar cannot read case_participant for SEALED case F','0',v_count::text,v_count=0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';

    -- Cross-case leakage guard: Karim can see his own public case C rows but not case A rows via direct table reads
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM case_participant WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-103');
    PERFORM p4test.record_security('SEC-72','Karim can read case_participant for his own case C (legitimate access preserved)','>0',v_count::text,v_count>0,NULL);
    SELECT count(*) INTO v_count FROM case_participant WHERE case_id = v_case_a;
    PERFORM p4test.record_security('SEC-73','Karim still cannot read case_participant for case A while seeing own case C','0',v_count::text,v_count=0,NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';
END;
$$;


-- ---------------------------------------------------------------------
-- Part D: real password-authenticated application logins (TCP)
-- ---------------------------------------------------------------------

-- =====================================================================
-- UPSTREAM P2 v1.3 MATRIX CORRECTION REGRESSION (WITNESS = PUBLIC only)
-- =====================================================================
\echo ''
\echo '=== P2 v1.3 WITNESS matrix correction regression ==='

SELECT p4test.record_security('SEC-81',
    'P2 v1.3 matrix: role_access has no WITNESS grant for RESTRICTED/CONFIDENTIAL/SEALED',
    '0', (SELECT count(*)::text FROM role_access ra JOIN role_type rt ON rt.role_type_id=ra.role_type_id JOIN confidentiality_level cl ON cl.confidentiality_level_id=ra.confidentiality_level_id WHERE rt.role_code='WITNESS' AND cl.level_code IN ('RESTRICTED','CONFIDENTIAL','SEALED')),
    (SELECT count(*) = 0 FROM role_access ra JOIN role_type rt ON rt.role_type_id=ra.role_type_id JOIN confidentiality_level cl ON cl.confidentiality_level_id=ra.confidentiality_level_id WHERE rt.role_code='WITNESS' AND cl.level_code IN ('RESTRICTED','CONFIDENTIAL','SEALED')), NULL);

SELECT p4test.record_security('SEC-82',
    'P2 v1.3 matrix: WITNESS has exactly PUBLIC grant',
    '1', (SELECT count(*)::text FROM role_access ra JOIN role_type rt ON rt.role_type_id=ra.role_type_id JOIN confidentiality_level cl ON cl.confidentiality_level_id=ra.confidentiality_level_id WHERE rt.role_code='WITNESS' AND cl.level_code='PUBLIC'),
    (SELECT count(*) = 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id=ra.role_type_id JOIN confidentiality_level cl ON cl.confidentiality_level_id=ra.confidentiality_level_id WHERE rt.role_code='WITNESS' AND cl.level_code='PUBLIC'), NULL);

DO $$
DECLARE
    v_case_b integer; v_case_e integer; v_nadia integer; v_witness integer;
    v_tmp_doc integer; v_tmp_participant integer; v_count integer;
BEGIN
    SELECT case_id INTO v_case_b FROM court_case WHERE case_number = 'P4-COM-102'; -- RESTRICTED
    SELECT case_id INTO v_case_e FROM court_case WHERE case_number = 'P4-CIV-077'; -- PUBLIC
    SELECT party_id INTO v_nadia FROM person WHERE national_id = 'P4-NID-003';
    SELECT role_type_id INTO v_witness FROM role_type WHERE role_code='WITNESS';

    -- Control: Nadia is authorized WITNESS on PUBLIC case E
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_nadia';
    PERFORM set_config('casesphere.role_type_id', v_witness::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_e;
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-83',
        'P2 v1.3: WITNESS (Nadia) can access PUBLIC case E where authorized',
        '1', v_count::text, v_count = 1, NULL);

    -- Temporary: make Nadia a WITNESS participant on RESTRICTED case B, test, then clean up.
    INSERT INTO case_participant (case_id, party_id, role_type_id, start_date)
    VALUES (v_case_b, v_nadia, v_witness, '2026-04-01')
    RETURNING participant_id INTO v_tmp_participant;

    INSERT INTO document (case_id, document_no, title, document_type_id, confidentiality_level_id, filed_by_participant_id)
    VALUES (v_case_b, 'DOC-P4-TMP-RESTRICTED', 'Temp restricted doc',
            (SELECT document_type_id FROM document_type WHERE type_code='EVIDENCE'),
            (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code='RESTRICTED'),
            v_tmp_participant)
    RETURNING document_id INTO v_tmp_doc;

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_nadia';
    PERFORM set_config('casesphere.role_type_id', v_witness::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_b;
    PERFORM p4test.record_security('SEC-84',
        'P2 v1.3: WITNESS cannot access RESTRICTED case even when participant (RLS)',
        '0', v_count::text, v_count = 0, NULL);
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_tmp_doc;
    PERFORM p4test.record_security('SEC-85',
        'P2 v1.3: WITNESS cannot access RESTRICTED document in RESTRICTED case (RLS)',
        '0', v_count::text, v_count = 0, NULL);
    EXECUTE 'RESET ROLE'; EXECUTE 'RESET SESSION AUTHORIZATION';

    -- Function-level check too (defense in depth)
    PERFORM p4test.record_security('SEC-86',
        'P2 v1.3: fn_can_access_case denies WITNESS on RESTRICTED case',
        'false', fn_can_access_case(v_nadia, v_witness, v_case_b)::text,
        fn_can_access_case(v_nadia, v_witness, v_case_b) = false, NULL);
    PERFORM p4test.record_security('SEC-87',
        'P2 v1.3: fn_can_access_document denies WITNESS on RESTRICTED document',
        'false', fn_can_access_document(v_nadia, v_witness, v_tmp_doc)::text,
        fn_can_access_document(v_nadia, v_witness, v_tmp_doc) = false, NULL);

    -- Cleanup temp rows (keeps DB state unchanged for later tests)
    DELETE FROM document WHERE document_id = v_tmp_doc;
    DELETE FROM case_participant WHERE participant_id = v_tmp_participant;
END;
$$;

ALTER ROLE p4_login_omar     LOGIN PASSWORD 'p4test-only-do-not-use';
ALTER ROLE p4_login_karim    LOGIN PASSWORD 'p4test-only-do-not-use';
ALTER ROLE p4_login_unmapped LOGIN PASSWORD 'p4test-only-do-not-use';

-- Capture owner connection for reconnects (run as superuser/owner session).
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s', current_setting('port'), current_database(), current_user) AS owner_conninfo \gset

\echo '--- real login: p4_login_karim (unauthorized direct table reads) ---'
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s',
              current_setting('port'), current_database(), 'p4_login_karim') AS conninfo \gset
\c :conninfo
SET ROLE casesphere_app;
SELECT set_config('casesphere.role_type_id', (SELECT role_type_id::text FROM role_type WHERE role_code='PLAINTIFF'), false);
SELECT p4test.record_security('SEC-74',
    'Real login Karim: direct SELECT case_participant for case A returns 0',
    '0', (SELECT count(*)::text FROM case_participant WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')),
    (SELECT count(*) = 0 FROM case_participant WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')), NULL);
SELECT p4test.record_security('SEC-75',
    'Real login Karim: direct SELECT hearing for case A returns 0',
    '0', (SELECT count(*)::text FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')),
    (SELECT count(*) = 0 FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')), NULL);
SELECT p4test.record_security('SEC-76',
    'Real login Karim: direct SELECT document_version for case A returns 0',
    '0', (SELECT count(*)::text FROM document_version dv WHERE EXISTS (SELECT 1 FROM document d WHERE d.document_id=dv.document_id AND d.case_id=(SELECT case_id FROM court_case WHERE case_number='P4-COM-101'))),
    (SELECT count(*) = 0 FROM document_version dv WHERE EXISTS (SELECT 1 FROM document d WHERE d.document_id=dv.document_id AND d.case_id=(SELECT case_id FROM court_case WHERE case_number='P4-COM-101'))), NULL);
RESET ROLE;
\c :owner_conninfo

\echo '--- real login: p4_login_omar (authorized / multi-role) ---'
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s',
              current_setting('port'), current_database(), 'p4_login_omar') AS conninfo \gset
\c :conninfo
SET ROLE casesphere_app;
SELECT set_config('casesphere.role_type_id', (SELECT role_type_id::text FROM role_type WHERE role_code='WITNESS'), false);
SELECT p4test.record_security('SEC-77',
    'Real login Omar as WITNESS (insufficient for CONFIDENTIAL): direct case_participant case A returns 0',
    '0', (SELECT count(*)::text FROM case_participant WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')),
    (SELECT count(*) = 0 FROM case_participant WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')), NULL);
SELECT set_config('casesphere.role_type_id', (SELECT role_type_id::text FROM role_type WHERE role_code='PLAINTIFF'), false);
SELECT p4test.record_security('SEC-78',
    'Real login Omar as PLAINTIFF (authorized): direct case_participant case A returns >0',
    '>0', (SELECT count(*)::text FROM case_participant WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')),
    (SELECT count(*) > 0 FROM case_participant WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')), NULL);
RESET ROLE;
\c :owner_conninfo

\echo '--- real login: p4_login_unmapped ---'
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s',
              current_setting('port'), current_database(), 'p4_login_unmapped') AS conninfo \gset
\c :conninfo
SET ROLE casesphere_app;
SELECT set_config('casesphere.role_type_id', (SELECT role_type_id::text FROM role_type WHERE role_code='PLAINTIFF'), false);
SELECT p4test.record_security('SEC-79',
    'Real unmapped login: direct SELECT hearing for case A returns 0',
    '0', (SELECT count(*)::text FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')),
    (SELECT count(*) = 0 FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number='P4-COM-101')), NULL);
SELECT p4test.record_security('SEC-80',
    'Real unmapped login: direct SELECT panel for case A panel returns 0',
    '0', (SELECT count(*)::text FROM panel WHERE panel_id = (SELECT panel_id FROM hearing WHERE case_id=(SELECT case_id FROM court_case WHERE case_number='P4-COM-101') LIMIT 1)),
    (SELECT count(*) = 0 FROM panel WHERE panel_id = (SELECT panel_id FROM hearing WHERE case_id=(SELECT case_id FROM court_case WHERE case_number='P4-COM-101') LIMIT 1)), NULL);
RESET ROLE;
\c :owner_conninfo

-- Cleanup real-login state (ensure all six test roles end as NOLOGIN)
ALTER ROLE p4_login_omar     NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_sara     NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_karim    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_judge    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_nadia    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_unmapped NOLOGIN PASSWORD NULL;

\echo ''
\echo '=== Final security regression summary ==='
SELECT category, count(*) AS total,
       count(*) FILTER (WHERE passed) AS passed,
       count(*) FILTER (WHERE NOT passed) AS failed
FROM p4test.results
WHERE category = 'SECURITY'
GROUP BY category ORDER BY category;

SELECT 'SECURITY TOTAL' AS label,
       count(*) AS total,
       count(*) FILTER (WHERE passed) AS passed,
       count(*) FILTER (WHERE NOT passed) AS failed
FROM p4test.results
WHERE category = 'SECURITY';

\echo '=== Final security regression: failing tests (must be empty) ==='
SELECT test_id, label, expected, actual, sqlstate
FROM p4test.results
WHERE category = 'SECURITY' AND NOT passed
ORDER BY result_id;

