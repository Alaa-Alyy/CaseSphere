-- =====================================================================
-- CaseSphere — Court Case Registry
-- Person 4 — Physical schema for PostgreSQL 16
-- File: 01_schema.sql
--
-- Source of truth:
--   Person 3, "Logical Model and Normalization Final" (27 relations)
--   Person 2 v1.3 handoff (working business-rule interpretations)
--   Person 1, "Court Registry - Analysis v4" (BR1-BR11)
--
-- Scope:
--   * 27 logical relations, no invented entities and no removed attributes.
--   * PK, FK, composite FK, UNIQUE, CHECK and NOT NULL constraints.
--   * Secondary indexes for important FK / relationship paths.
--   * Business-rule functions and triggers (BR1-BR11 plus R9 totality).
--   * Access-control helper functions and authorized views (BR11).
--
-- Run against an EMPTY database.  The script ends with a 27-table check.
-- =====================================================================

SET client_min_messages = warning;

BEGIN;

-- =====================================================================
-- SECTION 1 — LOOKUP RELATIONS
-- =====================================================================

CREATE TABLE court_level (
    court_level_id integer GENERATED ALWAYS AS IDENTITY,
    rank_no        integer      NOT NULL,
    level_name     varchar(100) NOT NULL,
    CONSTRAINT pk_court_level PRIMARY KEY (court_level_id),
    CONSTRAINT uq_court_level_rank_no UNIQUE (rank_no),
    CONSTRAINT uq_court_level_level_name UNIQUE (level_name)
);
COMMENT ON TABLE court_level IS 'Ranked court hierarchy; rank_no drives BR1 (appeal must go to a strictly higher level).';

CREATE TABLE confidentiality_level (
    confidentiality_level_id integer GENERATED ALWAYS AS IDENTITY,
    level_code               varchar(20) NOT NULL,
    rank_no                  smallint    NOT NULL,
    CONSTRAINT pk_confidentiality_level PRIMARY KEY (confidentiality_level_id),
    CONSTRAINT uq_confidentiality_level_code UNIQUE (level_code),
    CONSTRAINT uq_confidentiality_level_rank UNIQUE (rank_no),
    CONSTRAINT ck_confidentiality_level_rank CHECK (rank_no BETWEEN 0 AND 3)
);
COMMENT ON TABLE confidentiality_level IS 'Four ranked levels: PUBLIC 0, RESTRICTED 1, CONFIDENTIAL 2, SEALED 3.';

CREATE TABLE role_type (
    role_type_id  integer GENERATED ALWAYS AS IDENTITY,
    role_code     varchar(20) NOT NULL,
    role_category varchar(10) NOT NULL,
    CONSTRAINT pk_role_type PRIMARY KEY (role_type_id),
    CONSTRAINT uq_role_type_code UNIQUE (role_code),
    CONSTRAINT ck_role_type_category CHECK (role_category IN ('PARTY', 'JUDICIAL', 'LEGAL'))
);
COMMENT ON TABLE role_type IS 'Role codes and categories. JUDICIAL and LEGAL roles may not be Case Participant roles (BR4).';

CREATE TABLE case_type (
    case_type_id integer GENERATED ALWAYS AS IDENTITY,
    type_code    varchar(30)  NOT NULL,
    type_name    varchar(150) NOT NULL,
    CONSTRAINT pk_case_type PRIMARY KEY (case_type_id),
    CONSTRAINT uq_case_type_code UNIQUE (type_code)
);

CREATE TABLE hearing_outcome (
    hearing_outcome_id integer GENERATED ALWAYS AS IDENTITY,
    outcome_code       varchar(30)  NOT NULL,
    outcome_name       varchar(150) NOT NULL,
    CONSTRAINT pk_hearing_outcome PRIMARY KEY (hearing_outcome_id),
    CONSTRAINT uq_hearing_outcome_code UNIQUE (outcome_code)
);

CREATE TABLE document_type (
    document_type_id integer GENERATED ALWAYS AS IDENTITY,
    type_code        varchar(30)  NOT NULL,
    type_name        varchar(150) NOT NULL,
    CONSTRAINT pk_document_type PRIMARY KEY (document_type_id),
    CONSTRAINT uq_document_type_code UNIQUE (type_code)
);

CREATE TABLE ruling_type (
    ruling_type_id integer GENERATED ALWAYS AS IDENTITY,
    type_code      varchar(30)  NOT NULL,
    type_name      varchar(150) NOT NULL,
    CONSTRAINT pk_ruling_type PRIMARY KEY (ruling_type_id),
    CONSTRAINT uq_ruling_type_code UNIQUE (type_code)
);

-- =====================================================================
-- SECTION 2 — COURT AND INSTITUTIONAL STRUCTURE
-- =====================================================================

CREATE TABLE court (
    court_id       integer GENERATED ALWAYS AS IDENTITY,
    court_level_id integer      NOT NULL,
    court_name     varchar(200) NOT NULL,
    CONSTRAINT pk_court PRIMARY KEY (court_id),
    CONSTRAINT uq_court_name UNIQUE (court_name),
    CONSTRAINT fk_court_court_level FOREIGN KEY (court_level_id)
        REFERENCES court_level (court_level_id) ON DELETE RESTRICT
);
COMMENT ON TABLE court IS 'A court belongs to exactly one court level (R1).';

CREATE TABLE chamber (
    chamber_id     integer GENERATED ALWAYS AS IDENTITY,
    court_id       integer      NOT NULL,
    chamber_name   varchar(150) NOT NULL,
    specialization varchar(150) NOT NULL,
    CONSTRAINT pk_chamber PRIMARY KEY (chamber_id),
    CONSTRAINT uq_chamber_court_name UNIQUE (court_id, chamber_name),
    CONSTRAINT fk_chamber_court FOREIGN KEY (court_id)
        REFERENCES court (court_id) ON DELETE RESTRICT
);
COMMENT ON TABLE chamber IS 'A specialized division inside one court (R2).';

CREATE TABLE panel (
    panel_id     integer GENERATED ALWAYS AS IDENTITY,
    chamber_id   integer NOT NULL,
    panel_no     integer NOT NULL,
    formed_on    date    NOT NULL,
    dissolved_on date    NULL,
    CONSTRAINT pk_panel PRIMARY KEY (panel_id),
    CONSTRAINT uq_panel_chamber_no UNIQUE (chamber_id, panel_no),
    CONSTRAINT fk_panel_chamber FOREIGN KEY (chamber_id)
        REFERENCES chamber (chamber_id) ON DELETE RESTRICT,
    CONSTRAINT ck_panel_dissolved_on CHECK (dissolved_on IS NULL OR dissolved_on >= formed_on)
);
COMMENT ON TABLE panel IS 'A bench of judges formed in one chamber (R3). Membership is assumed fixed for the panel period (Person 2 C-5).';

-- =====================================================================
-- SECTION 3 — PARTIES AND PROFESSIONAL ROLES
-- =====================================================================

CREATE TABLE party (
    party_id   integer GENERATED ALWAYS AS IDENTITY,
    party_kind varchar(1) NOT NULL,
    CONSTRAINT pk_party PRIMARY KEY (party_id),
    CONSTRAINT ck_party_kind CHECK (party_kind IN ('P', 'O'))
);
COMMENT ON TABLE party IS 'Total, disjoint supertype: every party is exactly one person or one organization (R9). Enforced by triggers and a deferred totality check.';

CREATE TABLE person (
    party_id    integer      NOT NULL,
    national_id varchar(50)  NOT NULL,
    full_name   varchar(200) NOT NULL,
    CONSTRAINT pk_person PRIMARY KEY (party_id),
    CONSTRAINT uq_person_national_id UNIQUE (national_id),
    CONSTRAINT fk_person_party FOREIGN KEY (party_id)
        REFERENCES party (party_id) ON DELETE CASCADE
);
COMMENT ON TABLE person IS 'Natural person subtype of party (R9).';

CREATE TABLE organization (
    party_id        integer      NOT NULL,
    registration_no varchar(50)  NOT NULL,
    org_name        varchar(200) NOT NULL,
    CONSTRAINT pk_organization PRIMARY KEY (party_id),
    CONSTRAINT uq_organization_registration_no UNIQUE (registration_no),
    CONSTRAINT fk_organization_party FOREIGN KEY (party_id)
        REFERENCES party (party_id) ON DELETE CASCADE
);
COMMENT ON TABLE organization IS 'Legal body subtype of party (R9); may be a party or a law firm.';

CREATE TABLE judge (
    party_id     integer     NOT NULL,
    judge_code   varchar(30) NOT NULL,
    appointed_on date        NOT NULL,
    retired_on   date        NULL,
    CONSTRAINT pk_judge PRIMARY KEY (party_id),
    CONSTRAINT uq_judge_code UNIQUE (judge_code),
    CONSTRAINT fk_judge_person FOREIGN KEY (party_id)
        REFERENCES person (party_id) ON DELETE CASCADE,
    CONSTRAINT ck_judge_retired_on CHECK (retired_on IS NULL OR retired_on > appointed_on)
);
COMMENT ON TABLE judge IS 'A person in judicial capacity (R10). A judge reaches a case through Panel Membership, never as a Case Participant.';

CREATE TABLE lawyer (
    party_id      integer     NOT NULL,
    bar_no        varchar(30) NOT NULL,
    firm_party_id integer     NULL,
    CONSTRAINT pk_lawyer PRIMARY KEY (party_id),
    CONSTRAINT uq_lawyer_bar_no UNIQUE (bar_no),
    CONSTRAINT fk_lawyer_person FOREIGN KEY (party_id)
        REFERENCES person (party_id) ON DELETE CASCADE,
    CONSTRAINT fk_lawyer_firm FOREIGN KEY (firm_party_id)
        REFERENCES organization (party_id) ON DELETE RESTRICT
);
COMMENT ON TABLE lawyer IS 'A person in legal-representative capacity (R11), optionally belonging to a firm (R12).';

CREATE TABLE panel_member (
    panel_id     integer NOT NULL,
    judge_id     integer NOT NULL,
    is_presiding boolean NOT NULL DEFAULT false,
    CONSTRAINT pk_panel_member PRIMARY KEY (panel_id, judge_id),
    CONSTRAINT fk_panel_member_panel FOREIGN KEY (panel_id)
        REFERENCES panel (panel_id) ON DELETE RESTRICT,
    CONSTRAINT fk_panel_member_judge FOREIGN KEY (judge_id)
        REFERENCES judge (party_id) ON DELETE RESTRICT
);
COMMENT ON TABLE panel_member IS 'One judge seat on one panel (R4/R5). At most one presiding member is enforced by a partial unique index; at least one before use is enforced by triggers (BR2).';
COMMENT ON COLUMN panel_member.judge_id IS 'Role-named FK exception: judge_id references judge.party_id.';

-- =====================================================================
-- SECTION 4 — CASES AND PARTICIPANTS
-- =====================================================================

CREATE TABLE court_case (
    case_id                  integer GENERATED ALWAYS AS IDENTITY,
    case_number              varchar(50)  NOT NULL,
    chamber_id               integer      NOT NULL,
    case_type_id             integer      NOT NULL,
    confidentiality_level_id integer      NOT NULL,
    title                    varchar(300) NOT NULL,
    filing_date              date         NOT NULL,
    closed_date              date         NULL,
    CONSTRAINT pk_court_case PRIMARY KEY (case_id),
    CONSTRAINT uq_court_case_number UNIQUE (case_number),
    CONSTRAINT fk_court_case_chamber FOREIGN KEY (chamber_id)
        REFERENCES chamber (chamber_id) ON DELETE RESTRICT,
    CONSTRAINT fk_court_case_case_type FOREIGN KEY (case_type_id)
        REFERENCES case_type (case_type_id) ON DELETE RESTRICT,
    CONSTRAINT fk_court_case_confidentiality FOREIGN KEY (confidentiality_level_id)
        REFERENCES confidentiality_level (confidentiality_level_id) ON DELETE RESTRICT,
    CONSTRAINT ck_court_case_closed_date CHECK (closed_date IS NULL OR closed_date >= filing_date)
);
COMMENT ON TABLE court_case IS 'One matter filed before one chamber (R6). closed_date NULL means the case is open; reopening is outside this iteration (BR8).';

CREATE TABLE case_link (
    from_case_id integer     NOT NULL,
    to_case_id   integer     NOT NULL,
    link_type    varchar(10) NOT NULL,
    link_date    date        NOT NULL,
    CONSTRAINT pk_case_link PRIMARY KEY (from_case_id, to_case_id, link_type),
    CONSTRAINT fk_case_link_from_case FOREIGN KEY (from_case_id)
        REFERENCES court_case (case_id) ON DELETE RESTRICT,
    CONSTRAINT fk_case_link_to_case FOREIGN KEY (to_case_id)
        REFERENCES court_case (case_id) ON DELETE RESTRICT,
    CONSTRAINT ck_case_link_type CHECK (link_type IN ('APPEAL', 'RETRIAL', 'MERGE', 'SPLIT')),
    CONSTRAINT ck_case_link_distinct CHECK (from_case_id <> to_case_id)
);
COMMENT ON TABLE case_link IS 'Dated typed link between two cases (R7/R8). For MERGE, source is the absorbed case and target survives; for SPLIT, source is the original and targets are the new cases.';
COMMENT ON COLUMN case_link.from_case_id IS 'Role-named FK exception: source case of the link.';
COMMENT ON COLUMN case_link.to_case_id IS 'Role-named FK exception: target case of the link.';

CREATE TABLE case_participant (
    participant_id integer GENERATED ALWAYS AS IDENTITY,
    case_id        integer NOT NULL,
    party_id       integer NOT NULL,
    role_type_id   integer NOT NULL,
    start_date     date    NOT NULL,
    end_date       date    NULL,
    CONSTRAINT pk_case_participant PRIMARY KEY (participant_id),
    CONSTRAINT uq_case_participant_business UNIQUE (case_id, party_id, role_type_id, start_date),
    -- Required only so the composite document-filer FK has a matching unique key.
    CONSTRAINT uq_case_participant_id_case UNIQUE (participant_id, case_id),
    CONSTRAINT fk_case_participant_case FOREIGN KEY (case_id)
        REFERENCES court_case (case_id) ON DELETE RESTRICT,
    CONSTRAINT fk_case_participant_party FOREIGN KEY (party_id)
        REFERENCES party (party_id) ON DELETE RESTRICT,
    CONSTRAINT fk_case_participant_role FOREIGN KEY (role_type_id)
        REFERENCES role_type (role_type_id) ON DELETE RESTRICT,
    CONSTRAINT ck_case_participant_dates CHECK (end_date IS NULL OR end_date >= start_date)
);
COMMENT ON TABLE case_participant IS 'One party in one case under one role type for one period (R13-R15). A second role in the same case is a second row.';

CREATE TABLE representation (
    participant_id integer NOT NULL,
    lawyer_id      integer NOT NULL,
    start_date     date    NOT NULL,
    end_date       date    NULL,
    CONSTRAINT pk_representation PRIMARY KEY (participant_id, lawyer_id, start_date),
    CONSTRAINT fk_representation_participant FOREIGN KEY (participant_id)
        REFERENCES case_participant (participant_id) ON DELETE RESTRICT,
    CONSTRAINT fk_representation_lawyer FOREIGN KEY (lawyer_id)
        REFERENCES lawyer (party_id) ON DELETE RESTRICT,
    CONSTRAINT ck_representation_dates CHECK (end_date IS NULL OR end_date >= start_date)
);
COMMENT ON TABLE representation IS 'One lawyer representing one case participant for one period (R16/R17).';

-- =====================================================================
-- SECTION 5 — HEARINGS AND POSTPONEMENTS
-- =====================================================================

CREATE TABLE hearing (
    hearing_id         integer GENERATED ALWAYS AS IDENTITY,
    case_id            integer     NOT NULL,
    panel_id           integer     NOT NULL,
    scheduled_at       timestamptz NOT NULL,
    status             varchar(10) NOT NULL,
    hearing_outcome_id integer     NULL,
    CONSTRAINT pk_hearing PRIMARY KEY (hearing_id),
    CONSTRAINT uq_hearing_case_scheduled UNIQUE (case_id, scheduled_at),
    CONSTRAINT fk_hearing_case FOREIGN KEY (case_id)
        REFERENCES court_case (case_id) ON DELETE RESTRICT,
    CONSTRAINT fk_hearing_panel FOREIGN KEY (panel_id)
        REFERENCES panel (panel_id) ON DELETE RESTRICT,
    CONSTRAINT fk_hearing_outcome FOREIGN KEY (hearing_outcome_id)
        REFERENCES hearing_outcome (hearing_outcome_id) ON DELETE RESTRICT,
    CONSTRAINT ck_hearing_status CHECK (status IN ('SCHEDULED', 'HELD', 'CANCELLED')),
    -- BR3: an outcome exists if and only if the hearing was held.
    CONSTRAINT ck_hearing_outcome_iff_held CHECK ((status = 'HELD') = (hearing_outcome_id IS NOT NULL))
);
COMMENT ON TABLE hearing IS 'One sitting of one case before one panel (R18/R19). The original scheduled_at is retained; postponements record each move.';

CREATE TABLE hearing_postponement (
    hearing_id      integer     NOT NULL,
    postponement_no integer     NOT NULL,
    postponed_from  timestamptz NOT NULL,
    new_date        timestamptz NOT NULL,
    reason          text        NOT NULL,
    decision_date   date        NOT NULL,
    CONSTRAINT pk_hearing_postponement PRIMARY KEY (hearing_id, postponement_no),
    CONSTRAINT fk_hearing_postponement_hearing FOREIGN KEY (hearing_id)
        REFERENCES hearing (hearing_id) ON DELETE RESTRICT,
    CONSTRAINT ck_hearing_postponement_no CHECK (postponement_no > 0),
    -- Data-quality rule; the stricter chain rule is an open team decision (D-O10 / audit D-15).
    CONSTRAINT ck_hearing_postponement_dates CHECK (new_date > postponed_from)
);
COMMENT ON TABLE hearing_postponement IS 'One deferral event of one hearing (R20). A hearing postponed three times has three rows, not a counter.';

-- =====================================================================
-- SECTION 6 — DOCUMENTS AND DOCUMENT VERSIONS
-- =====================================================================

CREATE TABLE document (
    document_id              integer GENERATED ALWAYS AS IDENTITY,
    case_id                  integer     NOT NULL,
    document_no              varchar(50) NOT NULL,
    title                    varchar(300) NOT NULL,
    document_type_id         integer     NOT NULL,
    confidentiality_level_id integer     NOT NULL,
    filed_by_participant_id  integer     NOT NULL,
    CONSTRAINT pk_document PRIMARY KEY (document_id),
    CONSTRAINT uq_document_case_no UNIQUE (case_id, document_no),
    CONSTRAINT fk_document_case FOREIGN KEY (case_id)
        REFERENCES court_case (case_id) ON DELETE RESTRICT,
    CONSTRAINT fk_document_type FOREIGN KEY (document_type_id)
        REFERENCES document_type (document_type_id) ON DELETE RESTRICT,
    CONSTRAINT fk_document_confidentiality FOREIGN KEY (confidentiality_level_id)
        REFERENCES confidentiality_level (confidentiality_level_id) ON DELETE RESTRICT,
    -- BR5: the filer and the document must belong to the same case.
    CONSTRAINT fk_document_filer_same_case FOREIGN KEY (filed_by_participant_id, case_id)
        REFERENCES case_participant (participant_id, case_id) ON DELETE RESTRICT
);
COMMENT ON TABLE document IS 'One filing in one case by one participant of that case (R21/R22). The composite FK implements BR5.';
COMMENT ON COLUMN document.filed_by_participant_id IS 'Composite FK with case_id to case_participant(participant_id, case_id); prevents a filer from another case.';

CREATE TABLE document_version (
    document_id           integer NOT NULL,
    version_no            integer NOT NULL,
    created_by_person_id  integer NOT NULL,
    CONSTRAINT pk_document_version PRIMARY KEY (document_id, version_no),
    CONSTRAINT fk_document_version_document FOREIGN KEY (document_id)
        REFERENCES document (document_id) ON DELETE RESTRICT,
    CONSTRAINT fk_document_version_author FOREIGN KEY (created_by_person_id)
        REFERENCES person (party_id) ON DELETE RESTRICT,
    CONSTRAINT ck_document_version_no CHECK (version_no > 0)
);
COMMENT ON TABLE document_version IS 'One numbered revision of a document, created by one person (R23/R24).';

-- =====================================================================
-- SECTION 7 — RULINGS AND RULING ACTIONS
-- =====================================================================

CREATE TABLE ruling (
    ruling_id     integer GENERATED ALWAYS AS IDENTITY,
    case_id       integer NOT NULL,
    panel_id      integer NOT NULL,
    ruling_type_id integer NOT NULL,
    summary       text    NOT NULL,
    document_id   integer NULL,
    CONSTRAINT pk_ruling PRIMARY KEY (ruling_id),
    CONSTRAINT uq_ruling_document UNIQUE (document_id),
    CONSTRAINT fk_ruling_case FOREIGN KEY (case_id)
        REFERENCES court_case (case_id) ON DELETE RESTRICT,
    CONSTRAINT fk_ruling_panel FOREIGN KEY (panel_id)
        REFERENCES panel (panel_id) ON DELETE RESTRICT,
    CONSTRAINT fk_ruling_type FOREIGN KEY (ruling_type_id)
        REFERENCES ruling_type (ruling_type_id) ON DELETE RESTRICT,
    CONSTRAINT fk_ruling_document FOREIGN KEY (document_id)
        REFERENCES document (document_id) ON DELETE RESTRICT
);
COMMENT ON TABLE ruling IS 'One decision issued by one panel in one case (R25/R26), optionally recorded in one document (R27). BR7 is enforced by trigger.';

CREATE TABLE ruling_action (
    target_ruling_id integer     NOT NULL,
    by_ruling_id     integer     NOT NULL,
    action_type      varchar(10) NOT NULL,
    action_date      date        NOT NULL,
    CONSTRAINT pk_ruling_action PRIMARY KEY (target_ruling_id, by_ruling_id),
    CONSTRAINT fk_ruling_action_target FOREIGN KEY (target_ruling_id)
        REFERENCES ruling (ruling_id) ON DELETE RESTRICT,
    CONSTRAINT fk_ruling_action_by FOREIGN KEY (by_ruling_id)
        REFERENCES ruling (ruling_id) ON DELETE RESTRICT,
    CONSTRAINT ck_ruling_action_type CHECK (action_type IN ('AMENDS', 'OVERTURNS')),
    CONSTRAINT ck_ruling_action_distinct CHECK (target_ruling_id <> by_ruling_id)
);
COMMENT ON TABLE ruling_action IS 'A later ruling amends or overturns an earlier ruling (R28/R29). The two rulings may belong to different cases (for example an appeal overturning the original ruling).';
COMMENT ON COLUMN ruling_action.target_ruling_id IS 'Role-named FK exception: the earlier ruling being amended or overturned.';
COMMENT ON COLUMN ruling_action.by_ruling_id IS 'Role-named FK exception: the later acting ruling.';

-- =====================================================================
-- SECTION 8 — CONFIDENTIALITY AND ROLE ACCESS
-- =====================================================================

CREATE TABLE role_access (
    role_type_id             integer NOT NULL,
    confidentiality_level_id integer NOT NULL,
    CONSTRAINT pk_role_access PRIMARY KEY (role_type_id, confidentiality_level_id),
    CONSTRAINT fk_role_access_role FOREIGN KEY (role_type_id)
        REFERENCES role_type (role_type_id) ON DELETE RESTRICT,
    CONSTRAINT fk_role_access_level FOREIGN KEY (confidentiality_level_id)
        REFERENCES confidentiality_level (confidentiality_level_id) ON DELETE RESTRICT
);
COMMENT ON TABLE role_access IS 'Permission fact: a role type may see a confidentiality level (R32/R33). The matrix is loaded separately and is a working policy pending team approval.';

-- =====================================================================
-- SECTION 9 — INDEXES
-- Primary-key, unique-constraint and unique-index backends already exist.
-- The following indexes support foreign-key and relationship access paths.
-- =====================================================================

-- BR2: at most one presiding judge per panel.
CREATE UNIQUE INDEX uq_panel_member_one_presiding
    ON panel_member (panel_id)
    WHERE is_presiding;

CREATE INDEX ix_court_court_level             ON court (court_level_id);
CREATE INDEX ix_panel_member_judge            ON panel_member (judge_id);
CREATE INDEX ix_lawyer_firm                   ON lawyer (firm_party_id);
CREATE INDEX ix_court_case_chamber            ON court_case (chamber_id);
CREATE INDEX ix_court_case_case_type          ON court_case (case_type_id);
CREATE INDEX ix_court_case_confidentiality    ON court_case (confidentiality_level_id);
CREATE INDEX ix_court_case_filing_date        ON court_case (filing_date);
CREATE INDEX ix_case_link_reverse             ON case_link (to_case_id, link_type);
CREATE INDEX ix_case_link_merge_split         ON case_link (from_case_id, to_case_id)
    WHERE link_type IN ('MERGE', 'SPLIT');
CREATE INDEX ix_case_link_appeal              ON case_link (from_case_id, to_case_id)
    WHERE link_type = 'APPEAL';
CREATE INDEX ix_case_participant_party        ON case_participant (party_id, case_id);
CREATE INDEX ix_case_participant_role         ON case_participant (role_type_id);
CREATE INDEX ix_representation_lawyer         ON representation (lawyer_id, start_date);
CREATE INDEX ix_hearing_panel                 ON hearing (panel_id, case_id);
CREATE INDEX ix_hearing_outcome               ON hearing (hearing_outcome_id);
CREATE INDEX ix_document_type                 ON document (document_type_id);
CREATE INDEX ix_document_confidentiality      ON document (confidentiality_level_id);
CREATE INDEX ix_document_filer                ON document (filed_by_participant_id, case_id);
CREATE INDEX ix_document_version_author       ON document_version (created_by_person_id);
CREATE INDEX ix_ruling_case                   ON ruling (case_id);
CREATE INDEX ix_ruling_panel                  ON ruling (panel_id);
CREATE INDEX ix_ruling_type                   ON ruling (ruling_type_id);
CREATE INDEX ix_ruling_action_by              ON ruling_action (by_ruling_id);
CREATE INDEX ix_role_access_level             ON role_access (confidentiality_level_id);

-- =====================================================================
-- SECTION 10 — BUSINESS-RULE FUNCTIONS AND TRIGGERS
-- =====================================================================

-- ---------------------------------------------------------------------
-- 10.1 Shared concurrency guard
--
-- Cross-table rules are checked with SELECTs.  Two concurrent
-- transactions could otherwise each see the other's old state.  A
-- single transaction-scoped advisory lock serializes changes that can
-- affect those rules.  It is intentionally one lock for the whole
-- integrity domain: at registry scale this is cheap and avoids
-- deadlock ordering between different rules.
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_acquire_integrity_lock()
RETURNS void
LANGUAGE sql
AS $$
    SELECT pg_advisory_xact_lock(731001::bigint);
$$;
COMMENT ON FUNCTION fn_acquire_integrity_lock() IS 'Serializes cross-table business-rule checks. Released automatically at transaction end.';

-- ---------------------------------------------------------------------
-- 10.2 BR1 — an APPEAL target must be at a strictly higher court level
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_case_court_rank(p_case_id integer)
RETURNS integer
LANGUAGE sql
STABLE
AS $$
    SELECT cl.rank_no
    FROM court_case cc
    JOIN chamber    ch ON ch.chamber_id = cc.chamber_id
    JOIN court      co ON co.court_id   = ch.court_id
    JOIN court_level cl ON cl.court_level_id = co.court_level_id
    WHERE cc.case_id = p_case_id;
$$;
COMMENT ON FUNCTION fn_case_court_rank(integer) IS 'Returns the court-level rank of a case, or NULL if the case is not yet present.';

CREATE FUNCTION fn_assert_appeal_level(p_from_case_id integer, p_to_case_id integer)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    v_from_rank integer;
    v_to_rank   integer;
BEGIN
    v_from_rank := fn_case_court_rank(p_from_case_id);
    v_to_rank   := fn_case_court_rank(p_to_case_id);

    -- Missing cases are left to the foreign keys to reject.
    IF v_from_rank IS NULL OR v_to_rank IS NULL THEN
        RETURN;
    END IF;

    IF v_to_rank <= v_from_rank THEN
        RAISE EXCEPTION
            'BR1 violated: appeal target case % (court level rank %) must be strictly higher than source case % (rank %)',
            p_to_case_id, v_to_rank, p_from_case_id, v_from_rank
            USING ERRCODE = '23514';
    END IF;
END;
$$;
COMMENT ON FUNCTION fn_assert_appeal_level(integer, integer) IS 'BR1 helper: raises when an appeal target is not at a strictly higher court level.';

CREATE FUNCTION fn_validate_appeals_for_case(p_case_id integer)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    r record;
BEGIN
    FOR r IN
        SELECT cl.from_case_id, cl.to_case_id
        FROM case_link cl
        WHERE cl.link_type = 'APPEAL'
          AND (cl.from_case_id = p_case_id OR cl.to_case_id = p_case_id)
    LOOP
        PERFORM fn_assert_appeal_level(r.from_case_id, r.to_case_id);
    END LOOP;
END;
$$;

CREATE FUNCTION fn_validate_appeals_for_court(p_court_id integer)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    r record;
BEGIN
    FOR r IN
        SELECT cl.from_case_id, cl.to_case_id
        FROM case_link cl
        JOIN court_case cf ON cf.case_id = cl.from_case_id
        JOIN chamber    chf ON chf.chamber_id = cf.chamber_id
        JOIN court_case ct ON ct.case_id = cl.to_case_id
        JOIN chamber    cht ON cht.chamber_id = ct.chamber_id
        WHERE cl.link_type = 'APPEAL'
          AND (chf.court_id = p_court_id OR cht.court_id = p_court_id)
    LOOP
        PERFORM fn_assert_appeal_level(r.from_case_id, r.to_case_id);
    END LOOP;
END;
$$;

CREATE FUNCTION trg_case_link_br1()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    IF NEW.link_type = 'APPEAL' THEN
        PERFORM fn_assert_appeal_level(NEW.from_case_id, NEW.to_case_id);
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_case_link_br1
BEFORE INSERT OR UPDATE OF link_type, from_case_id, to_case_id
ON case_link
FOR EACH ROW
EXECUTE FUNCTION trg_case_link_br1();

-- BR1 maintenance: ordinary updates to the court hierarchy must not
-- leave an existing appeal invalid.
CREATE FUNCTION trg_court_case_br1_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_validate_appeals_for_case(NEW.case_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_court_case_br1_guard
AFTER UPDATE OF chamber_id
ON court_case
FOR EACH ROW
EXECUTE FUNCTION trg_court_case_br1_guard();

CREATE FUNCTION trg_court_br1_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_validate_appeals_for_court(NEW.court_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_court_br1_guard
AFTER UPDATE OF court_level_id
ON court
FOR EACH ROW
EXECUTE FUNCTION trg_court_br1_guard();

CREATE FUNCTION trg_chamber_br1_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_validate_appeals_for_court(NEW.court_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_chamber_br1_guard
AFTER UPDATE OF court_id
ON chamber
FOR EACH ROW
EXECUTE FUNCTION trg_chamber_br1_guard();

-- ---------------------------------------------------------------------
-- 10.3 BR2 — exactly one presiding judge before panel use
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_assert_panel_ready(p_panel_id integer)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    v_presiding integer;
BEGIN
    IF p_panel_id IS NULL THEN
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM panel p WHERE p.panel_id = p_panel_id) THEN
        RETURN; -- FK will report the missing panel.
    END IF;

    SELECT count(*) INTO v_presiding
    FROM panel_member pm
    WHERE pm.panel_id = p_panel_id
      AND pm.is_presiding;

    IF v_presiding <> 1 THEN
        RAISE EXCEPTION
            'BR2 violated: panel % must have exactly one presiding judge before it is used (found %)',
            p_panel_id, v_presiding
            USING ERRCODE = '23514';
    END IF;
END;
$$;
COMMENT ON FUNCTION fn_assert_panel_ready(integer) IS 'BR2 helper: a panel may be empty before use, but once used it must have exactly one presiding judge.';

CREATE FUNCTION trg_hearing_panel_ready()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_assert_panel_ready(NEW.panel_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_hearing_panel_ready
BEFORE INSERT OR UPDATE OF panel_id
ON hearing
FOR EACH ROW
EXECUTE FUNCTION trg_hearing_panel_ready();

CREATE FUNCTION trg_ruling_panel_ready()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_assert_panel_ready(NEW.panel_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_ruling_panel_ready
BEFORE INSERT OR UPDATE OF panel_id
ON ruling
FOR EACH ROW
EXECUTE FUNCTION trg_ruling_panel_ready();

CREATE FUNCTION trg_panel_member_presiding_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_old_panel       integer;
    v_lost_presiding  boolean := false;
    v_other_presiding integer;
BEGIN
    PERFORM fn_acquire_integrity_lock();

    v_old_panel := OLD.panel_id;

    IF TG_OP = 'DELETE' THEN
        v_lost_presiding := OLD.is_presiding;
    ELSIF TG_OP = 'UPDATE' THEN
        v_lost_presiding := OLD.is_presiding
            AND (NEW.panel_id <> OLD.panel_id OR NEW.is_presiding = false);
    END IF;

    IF v_lost_presiding THEN
        -- Only panels already used for a hearing or a ruling need a presiding judge.
        IF EXISTS (SELECT 1 FROM hearing h WHERE h.panel_id = v_old_panel)
           OR EXISTS (SELECT 1 FROM ruling r WHERE r.panel_id = v_old_panel)
        THEN
            SELECT count(*) INTO v_other_presiding
            FROM panel_member pm
            WHERE pm.panel_id = v_old_panel
              AND pm.is_presiding
              AND NOT (pm.panel_id = OLD.panel_id AND pm.judge_id = OLD.judge_id);

            IF v_other_presiding = 0 THEN
                RAISE EXCEPTION
                    'BR2 violated: panel % is already used and would be left without a presiding judge',
                    v_old_panel
                    USING ERRCODE = '23514';
            END IF;
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_panel_member_presiding_guard
BEFORE UPDATE OF panel_id, is_presiding OR DELETE
ON panel_member
FOR EACH ROW
EXECUTE FUNCTION trg_panel_member_presiding_guard();

-- ---------------------------------------------------------------------
-- 10.4 BR4 — JUDICIAL and LEGAL roles cannot be Case Participant roles
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_assert_party_role(p_role_type_id integer)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM role_type rt
        WHERE rt.role_type_id = p_role_type_id
          AND rt.role_category = 'PARTY'
    ) THEN
        RAISE EXCEPTION
            'BR4 violated: role type % is not a PARTY role; JUDICIAL and LEGAL roles cannot be Case Participant roles',
            p_role_type_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

CREATE FUNCTION trg_case_participant_br4()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_assert_party_role(NEW.role_type_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_case_participant_br4
BEFORE INSERT OR UPDATE OF role_type_id
ON case_participant
FOR EACH ROW
EXECUTE FUNCTION trg_case_participant_br4();

CREATE FUNCTION trg_role_type_category_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();

    IF NEW.role_category <> 'PARTY'
       AND EXISTS (SELECT 1 FROM case_participant cp WHERE cp.role_type_id = NEW.role_type_id)
    THEN
        RAISE EXCEPTION
            'BR4 violated: role type % is used by a Case Participant and cannot be changed to category %',
            NEW.role_type_id, NEW.role_category
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_role_type_category_guard
BEFORE UPDATE OF role_category
ON role_type
FOR EACH ROW
EXECUTE FUNCTION trg_role_type_category_guard();

-- ---------------------------------------------------------------------
-- 10.5 BR7 — a ruling's panel must have held a hearing of the same case
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_assert_hearing_for_ruling(p_case_id integer, p_panel_id integer)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_case_id IS NULL OR p_panel_id IS NULL THEN
        RETURN; -- NOT NULL will reject the row.
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM hearing h
        WHERE h.case_id = p_case_id
          AND h.panel_id = p_panel_id
    ) THEN
        RAISE EXCEPTION
            'BR7 violated: panel % has not held a hearing of case %, so it cannot issue a ruling in that case',
            p_panel_id, p_case_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

CREATE FUNCTION trg_ruling_br7()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_assert_hearing_for_ruling(NEW.case_id, NEW.panel_id);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_ruling_br7
BEFORE INSERT OR UPDATE OF case_id, panel_id
ON ruling
FOR EACH ROW
EXECUTE FUNCTION trg_ruling_br7();

-- BR7 maintenance: a hearing cannot be deleted or moved away if it is
-- the last hearing supporting an existing ruling for that case/panel.
CREATE FUNCTION trg_hearing_br7_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        PERFORM fn_acquire_integrity_lock();

        IF EXISTS (
            SELECT 1 FROM ruling r
            WHERE r.case_id = OLD.case_id AND r.panel_id = OLD.panel_id
        ) AND NOT EXISTS (
            SELECT 1 FROM hearing h
            WHERE h.case_id = OLD.case_id
              AND h.panel_id = OLD.panel_id
              AND h.hearing_id <> OLD.hearing_id
        ) THEN
            RAISE EXCEPTION
                'BR7 violated: hearing % is the last hearing of case % before panel % and supports an existing ruling',
                OLD.hearing_id, OLD.case_id, OLD.panel_id
                USING ERRCODE = '23514';
        END IF;

        RETURN OLD;
    END IF;

    IF OLD.case_id IS DISTINCT FROM NEW.case_id
       OR OLD.panel_id IS DISTINCT FROM NEW.panel_id
    THEN
        PERFORM fn_acquire_integrity_lock();

        IF EXISTS (
            SELECT 1 FROM ruling r
            WHERE r.case_id = OLD.case_id AND r.panel_id = OLD.panel_id
        ) AND NOT EXISTS (
            SELECT 1 FROM hearing h
            WHERE h.case_id = OLD.case_id
              AND h.panel_id = OLD.panel_id
              AND h.hearing_id <> OLD.hearing_id
        ) THEN
            RAISE EXCEPTION
                'BR7 violated: moving hearing % would leave an existing ruling in case % without a supporting hearing before panel %',
                OLD.hearing_id, OLD.case_id, OLD.panel_id
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_hearing_br7_guard
BEFORE UPDATE OR DELETE
ON hearing
FOR EACH ROW
EXECUTE FUNCTION trg_hearing_br7_guard();

-- ---------------------------------------------------------------------
-- 10.6 BR8 — participant dates within the life of the case
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_assert_participant_dates(
    p_case_id    integer,
    p_start_date date,
    p_end_date   date
)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    v_filing_date date;
    v_closed_date date;
BEGIN
    SELECT cc.filing_date, cc.closed_date
    INTO v_filing_date, v_closed_date
    FROM court_case cc
    WHERE cc.case_id = p_case_id;

    IF NOT FOUND THEN
        RETURN; -- FK will reject the missing case.
    END IF;

    IF p_start_date < v_filing_date THEN
        RAISE EXCEPTION
            'BR8 violated: participant start date % is before case % filing date %',
            p_start_date, p_case_id, v_filing_date
            USING ERRCODE = '23514';
    END IF;

    IF p_end_date IS NOT NULL AND p_end_date < p_start_date THEN
        RAISE EXCEPTION
            'BR8 violated: participant end date % is before start date %',
            p_end_date, p_start_date
            USING ERRCODE = '23514';
    END IF;

    IF p_end_date IS NOT NULL
       AND v_closed_date IS NOT NULL
       AND p_end_date > v_closed_date
    THEN
        RAISE EXCEPTION
            'BR8 violated: participant end date % is after case % closed date %',
            p_end_date, p_case_id, v_closed_date
            USING ERRCODE = '23514';
    END IF;
END;
$$;

CREATE FUNCTION trg_case_participant_br8()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();
    PERFORM fn_assert_participant_dates(NEW.case_id, NEW.start_date, NEW.end_date);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_case_participant_br8
BEFORE INSERT OR UPDATE OF case_id, start_date, end_date
ON case_participant
FOR EACH ROW
EXECUTE FUNCTION trg_case_participant_br8();

-- BR8 maintenance: changing filing_date or closed_date must not
-- invalidate an existing participant period.
CREATE FUNCTION trg_court_case_br8_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    r record;
BEGIN
    PERFORM fn_acquire_integrity_lock();

    FOR r IN
        SELECT cp.case_id, cp.start_date, cp.end_date
        FROM case_participant cp
        WHERE cp.case_id = NEW.case_id
    LOOP
        PERFORM fn_assert_participant_dates(r.case_id, r.start_date, r.end_date);
    END LOOP;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_court_case_br8_guard
AFTER UPDATE OF filing_date, closed_date
ON court_case
FOR EACH ROW
EXECUTE FUNCTION trg_court_case_br8_guard();

-- ---------------------------------------------------------------------
-- 10.7 BR9 — a judge may not be a Case Participant in a case they judge
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_is_judge_of_case(p_person_id integer, p_case_id integer)
RETURNS boolean
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.judge j WHERE j.party_id = p_person_id
    ) THEN
        RETURN false;
    END IF;

    RETURN EXISTS (
        SELECT 1
        FROM public.panel_member pm
        WHERE pm.judge_id = p_person_id
          AND (
              EXISTS (
                  SELECT 1 FROM public.hearing h
                  WHERE h.panel_id = pm.panel_id
                    AND h.case_id = p_case_id
              )
              OR EXISTS (
                  SELECT 1 FROM public.ruling r
                  WHERE r.panel_id = pm.panel_id
                    AND r.case_id = p_case_id
              )
          )
    );
END;
$$;
COMMENT ON FUNCTION fn_is_judge_of_case(integer, integer) IS 'True when the person is a member of a panel that held a hearing or issued a ruling in the case.';

CREATE FUNCTION fn_panel_judge_has_participant(p_panel_id integer, p_judge_id integer)
RETURNS boolean
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM case_participant cp
        WHERE cp.party_id = p_judge_id
          AND (
              EXISTS (
                  SELECT 1 FROM hearing h
                  WHERE h.panel_id = p_panel_id
                    AND h.case_id = cp.case_id
              )
              OR EXISTS (
                  SELECT 1 FROM ruling r
                  WHERE r.panel_id = p_panel_id
                    AND r.case_id = cp.case_id
              )
          )
    );
END;
$$;

CREATE FUNCTION fn_panel_case_judge_conflict(p_panel_id integer, p_case_id integer)
RETURNS boolean
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM panel_member pm
        JOIN case_participant cp ON cp.party_id = pm.judge_id
        WHERE pm.panel_id = p_panel_id
          AND cp.case_id = p_case_id
    );
END;
$$;

CREATE FUNCTION trg_case_participant_br9()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();

    IF fn_is_judge_of_case(NEW.party_id, NEW.case_id) THEN
        RAISE EXCEPTION
            'BR9 violated: party % is a judge on a panel that heard or ruled in case %, so the person cannot be a Case Participant in that case',
            NEW.party_id, NEW.case_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_case_participant_br9
BEFORE INSERT OR UPDATE OF case_id, party_id
ON case_participant
FOR EACH ROW
EXECUTE FUNCTION trg_case_participant_br9();

CREATE FUNCTION trg_panel_member_br9()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();

    IF fn_panel_judge_has_participant(NEW.panel_id, NEW.judge_id) THEN
        RAISE EXCEPTION
            'BR9 violated: judge % is a Case Participant in a case already heard or ruled on by panel %',
            NEW.judge_id, NEW.panel_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_panel_member_br9
BEFORE INSERT OR UPDATE OF panel_id, judge_id
ON panel_member
FOR EACH ROW
EXECUTE FUNCTION trg_panel_member_br9();

CREATE FUNCTION trg_hearing_br9()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();

    IF fn_panel_case_judge_conflict(NEW.panel_id, NEW.case_id) THEN
        RAISE EXCEPTION
            'BR9 violated: a member of panel % is a Case Participant in case %',
            NEW.panel_id, NEW.case_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_hearing_br9
BEFORE INSERT OR UPDATE OF case_id, panel_id
ON hearing
FOR EACH ROW
EXECUTE FUNCTION trg_hearing_br9();

CREATE FUNCTION trg_ruling_br9()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM fn_acquire_integrity_lock();

    IF fn_panel_case_judge_conflict(NEW.panel_id, NEW.case_id) THEN
        RAISE EXCEPTION
            'BR9 violated: a member of panel % is a Case Participant in case %',
            NEW.panel_id, NEW.case_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_ruling_br9
BEFORE INSERT OR UPDATE OF case_id, panel_id
ON ruling
FOR EACH ROW
EXECUTE FUNCTION trg_ruling_br9();

-- ---------------------------------------------------------------------
-- 10.8 BR10 — no MERGE/SPLIT cycle
-- ---------------------------------------------------------------------
CREATE FUNCTION trg_case_link_br10()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_cycle boolean := false;
BEGIN
    IF NEW.link_type NOT IN ('MERGE', 'SPLIT') THEN
        RETURN NEW;
    END IF;

    PERFORM fn_acquire_integrity_lock();

    IF NEW.from_case_id = NEW.to_case_id THEN
        RETURN NEW; -- ck_case_link_distinct handles this with a clearer constraint error.
    END IF;

    IF TG_OP = 'UPDATE' THEN
        -- Ignore the row being replaced; it is not part of the new graph.
        WITH RECURSIVE reach(case_id) AS (
            SELECT l.to_case_id
            FROM case_link l
            WHERE l.from_case_id = NEW.to_case_id
              AND l.link_type IN ('MERGE', 'SPLIT')
              AND NOT (
                  l.from_case_id = OLD.from_case_id
                  AND l.to_case_id = OLD.to_case_id
                  AND l.link_type = OLD.link_type
              )
            UNION
            SELECT l.to_case_id
            FROM case_link l
            JOIN reach r ON l.from_case_id = r.case_id
            WHERE l.link_type IN ('MERGE', 'SPLIT')
              AND NOT (
                  l.from_case_id = OLD.from_case_id
                  AND l.to_case_id = OLD.to_case_id
                  AND l.link_type = OLD.link_type
              )
        )
        SELECT EXISTS (SELECT 1 FROM reach WHERE case_id = NEW.from_case_id)
        INTO v_cycle;
    ELSE
        WITH RECURSIVE reach(case_id) AS (
            SELECT l.to_case_id
            FROM case_link l
            WHERE l.from_case_id = NEW.to_case_id
              AND l.link_type IN ('MERGE', 'SPLIT')
            UNION
            SELECT l.to_case_id
            FROM case_link l
            JOIN reach r ON l.from_case_id = r.case_id
            WHERE l.link_type IN ('MERGE', 'SPLIT')
        )
        SELECT EXISTS (SELECT 1 FROM reach WHERE case_id = NEW.from_case_id)
        INTO v_cycle;
    END IF;

    IF v_cycle THEN
        RAISE EXCEPTION
            'BR10 violated: % link from case % to case % would create a MERGE/SPLIT cycle',
            NEW.link_type, NEW.from_case_id, NEW.to_case_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_case_link_br10
BEFORE INSERT OR UPDATE OF link_type, from_case_id, to_case_id
ON case_link
FOR EACH ROW
EXECUTE FUNCTION trg_case_link_br10();

-- ---------------------------------------------------------------------
-- 10.9 R9 — Party supertype totality and disjointness
-- ---------------------------------------------------------------------
CREATE FUNCTION trg_party_subtype_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_kind     varchar(1);
    v_expected varchar(1);
BEGIN
    PERFORM fn_acquire_integrity_lock();

    IF TG_TABLE_NAME = 'person' THEN
        v_expected := 'P';
    ELSE
        v_expected := 'O';
    END IF;

    SELECT p.party_kind INTO v_kind
    FROM party p
    WHERE p.party_id = NEW.party_id;

    IF NOT FOUND THEN
        RETURN NEW; -- FK will reject the missing party.
    END IF;

    IF v_kind <> v_expected THEN
        RAISE EXCEPTION
            'R9 violated: party % has party_kind % but is being stored as %',
            NEW.party_id, v_kind,
            CASE WHEN v_expected = 'P' THEN 'a person' ELSE 'an organization' END
            USING ERRCODE = '23514';
    END IF;

    IF TG_TABLE_NAME = 'person' THEN
        IF EXISTS (SELECT 1 FROM organization o WHERE o.party_id = NEW.party_id) THEN
            RAISE EXCEPTION
                'R9 violated: party % cannot be both a person and an organization',
                NEW.party_id
                USING ERRCODE = '23514';
        END IF;
    ELSE
        IF EXISTS (SELECT 1 FROM person p WHERE p.party_id = NEW.party_id) THEN
            RAISE EXCEPTION
                'R9 violated: party % cannot be both a person and an organization',
                NEW.party_id
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_person_subtype_guard
BEFORE INSERT OR UPDATE OF party_id
ON person
FOR EACH ROW
EXECUTE FUNCTION trg_party_subtype_guard();

CREATE TRIGGER trg_organization_subtype_guard
BEFORE INSERT OR UPDATE OF party_id
ON organization
FOR EACH ROW
EXECUTE FUNCTION trg_party_subtype_guard();

CREATE FUNCTION trg_party_kind_guard()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.party_kind = OLD.party_kind THEN
        RETURN NEW;
    END IF;

    PERFORM fn_acquire_integrity_lock();

    IF NEW.party_kind = 'P'
       AND EXISTS (SELECT 1 FROM organization o WHERE o.party_id = NEW.party_id)
    THEN
        RAISE EXCEPTION
            'R9 violated: party % already has an organization subtype and cannot become kind P',
            NEW.party_id
            USING ERRCODE = '23514';
    END IF;

    IF NEW.party_kind = 'O'
       AND EXISTS (SELECT 1 FROM person p WHERE p.party_id = NEW.party_id)
    THEN
        RAISE EXCEPTION
            'R9 violated: party % already has a person subtype and cannot become kind O',
            NEW.party_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_party_kind_guard
BEFORE UPDATE OF party_kind
ON party
FOR EACH ROW
EXECUTE FUNCTION trg_party_kind_guard();

-- Totality at commit: every party has exactly one subtype.
CREATE FUNCTION trg_party_subtype_totality()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_persons       integer;
    v_organizations integer;
BEGIN
    -- If the party was deleted in the same transaction, there is nothing to check.
    IF NOT EXISTS (SELECT 1 FROM party p WHERE p.party_id = NEW.party_id) THEN
        RETURN NULL;
    END IF;

    SELECT count(*) INTO v_persons
    FROM person p
    WHERE p.party_id = NEW.party_id;

    SELECT count(*) INTO v_organizations
    FROM organization o
    WHERE o.party_id = NEW.party_id;

    IF v_persons + v_organizations <> 1 THEN
        RAISE EXCEPTION
            'R9 violated: party % must have exactly one subtype (person or organization), found % person row(s) and % organization row(s)',
            NEW.party_id, v_persons, v_organizations
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_party_subtype_totality
AFTER INSERT OR UPDATE
ON party
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION trg_party_subtype_totality();

-- Deleting a subtype must not leave a bare party; deleting the party
-- itself cascades to the subtype and is allowed.
CREATE FUNCTION trg_subtype_delete_totality()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_persons       integer;
    v_organizations integer;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM party p WHERE p.party_id = OLD.party_id) THEN
        RETURN NULL;
    END IF;

    SELECT count(*) INTO v_persons
    FROM person p
    WHERE p.party_id = OLD.party_id;

    SELECT count(*) INTO v_organizations
    FROM organization o
    WHERE o.party_id = OLD.party_id;

    IF v_persons + v_organizations <> 1 THEN
        RAISE EXCEPTION
            'R9 violated: deleting this subtype would leave party % without exactly one subtype',
            OLD.party_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_person_delete_totality
AFTER DELETE
ON person
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION trg_subtype_delete_totality();

CREATE CONSTRAINT TRIGGER trg_organization_delete_totality
AFTER DELETE
ON organization
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION trg_subtype_delete_totality();

-- ---------------------------------------------------------------------
-- 10.10 BR11 — confidentiality access computation
--
-- A role's permission is checked one role at a time.  A person who holds
-- several roles in a case never combines their permissions.
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_person_case_roles(p_person_id integer, p_case_id integer)
RETURNS TABLE (role_type_id integer, role_code text)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
BEGIN
    RETURN QUERY
    -- Party roles from Case Participant.
    SELECT DISTINCT rt.role_type_id, rt.role_code::text
    FROM public.case_participant cp
    JOIN public.role_type rt ON rt.role_type_id = cp.role_type_id
    WHERE cp.party_id = p_person_id
      AND cp.case_id  = p_case_id

    UNION

    -- JUDGE role derived through Panel Membership -> Hearing/Ruling.
    SELECT rt.role_type_id, rt.role_code::text
    FROM public.role_type rt
    WHERE rt.role_code = 'JUDGE'
      AND public.fn_is_judge_of_case(p_person_id, p_case_id)

    UNION

    -- LAWYER role derived through Representation -> Case Participant.
    SELECT rt.role_type_id, rt.role_code::text
    FROM public.role_type rt
    WHERE rt.role_code = 'LAWYER'
      AND EXISTS (
          SELECT 1
          FROM public.representation rep
          JOIN public.lawyer l ON l.party_id = rep.lawyer_id
          JOIN public.case_participant cp ON cp.participant_id = rep.participant_id
          WHERE l.party_id = p_person_id
            AND cp.case_id = p_case_id
      );
END;
$$;
COMMENT ON FUNCTION fn_person_case_roles(integer, integer) IS 'BR11: returns the distinct roles a person actually holds in a case, including derived JUDGE and LAWYER roles.';

CREATE FUNCTION fn_can_access_case(
    p_person_id    integer,
    p_role_type_id integer,
    p_case_id      integer
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
BEGIN
    IF p_person_id IS NULL OR p_role_type_id IS NULL OR p_case_id IS NULL THEN
        RETURN false;
    END IF;

    -- The selected role must actually be held by this person in this case.
    IF NOT EXISTS (
        SELECT 1
        FROM public.fn_person_case_roles(p_person_id, p_case_id) r
        WHERE r.role_type_id = p_role_type_id
    ) THEN
        RETURN false;
    END IF;

    -- The role must be granted the case's confidentiality level.
    RETURN EXISTS (
        SELECT 1
        FROM public.court_case cc
        JOIN public.role_access ra
          ON ra.confidentiality_level_id = cc.confidentiality_level_id
        WHERE cc.case_id = p_case_id
          AND ra.role_type_id = p_role_type_id
    );
END;
$$;
COMMENT ON FUNCTION fn_can_access_case(integer, integer, integer) IS 'BR11: true only when the person holds the selected role in the case and that role may see the case level.';

CREATE FUNCTION fn_can_access_document(
    p_person_id    integer,
    p_role_type_id integer,
    p_document_id  integer
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
    v_case_id          integer;
    v_document_level   integer;
BEGIN
    IF p_person_id IS NULL OR p_role_type_id IS NULL OR p_document_id IS NULL THEN
        RETURN false;
    END IF;

    SELECT d.case_id, d.confidentiality_level_id
    INTO v_case_id, v_document_level
    FROM public.document d
    WHERE d.document_id = p_document_id;

    IF NOT FOUND THEN
        RETURN false;
    END IF;

    -- Both the case level and the document level must be permitted.
    IF NOT public.fn_can_access_case(p_person_id, p_role_type_id, v_case_id) THEN
        RETURN false;
    END IF;

    RETURN EXISTS (
        SELECT 1
        FROM public.role_access ra
        WHERE ra.role_type_id = p_role_type_id
          AND ra.confidentiality_level_id = v_document_level
    );
END;
$$;
COMMENT ON FUNCTION fn_can_access_document(integer, integer, integer) IS 'BR11: true only when the selected role can see both the document level and its case level.';

-- =====================================================================
-- 10.11 BR11 TRUSTED SESSION IDENTITY
--
-- The old design read the person from casesphere.person_id, a custom GUC
-- that any database session can set.  That was spoofable.  Identity is now
-- bound to the PostgreSQL login (session_user), which the application role
-- cannot change.  The login-to-person binding lives outside public and is
-- written only through a restricted provisioning function.
--
-- casesphere.role_type_id remains a client hint, but it is never trusted:
-- fn_can_access_case() checks that the person actually holds that role in
-- the specific case before granting access.
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS security;
COMMENT ON SCHEMA security IS 'Trusted identity bindings and session-scoped BR11 helpers. Not part of the 27-table public model.';

CREATE TABLE security.person_login (
    login_role name        NOT NULL,
    party_id   integer     NOT NULL,
    disabled   boolean     NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_person_login PRIMARY KEY (login_role),
    CONSTRAINT uq_person_login_party UNIQUE (party_id),
    CONSTRAINT fk_person_login_person
        FOREIGN KEY (party_id) REFERENCES public.person (party_id)
        ON DELETE CASCADE
);
COMMENT ON TABLE security.person_login IS 'Maps a provisioned PostgreSQL login role (session_user) to exactly one person. One login per person is enforced (party_id is UNIQUE). Written only by the owner/admin.';

CREATE FUNCTION security.current_person_id()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
    SELECT pl.party_id
    FROM security.person_login pl
    WHERE pl.login_role = session_user
      AND NOT pl.disabled;
$$;
COMMENT ON FUNCTION security.current_person_id() IS 'BR11: person bound to the database login (session_user). NULL when the login is unmapped or disabled.';

CREATE FUNCTION security.session_role_type_id()
RETURNS integer
LANGUAGE plpgsql
STABLE
SET search_path = pg_catalog
AS $$
DECLARE
    v_value text;
BEGIN
    v_value := pg_catalog.current_setting('casesphere.role_type_id', true);
    IF v_value IS NULL OR v_value = '' THEN
        RETURN NULL;
    END IF;
    BEGIN
        RETURN v_value::integer;
    EXCEPTION WHEN invalid_text_representation THEN
        RETURN NULL;
    END;
END;
$$;
COMMENT ON FUNCTION security.session_role_type_id() IS 'BR11: client-selected active role hint. Never trusted for identity; fn_can_access_case validates it per case.';

CREATE FUNCTION security.session_can_access_case(p_case_id integer)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
    SELECT public.fn_can_access_case(
               security.current_person_id(),
               security.session_role_type_id(),
               p_case_id
           );
$$;
COMMENT ON FUNCTION security.session_can_access_case(integer) IS 'BR11: access decision for the login-bound person and selected role. Used by RLS and views.';

CREATE FUNCTION security.session_can_access_document(p_document_id integer)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
    SELECT public.fn_can_access_document(
               security.current_person_id(),
               security.session_role_type_id(),
               p_document_id
           );
$$;
COMMENT ON FUNCTION security.session_can_access_document(integer) IS 'BR11: document access decision for the login-bound person and selected role. Used by RLS and views.';

CREATE FUNCTION security.bind_person_login(p_login_role name, p_party_id integer)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
    v_role pg_catalog.pg_roles%ROWTYPE;
    v_existing_party integer;
BEGIN
    IF p_login_role IS NULL OR btrim(p_login_role::text) = '' OR p_party_id IS NULL THEN
        RAISE EXCEPTION 'bind_person_login: login role and party id are required'
            USING ERRCODE = '22023';
    END IF;

    IF p_login_role IN ('casesphere_app', 'casesphere_admin') THEN
        RAISE EXCEPTION 'bind_person_login: % is a service role and cannot be bound to a person', p_login_role
            USING ERRCODE = '22023';
    END IF;

    SELECT r.* INTO v_role
    FROM pg_catalog.pg_roles r
    WHERE r.rolname = p_login_role;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'bind_person_login: role % does not exist', p_login_role
            USING ERRCODE = '22023';
    END IF;

    IF NOT v_role.rolcanlogin THEN
        RAISE EXCEPTION 'bind_person_login: role % must have LOGIN', p_login_role
            USING ERRCODE = '22023';
    END IF;

    IF v_role.rolsuper THEN
        RAISE EXCEPTION 'bind_person_login: role % is a superuser and cannot be bound', p_login_role
            USING ERRCODE = '22023';
    END IF;

    IF v_role.rolbypassrls THEN
        RAISE EXCEPTION 'bind_person_login: role % has BYPASSRLS and cannot be bound', p_login_role
            USING ERRCODE = '22023';
    END IF;

    IF v_role.rolcreaterole THEN
        RAISE EXCEPTION 'bind_person_login: role % has CREATEROLE and cannot be bound', p_login_role
            USING ERRCODE = '22023';
    END IF;

    -- Recursive membership check: the role must not be able to inherit/assume a
    -- privileged role that bypasses the intended identity boundary.
    IF pg_catalog.pg_has_role(p_login_role, 'casesphere_admin', 'member') THEN
        RAISE EXCEPTION 'bind_person_login: role % is a member of casesphere_admin and cannot be bound', p_login_role
            USING ERRCODE = '22023';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_roles priv
        WHERE priv.rolname <> p_login_role
          AND (priv.rolsuper OR priv.rolbypassrls OR priv.rolcreaterole)
          AND pg_catalog.pg_has_role(p_login_role, priv.oid, 'member')
    ) THEN
        RAISE EXCEPTION 'bind_person_login: role % is a member of a privileged role and cannot be bound', p_login_role
            USING ERRCODE = '22023';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.person pe WHERE pe.party_id = p_party_id
    ) THEN
        RAISE EXCEPTION 'bind_person_login: party % is not a person', p_party_id
            USING ERRCODE = '23503';
    END IF;

    -- Enforce one-login-per-person contract explicitly for a clear error.
    SELECT pl.party_id INTO v_existing_party
    FROM security.person_login pl
    WHERE pl.login_role = p_login_role;

    IF EXISTS (
        SELECT 1
        FROM security.person_login pl
        WHERE pl.party_id = p_party_id
          AND pl.login_role <> p_login_role
    ) THEN
        RAISE EXCEPTION 'bind_person_login: party % is already bound to a different login role', p_party_id
            USING ERRCODE = '23505';
    END IF;

    INSERT INTO security.person_login (login_role, party_id, disabled)
    VALUES (p_login_role, p_party_id, false)
    ON CONFLICT (login_role) DO UPDATE
        SET party_id = EXCLUDED.party_id,
            disabled = false;
END;
$$;
COMMENT ON FUNCTION security.bind_person_login(name, integer) IS 'Creates or updates the trusted login-to-person binding. Validates the target is a non-privileged LOGIN role with no recursive membership in privileged/admin roles. One login per person is enforced. Restricted to casesphere_admin/owner; never granted to casesphere_app.';

CREATE FUNCTION security.unbind_person_login(p_login_role name)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
BEGIN
    DELETE FROM security.person_login pl WHERE pl.login_role = p_login_role;
END;
$$;
COMMENT ON FUNCTION security.unbind_person_login(name) IS 'Removes a login-to-person binding. Restricted to casesphere_admin/owner.';

-- Convenience views.  security_invoker means the caller's RLS policies
-- still apply; the WHERE clause applies the BR11 rule explicitly.
-- Identity comes from the database login; only the active role is a
-- session setting.
CREATE VIEW v_accessible_cases
WITH (security_invoker = true)
AS
SELECT cc.case_id,
       cc.case_number,
       cc.chamber_id,
       cc.case_type_id,
       cc.confidentiality_level_id,
       cc.title,
       cc.filing_date,
       cc.closed_date,
       rt.role_type_id AS acting_role_type_id,
       rt.role_code    AS acting_role_code
FROM public.court_case cc
JOIN public.role_type rt
  ON rt.role_type_id = security.session_role_type_id()
WHERE security.session_can_access_case(cc.case_id);

CREATE VIEW v_accessible_documents
WITH (security_invoker = true)
AS
SELECT d.document_id,
       d.case_id,
       d.document_no,
       d.title,
       d.document_type_id,
       d.confidentiality_level_id,
       d.filed_by_participant_id,
       rt.role_type_id AS acting_role_type_id,
       rt.role_code    AS acting_role_code
FROM public.document d
JOIN public.role_type rt
  ON rt.role_type_id = security.session_role_type_id()
WHERE security.session_can_access_document(d.document_id);

COMMENT ON VIEW v_accessible_cases IS 'Cases visible to the login-bound person in the session active role (BR11). Only casesphere.role_type_id is set by the client.';
COMMENT ON VIEW v_accessible_documents IS 'Documents visible to the login-bound person in the session active role (BR11), requiring both case and document level permission.';

-- =====================================================================
-- SECTION 11 — ACCESS CONTROL (BR11, RLS)
--
-- The application connects through a per-person PostgreSQL login and then
-- runs as casesphere_app for reads.  casesphere_app is NOT the table owner,
-- so RLS applies.  The owner (postgres) still bypasses RLS by design; the
-- tests therefore use SET ROLE casesphere_app.
--
-- Identity is resolved from session_user, not from a custom GUC.  The
-- client may choose only the active role via casesphere.role_type_id; the
-- access function validates that role against the person's real roles in
-- the specific case.  A case is visible only when that role is granted the
-- case's level.  A document additionally requires the role to be granted
-- the document's own level.
-- =====================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'casesphere_app') THEN
        CREATE ROLE casesphere_app NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'casesphere_admin') THEN
        CREATE ROLE casesphere_admin NOLOGIN;
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA public TO casesphere_app;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO casesphere_app;

-- Functions default to EXECUTE for PUBLIC.  Remove that default and grant
-- deliberately by explicit allowlist.  The application contract is read-only
-- access through RLS-protected tables/views; it does not require direct EXECUTE
-- on public helper or trigger functions.  Person-parameterised BR11 helpers are
-- especially sensitive and must never be callable by the application role.
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM casesphere_app;
-- Explicit allowlist for casesphere_app (public schema): NONE.
-- RLS/views use security.session_* wrappers; trigger functions run internally.
-- If a future application feature needs a specific function, grant it here by
-- name after a security review.

-- Trusted identity schema: no direct table access for the application.
REVOKE ALL ON SCHEMA security FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA security FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA security FROM PUBLIC;

GRANT USAGE ON SCHEMA security TO casesphere_app;
GRANT EXECUTE ON FUNCTION security.current_person_id() TO casesphere_app;
GRANT EXECUTE ON FUNCTION security.session_role_type_id() TO casesphere_app;
GRANT EXECUTE ON FUNCTION security.session_can_access_case(integer) TO casesphere_app;
GRANT EXECUTE ON FUNCTION security.session_can_access_document(integer) TO casesphere_app;

GRANT USAGE ON SCHEMA security TO casesphere_admin;
GRANT EXECUTE ON FUNCTION security.bind_person_login(name, integer) TO casesphere_admin;
GRANT EXECUTE ON FUNCTION security.unbind_person_login(name) TO casesphere_admin;

ALTER TABLE court_case          ENABLE ROW LEVEL SECURITY;
ALTER TABLE document            ENABLE ROW LEVEL SECURITY;
ALTER TABLE case_participant    ENABLE ROW LEVEL SECURITY;
ALTER TABLE hearing             ENABLE ROW LEVEL SECURITY;
ALTER TABLE hearing_postponement ENABLE ROW LEVEL SECURITY;
ALTER TABLE ruling              ENABLE ROW LEVEL SECURITY;
ALTER TABLE ruling_action       ENABLE ROW LEVEL SECURITY;
ALTER TABLE representation      ENABLE ROW LEVEL SECURITY;
ALTER TABLE case_link           ENABLE ROW LEVEL SECURITY;
ALTER TABLE document_version    ENABLE ROW LEVEL SECURITY;
ALTER TABLE panel               ENABLE ROW LEVEL SECURITY;
ALTER TABLE panel_member        ENABLE ROW LEVEL SECURITY;

CREATE POLICY pol_court_case_br11_select
    ON court_case
    FOR SELECT
    TO casesphere_app
    USING (security.session_can_access_case(case_id));

CREATE POLICY pol_document_br11_select
    ON document
    FOR SELECT
    TO casesphere_app
    USING (security.session_can_access_document(document_id));

CREATE POLICY pol_case_participant_br11_select
    ON case_participant
    FOR SELECT
    TO casesphere_app
    USING (security.session_can_access_case(case_id));

CREATE POLICY pol_hearing_br11_select
    ON hearing
    FOR SELECT
    TO casesphere_app
    USING (security.session_can_access_case(case_id));

CREATE POLICY pol_hearing_postponement_br11_select
    ON hearing_postponement
    FOR SELECT
    TO casesphere_app
    USING (
        EXISTS (
            SELECT 1
            FROM public.hearing h
            WHERE h.hearing_id = hearing_postponement.hearing_id
              AND security.session_can_access_case(h.case_id)
        )
    );

CREATE POLICY pol_ruling_br11_select
    ON ruling
    FOR SELECT
    TO casesphere_app
    USING (security.session_can_access_case(case_id));

CREATE POLICY pol_ruling_action_br11_select
    ON ruling_action
    FOR SELECT
    TO casesphere_app
    USING (
        EXISTS (
            SELECT 1 FROM public.ruling rt
            WHERE rt.ruling_id = ruling_action.target_ruling_id
              AND security.session_can_access_case(rt.case_id)
        )
        AND EXISTS (
            SELECT 1 FROM public.ruling rb
            WHERE rb.ruling_id = ruling_action.by_ruling_id
              AND security.session_can_access_case(rb.case_id)
        )
    );

CREATE POLICY pol_representation_br11_select
    ON representation
    FOR SELECT
    TO casesphere_app
    USING (
        EXISTS (
            SELECT 1
            FROM public.case_participant cp
            WHERE cp.participant_id = representation.participant_id
              AND security.session_can_access_case(cp.case_id)
        )
    );

CREATE POLICY pol_case_link_br11_select
    ON case_link
    FOR SELECT
    TO casesphere_app
    USING (
        security.session_can_access_case(from_case_id)
        AND security.session_can_access_case(to_case_id)
    );

CREATE POLICY pol_document_version_br11_select
    ON document_version
    FOR SELECT
    TO casesphere_app
    USING (security.session_can_access_document(document_id));

CREATE POLICY pol_panel_br11_select
    ON panel
    FOR SELECT
    TO casesphere_app
    USING (
        EXISTS (
            SELECT 1 FROM public.hearing h
            WHERE h.panel_id = panel.panel_id
              AND security.session_can_access_case(h.case_id)
        )
        OR EXISTS (
            SELECT 1 FROM public.ruling ru
            WHERE ru.panel_id = panel.panel_id
              AND security.session_can_access_case(ru.case_id)
        )
        OR (
            NOT EXISTS (SELECT 1 FROM public.hearing h WHERE h.panel_id = panel.panel_id)
            AND NOT EXISTS (SELECT 1 FROM public.ruling ru WHERE ru.panel_id = panel.panel_id)
        )
    );

CREATE POLICY pol_panel_member_br11_select
    ON panel_member
    FOR SELECT
    TO casesphere_app
    USING (
        EXISTS (
            SELECT 1 FROM public.hearing h
            WHERE h.panel_id = panel_member.panel_id
              AND security.session_can_access_case(h.case_id)
        )
        OR EXISTS (
            SELECT 1 FROM public.ruling ru
            WHERE ru.panel_id = panel_member.panel_id
              AND security.session_can_access_case(ru.case_id)
        )
        OR (
            NOT EXISTS (SELECT 1 FROM public.hearing h WHERE h.panel_id = panel_member.panel_id)
            AND NOT EXISTS (SELECT 1 FROM public.ruling ru WHERE ru.panel_id = panel_member.panel_id)
        )
    );

COMMENT ON POLICY pol_court_case_br11_select ON court_case IS 'BR11: only cases the login-bound person may see in the selected role.';
COMMENT ON POLICY pol_document_br11_select ON document IS 'BR11: case level and document level must both be granted to the selected role.';
COMMENT ON POLICY pol_case_participant_br11_select ON case_participant IS 'BR11: case participants visible only when the linked case is accessible.';
COMMENT ON POLICY pol_hearing_br11_select ON hearing IS 'BR11: hearings visible only when the linked case is accessible.';
COMMENT ON POLICY pol_hearing_postponement_br11_select ON hearing_postponement IS 'BR11: postponements visible only when the parent hearing case is accessible.';
COMMENT ON POLICY pol_ruling_br11_select ON ruling IS 'BR11: rulings visible only when the linked case is accessible.';
COMMENT ON POLICY pol_ruling_action_br11_select ON ruling_action IS 'BR11: ruling actions visible only when both linked rulings belong to accessible cases.';
COMMENT ON POLICY pol_representation_br11_select ON representation IS 'BR11: representations visible only when the represented participant case is accessible.';
COMMENT ON POLICY pol_case_link_br11_select ON case_link IS 'BR11: case links visible only when both linked cases are accessible.';
COMMENT ON POLICY pol_document_version_br11_select ON document_version IS 'BR11: document versions visible only when the parent document is accessible.';
COMMENT ON POLICY pol_panel_br11_select ON panel IS 'BR11: panels visible when unused structurally or when linked to an accessible case through hearing/ruling.';
COMMENT ON POLICY pol_panel_member_br11_select ON panel_member IS 'BR11: panel membership visible when the panel is unused structurally or linked to an accessible case.';

-- =====================================================================
-- SECTION 12 — FINAL VALIDATION
-- =====================================================================

DO $$
DECLARE
    v_table_count integer;
BEGIN
    SELECT count(*) INTO v_table_count
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_type = 'BASE TABLE';

    IF v_table_count <> 27 THEN
        RAISE EXCEPTION 'Expected exactly 27 logical tables in schema public, found %', v_table_count;
    END IF;

    RAISE NOTICE 'CaseSphere schema created: % logical tables.', v_table_count;
END;
$$;

COMMIT;
