-- =====================================================================
-- CaseSphere — Person 4 test harness
-- File: 00_test_harness.sql
--
-- Creates a small, separate test schema.  The 27 logical tables stay in
-- public; nothing here touches them.  Run after 01_schema.sql and
-- 02_seed_reference.sql, before the test scripts.
--
-- Also creates NOLOGIN roles used to simulate distinct authenticated
-- logins in the access/identity tests.  They are test objects only and
-- are never part of the production schema.
-- =====================================================================

SET client_min_messages = warning;
SET TIME ZONE 'UTC';

DROP SCHEMA IF EXISTS p4test CASCADE;
CREATE SCHEMA p4test;

CREATE TABLE p4test.results (
    result_id  integer GENERATED ALWAYS AS IDENTITY,
    test_id    varchar(40)  NOT NULL,
    category   varchar(20)  NOT NULL,
    label      varchar(300) NOT NULL,
    expected   text,
    actual     text,
    passed     boolean      NOT NULL,
    sqlstate   varchar(5),
    detail     text,
    created_at timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT pk_p4test_results PRIMARY KEY (result_id),
    CONSTRAINT ck_p4test_results_category
        CHECK (category IN ('POSITIVE', 'NEGATIVE', 'ACCESS', 'STRUCTURE', 'SECURITY'))
);

COMMENT ON TABLE p4test.results IS 'Person 4 test evidence. Test-only table, outside the 27-table production schema.';

CREATE OR REPLACE FUNCTION p4test.record(
    p_test_id  text,
    p_category text,
    p_label    text,
    p_passed   boolean,
    p_detail   text DEFAULT NULL
)
RETURNS void
LANGUAGE sql
AS $$
    INSERT INTO p4test.results (test_id, category, label, passed, detail)
    VALUES (p_test_id, p_category, p_label, p_passed, p_detail);
$$;

CREATE OR REPLACE FUNCTION p4test.record_security(
    p_test_id  text,
    p_label    text,
    p_expected text,
    p_actual   text,
    p_passed   boolean,
    p_sqlstate text DEFAULT NULL,
    p_detail   text DEFAULT NULL
)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
    INSERT INTO p4test.results
        (test_id, category, label, expected, actual, passed, sqlstate, detail)
    VALUES
        (p_test_id, 'SECURITY', p_label, p_expected, p_actual, p_passed, p_sqlstate, p_detail);
$$;

-- Test-only: let the simulated application sessions record their own
-- security evidence.  This grants no access to production objects.
GRANT USAGE ON SCHEMA p4test TO casesphere_app;
GRANT EXECUTE ON FUNCTION p4test.record_security(text, text, text, text, boolean, text, text)
    TO casesphere_app;

-- Removes all case data while preserving the reference/lookup seed.
-- TRUNCATE bypasses row triggers and handles the RESTRICT foreign keys;
-- RESTART IDENTITY makes repeated runs deterministic.
-- !!! DESTRUCTIVE WARNING !!!
-- reset_business_data() TRUNCATES ALL business tables and RESTARTS IDENTITY.
-- Tables truncated: ruling_action, ruling, document_version, document,
-- hearing_postponement, hearing, representation, case_participant, case_link,
-- panel_member, judge, lawyer, organization, person, party, chamber,
-- court_case, court.  Reference/lookup tables are NOT truncated.
-- NEVER run this (or 00_test_harness.sql) on a database containing Person 5
-- final project data. Use ONLY on a dedicated disposable Person 4 verification DB.
CREATE OR REPLACE FUNCTION p4test.reset_business_data()
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE 'DESTRUCTIVE: p4test.reset_business_data() truncating all business tables + RESTART IDENTITY. Use only on disposable test DB.';
    TRUNCATE TABLE
        ruling_action,
        ruling,
        document_version,
        document,
        hearing_postponement,
        hearing,
        representation,
        case_participant,
        case_link,
        panel_member,
        judge,
        lawyer,
        organization,
        person,
        party,
        chamber,
        court_case,
        court
    RESTART IDENTITY CASCADE;
END;
$$;

-- !!! DESTRUCTIVE WARNING (executes immediately below) !!!
-- Do NOT run 00_test_harness.sql against Person 5 integration/final-data DB.
SELECT p4test.reset_business_data();

-- Simulated authenticated logins.  NOLOGIN is sufficient because the
-- tests switch with SET SESSION AUTHORIZATION as the database owner, and
-- it keeps the test roles from being usable as real connection accounts.
-- Each login is a member of casesphere_app so it can SET ROLE for reads.
DO $$
DECLARE
    v_role text;
BEGIN
    FOREACH v_role IN ARRAY ARRAY[
        'p4_login_omar',
        'p4_login_sara',
        'p4_login_karim',
        'p4_login_judge',
        'p4_login_nadia',
        'p4_login_unmapped'
    ]
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_role) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', v_role);
        END IF;
        EXECUTE format('GRANT casesphere_app TO %I', v_role);
    END LOOP;
END;
$$;

-- Structural expectations of the harness itself.
DO $$
DECLARE
    v_schema boolean;
    v_table  boolean;
BEGIN
    SELECT EXISTS (SELECT 1 FROM information_schema.schemata WHERE schema_name = 'p4test')
    INTO v_schema;
    SELECT EXISTS (
        SELECT 1
        FROM information_schema.tables
        WHERE table_schema = 'p4test' AND table_name = 'results'
    ) INTO v_table;

    PERFORM p4test.record('HARNESS', 'STRUCTURE',
        'Test schema p4test exists', v_schema, NULL);
    PERFORM p4test.record('HARNESS', 'STRUCTURE',
        'Test results table p4test.results exists', v_table, NULL);
END;
$$;

\echo 'Test harness ready. p4test.results is empty except for harness checks.'
