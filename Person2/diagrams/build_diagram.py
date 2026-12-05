"""Build the Person 2 conceptual E-R diagram.

Outputs (written to the folder given as the first argument):
  court_registry_conceptual_er.drawio  editable diagrams.net source
  court_registry_conceptual_er.png     raster export
  court_registry_conceptual_er.pdf     vector export

The .drawio file and the PNG/PDF are drawn from the same coordinates below,
so they show the same diagram. The script also runs geometric checks and
prints a report (endpoints on borders, no line through a box, crossings).

Prepared with the help of Claude (an AI tool), per Project Rule 3.
"""
import math
import os
import sys
import textwrap
from xml.sax.saxutils import escape

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Circle, Arc

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from er_model import ENTITIES, RELS, ZONES, BUSINESS_RULES, geom, W, HDR, ROWH  # noqa: E402

CANVAS_W, CANVAS_H = 2940, 1520

# ------------------------------------------------------------------ routes
# Each route starts on the FIRST entity of the relationship (Analysis v4 order)
# and ends on the SECOND entity. Marker at first end = "each second -> first";
# marker at second end = "each first -> second".
ROUTES = {
    "R1":  [(2290, 440), (2290, 248)],
    "R2":  [(2020, 480), (2140, 480)],
    "R3":  [(1870, 730), (1870, 538)],
    "R4":  [(1870, 1020), (1870, 848)],
    "R5":  [(1870, 1118), (1870, 1310)],
    "R6":  [(1130, 440), (1130, 360), (1820, 360), (1820, 440)],
    "R7":  [(960, 268), (960, 440)],
    "R8":  [(1060, 268), (1060, 440)],
    "R10": [(1720, 1350), (1180, 1350)],
    "R11": [(190, 1388), (190, 1470), (1030, 1470), (1030, 1408)],
    "R12": [(340, 1350), (460, 1350)],
    "R13": [(680, 730), (680, 650), (920, 650), (920, 598)],
    "R14": [(610, 828), (610, 1020)],
    "R15": [(460, 765), (340, 765)],
    "R16": [(340, 1090), (400, 1090), (400, 805), (460, 805)],
    "R17": [(190, 1138), (190, 1310)],
    "R18": [(1300, 500), (1180, 500)],
    "R19": [(1600, 530), (1660, 530), (1660, 755), (1720, 755)],
    "R20": [(1450, 308), (1450, 440)],
    "R21": [(1030, 730), (1030, 598)],
    "R22": [(880, 790), (760, 790)],
    "R23": [(1030, 1020), (1030, 848)],
    "R24": [(1100, 1098), (1100, 1310)],
    "R25": [(1360, 730), (1360, 670), (1130, 670), (1130, 598)],
    "R26": [(1600, 785), (1720, 785)],
    "R27": [(1300, 770), (1180, 770)],
    "R28": [(1400, 1020), (1400, 828)],
    "R29": [(1500, 1020), (1500, 828)],
    "R30": [(880, 490), (760, 490)],
    "R31": [(960, 730), (960, 700), (540, 700), (540, 538)],
    "R32": [(190, 518), (190, 730)],
    "R33": [(340, 479), (460, 479)],
}
# label text, position along the path (0..1), vertical offset
LABELS = {
    "R1": ("R1 classifies", .5, 0), "R2": ("R2 contains", .5, -14), "R3": ("R3 forms", .5, 0),
    "R4": ("R4 has members", .5, 0), "R5": ("R5 holds seat", .5, 0), "R6": ("R6 hears", .69, 0),
    "R7": ("R7 source case", .42, 0), "R8": ("R8 target case", .58, 0),
    "R10": ("R10 is a judge", .5, 0), "R11": ("R11 is a lawyer", .5, 0), "R12": ("R12 firm of", .5, -14),
    "R13": ("R13 has participants", .5, 0), "R14": ("R14 plays", .5, 0), "R15": ("R15 role", .5, -14),
    "R16": ("R16 for", .5, 0), "R17": ("R17 by", .5, 0), "R18": ("R18 hearings", .5, -14),
    "R19": ("R19 held before", .5, 0), "R20": ("R20 postpones", .77, 0), "R21": ("R21 holds", .5, 0),
    "R22": ("R22 filed by", .5, -14), "R23": ("R23 has versions", .5, 0), "R24": ("R24 created by", .5, 0),
    "R25": ("R25 has rulings", .5, 0), "R26": ("R26 issued by", .5, -14), "R27": ("R27 recorded in", .5, -14),
    "R28": ("R28 target", .5, 0), "R29": ("R29 acting", .5, 0), "R30": ("R30 case level", .5, -14),
    "R31": ("R31 document level", .28, 0), "R32": ("R32 for role", .5, 0), "R33": ("R33 allows", .5, -14),
}
JUMPERS = ("R6", "R31")   # drawn last; they bridge the two unavoidable crossings

# Specialization R9 (EER notation): Party --(double line)--> (d) --> Person, Organization
SPEC_C = (610, 1185)
SPEC_R = 17
SPEC_PARTY = [(610, 1098), (610, SPEC_C[1] - SPEC_R)]
SPEC_ORG = [(610, SPEC_C[1] + SPEC_R), (610, 1310)]
SPEC_PERSON = [(SPEC_C[0] + SPEC_R, SPEC_C[1]), (960, SPEC_C[1]), (960, 1310)]
SUBSET_MARKS = [(610, 1262), (960, 1262)]
R9_TEXT = ("R9 – total (double line), disjoint (d)",
           "Each party is exactly one person or one organization, never both; shared party_id; party_kind P | O.")

MARK = {"one": "ERmandOne", "zeroOne": "ERzeroToOne", "oneMany": "ERoneToMany", "zeroMany": "ERzeroToMany"}

TITLE = "Court Case Registry – Conceptual E-R Diagram"
SUBTITLE = [
    "Information Modelling Project · Idea 2: Wearing Many Hats · Person 2 deliverable · Working baseline v1.3, 5 December 2026 (adds panel term, case close date and document number) · "
    "Built from Person 1's Analysis v4 and the team plan: 23 entities, R1–R33, L1–L4 as attributes; proposed attributes are marked.",
    "Status: selected working defaults, ready for team review; no client interview is claimed. See Handoff_v1.3_and_Change_Log.md for decisions, assumptions and implementation owners. "
    "Prepared with the help of Claude (an AI tool), per Project Rule 3.",
]

NOTES = [
    # x, y, w, h, heading, paragraphs
    (40, 150, 800, 180, "Confidentiality and role access (R30–R33)", [
        "Levels (rank): PUBLIC 0 · RESTRICTED 1 · CONFIDENTIAL 2 · SEALED 3. A higher level needs a higher permission.",
        "R30 and R31 are separate: each document has its own level, set separately from its case's level (working decision D-O5).",
        "Role Access records which role type may see which level (D-7).",
        "Working BR11 (D-O3): a role sees a case only if it is allowed the case's level, and a document only if it is allowed both "
        "the case's and the document's level. Access is checked for the role the person is acting in; the permissions of several roles are never merged.",
        "The working access matrix is in Handoff_v1.3_and_Change_Log.md; team confirmation is still required. Enforcement (per-role views or row-level security) is outside the conceptual model.",
    ]),
    (1720, 150, 380, 180, "Hearings (R18–R20)", [
        "Different hearings of one case may sit before different panels (CQ4).",
        "BR3: hearing_outcome is recorded only when status = HELD.",
        "Each postponement is its own record (D-5); RQ4 counts postponements per hearing, not per case.",
        "D-O10 working decision: Hearing keeps its original scheduled_at; each postponement records postponed_from, new_date, reason and decision_date.",
    ]),
]
LEGEND_BOX = (2140, 600, 760, 280)
RULES_BOX = (2140, 900, 760, 340)
LEGEND_MARKS = [("one", "exactly one  (must … one)"), ("zeroOne", "zero or one  (may … one)"),
                ("oneMany", "one or more  (must … one or more)"), ("zeroMany", "zero or more  (may … zero or more)")]
LEGEND_TEXT = [
    "Read a line from one entity to the other: the symbol at the FAR end says how many of the far entity each instance must or may have.",
    "ID = identifier (underlined); “via Rn” = the part comes from relationship Rn.  U = unique business identifier (Analysis v4 §3.1).  "
    "U* = proposed business identifier, pending team confirmation.",
    "L1–L4 = classification shown as an attribute (D-O8, proposed); each becomes a lookup table in the logical model.",
    "Double line + circle (d) + ∪ = total, disjoint specialization (R9). A gap (PNG/PDF) or arc (draw.io) on a line = two lines crossing, not a connection.",
]
RULES_TAIL = [
    "Hats (D-2, D-3): party roles are PLAINTIFF, DEFENDANT, APPELLANT, RESPONDENT, WITNESS, carried by Case Participant. A judge reaches a case only "
    "through Panel Membership → Panel → Hearing / Ruling; a lawyer only through Representation → Case Participant.",
    "R8 and R29: a link joins two different cases (BR6); the acting ruling differs from the target ruling (stated in R29, not enforced in the draft).",
]


# ------------------------------------------------------------------ helpers
def path_len(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def point_at(pts, t):
    target = path_len(pts) * t
    for i in range(len(pts) - 1):
        seg = math.dist(pts[i], pts[i + 1])
        if target <= seg or i == len(pts) - 2:
            f = 0 if seg == 0 else min(1, target / seg)
            return (pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f)
        target -= seg


def rel(rid):
    for r in RELS:
        if r[0] == rid:
            return r
    raise KeyError(rid)


def on_border(pt, key):
    x, y, w, h = geom(key)
    px, py = pt
    return ((abs(px - x) < .5 or abs(px - x - w) < .5) and y <= py <= y + h) or \
           ((abs(py - y) < .5 or abs(py - y - h) < .5) and x <= px <= x + w)


def segs(pts):
    return [(pts[i], pts[i + 1]) for i in range(len(pts) - 1)]


def seg_hits_box(a, b, box, margin=1):
    x, y, w, h = box
    x0, x1 = sorted((a[0], b[0]))
    y0, y1 = sorted((a[1], b[1]))
    return x0 < x + w - margin and x1 > x + margin and y0 < y + h - margin and y1 > y + margin


def cross(s1, s2):
    (a, b), (c, d) = s1, s2
    if a[0] == b[0] and c[1] == d[1]:
        v, hz = s1, s2
    elif a[1] == b[1] and c[0] == d[0]:
        v, hz = s2, s1
    else:
        return None
    vx = v[0][0]
    vy0, vy1 = sorted((v[0][1], v[1][1]))
    hy = hz[0][1]
    hx0, hx1 = sorted((hz[0][0], hz[1][0]))
    if hx0 < vx < hx1 and vy0 < hy < vy1:
        return (vx, hy)
    return None


# ------------------------------------------------------------------ checks
def run_checks():
    report, ok = [], True
    for rid, pts in ROUTES.items():
        r = rel(rid)
        if not on_border(pts[0], r[1]) or not on_border(pts[-1], r[2]):
            ok = False
            report.append(f"ENDPOINT {rid} not on border")
        for a, b in segs(pts):
            if a[0] != b[0] and a[1] != b[1]:
                ok = False
                report.append(f"DIAGONAL segment in {rid}")
            for key in ENTITIES:
                if key in (r[1], r[2]):
                    continue
                if seg_hits_box(a, b, geom(key)):
                    ok = False
                    report.append(f"{rid} passes through {key}")
    keys = list(ENTITIES)
    for i, k1 in enumerate(keys):
        for k2 in keys[i + 1:]:
            x1, y1, w1, h1 = geom(k1)
            x2, y2, w2, h2 = geom(k2)
            if x1 < x2 + w2 and x2 < x1 + w1 and y1 < y2 + h2 and y2 < y1 + h1:
                ok = False
                report.append(f"OVERLAP {k1} {k2}")
    allp = dict(ROUTES)
    allp["R9a"], allp["R9b"], allp["R9c"] = SPEC_PARTY, SPEC_ORG, SPEC_PERSON
    crossings = []
    ids = list(allp)
    for i, e1 in enumerate(ids):
        for e2 in ids[i + 1:]:
            for s1 in segs(allp[e1]):
                for s2 in segs(allp[e2]):
                    p = cross(s1, s2)
                    if p:
                        crossings.append((e1, e2, p))
    for k in (*[n[:4] for n in NOTES], LEGEND_BOX, RULES_BOX):
        for rid, pts in allp.items():
            for a, b in segs(pts):
                if seg_hits_box(a, b, k):
                    ok = False
                    report.append(f"{rid} passes through note box {k}")
    return ok, report, crossings


# ------------------------------------------------------------------ draw.io
def row_html(tag, name, note):
    t = escape(tag) if tag else ""
    nm = f"<u>{escape(name)}</u>" if tag == "ID" else escape(name)
    out = f'<font face="Courier New"><b>{t:<3}</b></font>'.replace(" ", "&nbsp;") if tag else \
        '<font face="Courier New">&nbsp;&nbsp;&nbsp;</font>'
    out += f"&nbsp;{nm}"
    if note:
        out += f' <font color="#6b6b6b" style="font-size:10px">{escape(note)}</font>'
    return out


def build_drawio(path):
    cells = []
    nid = [0]

    def new_id(p):
        nid[0] += 1
        return f"{p}{nid[0]}"

    def add(xml):
        cells.append(xml)

    def text_cell(cid, html, x, y, w, h, style):
        add(f'<mxCell id="{cid}" value="{escape(html, {chr(34): "&quot;"})}" style="{style}" vertex="1" parent="1">'
            f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')

    # title
    sub = "<br>".join(escape(s) for s in SUBTITLE)
    text_cell("title", f'<b style="font-size:24px">{escape(TITLE)}</b><br><span style="font-size:12px">{sub}</span>',
              40, 20, 2860, 100, "text;html=1;align=left;verticalAlign=top;whiteSpace=wrap;spacing=4;")
    # notes
    for i, (x, y, w, h, head, paras) in enumerate(NOTES):
        body = "".join(f"<li>{escape(p)}</li>" for p in paras)
        text_cell(f"note{i}", f'<b>{escape(head)}</b><ul style="margin:4px 0 0 0;padding-left:16px">{body}</ul>', x, y, w, h,
                  "rounded=1;arcSize=4;whiteSpace=wrap;html=1;fillColor=#fff2cc;strokeColor=#d6b656;fontSize=11;"
                  "align=left;verticalAlign=top;spacing=8;")
    # entities
    for key, (name, zone, c, r, rows, *_rest) in ENTITIES.items():
        x, y, w, h = geom(key)
        fill, stroke, _ = ZONES[zone]
        add(f'<mxCell id="e_{key}" value="{escape(name)}" style="swimlane;fontStyle=1;childLayout=stackLayout;horizontal=1;'
            f'startSize={HDR};horizontalStack=0;resizeParent=1;resizeParentMax=0;resizeLast=0;collapsible=0;marginBottom=8;'
            f'html=1;fillColor={fill};strokeColor={stroke};swimlaneFillColor=#ffffff;fontSize=13;" vertex="1" parent="1">'
            f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')
        for i, (tag, an, note) in enumerate(rows):
            html = row_html(tag, an, note)
            add(f'<mxCell id="e_{key}_{i}" value="{escape(html, {chr(34): "&quot;"})}" style="text;strokeColor=none;'
                f'fillColor=none;align=left;verticalAlign=middle;spacingLeft=6;spacingRight=4;overflow=hidden;rotatable=0;'
                f'points=[[0,0.5],[1,0.5]];portConstraint=eastwest;html=1;fontSize=11;" vertex="1" parent="e_{key}">'
                f'<mxGeometry y="{HDR + ROWH * i}" width="{w}" height="{ROWH}" as="geometry"/></mxCell>')
    # relationships (jumpers last, so their arcs sit on top)
    order = [k for k in ROUTES if k not in JUMPERS] + list(JUMPERS)
    for rid in order:
        pts = ROUTES[rid]
        r = rel(rid)
        sx, sy, sw, sh = geom(r[1])
        tx, ty, tw, th = geom(r[2])
        ex, ey = (pts[0][0] - sx) / sw, (pts[0][1] - sy) / sh
        nx, ny = (pts[-1][0] - tx) / tw, (pts[-1][1] - ty) / th
        start, end = MARK[r[8]], MARK[r[7]]
        jump = "jumpStyle=arc;jumpSize=12;" if rid in JUMPERS else ""
        text, t, dy = LABELS[rid]
        style = (f"edgeStyle=none;html=1;rounded=0;startArrow={start};endArrow={end};startFill=0;endFill=0;"
                 f"startSize=12;endSize=12;strokeWidth=1.3;exitX={ex:.4f};exitY={ey:.4f};exitDx=0;exitDy=0;exitPerimeter=0;"
                 f"entryX={nx:.4f};entryY={ny:.4f};entryDx=0;entryDy=0;entryPerimeter=0;fontSize=10;"
                 f"labelBackgroundColor=#ffffff;{jump}")
        mids = "".join(f'<mxPoint x="{p[0]}" y="{p[1]}"/>' for p in pts[1:-1])
        arr = f'<Array as="points">{mids}</Array>' if mids else ""
        off = f'<mxPoint y="{dy}" as="offset"/>' if dy else ""
        add(f'<mxCell id="{rid}" value="{escape(text)}" style="{style}" edge="1" parent="1" source="e_{r[1]}" target="e_{r[2]}">'
            f'<mxGeometry x="{2 * t - 1:.3f}" relative="1" as="geometry">{arr}{off}</mxGeometry></mxCell>')
    # specialization R9
    cxp, cyp = SPEC_C
    add(f'<mxCell id="spec_d" value="d" style="ellipse;whiteSpace=wrap;html=1;aspect=fixed;fontStyle=1;fontSize=14;" vertex="1" parent="1">'
        f'<mxGeometry x="{cxp - SPEC_R}" y="{cyp - SPEC_R}" width="{2 * SPEC_R}" height="{2 * SPEC_R}" as="geometry"/></mxCell>')
    add('<mxCell id="R9_total" value="" style="shape=link;html=1;endArrow=none;width=6;exitX=0.5;exitY=1;exitDx=0;exitDy=0;'
        'entryX=0.5;entryY=0;entryDx=0;entryDy=0;" edge="1" parent="1" source="e_Party" target="spec_d">'
        '<mxGeometry relative="1" as="geometry"/></mxCell>')
    add('<mxCell id="R9_org" value="" style="edgeStyle=none;html=1;endArrow=none;strokeWidth=1.3;exitX=0.5;exitY=1;exitDx=0;exitDy=0;'
        'entryX=0.5;entryY=0;entryDx=0;entryDy=0;" edge="1" parent="1" source="spec_d" target="e_Org">'
        '<mxGeometry relative="1" as="geometry"/></mxCell>')
    px_rel = (960 - geom("Person")[0]) / W
    add(f'<mxCell id="R9_person" value="" style="edgeStyle=none;html=1;endArrow=none;strokeWidth=1.3;exitX=1;exitY=0.5;exitDx=0;exitDy=0;'
        f'entryX={px_rel:.4f};entryY=0;entryDx=0;entryDy=0;entryPerimeter=0;" edge="1" parent="1" source="spec_d" target="e_Person">'
        f'<mxGeometry relative="1" as="geometry"><Array as="points"><mxPoint x="960" y="{cyp}"/></Array></mxGeometry></mxCell>')
    for i, (mx, my) in enumerate(SUBSET_MARKS):
        text_cell(f"subset{i}", "∪", mx - 12, my - 12, 24, 24,
                  "text;html=1;align=center;verticalAlign=middle;fontSize=18;fontStyle=1;labelBackgroundColor=#ffffff;")
    text_cell("r9txt", f"<b>{escape(R9_TEXT[0])}</b><br>{escape(R9_TEXT[1])}", 640, 1104, 232, 62,
              "text;html=1;align=left;verticalAlign=top;whiteSpace=wrap;fontSize=10;")
    # legend
    lx, ly, lw, lh = LEGEND_BOX
    text_cell("legend_box", "<b>Legend and notation (crow's foot / IE, with EER specialization for R9)</b>", lx, ly, lw, lh,
              "rounded=1;arcSize=3;whiteSpace=wrap;html=1;fillColor=#f5f5f5;strokeColor=#666666;fontSize=12;align=left;"
              "verticalAlign=top;spacing=8;")
    for i, (kind, txt) in enumerate(LEGEND_MARKS):
        yy = ly + 48 + 26 * i
        add(f'<mxCell id="lg_m{i}" value="" style="edgeStyle=none;html=1;endArrow={MARK[kind]};startArrow=none;endFill=0;endSize=12;'
            f'strokeWidth=1.3;" edge="1" parent="1"><mxGeometry relative="1" as="geometry">'
            f'<mxPoint x="{lx + 20}" y="{yy}" as="sourcePoint"/><mxPoint x="{lx + 100}" y="{yy}" as="targetPoint"/>'
            f'</mxGeometry></mxCell>')
        add(f'<mxCell id="lg_mb{i}" value="" style="rounded=0;html=1;fillColor=#ffffff;strokeColor=#999999;" vertex="1" parent="1">'
            f'<mxGeometry x="{lx + 100}" y="{yy - 10}" width="14" height="20" as="geometry"/></mxCell>')
        text_cell(f"lg_t{i}", escape(txt), lx + 124, yy - 10, 300, 20, "text;html=1;align=left;verticalAlign=middle;fontSize=11;")
    zy = ly + 48
    for i, (zk, (fill, stroke, zname)) in enumerate(ZONES.items()):
        yy = zy + 20 * i
        add(f'<mxCell id="lg_z{i}" value="" style="rounded=0;html=1;fillColor={fill};strokeColor={stroke};" vertex="1" parent="1">'
            f'<mxGeometry x="{lx + 470}" y="{yy - 7}" width="22" height="14" as="geometry"/></mxCell>')
        text_cell(f"lg_zt{i}", escape(zname), lx + 498, yy - 10, 255, 20, "text;html=1;align=left;verticalAlign=middle;fontSize=11;")
    body = "".join(f"<li>{escape(p)}</li>" for p in LEGEND_TEXT)
    text_cell("lg_text", f'<ul style="margin:0;padding-left:16px">{body}</ul>', lx + 8, ly + 160, lw - 16, lh - 168,
              "text;html=1;align=left;verticalAlign=top;whiteSpace=wrap;fontSize=11;")
    # rules
    rx, ry, rw, rh = RULES_BOX
    items = "".join(f"<li><b>{b}</b> {escape(t)} <i>[{escape(s)}]</i></li>" for b, t, s in BUSINESS_RULES)
    tail = "".join(f"<li>{escape(p)}</li>" for p in RULES_TAIL)
    text_cell("rules_box", f'<b>Business rules not expressed by cardinality (Analysis v4 §4.3)</b>'
                           f'<ul style="margin:4px 0 0 0;padding-left:16px">{items}</ul>'
                           f'<ul style="margin:6px 0 0 0;padding-left:16px">{tail}</ul>', rx, ry, rw, rh,
              "rounded=1;arcSize=3;whiteSpace=wrap;html=1;fillColor=#fff2cc;strokeColor=#d6b656;fontSize=11;align=left;"
              "verticalAlign=top;spacing=8;")

    xml = ('<mxfile host="Electron" type="device">'
           '<diagram id="court-registry-er" name="Conceptual E-R">'
           f'<mxGraphModel dx="1600" dy="900" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" '
           f'page="1" pageScale="1" pageWidth="{CANVAS_W}" pageHeight="{CANVAS_H}" math="0" shadow="0"><root>'
           '<mxCell id="0"/><mxCell id="1" parent="0"/>' + "".join(cells) +
           '</root></mxGraphModel></diagram></mxfile>')
    with open(path, "w", encoding="utf-8") as f:
        f.write(xml)


# ------------------------------------------------------------------ matplotlib
PT = 0.72  # points per canvas pixel at dpi 100


def draw_marker(ax, p, d, kind, z=4):
    nx, ny = -d[1], d[0]

    def at(s, o=0):
        return (p[0] + d[0] * s + nx * o, p[1] + d[1] * s + ny * o)

    def bar(s):
        a, b = at(s, 7), at(s, -7)
        ax.plot([a[0], b[0]], [a[1], b[1]], color="black", lw=1.3, zorder=z, solid_capstyle="butt")

    def foot():
        tip = at(15)
        for o in (8, -8):
            b = at(0, o)
            ax.plot([tip[0], b[0]], [tip[1], b[1]], color="black", lw=1.3, zorder=z)

    def ring(s):
        c = at(s)
        ax.add_patch(Circle(c, 5.5, facecolor="white", edgecolor="black", lw=1.3, zorder=z + 1))

    if kind == "one":
        bar(8), bar(14)
    elif kind == "zeroOne":
        bar(8), ring(21)
    elif kind == "oneMany":
        foot(), bar(20)
    elif kind == "zeroMany":
        foot(), ring(23)


def unit(a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    return (dx / n, dy / n)


def wrap_px(text, px, size_px):
    return textwrap.wrap(text, max(10, int(px / (size_px * 0.53))))


def draw_bullets(ax, x, y, w, paras, size=11, gap=4, bullet=True):
    for p in paras:
        lines = wrap_px(p, w - 18, size)
        for j, ln in enumerate(lines):
            if bullet and j == 0:
                ax.text(x, y, "•", fontsize=size * PT, va="top", ha="left", zorder=6)
            ax.text(x + 14, y, ln, fontsize=size * PT, va="top", ha="left", zorder=6)
            y += size * 1.32
        y += gap
    return y


def render(png_path, pdf_path):
    fig = plt.figure(figsize=(CANVAS_W / 100, CANVAS_H / 100), dpi=100)
    ax = fig.add_axes([0, 0, 1, 1])
    ax.set_xlim(0, CANVAS_W)
    ax.set_ylim(CANVAS_H, 0)
    ax.axis("off")
    fig.patch.set_facecolor("white")
    plt.rcParams["font.family"] = "DejaVu Sans"
    renderer = fig.canvas.get_renderer()

    # title
    ax.text(40, 26, TITLE, fontsize=24 * PT, fontweight="bold", va="top")
    for i, s in enumerate(SUBTITLE):
        ax.text(40, 64 + 18 * i, s, fontsize=12 * PT, va="top", color="#333333")

    # notes
    for x, y, w, h, head, paras in NOTES:
        ax.add_patch(Rectangle((x, y), w, h, facecolor="#fff2cc", edgecolor="#d6b656", lw=1, zorder=1))
        ax.text(x + 10, y + 9, head, fontsize=11.5 * PT, fontweight="bold", va="top", zorder=6)
        draw_bullets(ax, x + 10, y + 30, w - 20, paras, size=11)

    # relationship lines
    order = [k for k in ROUTES if k not in JUMPERS] + list(JUMPERS)
    for rid in order:
        pts = ROUTES[rid]
        xs, ys = zip(*pts)
        if rid in JUMPERS:
            ax.plot(xs, ys, color="white", lw=7, zorder=2.4, solid_capstyle="butt")
        ax.plot(xs, ys, color="black", lw=1.3, zorder=2.5 if rid in JUMPERS else 2)
        r = rel(rid)
        draw_marker(ax, pts[0], unit(pts[0], pts[1]), r[8])
        draw_marker(ax, pts[-1], unit(pts[-1], pts[-2]), r[7])
        text, t, dy = LABELS[rid]
        lx, ly = point_at(pts, t)
        ax.text(lx, ly + dy, text, fontsize=10 * PT, ha="center", va="center", zorder=7,
                bbox=dict(boxstyle="square,pad=0.15", facecolor="white", edgecolor="none"))

    # specialization R9
    for off in (-3, 3):
        ax.plot([SPEC_PARTY[0][0] + off] * 2, [SPEC_PARTY[0][1], SPEC_PARTY[1][1]], color="black", lw=1.3, zorder=2)
    for pts in (SPEC_ORG, SPEC_PERSON):
        xs, ys = zip(*pts)
        ax.plot(xs, ys, color="black", lw=1.3, zorder=2)
    ax.add_patch(Circle(SPEC_C, SPEC_R, facecolor="white", edgecolor="black", lw=1.3, zorder=5))
    ax.text(*SPEC_C, "d", fontsize=14 * PT, fontweight="bold", ha="center", va="center", zorder=6)
    for mx, my in SUBSET_MARKS:
        # subset symbol: a cup that opens toward the superclass (upward on screen; y axis is inverted)
        ax.add_patch(Arc((mx, my - 4), 22, 22, theta1=0, theta2=180, lw=1.8, color="black", zorder=6))
    ax.text(644, 1106, R9_TEXT[0], fontsize=10 * PT, fontweight="bold", va="top", zorder=6)
    draw_bullets(ax, 630, 1122, 246, [R9_TEXT[1]], size=10, bullet=False)

    # entities
    for key, (name, zone, c, r, rows, *_rest) in ENTITIES.items():
        x, y, w, h = geom(key)
        fill, stroke, _ = ZONES[zone]
        ax.add_patch(Rectangle((x, y), w, h, facecolor="white", edgecolor=stroke, lw=1.4, zorder=3))
        ax.add_patch(Rectangle((x, y), w, HDR, facecolor=fill, edgecolor=stroke, lw=1.4, zorder=3))
        ax.text(x + w / 2, y + HDR / 2, name, fontsize=13 * PT, fontweight="bold", ha="center", va="center", zorder=4)
        for i, (tag, an, note) in enumerate(rows):
            cy = y + HDR + ROWH * i + ROWH / 2
            if tag:
                ax.text(x + 8, cy, tag, fontsize=10 * PT, fontweight="bold", family="DejaVu Sans Mono",
                        va="center", zorder=4)
            t = ax.text(x + 40, cy, an, fontsize=11 * PT, va="center", zorder=4)
            bb = t.get_window_extent(renderer)
            if tag == "ID":
                ax.plot([x + 40, x + 40 + bb.width], [cy + 7, cy + 7], color="black", lw=0.8, zorder=4)
            if note:
                ax.text(x + 40 + bb.width + 7, cy, note, fontsize=9.5 * PT, color="#6b6b6b", va="center", zorder=4)

    # legend
    lx, ly, lw, lh = LEGEND_BOX
    ax.add_patch(Rectangle((lx, ly), lw, lh, facecolor="#f5f5f5", edgecolor="#666666", lw=1, zorder=1))
    ax.text(lx + 10, ly + 9, "Legend and notation (crow's foot / IE, with EER specialization for R9)",
            fontsize=12 * PT, fontweight="bold", va="top", zorder=6)
    for i, (kind, txt) in enumerate(LEGEND_MARKS):
        yy = ly + 48 + 26 * i
        ax.plot([lx + 20, lx + 100], [yy, yy], color="black", lw=1.3, zorder=2)
        ax.add_patch(Rectangle((lx + 100, yy - 10), 14, 20, facecolor="white", edgecolor="#999999", lw=1, zorder=3))
        draw_marker(ax, (lx + 100, yy), (-1, 0), kind)
        ax.text(lx + 124, yy, txt, fontsize=11 * PT, va="center", zorder=6)
    for i, (zk, (fill, stroke, zname)) in enumerate(ZONES.items()):
        yy = ly + 48 + 20 * i
        ax.add_patch(Rectangle((lx + 470, yy - 7), 22, 14, facecolor=fill, edgecolor=stroke, lw=1, zorder=3))
        ax.text(lx + 498, yy, zname, fontsize=11 * PT, va="center", zorder=6)
    draw_bullets(ax, lx + 10, ly + 162, lw - 20, LEGEND_TEXT, size=11)

    # rules
    rx, ry, rw, rh = RULES_BOX
    ax.add_patch(Rectangle((rx, ry), rw, rh, facecolor="#fff2cc", edgecolor="#d6b656", lw=1, zorder=1))
    ax.text(rx + 10, ry + 9, "Business rules not expressed by cardinality (Analysis v4 §4.3)",
            fontsize=12 * PT, fontweight="bold", va="top", zorder=6)
    yy = draw_bullets(ax, rx + 10, ry + 32, rw - 20, [f"{b}  {t}  [{s}]" for b, t, s in BUSINESS_RULES], size=10.5, gap=2)
    draw_bullets(ax, rx + 10, yy + 6, rw - 20, RULES_TAIL, size=10.5, gap=2)

    fig.savefig(png_path, dpi=200, facecolor="white")
    fig.savefig(pdf_path, facecolor="white")
    plt.close(fig)


if __name__ == "__main__":
    out = sys.argv[1]
    ok, report, crossings = run_checks()
    print("CHECKS:", "PASS" if ok else "FAIL")
    for line in report:
        print("  ", line)
    print("CROSSINGS:", len(crossings))
    for c in crossings:
        print("  ", c)
    base = os.path.join(out, "court_registry_conceptual_er")
    build_drawio(base + ".drawio")
    render(base + ".png", base + ".pdf")
    print("written:", base + ".drawio/.png/.pdf")
