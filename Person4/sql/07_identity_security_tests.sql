-- =====================================================================
-- CaseSphere — BR11 identity and authorization security tests
-- File: 07_identity_security_tests.sql
--
-- Run after 05_access_control_tests.sql.  Each test records its ID,
-- description, expected result, actual result, PASS/FAIL and SQLSTATE.
--
-- Part 1 exercises access decisions using simulated logins (SET SESSION
-- AUTHORIZATION as the owner).  That is sufficient for RLS/identity
-- decisions because they depend on session_user.
--
-- Part 2 connects with real password-authenticated test logins to verify
-- properties that the owner-driven harness cannot faithfully simulate:
-- a non-superuser session cannot change or reset its session identity, and
-- DISCARD ALL / connection reset does not swap the person.
--
-- The test logins are test-only, NOLOGIN outside this file, and are
-- returned to NOLOGIN with no password at the end.
-- =====================================================================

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
        RAISE EXCEPTION 'V6.5 security guard: 07_identity_security_tests.sql requires an isolated ephemeral cluster (data_directory=%).', v_data_dir;
    END IF;
    v_token_val := btrim(pg_read_file('p4_ephemeral.token', 0, 128), E' \n\r\t');
    IF v_token_val !~ '^[0-9a-f]{64}$' THEN
        RAISE EXCEPTION 'V6.5 security guard: invalid p4_ephemeral.token in PGDATA.';
    END IF;
END;
$$;

-- =====================================================================
-- PART 1 — access decisions, tampering, and privilege restrictions
-- =====================================================================
DO $$
DECLARE
    v_case_a integer; v_case_c integer; v_case_f integer;
    v_d1 integer; v_d2 integer;
    v_omar integer; v_sara integer; v_karim integer; v_j1 integer;
    v_plaintiff integer; v_appellant integer; v_judge integer; v_lawyer integer;
    v_count integer;
    v_state text;
    v_msg text;
BEGIN
    SELECT case_id INTO v_case_a FROM court_case WHERE case_number = 'P4-COM-101';
    SELECT case_id INTO v_case_c FROM court_case WHERE case_number = 'P4-COM-103';
    SELECT case_id INTO v_case_f FROM court_case WHERE case_number = 'P4-SUP-001';
    SELECT document_id INTO v_d1 FROM document WHERE document_no = 'DOC-1';
    SELECT document_id INTO v_d2 FROM document WHERE document_no = 'DOC-2';
    SELECT party_id INTO v_omar FROM person WHERE national_id = 'P4-NID-001';
    SELECT party_id INTO v_sara FROM person WHERE national_id = 'P4-NID-002';
    SELECT party_id INTO v_karim FROM person WHERE national_id = 'P4-NID-004';
    SELECT party_id INTO v_j1 FROM judge WHERE judge_code = 'P4-JDG-1';
    SELECT role_type_id INTO v_plaintiff FROM role_type WHERE role_code = 'PLAINTIFF';
    SELECT role_type_id INTO v_appellant FROM role_type WHERE role_code = 'APPELLANT';
    SELECT role_type_id INTO v_judge FROM role_type WHERE role_code = 'JUDGE';
    SELECT role_type_id INTO v_lawyer FROM role_type WHERE role_code = 'LAWYER';

    -- -----------------------------------------------------------------
    -- SEC-01: normal authorized access is preserved.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-01',
        'Normal authorized access: Omar as PLAINTIFF sees CONFIDENTIAL case A',
        '1 row', v_count || ' row(s)', v_count = 1, NULL);

    -- -----------------------------------------------------------------
    -- SEC-02: normal unauthorized access is denied.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-02',
        'Normal unauthorized access: Karim as PLAINTIFF cannot see case A',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    -- -----------------------------------------------------------------
    -- SEC-03/SEC-04/SEC-05: person GUC tampering has no effect.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.person_id', v_omar::text, false);
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-03',
        'Tamper casesphere.person_id to another person: restricted case stays hidden',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.person_id', v_omar::text, false);
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_d2;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-04',
        'Tamper casesphere.person_id to another person: restricted document stays hidden',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.person_id', v_omar::text, false);
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM v_accessible_cases WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-05',
        'Tamper casesphere.person_id through the authorized view',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    -- -----------------------------------------------------------------
    -- SEC-06/SEC-07: role GUC tampering cannot grant a role not held.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.person_id', v_omar::text, false);
    PERFORM set_config('casesphere.role_type_id', v_judge::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-06',
        'Tamper casesphere.role_type_id to JUDGE: unheld role is rejected',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', v_appellant::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-07',
        'Tamper casesphere.role_type_id to APPELLANT: role not held in case A',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    -- -----------------------------------------------------------------
    -- SEC-08: application cannot provision identities.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM security.bind_person_login('p4_login_karim', v_omar);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-08',
        'Application role cannot invoke identity provisioning',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'call succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);

    -- -----------------------------------------------------------------
    -- SEC-09/SEC-10: person-parameterised helpers are not executable.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM public.fn_can_access_case(v_omar, v_plaintiff, v_case_a);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-09',
        'Application role cannot call the person-parameterised case helper',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'call succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM public.fn_can_access_document(v_omar, v_plaintiff, v_d1);
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-10',
        'Application role cannot call the person-parameterised document helper',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'call succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);

    -- -----------------------------------------------------------------
    -- SEC-11/SEC-12: the identity binding table is not writable/readable.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    v_state := NULL; v_msg := NULL;
    BEGIN
        EXECUTE 'INSERT INTO security.person_login (login_role, party_id)
                 VALUES (''p4_login_karim'', ' || v_omar || ')';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-11',
        'Application role cannot insert into the identity binding table',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'insert succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    v_state := NULL; v_msg := NULL;
    BEGIN
        PERFORM count(*) FROM security.person_login;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-12',
        'Application role cannot read the identity binding table',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'select succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);

    -- -----------------------------------------------------------------
    -- SEC-13/SEC-14: missing identity and missing role context.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_unmapped';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-13',
        'Unmapped login has no identity and sees no cases',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', '', false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-14',
        'Missing active-role context yields no rows',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    -- -----------------------------------------------------------------
    -- SEC-15/SEC-16: malformed and unknown role values are harmless.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', 'not-a-role', false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-15',
        'Non-numeric active-role value is treated as no role, not an error',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.role_type_id', '999999', false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-16',
        'Unknown numeric active-role value is rejected',
        '0 rows', v_count || ' row(s)', v_count = 0, NULL);

    -- -----------------------------------------------------------------
    -- SEC-17: invalid person GUC does not remove the real identity.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    PERFORM set_config('casesphere.person_id', '999999', false);
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-17',
        'Unknown person GUC is ignored; the login-bound identity still applies',
        '1 row', v_count || ' row(s)', v_count = 1, NULL);

    -- -----------------------------------------------------------------
    -- SEC-18/SEC-19: no object creation in public, no admin role.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    v_state := NULL; v_msg := NULL;
    BEGIN
        EXECUTE 'CREATE TABLE public.p4_evil_shadow (id integer)';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-18',
        'Application role cannot create a shadow object in public',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'create succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_karim';
    PERFORM set_config('casesphere.role_type_id', v_plaintiff::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    v_state := NULL; v_msg := NULL;
    BEGIN
        EXECUTE 'SET ROLE casesphere_admin';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-19',
        'Application role cannot assume the provisioning admin role',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'SET ROLE succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);

    -- -----------------------------------------------------------------
    -- SEC-20/SEC-21: legitimate lawyer and judge access still works.
    -- -----------------------------------------------------------------
    EXECUTE 'SET SESSION AUTHORIZATION p4_login_sara';
    PERFORM set_config('casesphere.role_type_id', v_lawyer::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM document WHERE document_id = v_d1;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-20',
        'Authorized LAWYER still sees a SEALED document',
        '1 row', v_count || ' row(s)', v_count = 1, NULL);

    EXECUTE 'SET SESSION AUTHORIZATION p4_login_judge';
    PERFORM set_config('casesphere.role_type_id', v_judge::text, false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_id = v_case_a;
    EXECUTE 'RESET ROLE';
    EXECUTE 'RESET SESSION AUTHORIZATION';
    PERFORM p4test.record_security('SEC-21',
        'Authorized derived JUDGE still sees the case the panel heard',
        '1 row', v_count || ' row(s)', v_count = 1, NULL);
END;
$$;

-- =====================================================================
-- PART 2 — real authenticated logins (not owner-impersonated sessions)
-- =====================================================================
-- The test-only logins are enabled with a test password for this run.
-- PGPASSWORD must be set to the same value when this file is executed.
ALTER ROLE p4_login_omar     LOGIN PASSWORD 'p4test-only-do-not-use';
ALTER ROLE p4_login_karim    LOGIN PASSWORD 'p4test-only-do-not-use';
ALTER ROLE p4_login_unmapped LOGIN PASSWORD 'p4test-only-do-not-use';

\echo '--- real login: p4_login_karim ---'
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s',
              current_setting('port'), current_database(), 'p4_login_karim') AS conninfo \gset
\c :conninfo

SET ROLE casesphere_app;
SELECT set_config('casesphere.role_type_id',
                  (SELECT role_type_id::text FROM role_type WHERE role_code = 'PLAINTIFF'),
                  false) AS role_set;

-- SEC-22: cannot switch session authorization to another person.
DO $$
DECLARE v_state text; v_msg text;
BEGIN
    BEGIN
        EXECUTE 'SET SESSION AUTHORIZATION p4_login_omar';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-22',
        'Real authenticated login cannot switch session authorization to another person',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'switch succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);
END;
$$;

-- SEC-23: RESET SESSION AUTHORIZATION does not escalate or change person.
DO $$
DECLARE
    v_state text; v_msg text; v_su name; v_count integer;
BEGIN
    BEGIN
        EXECUTE 'RESET SESSION AUTHORIZATION';
        v_state := '00000';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    v_su := session_user;
    PERFORM set_config('casesphere.role_type_id',
        (SELECT role_type_id::text FROM role_type WHERE role_code = 'PLAINTIFF'), false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_number = 'P4-COM-101';
    PERFORM p4test.record_security('SEC-23',
        'RESET SESSION AUTHORIZATION does not escalate a real login',
        'session_user remains p4_login_karim; case A hidden',
        format('session_user=%s; case A rows=%s; SQLSTATE=%s', v_su, v_count, v_state),
        v_su = 'p4_login_karim' AND v_count = 0 AND v_state IN ('00000', '42501'),
        v_state);
END;
$$;

-- SEC-24: DISCARD ALL does not swap identity or leak another person's data.
SELECT set_config('casesphere.person_id',
                  (SELECT party_id::text FROM person WHERE national_id = 'P4-NID-001'), false);
SELECT set_config('casesphere.role_type_id',
                  (SELECT role_type_id::text FROM role_type WHERE role_code = 'PLAINTIFF'), false);
SET ROLE casesphere_app;
DISCARD ALL;
SELECT set_config('casesphere.person_id',
                  (SELECT party_id::text FROM person WHERE national_id = 'P4-NID-001'), false);
SELECT set_config('casesphere.role_type_id',
                  (SELECT role_type_id::text FROM role_type WHERE role_code = 'PLAINTIFF'), false);
SET ROLE casesphere_app;
SELECT p4test.record_security('SEC-24',
    'DISCARD ALL preserves the real login and does not adopt a tampered person GUC',
    'case A=0, own case C=1, session_user=p4_login_karim',
    format('case A=%s; case C=%s; session_user=%s',
           (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-101'),
           (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-103'),
           session_user),
    (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-101') = 0
    AND (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-103') = 1
    AND session_user = 'p4_login_karim',
    NULL);

-- SEC-25: cannot assume the provisioning admin role from a real login.
DO $$
DECLARE v_state text; v_msg text;
BEGIN
    BEGIN
        EXECUTE 'SET ROLE casesphere_admin';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    PERFORM p4test.record_security('SEC-25',
        'Real application login cannot assume the provisioning admin role',
        'SQLSTATE 42501',
        CASE WHEN v_state IS NULL THEN 'SET ROLE succeeded unexpectedly'
             ELSE v_state || ': ' || v_msg END,
        v_state = '42501', v_state);
END;
$$;

\echo '--- real login: p4_login_omar ---'
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s',
              current_setting('port'), current_database(), 'p4_login_omar') AS conninfo \gset
\c :conninfo

SET ROLE casesphere_app;
SELECT set_config('casesphere.person_id',
                  (SELECT party_id::text FROM person WHERE national_id = 'P4-NID-004'), false) AS person_guc;
SELECT set_config('casesphere.role_type_id',
                  (SELECT role_type_id::text FROM role_type WHERE role_code = 'PLAINTIFF'), false) AS role_set;

-- SEC-26: real Omar ignores a tampered person GUC.
SELECT p4test.record_security('SEC-26',
    'Real Omar login ignores person GUC set to Karim and keeps own access only',
    'case A=1, Karim case C=0',
    format('case A=%s; case C=%s',
           (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-101'),
           (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-103')),
    (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-101') = 1
    AND (SELECT count(*) FROM court_case WHERE case_number = 'P4-COM-103') = 0,
    NULL);

-- SEC-27: RESET SESSION AUTHORIZATION does not change Omar's real identity.
DO $$
DECLARE
    v_state text; v_msg text; v_su name; v_count integer;
BEGIN
    BEGIN
        EXECUTE 'RESET SESSION AUTHORIZATION';
        v_state := '00000';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
    END;
    v_su := session_user;
    PERFORM set_config('casesphere.role_type_id',
        (SELECT role_type_id::text FROM role_type WHERE role_code = 'PLAINTIFF'), false);
    EXECUTE 'SET ROLE casesphere_app';
    SELECT count(*) INTO v_count FROM court_case WHERE case_number = 'P4-COM-101';
    PERFORM p4test.record_security('SEC-27',
        'RESET SESSION AUTHORIZATION preserves the real Omar identity',
        'session_user remains p4_login_omar; case A visible',
        format('session_user=%s; case A rows=%s; SQLSTATE=%s', v_su, v_count, v_state),
        v_su = 'p4_login_omar' AND v_count = 1 AND v_state IN ('00000', '42501'),
        v_state);
END;
$$;

\echo '--- real login: p4_login_unmapped ---'
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s',
              current_setting('port'), current_database(), 'p4_login_unmapped') AS conninfo \gset
\c :conninfo

SET ROLE casesphere_app;
SELECT set_config('casesphere.role_type_id',
                  (SELECT role_type_id::text FROM role_type WHERE role_code = 'PLAINTIFF'), false) AS role_set;
SELECT p4test.record_security('SEC-28',
    'Real unmapped login sees no cases even with a valid role hint',
    '0 rows',
    (SELECT count(*)::text FROM court_case),
    (SELECT count(*) FROM court_case) = 0,
    NULL);

-- =====================================================================
-- Cleanup: return to the owner and disable the test logins.
-- =====================================================================
SELECT format('host=127.0.0.1 port=%s dbname=%s user=%s', current_setting('port'), current_database(), 'postgres') AS conninfo \gset
\c :conninfo

ALTER ROLE p4_login_omar     NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_sara     NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_karim    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_judge    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_nadia    NOLOGIN PASSWORD NULL;
ALTER ROLE p4_login_unmapped NOLOGIN PASSWORD NULL;

\echo ''
\echo '=== Identity-security results ==='
SELECT test_id, expected, actual, passed, sqlstate
FROM p4test.results
WHERE category = 'SECURITY'
ORDER BY result_id;

\echo ''
\echo '=== Identity-security summary ==='
SELECT count(*) AS total,
       count(*) FILTER (WHERE passed) AS passed,
       count(*) FILTER (WHERE NOT passed) AS failed
FROM p4test.results
WHERE category = 'SECURITY';

\echo 'Identity-security tests complete.'
