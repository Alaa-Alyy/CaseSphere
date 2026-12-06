-- =====================================================================
-- CaseSphere — Person 4 schema and data validation
-- File: 06_validation_queries.sql
--
-- Read-only catalog checks plus database-level integrity checks against
-- the positive dataset.  Records STRUCTURE evidence in p4test.results and
-- prints the inventories used in the reports.
--
-- Run after 00_test_harness.sql and the positive/negative/access tests.
-- =====================================================================

SET client_min_messages = warning;
SET TIME ZONE 'UTC';

\echo ''
\echo '=== 1. The 27 relations ==='
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;

\echo ''
\echo '=== 2. Object counts ==='
SELECT
    (SELECT count(*) FROM information_schema.tables
      WHERE table_schema = 'public' AND table_type = 'BASE TABLE') AS base_tables,
    (SELECT count(*) FROM pg_constraint c
      JOIN pg_namespace n ON n.oid = c.connamespace
      WHERE n.nspname = 'public' AND c.contype = 'p') AS primary_keys,
    (SELECT count(*) FROM pg_constraint c
      JOIN pg_namespace n ON n.oid = c.connamespace
      WHERE n.nspname = 'public' AND c.contype = 'f') AS foreign_keys,
    (SELECT count(*) FROM pg_constraint c
      JOIN pg_namespace n ON n.oid = c.connamespace
      WHERE n.nspname = 'public' AND c.contype = 'u') AS unique_constraints,
    (SELECT count(*) FROM pg_constraint c
      JOIN pg_namespace n ON n.oid = c.connamespace
      WHERE n.nspname = 'public' AND c.contype = 'c') AS check_constraints,
    (SELECT count(*) FROM pg_indexes WHERE schemaname = 'public') AS indexes,
    (SELECT count(*) FROM pg_trigger t
      JOIN pg_class cl ON cl.oid = t.tgrelid
      JOIN pg_namespace n ON n.oid = cl.relnamespace
      WHERE n.nspname = 'public' AND NOT t.tgisinternal) AS triggers,
    (SELECT count(*) FROM pg_policies WHERE schemaname = 'public') AS rls_policies;

-- ---------------------------------------------------------------------
-- 2a. Assert exact inventory and record STRUCTURE evidence.
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_tables   integer;
    v_pk       integer;
    v_fk       integer;
    v_uq       integer;
    v_ck       integer;
    v_idx      integer;
    v_trg      integer;
    v_pol      integer;
    v_missing  text;
    v_extra    text;
    v_no_pk    integer;
BEGIN
    WITH expected(name) AS (VALUES
        ('case_link'), ('case_participant'), ('case_type'), ('chamber'),
        ('confidentiality_level'), ('court'), ('court_case'), ('court_level'),
        ('document'), ('document_type'), ('document_version'), ('hearing'),
        ('hearing_outcome'), ('hearing_postponement'), ('judge'), ('lawyer'),
        ('organization'), ('panel'), ('panel_member'), ('party'), ('person'),
        ('representation'), ('role_access'), ('role_type'), ('ruling'),
        ('ruling_action'), ('ruling_type'))
    SELECT string_agg(name, ', ' ORDER BY name)
    INTO v_missing
    FROM expected
    WHERE name NOT IN (
        SELECT table_name FROM information_schema.tables
        WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
    );

    WITH actual(name) AS (
        SELECT table_name FROM information_schema.tables
        WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
    ),
    expected(name) AS (VALUES
        ('case_link'), ('case_participant'), ('case_type'), ('chamber'),
        ('confidentiality_level'), ('court'), ('court_case'), ('court_level'),
        ('document'), ('document_type'), ('document_version'), ('hearing'),
        ('hearing_outcome'), ('hearing_postponement'), ('judge'), ('lawyer'),
        ('organization'), ('panel'), ('panel_member'), ('party'), ('person'),
        ('representation'), ('role_access'), ('role_type'), ('ruling'),
        ('ruling_action'), ('ruling_type'))
    SELECT string_agg(name, ', ' ORDER BY name)
    INTO v_extra
    FROM actual
    WHERE name NOT IN (SELECT name FROM expected);

    SELECT count(*) INTO v_tables FROM information_schema.tables
    WHERE table_schema = 'public' AND table_type = 'BASE TABLE';

    SELECT count(*) INTO v_pk FROM pg_constraint c
    JOIN pg_namespace n ON n.oid = c.connamespace
    WHERE n.nspname = 'public' AND c.contype = 'p';
    SELECT count(*) INTO v_fk FROM pg_constraint c
    JOIN pg_namespace n ON n.oid = c.connamespace
    WHERE n.nspname = 'public' AND c.contype = 'f';
    SELECT count(*) INTO v_uq FROM pg_constraint c
    JOIN pg_namespace n ON n.oid = c.connamespace
    WHERE n.nspname = 'public' AND c.contype = 'u';
    SELECT count(*) INTO v_ck FROM pg_constraint c
    JOIN pg_namespace n ON n.oid = c.connamespace
    WHERE n.nspname = 'public' AND c.contype = 'c';
    SELECT count(*) INTO v_idx FROM pg_indexes WHERE schemaname = 'public';
    SELECT count(*) INTO v_trg FROM pg_trigger t
    JOIN pg_class cl ON cl.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = cl.relnamespace
    WHERE n.nspname = 'public' AND NOT t.tgisinternal;
    SELECT count(*) INTO v_pol FROM pg_policies WHERE schemaname = 'public';

    SELECT count(*) INTO v_no_pk
    FROM information_schema.tables t
    WHERE t.table_schema = 'public'
      AND t.table_type = 'BASE TABLE'
      AND NOT EXISTS (
          SELECT 1
          FROM pg_constraint c
          JOIN pg_class cl ON cl.oid = c.conrelid
          JOIN pg_namespace n ON n.oid = cl.relnamespace
          WHERE n.nspname = 'public'
            AND cl.relname = t.table_name
            AND c.contype = 'p'
      );

    PERFORM p4test.record('SCHEMA', 'STRUCTURE',
        'Exactly the 27 Person 3 relations exist in public',
        v_tables = 27 AND v_missing IS NULL AND v_extra IS NULL,
        'tables=' || v_tables
        || '; missing=' || COALESCE(v_missing, 'none')
        || '; extra=' || COALESCE(v_extra, 'none'));

    PERFORM p4test.record('SCHEMA', 'STRUCTURE',
        'Every relation has a primary key', v_no_pk = 0,
        'relations without PK = ' || v_no_pk);

    PERFORM p4test.record('SCHEMA', 'STRUCTURE',
        'Constraint and index inventory',
        v_pk = 27 AND v_fk = 38 AND v_uq = 22 AND v_ck = 17 AND v_trg = 24 AND v_pol = 12,
        'PK=' || v_pk || ', FK=' || v_fk || ', UQ=' || v_uq
        || ', CHECK=' || v_ck || ', INDEX=' || v_idx
        || ', TRIGGER=' || v_trg || ', POLICY=' || v_pol);

    PERFORM p4test.record('SCHEMA', 'STRUCTURE',
        'All constraints are validated', 
        NOT EXISTS (
            SELECT 1 FROM pg_constraint c
            JOIN pg_namespace n ON n.oid = c.connamespace
            WHERE n.nspname = 'public' AND NOT c.convalidated
        ),
        'no NOT VALID constraints');
END;
$$;

\echo ''
\echo '=== 3. Constraints by type ==='
SELECT contype, count(*)
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname = 'public'
GROUP BY contype
ORDER BY contype;

\echo ''
\echo '=== 4. Foreign keys and their supporting indexes ==='
SELECT
    c.conrelid::regclass AS table_name,
    c.conname,
    EXISTS (
        SELECT 1
        FROM pg_index i
        WHERE i.indrelid = c.conrelid
          AND (SELECT array_agg(k ORDER BY k)
                 FROM unnest(i.indkey::int2[]) WITH ORDINALITY AS u(k, ord)
                WHERE ord <= array_length(c.conkey, 1))
              = (SELECT array_agg(k ORDER BY k) FROM unnest(c.conkey) AS k)
    ) AS has_covering_index
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname = 'public' AND c.contype = 'f'
ORDER BY 1, 2;

DO $$
DECLARE
    v_unindexed integer;
BEGIN
    SELECT count(*) INTO v_unindexed
    FROM pg_constraint c
    JOIN pg_namespace n ON n.oid = c.connamespace
    WHERE n.nspname = 'public' AND c.contype = 'f'
      AND NOT EXISTS (
          SELECT 1 FROM pg_index i
          WHERE i.indrelid = c.conrelid
            AND (SELECT array_agg(k ORDER BY k)
                   FROM unnest(i.indkey::int2[]) WITH ORDINALITY AS u(k, ord)
                  WHERE ord <= array_length(c.conkey, 1))
                = (SELECT array_agg(k ORDER BY k) FROM unnest(c.conkey) AS k)
      );

    PERFORM p4test.record('SCHEMA', 'STRUCTURE',
        'Every foreign key has a covering index', v_unindexed = 0,
        'unindexed foreign keys = ' || v_unindexed);
END;
$$;

\echo ''
\echo '=== 5. Triggers ==='
SELECT cl.relname AS table_name, t.tgname,
       CASE WHEN t.tgdeferrable THEN 'DEFERRABLE' ELSE 'IMMEDIATE' END AS timing
FROM pg_trigger t
JOIN pg_class cl ON cl.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = cl.relnamespace
WHERE n.nspname = 'public' AND NOT t.tgisinternal
ORDER BY cl.relname, t.tgname;

\echo ''
\echo '=== 6. Row-level security ==='
SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled,
       c.relforcerowsecurity AS forced
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relrowsecurity
ORDER BY c.relname;

SELECT tablename, policyname, cmd, roles, qual
FROM pg_policies
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

\echo ''
\echo '=== 7. SECURITY DEFINER helpers ==='
SELECT p.proname,
       p.prosecdef AS security_definer,
       pg_get_userbyid(p.proowner) AS owner,
       p.proconfig
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.prosecdef
ORDER BY p.proname;

\echo ''
\echo '=== 8. Application role ==='
SELECT rolname, rolcanlogin, rolsuper, rolbypassrls
FROM pg_roles
WHERE rolname = 'casesphere_app';

\echo ''
\echo '=== 9. Reference data ==='
SELECT 'court_level' AS family, count(*) FROM court_level
UNION ALL SELECT 'confidentiality_level', count(*) FROM confidentiality_level
UNION ALL SELECT 'role_type', count(*) FROM role_type
UNION ALL SELECT 'case_type', count(*) FROM case_type
UNION ALL SELECT 'hearing_outcome', count(*) FROM hearing_outcome
UNION ALL SELECT 'document_type', count(*) FROM document_type
UNION ALL SELECT 'ruling_type', count(*) FROM ruling_type
UNION ALL SELECT 'role_access', count(*) FROM role_access
ORDER BY family;

SELECT rt.role_code, rt.role_category,
       string_agg(cl.level_code, ', ' ORDER BY cl.rank_no) AS levels
FROM role_type rt
JOIN role_access ra ON ra.role_type_id = rt.role_type_id
JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
GROUP BY rt.role_code, rt.role_category
ORDER BY rt.role_code;

\echo ''
\echo '=== 10. Database-level business-rule integrity (all must be 0) ==='
SELECT 'BR1 bad appeals' AS check_name, count(*) AS violations
FROM case_link
WHERE link_type = 'APPEAL'
  AND fn_case_court_rank(to_case_id) <= fn_case_court_rank(from_case_id)
UNION ALL
SELECT 'BR2 used panel not exactly one presiding', count(*)
FROM panel p
WHERE (EXISTS (SELECT 1 FROM hearing h WHERE h.panel_id = p.panel_id)
    OR EXISTS (SELECT 1 FROM ruling r WHERE r.panel_id = p.panel_id))
  AND (SELECT count(*) FROM panel_member pm
       WHERE pm.panel_id = p.panel_id AND pm.is_presiding) <> 1
UNION ALL
SELECT 'BR3 outcome/status mismatch', count(*)
FROM hearing
WHERE (status = 'HELD') <> (hearing_outcome_id IS NOT NULL)
UNION ALL
SELECT 'BR4 non-PARTY participant role', count(*)
FROM case_participant cp
JOIN role_type rt ON rt.role_type_id = cp.role_type_id
WHERE rt.role_category <> 'PARTY'
UNION ALL
SELECT 'BR5 cross-case document filer', count(*)
FROM document d
JOIN case_participant cp ON cp.participant_id = d.filed_by_participant_id
WHERE cp.case_id <> d.case_id
UNION ALL
SELECT 'BR6 self case link', count(*)
FROM case_link WHERE from_case_id = to_case_id
UNION ALL
SELECT 'BR7 ruling without supporting hearing', count(*)
FROM ruling r
WHERE NOT EXISTS (
    SELECT 1 FROM hearing h
    WHERE h.case_id = r.case_id AND h.panel_id = r.panel_id)
UNION ALL
SELECT 'BR8 participant outside case life', count(*)
FROM case_participant cp
JOIN court_case cc ON cc.case_id = cp.case_id
WHERE cp.start_date < cc.filing_date
   OR (cp.end_date IS NOT NULL AND cp.end_date < cp.start_date)
   OR (cp.end_date IS NOT NULL AND cc.closed_date IS NOT NULL
       AND cp.end_date > cc.closed_date)
UNION ALL
SELECT 'BR9 judge is a participant', count(*)
FROM case_participant cp
WHERE fn_is_judge_of_case(cp.party_id, cp.case_id)
UNION ALL
SELECT 'BR10 MERGE/SPLIT cycles', count(*)
FROM (
    WITH RECURSIVE edges AS (
        SELECT from_case_id AS src, to_case_id AS dst
        FROM case_link
        WHERE link_type IN ('MERGE', 'SPLIT')
    ),
    reach(src, node) AS (
        SELECT src, dst FROM edges
        UNION
        SELECT r.src, e.dst
        FROM reach r JOIN edges e ON e.src = r.node
    )
    SELECT DISTINCT src FROM reach WHERE src = node
) cycle_check
UNION ALL
SELECT 'R9 bare or double-subtype parties', count(*)
FROM party p
WHERE (SELECT count(*) FROM person pe WHERE pe.party_id = p.party_id)
    + (SELECT count(*) FROM organization o WHERE o.party_id = p.party_id) <> 1
ORDER BY check_name;

-- ---------------------------------------------------------------------
-- 10a. Record the integrity results.
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_br1  integer;
    v_br2  integer;
    v_br3  integer;
    v_br4  integer;
    v_br5  integer;
    v_br6  integer;
    v_br7  integer;
    v_br8  integer;
    v_br9  integer;
    v_br10 integer;
    v_r9   integer;
BEGIN
    SELECT count(*) INTO v_br1 FROM case_link
    WHERE link_type = 'APPEAL'
      AND fn_case_court_rank(to_case_id) <= fn_case_court_rank(from_case_id);

    SELECT count(*) INTO v_br2 FROM panel p
    WHERE (EXISTS (SELECT 1 FROM hearing h WHERE h.panel_id = p.panel_id)
        OR EXISTS (SELECT 1 FROM ruling r WHERE r.panel_id = p.panel_id))
      AND (SELECT count(*) FROM panel_member pm
           WHERE pm.panel_id = p.panel_id AND pm.is_presiding) <> 1;

    SELECT count(*) INTO v_br3 FROM hearing
    WHERE (status = 'HELD') <> (hearing_outcome_id IS NOT NULL);

    SELECT count(*) INTO v_br4 FROM case_participant cp
    JOIN role_type rt ON rt.role_type_id = cp.role_type_id
    WHERE rt.role_category <> 'PARTY';

    SELECT count(*) INTO v_br5 FROM document d
    JOIN case_participant cp ON cp.participant_id = d.filed_by_participant_id
    WHERE cp.case_id <> d.case_id;

    SELECT count(*) INTO v_br6 FROM case_link
    WHERE from_case_id = to_case_id;

    SELECT count(*) INTO v_br7 FROM ruling r
    WHERE NOT EXISTS (
        SELECT 1 FROM hearing h
        WHERE h.case_id = r.case_id AND h.panel_id = r.panel_id);

    SELECT count(*) INTO v_br8 FROM case_participant cp
    JOIN court_case cc ON cc.case_id = cp.case_id
    WHERE cp.start_date < cc.filing_date
       OR (cp.end_date IS NOT NULL AND cp.end_date < cp.start_date)
       OR (cp.end_date IS NOT NULL AND cc.closed_date IS NOT NULL
           AND cp.end_date > cc.closed_date);

    SELECT count(*) INTO v_br9 FROM case_participant cp
    WHERE fn_is_judge_of_case(cp.party_id, cp.case_id);

    WITH RECURSIVE edges AS (
        SELECT from_case_id AS src, to_case_id AS dst
        FROM case_link
        WHERE link_type IN ('MERGE', 'SPLIT')
    ),
    reach(src, node) AS (
        SELECT src, dst FROM edges
        UNION
        SELECT r.src, e.dst
        FROM reach r JOIN edges e ON e.src = r.node
    )
    SELECT count(*) INTO v_br10 FROM (
        SELECT DISTINCT src FROM reach WHERE src = node
    ) c;

    SELECT count(*) INTO v_r9 FROM party p
    WHERE (SELECT count(*) FROM person pe WHERE pe.party_id = p.party_id)
        + (SELECT count(*) FROM organization o WHERE o.party_id = p.party_id) <> 1;

    PERFORM p4test.record('BR1', 'STRUCTURE', 'Stored appeals all satisfy BR1', v_br1 = 0, 'violations=' || v_br1);
    PERFORM p4test.record('BR2', 'STRUCTURE', 'Stored used panels all satisfy BR2', v_br2 = 0, 'violations=' || v_br2);
    PERFORM p4test.record('BR3', 'STRUCTURE', 'Stored hearings all satisfy BR3', v_br3 = 0, 'violations=' || v_br3);
    PERFORM p4test.record('BR4', 'STRUCTURE', 'Stored participants all satisfy BR4', v_br4 = 0, 'violations=' || v_br4);
    PERFORM p4test.record('BR5', 'STRUCTURE', 'Stored documents all satisfy BR5', v_br5 = 0, 'violations=' || v_br5);
    PERFORM p4test.record('BR6', 'STRUCTURE', 'Stored links all satisfy BR6', v_br6 = 0, 'violations=' || v_br6);
    PERFORM p4test.record('BR7', 'STRUCTURE', 'Stored rulings all satisfy BR7', v_br7 = 0, 'violations=' || v_br7);
    PERFORM p4test.record('BR8', 'STRUCTURE', 'Stored participants all satisfy BR8', v_br8 = 0, 'violations=' || v_br8);
    PERFORM p4test.record('BR9', 'STRUCTURE', 'Stored data has no judge conflict', v_br9 = 0, 'violations=' || v_br9);
    PERFORM p4test.record('BR10', 'STRUCTURE', 'Stored MERGE/SPLIT graph is acyclic', v_br10 = 0, 'violations=' || v_br10);
    PERFORM p4test.record('R9', 'STRUCTURE', 'Stored parties are total and disjoint', v_r9 = 0, 'violations=' || v_r9);
END;
$$;

\echo ''
\echo '=== 11. Working BR11 matrix (P2 v1.3) ==='
SELECT
    EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
            JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
            WHERE rt.role_code = 'JUDGE' AND cl.level_code = 'SEALED') AS judge_sealed,
    EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
            JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
            WHERE rt.role_code = 'LAWYER' AND cl.level_code = 'SEALED') AS lawyer_sealed,
    EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
            JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
            WHERE rt.role_code = 'WITNESS' AND cl.level_code = 'PUBLIC') AS witness_public,
    NOT EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
            JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
            WHERE rt.role_code = 'WITNESS' AND cl.level_code IN ('RESTRICTED','CONFIDENTIAL','SEALED')) AS witness_only_public;

DO $$
DECLARE
    v_roles_without_access integer;
    v_judge_sealed boolean;
    v_lawyer_sealed boolean;
    v_witness_public boolean;
    v_witness_only_public boolean;
    v_judge_all4 boolean;
    v_lawyer_all4 boolean;
BEGIN
    SELECT count(*) INTO v_roles_without_access
    FROM role_type rt
    WHERE NOT EXISTS (SELECT 1 FROM role_access ra WHERE ra.role_type_id = rt.role_type_id);

    SELECT EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
        JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
        WHERE rt.role_code = 'JUDGE' AND cl.level_code = 'SEALED') INTO v_judge_sealed;
    SELECT EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
        JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
        WHERE rt.role_code = 'LAWYER' AND cl.level_code = 'SEALED') INTO v_lawyer_sealed;
    SELECT EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
        JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
        WHERE rt.role_code = 'WITNESS' AND cl.level_code = 'PUBLIC') INTO v_witness_public;
    SELECT NOT EXISTS (SELECT 1 FROM role_access ra JOIN role_type rt ON rt.role_type_id = ra.role_type_id
        JOIN confidentiality_level cl ON cl.confidentiality_level_id = ra.confidentiality_level_id
        WHERE rt.role_code = 'WITNESS' AND cl.level_code IN ('RESTRICTED','CONFIDENTIAL','SEALED')) INTO v_witness_only_public;
    SELECT count(*) = 4 INTO v_judge_all4 FROM role_access ra JOIN role_type rt ON rt.role_type_id=ra.role_type_id WHERE rt.role_code='JUDGE';
    SELECT count(*) = 4 INTO v_lawyer_all4 FROM role_access ra JOIN role_type rt ON rt.role_type_id=ra.role_type_id WHERE rt.role_code='LAWYER';

    PERFORM p4test.record('BR11', 'STRUCTURE',
        'Every role type has at least one access grant',
        v_roles_without_access = 0,
        'roles without grants = ' || v_roles_without_access);
    PERFORM p4test.record('BR11', 'STRUCTURE',
        'P2 v1.3 sourced facts present (JUDGE/LAWYER SEALED; WITNESS not SEALED)',
        v_judge_sealed AND v_lawyer_sealed AND v_witness_only_public,
        'JUDGE/LAWYER SEALED=true, WITNESS only PUBLIC=' || v_witness_only_public);
    PERFORM p4test.record('BR11', 'STRUCTURE',
        'P2 v1.3 matrix: WITNESS is PUBLIC only',
        v_witness_public AND v_witness_only_public,
        'WITNESS PUBLIC=' || v_witness_public || ' only_public=' || v_witness_only_public);
    PERFORM p4test.record('BR11', 'STRUCTURE',
        'P2 v1.3 matrix: JUDGE and LAWYER have all four levels',
        v_judge_all4 AND v_lawyer_all4,
        'JUDGE all4=' || v_judge_all4 || ' LAWYER all4=' || v_lawyer_all4);
END;
$$;

\echo ''
\echo '=== 12. Result summary ==='
SELECT category, count(*) AS total,
       count(*) FILTER (WHERE passed) AS passed,
       count(*) FILTER (WHERE NOT passed) AS failed
FROM p4test.results
GROUP BY category
ORDER BY category;

SELECT count(*) AS total_checks,
       count(*) FILTER (WHERE passed) AS passed,
       count(*) FILTER (WHERE NOT passed) AS failed
FROM p4test.results;

\echo ''
\echo '=== 13. Failures (empty means all passed) ==='
SELECT result_id, test_id, category, label, detail
FROM p4test.results
WHERE NOT passed
ORDER BY result_id;
