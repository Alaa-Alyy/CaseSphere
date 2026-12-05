"""Build the Person 2 handoff document (DOCX) from the same model as the diagram.

Usage: py build_handoff_doc.py <output.docx> <diagram.png>
Prepared with the help of Claude (an AI tool), per Project Rule 3.
"""
import os
import re
import sys

from docx import Document
from docx.enum.section import WD_ORIENT
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "diagrams", "source"))
from er_model import ENTITIES, ENTITY_ORDER, RELS, LOOKUPS, BUSINESS_RULES, CARD_TEXT  # noqa: E402

# Independent transcription of Analysis v4 s.6.2 ("each first -> second", "each second -> first").
V4_62 = {
    "R1": ("exactly one", "zero or more"), "R2": ("exactly one", "one or more"), "R3": ("exactly one", "zero or more"),
    "R4": ("exactly one", "one or more"), "R5": ("exactly one", "zero or more"), "R6": ("exactly one", "zero or more"),
    "R7": ("exactly one", "zero or more"), "R8": ("exactly one", "zero or more"),
    "R9": ("exactly one of the two", "exactly one"), "R10": ("exactly one", "zero or one"),
    "R11": ("exactly one", "zero or one"), "R12": ("zero or one", "zero or more"),
    **{f"R{i}": ("exactly one", "zero or more") for i in range(13, 23)},
    "R23": ("exactly one", "one or more"), "R24": ("exactly one", "zero or more"),
    "R25": ("exactly one", "zero or more"), "R26": ("exactly one", "zero or more"),
    "R27": ("zero or one", "zero or one"),
    **{f"R{i}": ("exactly one", "zero or more") for i in range(28, 34)},
}
SYMBOL = {"one": "||  exactly one", "zeroOne": "o|  zero or one", "oneMany": "|<  one or more", "zeroMany": "o<  zero or more"}
NAME = {k: v[0] for k, v in ENTITIES.items()}
TABLE_NAME = {"Court": "court", "CourtLevel": "court_level", "Chamber": "chamber", "Party": "party", "Person": "person",
              "Org": "organization", "Judge": "judge", "Lawyer": "lawyer", "Panel": "panel", "PM": "panel_member",
              "CourtCase": "court_case", "CaseLink": "case_link", "CP": "case_participant", "Rep": "representation",
              "Hearing": "hearing", "HP": "hearing_postponement", "Doc": "document", "DV": "document_version",
              "Ruling": "ruling", "RA": "ruling_action", "CL": "confidentiality_level", "RoleType": "role_type",
              "RoleAccess": "role_access"}


# ------------------------------------------------------------------ checks
def verify():
    problems = []
    for r in RELS:
        rid = r[0]
        if rid == "R9":
            if (r[7], CARD_TEXT[r[8]]) != V4_62[rid]:
                problems.append(rid)
            continue
        drawn = (CARD_TEXT[r[7]], CARD_TEXT[r[8]])
        if drawn != V4_62[rid]:
            problems.append(f"{rid} drawn {drawn} vs v4 6.2 {V4_62[rid]}")
        for sent, kind in ((r[5], r[7]), (r[6], r[8])):
            must = kind in ("one", "oneMany")
            if must and " must " not in f" {sent} ":
                problems.append(f"{rid} 'must' expected: {sent}")
            if not must and " may " not in f" {sent} ":
                problems.append(f"{rid} 'may' expected: {sent}")
    if len(RELS) != 33 or [r[0] for r in RELS] != [f"R{i}" for i in range(1, 34)]:
        problems.append("relationship list is not exactly R1-R33")
    if len(ENTITIES) != 23 or set(ENTITY_ORDER) != set(ENTITIES):
        problems.append("entity list is not the 23 entities")
    return problems


# ------------------------------------------------------------------ docx helpers
ARABIC_SPAN = re.compile(r"[؀-ۿ][؀-ۿً-ٟ\s\(\)،.0-9]*[؀-ۿً-ٟ\)]")


def rtl_safe(text):
    """Wrap each Arabic span in a right-to-left embedding so it keeps its word order inside English text."""
    return ARABIC_SPAN.sub(lambda m: "‫" + m.group(0) + "‬", text)


def shade(cell, hex_fill):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), hex_fill)
    tcPr.append(shd)


def repeat_header(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement("w:tblHeader")
    el.set(qn("w:val"), "true")
    trPr.append(el)


def table(doc, headers, rows, widths, size=8.5, header_fill="1F3864"):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    hdr = t.rows[0]
    repeat_header(hdr)
    for i, h in enumerate(headers):
        c = hdr.cells[i]
        c.text = ""
        run = c.paragraphs[0].add_run(h)
        run.bold = True
        run.font.size = Pt(size)
        run.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
        shade(c, header_fill)
    for row in rows:
        cells = t.add_row().cells
        for i, val in enumerate(row):
            cells[i].text = ""
            p = cells[i].paragraphs[0]
            bold = False
            if isinstance(val, tuple):
                val, bold = val
            run = p.add_run(rtl_safe(str(val)))
            run.font.size = Pt(size)
            run.bold = bold
    for row in t.rows:
        for i, w in enumerate(widths):
            row.cells[i].width = Cm(w)
    doc.add_paragraph()
    return t


def h(doc, text, level=1):
    doc.add_heading(text, level=level)


def para(doc, text, bold_lead=None, size=None, italic=False):
    p = doc.add_paragraph()
    if bold_lead:
        r = p.add_run(bold_lead)
        r.bold = True
    r = p.add_run(text)
    r.italic = italic
    if size:
        for run in p.runs:
            run.font.size = Pt(size)
    return p


def bullets(doc, items):
    for it in items:
        p = doc.add_paragraph(style="List Bullet")
        if isinstance(it, tuple):
            r = p.add_run(it[0])
            r.bold = True
            p.add_run(it[1])
        else:
            p.add_run(it)


def landscape(doc):
    s = doc.add_section()
    s.orientation = WD_ORIENT.LANDSCAPE
    s.page_width, s.page_height = Cm(29.7), Cm(21.0)
    for m in ("left_margin", "right_margin"):
        setattr(s, m, Cm(1.5))
    s.top_margin = s.bottom_margin = Cm(1.5)
    return s


def portrait(doc):
    s = doc.add_section()
    s.orientation = WD_ORIENT.PORTRAIT
    s.page_width, s.page_height = Cm(21.0), Cm(29.7)
    s.left_margin = s.right_margin = Cm(2.0)
    s.top_margin = s.bottom_margin = Cm(2.0)
    return s


# ------------------------------------------------------------------ content
DECISIONS = [
    ("P2-01", "Party specialization", "Party is a supertype with subtypes Person and Organization, sharing party_id. Total and disjoint (CQ1), drawn with a double line, a (d) circle and subset marks (R9).",
     "Two nullable columns (person_id, org_id) on the participation record, or one wide table with many empty columns.",
     "One identifier for every party; no “exactly one of two” check; Person and Organization are not unrelated entities.",
     "Party box, (d) circle, Person and Organization boxes; R14 attaches to Party, not to Person.", "In shared draft (D-1); team to confirm"),
    ("P2-02", "Role as a record", "Case Participant is an entity: one party + one case + one role type + a period (start_date, end_date). A second role in the same case is a second record.",
     "A role column on Person, or one table per role (plaintiff, witness, …).",
     "One person wears many hats without duplicating identity; one column cannot hold several roles. Gives RQ1 and CQ2.",
     "Case Participant box with R13 (case), R14 (party), R15 (role type).", "In shared draft (D-2); team to confirm"),
    ("P2-03", "Judge, Lawyer and Witness (Person 2 task 3)", "WITNESS (like PLAINTIFF, DEFENDANT, APPELLANT, RESPONDENT) is a Role Type value carried by Case Participant. A judge reaches a case only through Panel Membership → Panel → Hearing / Ruling. A lawyer reaches a case only through Representation → Case Participant.",
     "One participant table holding JUDGE and LAWYER as roles beside the party roles; or separate tables per role.",
     "A judge sits on a panel, not on a case, and the panel can differ by hearing (CQ4). A lawyer acts for a participant over a dated period and can be replaced (CQ15). Keeping both out of Case Participant also keeps BR4 meaningful.",
     "Judge → R5 → Panel Membership → R4 → Panel → R19 / R26; Lawyer → R17 → Representation → R16 → Case Participant.",
     "Shared contract §3 and D-3; team to confirm"),
    ("P2-04", "Judge and Lawyer against Person", "Judge and Lawyer are separate entities, each linked to exactly one Person by R10 / R11 (each person zero or one judge, zero or one lawyer), sharing party_id.",
     "A second, overlapping and partial specialization of Person into Judge / Lawyer.",
     "Analysis v4 writes R10 and R11 as relationships with these cardinalities; drawing them as such matches Person 1's sentences exactly. The meaning is the same and the diagram keeps a single, clear specialization (R9).",
     "Two 1 : 0..1 lines from Person (R10, R11).", "Person 2 drawing choice; Person 1 to confirm"),
    ("P2-05", "Panel Membership", "Panel Membership is an entity box between Panel and Judge with the attribute is_presiding. R4 states “one or more memberships, exactly one presiding”.",
     "A plain many-to-many line Panel – Judge (the plan's §6.3 / §7 drawing).",
     "The presiding flag needs a home. Cardinality cannot say “exactly one of them presides”: that is BR2. The draft enforces at most one presiding judge; at least one is open (D-O7, Person 4).",
     "Panel Membership box; BR2 in the rules panel.", "Proposed (D-O6) – not approved"),
    ("P2-06", "Case-to-case links", "One Case Link entity with two named relationships to Court Case: R7 source case and R8 target case. link_type ∈ {APPEAL, RETRIAL, MERGE, SPLIT}, link_date.",
     "A parent_case_id column on Court Case, or four link entities.",
     "Merges, splits and branching appeals (CQ8) are many-to-many; one parent column holds one parent only. Source and target keep Person 1's meanings (absorbed → surviving case for MERGE).",
     "Case Link box with two separate lines, each labelled.", "In shared draft (D-4); team to confirm"),
    ("P2-07", "Ruling amends / overturns ruling", "Ruling Action is an entity with R28 target ruling (earlier) and R29 acting ruling (later), action_type ∈ {AMENDS, OVERTURNS} and action_date.",
     "A status column on Ruling; or a plain self-relationship line.",
     "A status cannot say which ruling acted or record several acts; a plain line loses action_type and action_date. RQ3 and Q7 need the link.",
     "Ruling Action box with two labelled lines to Ruling.", "Ruling Action in shared draft (D-6); drawing as a box proposed (D-O6) – not approved"),
    ("P2-08", "Case and document confidentiality", "Two separate relationships: R30 Court Case – Confidentiality Level and R31 Document – Confidentiality Level.",
     "The plan's combined sentence “a case or a document must have exactly one level” (§6.3).",
     "A document carries its own level, which may differ from its case's level (CQ14, v4 §1.2). The draft already has both foreign keys.",
     "Two lines into Confidentiality Level.", "Proposed (D-O5) – not approved"),
    ("P2-09", "Who may see what (Person 2 task 4)", "Ranked Confidentiality Level (PUBLIC 0 … SEALED 3) and a Role Access entity (role type × level). Proposed BR11 shown as a note. No access matrix is drawn.",
     "A per-user access list; or drawing an access matrix as if approved.",
     "Role-based levels are easier to assign and explain (D-7). The matrix and the both-levels rule are open (D-O3), so the diagram records the structure only. Enforcement (views, RLS) is not part of the conceptual model.",
     "Role Access box (R32, R33); confidentiality note; BR11 in the rules panel.", "Structure in shared draft (D-7); BR11 and matrix open (D-O3)"),
    ("P2-10", "Classification lookups L1–L4", "Case Type, Hearing Outcome, Document Type and Ruling Type are attributes of Court Case, Hearing, Document and Ruling, marked L1–L4. Court Level, Role Type and Confidentiality Level are entities because rules depend on them.",
     "Draw all seven as entity boxes.",
     "Keeps the diagram readable without hiding any rule; the four become lookup tables in the logical model (Person 3).",
     "No extra boxes; L1–L4 tags on attributes; L1–L4 listed in the verification register.", "Proposed (D-O8) – needs Persons 2 and 3"),
    ("P2-11", "Postponements and versions", "Hearing Postponement and Document Version are dependent entities identified through their parent (hearing_id + postponement_no; document_id + version_no).",
     "A postponement counter on Hearing; overwriting documents or version columns on Document.",
     "A counter loses dates and reasons (RQ4 counts records); versions keep each revision and its author (R24, Q6).",
     "Two dependent boxes; identifier parts marked “via R20” and “via R23”.", "In shared draft (D-5, D-8); team to confirm"),
    ("P2-12", "Business identifiers", "Business identifiers from v4 §3.1 are marked U; the three not enforced in the draft (Panel, Case Participant, Hearing) are marked U* as proposals.",
     "Show only surrogate identifiers.",
     "Readiness criterion: every entity has a clear identifying key. Marking U* keeps D-O12 visibly open.",
     "U / U* tags on attributes.", "U from v4 §3.1; U* proposed (D-O12) – Persons 3, 4"),
    ("P2-13", "Notation and level of detail", "Crow's foot (IE) notation; EER symbols only for the R9 specialization. Identifiers underlined; parts inherited from a relationship marked “via Rn”. No foreign-key columns, no data types.",
     "Chen notation; or a relational-style diagram with all FK columns.",
     "Crow's foot shows must/may and one/many at both ends of every line, which is what the readiness criterion checks. Keeping FK columns out leaves the relational model to Person 3.",
     "Whole diagram.", "Person 2 choice; team to confirm it matches the course's required tool"),
    ("P2-14", "Scope", "Not drawn: hearing attendance (CQ12), court fees, a public-prosecutor party type, row-level security or per-role views.",
     "Adding them as extras.",
     "They are out of scope in v4 §1.3 or are change-request practice only (Plan §12.3).",
     "None.", "Follows v4 §1.3"),
]

OPEN_DECISIONS = [
    ("D-O1", "Meaning of “ruling panel connected to the case” (BR7)", "No change: R18, R19, R26 drawn exactly as written", "BR7 listed as open", "Persons 2, 3, 4"),
    ("D-O2", "Participant dates within the case's life (BR8)", "No change", "BR8 listed as open", "Persons 3, 4"),
    ("D-O3", "BR11 access rule and the access matrix", "No change to entities", "Confidentiality note and BR11 marked proposed/open; no matrix drawn", "Persons 2, 4; matrix: whole team"),
    ("D-O4", "Person may not participate in a case they judge (BR9)", "No change", "BR9 listed as open", "Person 1 (client), Person 4"),
    ("D-O5", "Two confidentiality relationships", "Drawn as proposed (R30, R31)", "Marked proposed in title, note and register", "Person 2 proposes; team approves"),
    ("D-O6", "Panel Membership and Ruling Action as boxes", "Drawn as proposed", "Marked proposed in title and register", "Person 2 proposes; team approves"),
    ("D-O7", "At least one presiding judge", "No change", "BR2 shows the enforcement gap", "Person 4"),
    ("D-O8", "Lookups as attributes", "Drawn as proposed (L1–L4 attributes)", "L1–L4 tags; legend", "Persons 2 and 3"),
    ("D-O9", "No MERGE/SPLIT cycles (BR10)", "No change", "BR10 listed as proposed", "Person 4 (Person 5 for queries)"),
    ("D-O10", "Date structure of Hearing / Hearing Postponement", "new_date drawn on Hearing Postponement as the D-O10 proposal (with postponed_from, reason, decision_date)", "Attribute labelled “proposed – D-O10 open”; Hearings note says open", "Persons 3, 4"),
    ("D-O11", "LAWYER counts as a role for RQ1", "No change (the lawyer path exists either way)", "Query coverage notes both options", "Whole team, before Person 5 writes RQ1"),
    ("D-O12", "Extra business-identifier uniqueness", "U* tags on Panel, Case Participant, Hearing", "Legend explains U*", "Persons 3, 4"),
]

QUERIES = [
    ("RQ1", "People who held more than one role (across or within cases)",
     "Party path: Person –R9– Party –R14– Case Participant –R15– Role Type, with R13 to Court Case. Judge path: Person –R10– Judge –R5– Panel Membership –R4– Panel, then R19 + R18 (hearing) or R26 + R25 (ruling) to Court Case. Lawyer path (if D-O11): Person –R11– Lawyer –R17– Representation –R16– Case Participant –R13– Court Case.",
     "Supported. All three paths end at the same Person, so one person's hats can be listed together and the distinct role codes counted (v4 §6.4). Whether LAWYER counts is D-O11; until D-O1 is decided, use both judge routes."),
    ("RQ2", "The complete appeal chain from a given case",
     "Court Case –R7– Case Link (link_type = APPEAL) –R8– Court Case, followed repeatedly from source to target.",
     "Supported. R7 and R8 are both zero-or-more, so the chain can branch and rejoin (CQ8); it is a DAG. BR1 (strictly higher level) prevents cycles."),
    ("RQ3", "Judges who sat on a panel whose ruling was later overturned",
     "Judge –R5– Panel Membership –R4– Panel –R26– Ruling –R28– Ruling Action (action_type = OVERTURNS); Judge –R10– Person for the name.",
     "Supported. The issuing panel's ruling must be the target ruling (R28). Panel Membership has no dates, so “sat on” means “was a member” (v4 §6.4; see C-5)."),
    ("RQ4", "Cases with a hearing postponed more than twice",
     "Court Case –R18– Hearing –R20– Hearing Postponement.",
     "Supported. Postponements are records, counted per hearing (not summed across a case's hearings)."),
]

VALIDATION = [
    ("1", "A person is Plaintiff and Witness in the same case.",
     "Two Case Participant records for the same Party (R14) and the same Court Case (R13), with different Role Types (R15). R14 allows several records per party “with several roles in one case”.", "Pass"),
    ("2", "A person is Judge in one case and Plaintiff in another.",
     "The same Person is a Judge (R10) who holds a Panel Membership (R5) on a panel that held hearings (R19 → R18) of case A; as a Party (R9) the person has a PLAINTIFF Case Participant record in case B. Blocking the same person in case A itself is BR9, open (D-O4).", "Pass (BR9 open)"),
    ("3", "An Organization is a Defendant and has a Lawyer.",
     "Organization is a Party (R9); its Case Participant record carries DEFENDANT (R14, R15). A Representation (R16) links that participant to a Lawyer (R17), who is a Person (R11) and may belong to a firm (R12).", "Pass"),
    ("4", "A case has multiple appeal branches.",
     "The original case is the source case (R7) of two APPEAL Case Links, each with a different target case (R8). R7 is zero-or-more.", "Pass"),
    ("5", "Two cases merge into one surviving case.",
     "One MERGE Case Link with the absorbed case as source (R7) and the surviving case as target (R8), dated. No new case is created (CQ9).", "Pass"),
    ("6", "One case splits into multiple resulting cases.",
     "The original case is the source (R7) of two or more SPLIT Case Links; each resulting case is a target (R8) with its own case_number (CQ10).", "Pass"),
    ("7", "A ruling is amended more than once.",
     "The ruling is the target ruling (R28) of several AMENDS Ruling Actions, each made by a different acting ruling (R29), each dated.", "Pass"),
    ("8", "A ruling is later overturned.",
     "A Ruling Action with action_type OVERTURNS, target = the earlier ruling (R28), acting = the later ruling (R29). An amended ruling can also be overturned later (CQ11).", "Pass"),
    ("9", "A hearing is postponed three times.",
     "Three Hearing Postponement records for the same Hearing (R20), postponement_no 1–3, each with a reason and a decision date.", "Pass"),
    ("10", "A document has multiple versions.",
     "Several Document Version records for one Document (R23, one or more), each version_no unique within the document and each created by a Person (R24).", "Pass"),
    ("11", "A document has a different confidentiality level from its case.",
     "R31 gives the Document its own level, separate from the Court Case's level (R30). BR11 (proposed) decides visibility using both levels.", "Pass (BR11 open)"),
    ("12", "A Panel has multiple Judges and exactly one presiding member.",
     "Several Panel Membership records for one Panel (R4, one or more), each with one Judge (R5); is_presiding marks the presiding member. “Exactly one presiding” is BR2: the draft enforces at most one; at least one is open (D-O7).", "Pass at concept level; enforcement gap recorded"),
]

CONFLICTS = [
    ("C-1", "Plan §7: “لازم تعيدوا رسمها بنفسكم … وتتأكدوا إن كل علاقة تطابق جملتيها في القسم 6.3” (redraw it yourselves and make sure every relationship matches its two sentences in §6.3). v4 §6.1 lists 23 entity boxes and §6.2 lists R1–R33.",
     "The plan's automatic Mermaid draft draws Panel–Judge, Participant–Lawyer, Role–Confidentiality and Ruling–Ruling as plain many-to-many lines and has no lines for R12 (firm), R22 (filer), R24 (version author) or R27 (ruling text).",
     "Following the Mermaid draft would lose is_presiding, the representation period, action_type and action_date, and four relationships.",
     "The diagram follows v4 (the later and more complete handoff). The Mermaid draft is treated as a superseded starting point.", "Person 1: confirm v4 supersedes Plan §6.3/§7 (D-O6 for the boxes)"),
    ("C-2", "Plan §6.3: “A chamber may form one or more panels.” v4 §4: “Where the team plan wrote ‘may … one or more’, this document writes ‘may … zero or more’.”",
     "“May … one or more” mixes optional and mandatory wording.",
     "Optional many ends are drawn o< (zero or more).",
     "None in the diagram. When the solution document is compiled, the §6.3 wording should be replaced by v4's.", "Person 1 / Person 6 (information)"),
    ("C-3", "Plan §6.3: “A case or a document must have exactly one level.” v4 R30, R31 and D-O5.",
     "One combined sentence versus two separate relationships.",
     "Drawn as two relationships (R30, R31).",
     "Adopt D-O5. The draft already has both foreign keys, so the schema does not change.", "Team approval (D-O5)"),
    ("C-4", "Plan §6.2, row Lawyer / Judge. Instance column: a person as judge, with “تاريخ تعيين” (appointment date), or as lawyer, with “رقم قيد” (registration number). Identifier column: “كود القاضي، ورقم القيد” (judge code, and the registration number). v4 §3.1 Judge: “Business: judge code and registration number (§6.2)”; v4 Lawyer: “Business: bar registration number (§6.2)”.",
     "In the plan the registration number belongs to the lawyer; v4 gives it to both Judge and Lawyer.",
     "The diagram gives Judge judge_code (U) and Lawyer bar_no (U). No registration number on Judge.",
     "Change v4 §3.1 Judge to “Business: judge code (§6.2)”.", "Person 1"),
    ("C-5", "Plan §6.2, Panel: “تشكيل قضاة في دائرة لفترة زمنية” (a formation of judges in a chamber for a period of time). v4 §3.1 Panel has no period; v4 §6.4: “Panel Membership has no dates in the draft, so ‘sat on’ means ‘was a member of the issuing panel’.”",
     "The plan gives a panel a period; v4 and the draft do not.",
     "No dates are drawn on Panel or Panel Membership (no unsupported attributes). RQ3 keeps v4's reading.",
     "Team decides whether Panel needs formed_on / dissolved_on (attributes only, no new relationship). If yes, Person 1 updates §3.1 and Person 2 adds them.", "Person 1 + team; Person 3"),
    ("C-6", "v4 §3.1 Document: “Draft key: document_id. Business: document number (§6.2).” Plan §8 lists no document-number column.",
     "A business identifier is named but no attribute carries it.",
     "Document is identified by document_id only; no document_no attribute is drawn.",
     "Person 1 confirms whether the document number is document_id or a separate unique document_no (which would be a U attribute).", "Person 1, Person 3"),
    ("C-7", "v4 §3.1 Ruling Action: “with an action type and date”. Plan §8 ruling_action lists only action_type IN ('AMENDS','OVERTURNS'). Plan §6.1 Q8 assumes each act is a separate record with a date.",
     "The date is in the definition but not in the draft table.",
     "action_date is drawn on Ruling Action.",
     "Person 3 carries action_date into the logical model; Person 4 adds the column.", "Persons 3, 4 (information)"),
    ("C-8", "Plan §3: “المفتاح الخارجي بنفس اسم المفتاح الأساسي اللي بيشاور عليه” (a foreign key has the same name as the primary key it points to). v4 §3.1 and Plan §8 use judge_id, lawyer_id, from_case_id, to_case_id, target_ruling_id, by_ruling_id.",
     "Role-named identifier parts do not follow the naming rule. When two references point at the same entity (R7/R8, R28/R29) they cannot both follow it.",
     "The diagram copies v4's names, as required.",
     "Person 3 records a naming exception for role-named references, so Person 6's name check passes.", "Team (Person 3 to propose)"),
    ("C-9", "v4 CQ13 / D-O10: Hearing keeps the original scheduled date; each postponement stores the date moved from, the new date, the reason and the decision date. Plan §8 gives only the postponement key.",
     "The date attributes are not settled.",
     "v1.1: Hearing.scheduled_at; on Hearing Postponement postponed_from, new_date, reason, decision_date. new_date (from CQ13 / D-O10) is labelled “proposed – D-O10 open”; v1.0 had omitted it.",
     "Decide D-O10. If rejected, remove new_date (attribute only; no relationship changes).", "Persons 3, 4 (D-O10)"),
    ("C-10", "v4 BR4: “Person 4 to confirm which category LAWYER has.”",
     "If LAWYER is not JUDICIAL, the BR4 trigger would let LAWYER be stored as a participant role.",
     "None in the diagram; the rules panel states that LAWYER is not a party role.",
     "Person 4 confirms that the trigger also blocks LAWYER.", "Person 4"),
]

QUALITY = [
    ("All 23 entities", "23 boxes, names as in v4 §6.1 (checked by script)"),
    ("All 33 relationships", "R1–R8 and R10–R33 as 32 labelled lines; R9 as the specialization (checked by script)"),
    ("Four classification lookups", "L1–L4 as attributes and in the register (D-O8 proposed)"),
    ("Every identifier", "Matches v4 §3.1 draft keys; see the entity register"),
    ("Two-sided cardinality", "Each line's markers compared with an independent transcription of v4 §6.2 (script: no differences)"),
    ("Must / may", "Each marker compared with the must/may wording of its v4 sentence (script: no differences)"),
    ("Party specialization", "Total, disjoint; shared party_id; discriminator party_kind"),
    ("Role modeling", "Case Participant with role type and period; JUDGE and LAWYER not party roles"),
    ("Case Link", "Separate source (R7) and target (R8) relationships, typed and dated"),
    ("Ruling Action", "Separate target (R28) and acting (R29) relationships, action_type and action_date"),
    ("Panel Membership", "Entity with is_presiding; BR2 enforcement gap stated"),
    ("Confidentiality", "R30 and R31 separate; Role Access entity; BR11 proposed; no matrix invented"),
    ("Query paths", "RQ1–RQ4 traced in section 9"),
    ("Open decisions", "D-O1–D-O12 status table; none marked approved"),
    ("Nothing invented", "Every attribute has a source (entity register); out-of-scope items not drawn"),
    ("Layout", "Script check: every line ends on its entities' borders, no line passes through a box, only 2 unavoidable crossings (R6 × R20, R13 × R31)"),
]


def build(out_path, png_path):
    problems = verify()
    if problems:
        raise SystemExit("VERIFY FAILED:\n" + "\n".join(problems))

    doc = Document()
    st = doc.styles["Normal"]
    st.font.name = "Calibri"
    st.font.size = Pt(10.5)
    s0 = doc.sections[0]
    s0.page_width, s0.page_height = Cm(21.0), Cm(29.7)
    s0.left_margin = s0.right_margin = Cm(2.0)

    t = doc.add_paragraph()
    r = t.add_run("Court Case Registry – Conceptual E-R Model")
    r.bold, r.font.size = True, Pt(22)
    t = doc.add_paragraph()
    r = t.add_run("Person 2 handoff: diagram, decision register, relationship verification and validation")
    r.font.size = Pt(13)
    para(doc, "Information Modelling Project – Idea 2: Wearing Many Hats. Prepared by Person 2 (Conceptual E-R). Draft v1.1, 5 December 2026.")
    para(doc, "v1.1 (after audit of the .drawio file against Analysis v4): added new_date to Hearing Postponement as a proposal "
              "under open decision D-O10 (source: v4 CQ13 and D-O10). No entity, relationship or cardinality changed. v1.0 files are kept in diagrams/backup_v1.0 and docs/backup_v1.0.",
         bold_lead="Change log. ")
    para(doc, "This document continues Person 1's Requirements Analysis v4. It does not redesign the model: every entity, identifier, relationship sentence and cardinality comes from v4 §3, §4 and §6.2. Decisions that are still open are marked open; nothing is marked approved without team confirmation.",
         bold_lead="Status: draft for team review. ")
    para(doc, "This draft and the diagram were prepared with the help of Claude, an AI tool, working from the three reference files listed in section 13. The diagram and this document are generated from one shared model file, so their names and numbers match. Every member should check and be able to explain each part.",
         bold_lead="Use of AI (Project Rule 3). ")

    h(doc, "Files delivered")
    table(doc, ["File", "Contents"], [
        ("diagrams/court_registry_conceptual_er.drawio", "Editable diagrams.net (draw.io) source of the final conceptual E-R diagram"),
        ("diagrams/court_registry_conceptual_er.png", "High-resolution image export (5880 × 3040 px)"),
        ("diagrams/court_registry_conceptual_er.pdf", "Vector PDF export of the diagram"),
        ("docs/Person2_Conceptual_ER_Handoff.docx / .pdf", "This document: decision register, relationship verification register R1–R33 and L1–L4, validation report"),
        ("diagrams/source/er_model.py, build_diagram.py; docs/source/build_handoff_doc.py",
         "The shared model and the scripts that draw the diagram and this document, so both can be regenerated after any change"),
    ], [7.5, 9.5])

    h(doc, "1. Purpose and boundaries")
    para(doc, "Person 2's four tasks (Team Plan §4, role 2) and where each is answered:")
    table(doc, ["Task", "Where answered"], [
        ("1. All entities and relationships with cardinality and must/may", "Diagram; section 4 (R1–R33, L1–L4)"),
        ("2. Difficult cases: party supertype/subtype, role as a relationship, case-to-case links, ruling-to-ruling actions", "Section 5; decisions P2-01, P2-02, P2-06, P2-07"),
        ("3. Judge, Lawyer and Witness: one table or separate; choice and rejected alternative", "Section 5.5; decisions P2-03, P2-04"),
        ("4. Confidentiality levels and who may see what", "Section 5.7; decisions P2-08, P2-09"),
    ], [9, 8])
    para(doc, "Readiness criteria (Team Plan §4): every relationship in the diagram has two matching sentences from Person 1 (section 4, checked by script), and every entity has a clear identifying key (section 3).")
    para(doc, "Not included, by role boundary: the relational model, 3NF and normalization (Person 3); DDL, triggers and constraints (Person 4); sample data and SQL queries (Person 5). Section 12 says how Person 3 should use the diagram.")

    # ---------------------------------------------------- diagram (landscape)
    landscape(doc)
    h(doc, "2. The conceptual E-R diagram")
    doc.add_picture(png_path, width=Cm(26.5))
    doc.paragraphs[-1].alignment = WD_ALIGN_PARAGRAPH.CENTER
    para(doc, "Notation: crow's foot (IE). The symbol at the far end of a line says how many of the far entity each instance must or may have: || exactly one, o| zero or one, |< one or more, o< zero or more. EER symbols are used only for R9 (double line = total, d = disjoint, cup = subset). ID = identifier (underlined; “via Rn” = the part comes from relationship Rn); U = unique business identifier; U* = proposed business identifier (D-O12). L1–L4 = classifications drawn as attributes (D-O8). Open the PDF or the .drawio file to zoom.", size=9)

    h(doc, "3. Entity and identifier register (23 entities)")
    rows = []
    for i, key in enumerate(ENTITY_ORDER, 1):
        name, zone, c, rr, attrs, definition, v4_id, sources = ENTITIES[key]
        ids = ", ".join(a[1] for a in attrs if a[0] == "ID")
        bus = "; ".join(f"{a[1]} ({a[0]}{', ' + a[2] if a[2] and a[0] != 'U' else ''})" for a in attrs if a[0] in ("U", "U*")) or "–"
        rows.append((str(i), (name, True), definition, f"({ids})" if "," in ids else ids, bus, v4_id, sources))
    table(doc, ["#", "Entity", "One instance is… (v4 §3.1)", "Identifier drawn", "Business identifier drawn",
                "v4 §3.1 identifier", "Attributes drawn and their sources"], rows, [0.7, 2.4, 5.6, 3.0, 3.6, 4.6, 6.8], size=7.5)

    h(doc, "4. Relationship verification register")
    para(doc, "Each row copies Person 1's two sentences (v4 §4.1) and shows what the diagram draws at each end. “Drawn at second end” answers “each first → second”; “drawn at first end” answers “each second → first” (v4 §6.2 reading rule).", size=9)
    para(doc, "Automated check when this document was built: (1) every drawn marker equals an independent transcription of v4 §6.2; (2) every “exactly one” or “one or more” marker belongs to a sentence that says must, and every “zero or …” marker to a sentence that says may; (3) the list is exactly R1–R33 and 23 entities. Result: no differences.",
         bold_lead="Verification. ", size=9)
    rows = []
    for r in RELS:
        rid, a, b, la, lb, s1, s2, c12, c21, note = r
        if rid == "R9":
            d2, d1, how = "EER: total, disjoint (d)", "– (shared party_id)", "Double line Party → (d) → Person, Organization"
        else:
            d2, d1, how = SYMBOL[c12], SYMBOL[c21], f"Line labelled “{rid}”"
        rows.append(((rid, True), la, lb, s1, s2, d2, d1, how, note, "✓"))
    table(doc, ["ID", "First entity", "Second entity", "v4 sentence about first", "v4 sentence about second",
                "Drawn at second end", "Drawn at first end", "In diagram", "Draft enforces (v4)", "Match"],
          rows, [0.9, 2.2, 2.4, 4.4, 4.4, 2.4, 2.4, 2.6, 3.8, 1.2], size=7.5)
    h(doc, "Classification lookups L1–L4 (v4 §4.2)", 2)
    table(doc, ["ID", "Entity", "Classification", "v4 sentence about first", "v4 sentence about second", "First → second",
                "Second → first", "Draft enforces", "How drawn (D-O8 proposed)"],
          [((l[0], True), *l[1:]) for l in LOOKUPS], [0.9, 2.0, 2.4, 4.8, 4.2, 2.5, 2.0, 3.6, 4.3], size=7.5)

    # ---------------------------------------------------- text sections (portrait)
    portrait(doc)
    h(doc, "5. How the difficult cases are modelled")
    h(doc, "5.1 Party as Person or Organization (R9)", 2)
    para(doc, "Party is the supertype; Person and Organization are its subtypes and share the identifier party_id. The specialization is total (every party is one of the two: double line) and disjoint (never both: d), following CQ1. party_kind (P | O) is the discriminator. Case Participant (R14) refers to Party, so a person and an organization take part in cases the same way. Organization can also be a law firm (R12) but never a judge or a lawyer, because R10 and R11 attach to Person only.")
    h(doc, "5.2 Role as a record, not an attribute (R13–R15)", 2)
    para(doc, "Case Participant is one party in one case under one role type for one period (start_date, end_date). A person who is plaintiff and witness in the same case has two records. Role Type holds the role codes and their category, so a new role (for example a public prosecutor, Plan §12.3) is new data, not a new structure.")
    h(doc, "5.3 Case-to-case links (R7, R8)", 2)
    para(doc, "Case Link joins two Court Case roles. R7 is the source case (the original case of an appeal, retrial or split, or the absorbed case of a merge); R8 is the target case (the appeal case, the retrial case, a resulting case of a split, or the surviving case of a merge). Each link has link_type (APPEAL, RETRIAL, MERGE, SPLIT) and link_date. Rules on top of the cardinality: BR1 (appeal to a strictly higher level), BR6 (source ≠ target), BR10 (no merge/split cycles, open).")
    h(doc, "5.4 Ruling amends or overturns ruling (R28, R29)", 2)
    para(doc, "Ruling Action joins two Ruling roles: R28 target ruling (the earlier ruling) and R29 acting ruling (the later ruling, different from the target). It carries action_type (AMENDS, OVERTURNS) and action_date, so one ruling can be amended more than once and later overturned (CQ11).")
    h(doc, "5.5 Judge, Lawyer and Witness (Person 2 task 3)", 2)
    para(doc, "Chosen design: WITNESS is a Role Type value, carried by Case Participant like the other party roles (PLAINTIFF, DEFENDANT, APPELLANT, RESPONDENT). JUDGE and LAWYER are not party roles. A judge reaches a case only through Panel Membership → Panel → Hearing or Ruling; a lawyer only through Representation → Case Participant. Judge and Lawyer are separate entities, each tied to exactly one Person (R10, R11).")
    para(doc, "Rejected alternative: one participant table holding JUDGE and LAWYER as roles next to the party roles (or one table per role). Reason: a judge sits on a panel, not on a case, and the panel can change between hearings (CQ4); a lawyer acts for a participant over a dated period and can be replaced (CQ15). Both need their own path. BR4 (no JUDICIAL role type as a participant role) protects this choice in the database. See P2-03 and P2-04.")
    h(doc, "5.6 Panel Membership and the presiding judge (R4, R5, BR2)", 2)
    para(doc, "Panel Membership is an entity between Panel and Judge with the attribute is_presiding. The business requirement (R4, BR2) is that each panel has one or more members, exactly one of whom presides. Cardinality cannot express “exactly one of them presides”, so it is a business rule. Current enforcement in the draft: a partial unique index stops a second presiding judge (at most one). Nothing yet requires a first one (at least one); that is D-O7, assigned to Person 4. This diagram does not claim the gap is solved.")
    h(doc, "5.7 Confidentiality and who may see what (Person 2 task 4)", 2)
    para(doc, "Confidentiality Level holds four ranked levels: PUBLIC 0, RESTRICTED 1, CONFIDENTIAL 2, SEALED 3. A court case has exactly one level (R30), and a document has exactly one level of its own (R31), set separately from its case (D-O5). Role Access is an associative entity between Role Type and Confidentiality Level (R32, R33): each entry says that a role type may see a level. Access depends on the role being used.")
    para(doc, "Proposed BR11 (D-O3, open): a role may see a case only if Role Access allows the case's level; it may see a document only if Role Access allows both the case's and the document's level. Access is checked against the role the person is acting in, and the permissions of several roles are never merged. No access matrix has been approved, so none is drawn; the example in v4 §1.2 is illustrative only. Per-role views or row-level security are implementation choices outside Person 2's task.")

    landscape(doc)
    h(doc, "6. Conceptual design decision register (for Person 1)")
    para(doc, "Status values: “In shared draft – team to confirm” = already in the team's draft (Plan §10.2, v4 §5.1); “Proposed – not approved” = an open decision drawn as proposed; “Person 2 choice” = a drawing decision made here for Person 1 to confirm.", size=9)
    table(doc, ["ID", "Decision", "Selected design", "Rejected alternative", "Reason", "Impact on the diagram", "Status"],
          [((d[0], True), (d[1], True), *d[2:]) for d in DECISIONS], [1.2, 2.4, 5.6, 3.8, 5.6, 4.0, 3.6], size=7.5)

    h(doc, "7. Open decisions and how the diagram treats them")
    table(doc, ["ID", "Question", "Effect on the drawing", "How it is shown", "Owner"],
          [((o[0], True), *o[1:]) for o in OPEN_DECISIONS], [1.4, 6.5, 6.5, 6.0, 5.8], size=8)

    h(doc, "8. Conflicts and issues found while checking the sources")
    para(doc, "Each item quotes the source, explains the conflict and its effect, proposes a correction and names who must approve it. None has been resolved silently: where the diagram had to choose, it follows Analysis v4 and the choice is stated here.", size=9)
    table(doc, ["ID", "Source (quoted)", "Conflict", "Effect on the conceptual model", "Proposed correction", "Approval"],
          [((c[0], True), *c[1:]) for c in CONFLICTS], [1.0, 7.3, 4.2, 4.6, 5.0, 4.1], size=7.5)

    h(doc, "9. Required query coverage (RQ1–RQ4)")
    para(doc, "Person 2 does not write SQL. This table shows that the diagram contains every entity and relationship each required query needs (v4 §6.4). The model was not changed to make any query easier.", size=9)
    table(doc, ["Query", "Question", "Path in the diagram", "Result"], [((q[0], True), *q[1:]) for q in QUERIES],
          [1.3, 4.5, 11.0, 9.9], size=8)

    h(doc, "10. Validation report")
    para(doc, "Twelve scenarios were walked through the diagram. They are checks of the model, not new entities or relationships.", size=9)
    table(doc, ["#", "Scenario", "How the model records it", "Result"], VALIDATION, [0.8, 5.2, 16.5, 4.2], size=8)
    para(doc, "Summary: all 12 scenarios can be recorded with the 23 entities and R1–R33 as drawn. Three depend on business rules that cardinality cannot express and whose enforcement is open or partial: BR9 (scenario 2), BR11 (scenario 11) and BR2's “at least one presiding judge” (scenario 12).")

    h(doc, "11. Final quality check (against Analysis v4)")
    table(doc, ["Item", "Result"], [((q[0], True), q[1]) for q in QUALITY], [6, 20.7], size=8.5)

    portrait(doc)
    h(doc, "12. Handoff to Person 3: how to use the diagram")
    bullets(doc, [
        ("Names. ", "Each entity box becomes one table, named as in Plan §3 and §8 (snake_case, singular). Mapping: " +
         "; ".join(f"{NAME[k]} → {TABLE_NAME[k]}" for k in ENTITY_ORDER) + ". Note that Panel Membership becomes panel_member."),
        ("Keys. ", "Underlined ID attributes are the identifiers from v4 §3.1. Parts marked “via Rn” come from relationship Rn and become foreign-key parts of a composite primary key (Panel Membership, Case Link, Representation, Hearing Postponement, Document Version, Ruling Action, Role Access)."),
        ("Relationships. ", "On every line, the side with the crow's foot (many) receives the foreign key. Optional single ends (o|) become nullable foreign keys: R12 (lawyer's firm) and R27 (ruling text, UNIQUE in the draft)."),
        ("Specialization. ", "R9 maps to party, person and organization sharing party_id (D-1). Judge and Lawyer (R10, R11) also use party_id as primary and foreign key to person."),
        ("Lookups. ", "Attributes tagged L1–L4 become the lookup tables case_type, hearing_outcome, document_type and ruling_type, if D-O8 is approved as proposed."),
        ("Unique business identifiers. ", "U becomes a UNIQUE constraint; U* is proposed only (D-O12) and needs agreement from Persons 3 and 4."),
        ("What the diagram cannot carry. ", "Mandatory “one or more” ends (R2, R4, R23) and BR1–BR11 are not foreign keys. Pass them to Person 4 using the rules panel and v4 §4.3."),
        ("Items still open that affect your tables. ", "C-5 (panel period), C-6 (document number), C-7 (action_date), C-8 (naming of role-named keys), D-O10 (hearing dates), D-O12 (unique identifiers)."),
        ("Changes. ", "If the logical model needs a new name, attribute or relationship, tell Person 1 and Person 2 so the document, the diagram and the DDL stay the same (Person 6 checks this). To update the diagram, edit diagrams/source/er_model.py and rerun the two build scripts."),
    ])

    h(doc, "13. Sources")
    bullets(doc, [
        ("Information-Modelling-Project.docx: ", "the official brief. Idea 2 story, what to model, the four required queries, the deliverables and Project Rules 1–3."),
        ("Court-Registry-Team-Plan.pdf (30 November 2026): ", "§3 shared contract, §4 Person 2's role, §5 handoff matrix, §6 Person 1 material, §7 the automatic Mermaid draft, §8 draft tables, §9–§12 for attribute sources and rules."),
        ("Court Registry – Analysis v4.docx (Person 1): ", "§3 entity definitions and identifiers, §4 relationships R1–R33, lookups L1–L4 and business rules BR1–BR11, §5 decisions D-1–D-8 and D-O1–D-O12, §6 drawing reference."),
        ("Use of AI: ", "the diagram, the scripts and this document were prepared with the help of Claude, an AI tool, from the three files above. No client answer, team agreement or test result is invented; open points are marked open."),
    ])

    doc.save(out_path)
    print("written", out_path)


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
