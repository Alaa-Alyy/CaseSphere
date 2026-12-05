"""Single source of truth for Person 2's conceptual E-R model.

Every entity, identifier, relationship sentence and cardinality below is copied
from Person 1's "Court Registry - Analysis v4" (sections 3, 4 and 6.2). The
diagram builder and the handoff document builder both read this file, so the
diagram and the registers cannot drift apart.

Prepared with the help of Claude (an AI tool), as Project Rule 3 requires.
"""

# ---------------------------------------------------------------- layout grid
COLX = [40, 460, 880, 1300, 1720, 2140]   # left x of each column
ROWY = [150, 440, 730, 1020, 1310]        # top y of each row
W = 300                                   # entity width
HDR = 30                                  # header height
ROWH = 20                                 # attribute row height
PAD = 8                                   # bottom padding

ZONES = {
    "court":  ("#dae8fc", "#6c8ebf", "Courts and judiciary"),
    "party":  ("#d5e8d4", "#82b366", "Parties, roles and representation"),
    "case":   ("#e1d5e7", "#9673a6", "Cases and case links"),
    "proc":   ("#ffe6cc", "#d79b00", "Proceedings and records"),
    "access": ("#f8cecc", "#b85450", "Confidentiality and role access"),
}

# Attribute rows: (tag, name, note). tag: "ID" identifier, "U" unique business
# identifier (Analysis v4 s.3.1), "U*" proposed business identifier (D-O12 open),
# "" plain attribute.
# Entity tuple: display name, zone, col, row, rows, v4 definition, v4 identifier,
# attribute sources.
ENTITIES = {
    "CourtLevel": ("Court Level", "court", 5, 0, [
        ("ID", "court_level_id", ""), ("U", "rank_no", "drives BR1"), ("", "level_name", "")],
        "One rank in the court hierarchy (e.g. First Instance, Appeal, Cassation). Its rank decides what counts as “higher” for appeals.",
        "Draft key: court_level_id. Business: rank_no (unique, §8).",
        "court_level_id, rank_no: Plan §8. level_name: v4 §3.1 examples (First Instance, Appeal, Cassation)."),
    "Court": ("Court", "court", 5, 1, [
        ("ID", "court_id", ""), ("U", "court_name", "")],
        "One court with one court level.",
        "Draft key: court_id. Business: court name (unique, §6.2).",
        "court_id: Plan §8. court_name: Plan §6.2, v4 §3.1."),
    "Chamber": ("Chamber", "court", 4, 1, [
        ("ID", "chamber_id", ""), ("U", "chamber_name", "+ court (R2)"), ("", "specialization", "")],
        "One specialized division inside one court.",
        "Draft key: chamber_id. Business: court + chamber name (UNIQUE in draft).",
        "chamber_id, chamber_name: Plan §8 UNIQUE (court_id, chamber_name). specialization: Plan §6.2 (“a chamber inside a court with a given specialization”)."),
    "Panel": ("Panel", "court", 4, 2, [
        ("ID", "panel_id", ""), ("U*", "panel_no", "+ chamber (D-O12)"),
        ("", "formed_on", "proposed; panel term"), ("", "dissolved_on", "proposed; panel term")],
        "One bench of judges formed in one chamber. It belongs to no single case (CQ4).",
        "Draft key: panel_id. Business: chamber + panel number. §6.2 calls the number artificial; a UNIQUE pair is proposed (D-O12). Panel term dates are a working proposal (C-5).",
        "panel_id: Plan §8. panel_no: Plan §6.2 (panel number within the chamber), D-O12. formed_on / dissolved_on: proposed from Plan §6.2 wording that a panel is formed for a period; team confirmation needed (C-5)."),
    "PM": ("Panel Membership", "court", 4, 3, [
        ("ID", "panel_id", "via R4"), ("ID", "judge_id", "via R5"), ("", "is_presiding", "exactly one per panel (BR2)")],
        "One judge's seat on one panel, flagged if that judge presides.",
        "Draft key: (panel_id, judge_id), so a judge sits at most once per panel.",
        "panel_id, judge_id, is_presiding: Plan §8 and §11.3 (partial unique index on is_presiding)."),
    "Judge": ("Judge", "court", 4, 4, [
        ("ID", "party_id", "via R10"), ("U", "judge_code", ""), ("", "appointed_on", ""), ("", "retired_on", "")],
        "A person in the judicial capacity, with an appointment date. It says who is a judge, not where they sat.",
        "Draft key: party_id. Business identifier: judge_code. Registration number is assigned to Lawyer in this working baseline (C-4).",
        "party_id, appointed_on, retired_on: Plan §8 (CHECK retired_on > appointed_on). judge_code: Plan §6.2, §11.1 Q3. C-4: Analysis v4 wording is superseded for this working baseline."),
    "Lawyer": ("Lawyer", "party", 0, 4, [
        ("ID", "party_id", "via R11"), ("U", "bar_no", "")],
        "A person in the capacity of legal representative, optionally belonging to a firm.",
        "Draft key: party_id. Business: bar registration number (§6.2).",
        "party_id: Plan §8. bar_no: Plan §6.2 (registration number), §9 (lawyer_bar_no)."),
    "Party": ("Party", "party", 1, 3, [
        ("ID", "party_id", ""), ("", "party_kind", "P | O (discriminator)")],
        "Anyone who can stand in a case, whether a person or an organization, recorded once however many cases they appear in.",
        "Draft key: party_id. Business: the subtype's identifier (national ID or registration number).",
        "party_id, party_kind IN ('P','O'): Plan §8."),
    "Person": ("Person", "party", 2, 4, [
        ("ID", "party_id", "via R9"), ("U", "national_id", ""), ("", "full_name", "")],
        "One natural person. Every person is a party, and may also be a judge and/or a lawyer.",
        "Draft key: party_id (shared with Party). Business: national_id (UNIQUE in draft).",
        "party_id, national_id: Plan §8. full_name: Plan §11.1 Q1/Q3 output, §9 (participant_name)."),
    "Org": ("Organization", "party", 1, 4, [
        ("ID", "party_id", "via R9"), ("U", "registration_no", ""), ("", "org_name", "")],
        "One legal body (company, agency). It may be a party or a law firm, but never a judge or a lawyer.",
        "Draft key: party_id. Business: registration_no (UNIQUE in draft).",
        "party_id, registration_no: Plan §8. org_name: Plan §9 (participant_name), v4 §1.2 example."),
    "CourtCase": ("Court Case", "case", 2, 1, [
        ("ID", "case_id", ""), ("U", "case_number", ""), ("", "title", ""), ("", "filing_date", ""),
        ("", "closed_date", "proposed; nullable (BR8)"),
        ("", "case_type", "L1 (D-O8)")],
        "One matter filed before one chamber. A case is the standing matter; a hearing is one sitting within it.",
        "Draft key: case_id. Business: case_number (UNIQUE in draft).",
        "case_id, case_number: Plan §8. title, filing_date: Plan §9 raw form A. closed_date: working decision for BR8 (nullable for open cases). case_type: lookup L1 (Plan §8), drawn as attribute per D-O8."),
    "CaseLink": ("Case Link", "case", 2, 0, [
        ("ID", "from_case_id", "via R7 (source)"), ("ID", "to_case_id", "via R8 (target)"),
        ("ID", "link_type", "APPEAL | RETRIAL | MERGE | SPLIT"), ("", "link_date", "")],
        "One dated, typed link (APPEAL, RETRIAL, MERGE, SPLIT) from a source case to a different target case.",
        "Draft key: (from_case_id, to_case_id, link_type). The date is not part of the key.",
        "from_case_id, to_case_id, link_type: Plan §8; link types: Plan §3. link_date: Plan §11.1 Q8 output, v4 §3.1."),
    "CP": ("Case Participant", "party", 1, 2, [
        ("ID", "participant_id", ""), ("U*", "start_date", "+ case, party, role (D-O12)"), ("", "end_date", "")],
        "One party's participation in one case under one role type for one period. A second role in the same case is a second record.",
        "Draft key: participant_id. Business: case + party + role type + start date (§6.2). Not enforced in the draft (D-O12).",
        "participant_id: Plan §8. start_date, end_date: Plan §6.2 (“for a period”), CQ2, D-2."),
    "Rep": ("Representation", "party", 0, 3, [
        ("ID", "participant_id", "via R16"), ("ID", "lawyer_id", "via R17"), ("ID", "start_date", ""), ("", "end_date", "")],
        "One lawyer representing one case participant for one period.",
        "Draft key: (participant_id, lawyer_id, start_date).",
        "participant_id, lawyer_id, start_date: Plan §8. end_date: CQ15 (start and end date)."),
    "Hearing": ("Hearing", "proc", 3, 1, [
        ("ID", "hearing_id", ""), ("U*", "scheduled_at", "+ case (D-O12)"),
        ("", "status", "SCHEDULED | HELD | CANCELLED"), ("", "hearing_outcome", "L2, only if HELD (BR3)")],
        "One sitting of exactly one case before exactly one panel, with a status and, once held, an outcome.",
        "Draft key: hearing_id (artificial, §6.2). Proposed business identifier: case + original scheduled date-time (D-O12).",
        "hearing_id, scheduled_at, status, hearing_outcome: Plan §11.3 (hearing DDL). Outcome is lookup L2, drawn as attribute per D-O8."),
    "HP": ("Hearing Postponement", "proc", 3, 0, [
        ("ID", "hearing_id", "via R20"), ("ID", "postponement_no", ""), ("", "postponed_from", ""),
        ("", "new_date", "working decision D-O10"), ("", "reason", ""), ("", "decision_date", "")],
        "One deferral of one hearing, with a date and a reason. A hearing postponed three times has three records, not a counter.",
        "Draft key: (hearing_id, postponement_no).",
        "hearing_id, postponement_no: Plan §8. postponed_from, reason: Plan §9 raw form B. decision_date: Plan §6.1 Q10. new_date: v4 CQ13 and D-O10; selected working rule, team confirmation pending."),
    "Doc": ("Document", "proc", 2, 2, [
        ("ID", "document_id", ""), ("U*", "document_no", "unique within case (C-6)"),
        ("", "title", ""), ("", "document_type", "L3 (D-O8)")],
        "One filing in one case, made by one participant of that case, with its own confidentiality level.",
        "Draft key: document_id. Proposed business identifier: (case_id, document_no), pending confirmation (C-6).",
        "document_id: Plan §8. document_no: proposed separate court filing number from Plan §6.2 and v4 §3.1; proposed unique within a case (C-6). title: Plan §11.1 Q6 output. document_type: lookup L3, drawn as attribute per D-O8."),
    "DV": ("Document Version", "proc", 2, 3, [
        ("ID", "document_id", "via R23"), ("ID", "version_no", "")],
        "One numbered revision of one document, created by one person.",
        "Draft key: (document_id, version_no).",
        "document_id, version_no: Plan §8. Author is relationship R24, not an attribute."),
    "Ruling": ("Ruling", "proc", 3, 2, [
        ("ID", "ruling_id", ""), ("", "summary", ""), ("", "ruling_type", "L4 (D-O8)")],
        "One decision issued by one panel in one case, optionally recorded in one document.",
        "Draft key: ruling_id (artificial, §6.2). Two rulings in the same case are told apart by this number alone.",
        "ruling_id: Plan §8. summary: Plan §11.1 Q3/Q7 output. ruling_type: lookup L4, drawn as attribute per D-O8."),
    "RA": ("Ruling Action", "proc", 3, 3, [
        ("ID", "target_ruling_id", "via R28 (earlier ruling)"), ("ID", "by_ruling_id", "via R29 (acting ruling)"),
        ("", "action_type", "AMENDS | OVERTURNS"), ("", "action_date", "")],
        "One later ruling (acting ruling) amending or overturning an earlier ruling (target ruling), with an action type and date.",
        "Draft key: (target_ruling_id, by_ruling_id).",
        "target_ruling_id, by_ruling_id, action_type: Plan §8. action_date: v4 §3.1, Plan §6.1 Q8 (each act dated). See conflict C-7."),
    "CL": ("Confidentiality Level", "access", 1, 1, [
        ("ID", "confidentiality_level_id", ""), ("U", "level_code", "PUBLIC … SEALED"), ("U", "rank_no", "0 – 3")],
        "One of four ranked levels: PUBLIC 0, RESTRICTED 1, CONFIDENTIAL 2, SEALED 3. Referenced separately by cases and documents.",
        "Draft key: confidentiality_level_id. Business: rank_no (unique).",
        "confidentiality_level_id, rank_no: Plan §8. level codes and ranks: Plan §3."),
    "RoleType": ("Role Type", "access", 0, 2, [
        ("ID", "role_type_id", ""), ("U", "role_code", ""), ("", "role_category", "PARTY | JUDICIAL | LEGAL")],
        "One role code with a category. Party roles: PLAINTIFF, DEFENDANT, APPELLANT, RESPONDENT, WITNESS. JUDGE and LAWYER are access codes, not Case Participant roles.",
        "Draft key: role_type_id. Business: role code.",
        "role_type_id: Plan §8. role_code: Plan §3, §11.1 Q5. role_category: working decision separates PARTY, JUDICIAL, and LEGAL for BR4 and access."),
    "RoleAccess": ("Role Access", "access", 0, 1, [
        ("ID", "role_type_id", "via R32"), ("ID", "confidentiality_level_id", "via R33")],
        "One permission: a given role type may see a given confidentiality level.",
        "Draft key: (role_type_id, confidentiality_level_id).",
        "role_type_id, confidentiality_level_id: Plan §8."),
}

ENTITY_ORDER = ["Court", "CourtLevel", "Chamber", "Party", "Person", "Org", "Judge", "Lawyer", "Panel",
                "PM", "CourtCase", "CaseLink", "CP", "Rep", "Hearing", "HP", "Doc", "DV", "Ruling",
                "RA", "CL", "RoleType", "RoleAccess"]


def geom(key):
    name, zone, c, r, rows = ENTITIES[key][:5]
    return COLX[c], ROWY[r], W, HDR + ROWH * len(rows) + PAD


# --------------------------------------------------------- relationships
# Marker kinds: one = exactly one, zeroOne = zero or one, oneMany = one or more,
# zeroMany = zero or more.
# Each record: id, first entity, second entity, first label, second label,
# v4 sentence about first, v4 sentence about second,
# "each first -> second" (= marker at SECOND end),
# "each second -> first" (= marker at FIRST end),
# draft-enforcement note (v4 s.4.1 last column).
CARD_TEXT = {"one": "exactly one", "zeroOne": "zero or one", "oneMany": "one or more", "zeroMany": "zero or more"}

RELS = [
    ("R1", "Court", "CourtLevel", "Court", "Court Level",
     "Each court must have exactly one court level.",
     "Each court level may classify zero or more courts.", "one", "zeroMany",
     "FK court.court_level_id."),
    ("R2", "Chamber", "Court", "Chamber", "Court",
     "Each chamber must belong to exactly one court.",
     "Each court must contain one or more chambers.", "one", "oneMany",
     "FK; UNIQUE (court_id, chamber_name). The DDL does not enforce “one or more”."),
    ("R3", "Panel", "Chamber", "Panel", "Chamber",
     "Each panel must belong to exactly one chamber.",
     "Each chamber may form zero or more panels.", "one", "zeroMany",
     "FK panel.chamber_id."),
    ("R4", "PM", "Panel", "Panel Membership", "Panel",
     "Each panel membership must belong to exactly one panel.",
     "Each panel must have one or more panel memberships, exactly one of which is presiding.", "one", "oneMany",
     "Draft enforces at most one presiding (partial unique index). “One or more” and “at least one presiding” are not enforced (BR2, D-O7)."),
    ("R5", "PM", "Judge", "Panel Membership", "Judge",
     "Each panel membership must be held by exactly one judge.",
     "Each judge may hold zero or more panel memberships, at most one per panel.", "one", "zeroMany",
     "PK (panel_id, judge_id)."),
    ("R6", "CourtCase", "Chamber", "Court Case", "Chamber",
     "Each court case must be heard by exactly one chamber.",
     "Each chamber may hear zero or more court cases.", "one", "zeroMany",
     "FK court_case.chamber_id."),
    ("R7", "CaseLink", "CourtCase", "Case Link", "Court Case (source case)",
     "Each case link must have exactly one source case: the original case of an appeal, retrial or split, or the absorbed case of a merge.",
     "Each court case may be the source case of zero or more case links.", "one", "zeroMany",
     "FK from_case_id."),
    ("R8", "CaseLink", "CourtCase", "Case Link", "Court Case (target case)",
     "Each case link must have exactly one target case, different from its source case: the appeal case, the retrial case, a resulting case of a split, or the surviving case of a merge.",
     "Each court case may be the target case of zero or more case links.", "one", "zeroMany",
     "FK to_case_id; CHECK from ≠ to (BR6); APPEAL trigger (BR1)."),
    ("R9", "Party", "Person / Organization", "Party", "Person / Organization",
     "Each party must be exactly one person or exactly one organization, never both.",
     "Each person, and each organization, must be exactly one party.", "exactly one of the two", "one",
     "Shared PK party_id; party_kind IN ('P','O'). Person 4 to confirm that a 'P' party cannot also get an organization row."),
    ("R10", "Judge", "Person", "Judge", "Person",
     "Each judge must be exactly one person.",
     "Each person may be zero or one judge.", "one", "zeroOne",
     "judge.party_id is PK and FK to person."),
    ("R11", "Lawyer", "Person", "Lawyer", "Person",
     "Each lawyer must be exactly one person.",
     "Each person may be zero or one lawyer.", "one", "zeroOne",
     "lawyer.party_id is PK and FK to person."),
    ("R12", "Lawyer", "Org", "Lawyer", "Organization (firm)",
     "Each lawyer may belong to zero or one firm.",
     "Each organization may be the firm of zero or more lawyers.", "zeroOne", "zeroMany",
     "FK firm_party_id, nullable for an independent lawyer (§12.1)."),
    ("R13", "CP", "CourtCase", "Case Participant", "Court Case",
     "Each case participant must belong to exactly one court case.",
     "Each court case may have zero or more case participants.", "one", "zeroMany",
     "FK. “Zero” assumes a case can be registered before its parties; if the client needs at least one plaintiff, this becomes a rule the FK cannot enforce."),
    ("R14", "CP", "Party", "Case Participant", "Party",
     "Each case participant must refer to exactly one party.",
     "Each party may have zero or more case participant records, in different cases or with several roles in one case.", "one", "zeroMany",
     "FK party_id."),
    ("R15", "CP", "RoleType", "Case Participant", "Role Type",
     "Each case participant must carry exactly one role type, and it must be a party role.",
     "Each role type may be carried by zero or more case participants.", "one", "zeroMany",
     "Working BR4: trigger blocks JUDICIAL and LEGAL categories from Case Participant."),
    ("R16", "Rep", "CP", "Representation", "Case Participant",
     "Each representation must be for exactly one case participant.",
     "Each case participant may have zero or more representations over time.", "one", "zeroMany",
     "PK (participant_id, lawyer_id, start_date)."),
    ("R17", "Rep", "Lawyer", "Representation", "Lawyer",
     "Each representation must be by exactly one lawyer.",
     "Each lawyer may have zero or more representations.", "one", "zeroMany",
     "FK lawyer_id."),
    ("R18", "Hearing", "CourtCase", "Hearing", "Court Case",
     "Each hearing must belong to exactly one court case.",
     "Each court case may have zero or more hearings.", "one", "zeroMany",
     "FK hearing.case_id NOT NULL."),
    ("R19", "Hearing", "Panel", "Hearing", "Panel",
     "Each hearing must be held before exactly one panel.",
     "Each panel may hold zero or more hearings, of one case or of several cases.", "one", "zeroMany",
     "FK hearing.panel_id NOT NULL."),
    ("R20", "HP", "Hearing", "Hearing Postponement", "Hearing",
     "Each hearing postponement must belong to exactly one hearing.",
     "Each hearing may have zero or more postponements.", "one", "zeroMany",
     "PK (hearing_id, postponement_no)."),
    ("R21", "Doc", "CourtCase", "Document", "Court Case",
     "Each document must belong to exactly one court case.",
     "Each court case may hold zero or more documents.", "one", "zeroMany",
     "FK case_id."),
    ("R22", "Doc", "CP", "Document", "Case Participant (filer)",
     "Each document must be filed by exactly one case participant of the same court case.",
     "Each case participant may file zero or more documents.", "one", "zeroMany",
     "Composite FK (filed_by_participant_id, case_id) (BR5)."),
    ("R23", "DV", "Doc", "Document Version", "Document",
     "Each document version must belong to exactly one document.",
     "Each document must have one or more versions.", "one", "oneMany",
     "PK (document_id, version_no). The DDL does not enforce “one or more”."),
    ("R24", "DV", "Person", "Document Version", "Person (author)",
     "Each document version must be created by exactly one person.",
     "Each person may create zero or more document versions.", "one", "zeroMany",
     "FK created_by. The plan does not say whether it is NOT NULL."),
    ("R25", "Ruling", "CourtCase", "Ruling", "Court Case",
     "Each ruling must belong to exactly one court case.",
     "Each court case may have zero or more rulings.", "one", "zeroMany",
     "FK case_id."),
    ("R26", "Ruling", "Panel", "Ruling", "Panel",
     "Each ruling must be issued by exactly one panel.",
     "Each panel may issue zero or more rulings.", "one", "zeroMany",
     "FK panel_id. Needed by RQ3. The link to the same case is not enforced (BR7, D-O1)."),
    ("R27", "Ruling", "Doc", "Ruling", "Document (ruling text)",
     "Each ruling may be recorded in zero or one document.",
     "Each document may record zero or one ruling.", "zeroOne", "zeroOne",
     "FK document_id UNIQUE. Optionality to be confirmed by Person 4."),
    ("R28", "RA", "Ruling", "Ruling Action", "Ruling (target ruling)",
     "Each ruling action must have exactly one target ruling: the earlier ruling being amended or overturned.",
     "Each ruling may be the target ruling of zero or more ruling actions.", "one", "zeroMany",
     "FK target_ruling_id."),
    ("R29", "RA", "Ruling", "Ruling Action", "Ruling (acting ruling)",
     "Each ruling action must be made by exactly one acting ruling: the later ruling, different from the target.",
     "Each ruling may be the acting ruling of zero or more ruling actions.", "one", "zeroMany",
     "FK by_ruling_id; action_type IN ('AMENDS','OVERTURNS'). The plan lists no check that the two rulings differ."),
    ("R30", "CourtCase", "CL", "Court Case", "Confidentiality Level",
     "Each court case must have exactly one confidentiality level.",
     "Each confidentiality level may apply to zero or more court cases.", "one", "zeroMany",
     "FK on court_case. Split from the plan's combined wording (D-O5)."),
    ("R31", "Doc", "CL", "Document", "Confidentiality Level",
     "Each document must have exactly one confidentiality level, set separately from its case's level.",
     "Each confidentiality level may apply to zero or more documents.", "one", "zeroMany",
     "FK on document (D-O5)."),
    ("R32", "RoleAccess", "RoleType", "Role Access", "Role Type",
     "Each role access entry must refer to exactly one role type.",
     "Each role type may have zero or more role access entries.", "one", "zeroMany",
     "PK (role_type_id, confidentiality_level_id)."),
    ("R33", "RoleAccess", "CL", "Role Access", "Confidentiality Level",
     "Each role access entry must refer to exactly one confidentiality level.",
     "Each confidentiality level may appear in zero or more role access entries.", "one", "zeroMany",
     "Same PK."),
]

# Classification lookups L1-L4 (Analysis v4 s.4.2). Drawn as attributes (D-O8 proposal).
LOOKUPS = [
    ("L1", "Court Case", "Case Type", "Each court case must have exactly one case type.",
     "Each case type may classify zero or more court cases.", "exactly one", "zero or more",
     "FK case_type_id.", "Attribute case_type on Court Case"),
    ("L2", "Hearing", "Hearing Outcome",
     "Each hearing may have zero or one hearing outcome, and must have exactly one once its status is HELD.",
     "Each hearing outcome may be recorded for zero or more hearings.", "zero or one (one if HELD)", "zero or more",
     "CHECK ((status = 'HELD') = (outcome IS NOT NULL)) (BR3).", "Attribute hearing_outcome on Hearing (optional; BR3 note)"),
    ("L3", "Document", "Document Type", "Each document must have exactly one document type.",
     "Each document type may classify zero or more documents.", "exactly one", "zero or more",
     "FK document_type_id.", "Attribute document_type on Document"),
    ("L4", "Ruling", "Ruling Type", "Each ruling must have exactly one ruling type.",
     "Each ruling type may classify zero or more rulings.", "exactly one", "zero or more",
     "FK ruling_type_id.", "Attribute ruling_type on Ruling"),
]

# Business rules (Analysis v4 s.4.3), short form used on the diagram.
BUSINESS_RULES = [
    ("BR1", "An APPEAL link's target case is at a strictly higher court level than its source case.", "Enforced in draft (trigger), APPEAL only"),
    ("BR2", "Each panel has one or more members and exactly one presiding judge.", "Working decision: require one presiding member before first use; DDL enforcement still needed"),
    ("BR3", "A hearing has an outcome if and only if its status is HELD.", "Enforced in draft (CHECK)"),
    ("BR4", "JUDICIAL and LEGAL role types (JUDGE, LAWYER) are never Case Participant roles.", "Working decision; Person 4 must block both categories in the trigger"),
    ("BR5", "A document is filed by a participant of the same case.", "Enforced in draft (composite FK)"),
    ("BR6", "A case cannot be linked to itself.", "Enforced in draft (CHECK)"),
    ("BR7", "A ruling's panel must have held at least one hearing of the same case.", "Working decision; Person 4 must enforce across tables"),
    ("BR8", "Participant start_date >= case filing_date; end_date <= nullable case closed_date.", "Working decision; add closed_date and enforce across tables"),
    ("BR9", "A person may not be a Case Participant in a case where they sit as a judge.", "Working decision; Person 4 must check inserts and panel assignments"),
    ("BR10", "No chain of MERGE / SPLIT links leads from a case back to itself.", "Working decision; reject a cycle when inserting a link"),
    ("BR11", "A role sees a case if allowed its level, and a document only if allowed both the case's and the document's level; roles are never merged.", "Matrix in Handoff_v1.3_and_Change_Log.md; enforcement still needed"),
]
