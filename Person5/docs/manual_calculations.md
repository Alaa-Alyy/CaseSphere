# Person 5 - Manual Expected Results

Dataset: `Person5/sql/02_data.sql` (15 cases, 15 persons + 2 organizations, 38 case_participant
rows, 15 hearings, 15 documents, 17 document_versions, 15 rulings, 5 case_links including one
RETRIAL).

This revision follows the team review that found two gaps: Q8 was not checking both the case
level and the document level (BR11), and the sample data did not meet the >=15-rows-per-main-table
target from the Person 5 handoff. Both are fixed below; see `problems_person5.md` for the writeup.

## Q1: people with more than one role

Traced by hand from `case_participant`, `panel_member` (via `hearing`), and `representation`:

- Karim Adel (NID-001): JUDGE (Commercial Chamber I + Cassation Chamber panels), WITNESS
  (2024/CIV/001), PLAINTIFF (2024/FAM/030) -> 3 distinct roles.
- Mostafa Lotfy (NID-014): WITNESS (2024/CRIM/051), DEFENDANT (2024/FAM/031), PLAINTIFF
  (2024/CIV/002) -> 3 distinct roles.
- Sara Ibrahim (NID-007): WITNESS (2024/CIV/001), DEFENDANT (2024/COM/011, 012, 013), PLAINTIFF
  (2024/ADM/040) -> 3 distinct roles.
- Ahmed Nabil (NID-006): DEFENDANT (2024/CIV/001, 2024/FAM/030), APPELLANT (2025/CIV/050,
  2026/CIV/009) -> 2 distinct roles.
- Dalia Mostafa (NID-011): PLAINTIFF (2024/CRIM/050, 2024/CRIM/051), DEFENDANT (2024/ADM/041)
  -> 2 distinct roles.
- Mona Hassan (NID-005): PLAINTIFF (2024/CIV/001), RESPONDENT (2025/CIV/050, 2026/CIV/009)
  -> 2 distinct roles.
- Reem Shawky (NID-015): PLAINTIFF (2024/ADM/041), DEFENDANT (2024/CIV/002) -> 2 distinct roles.
- Yasmin Adly (NID-013): WITNESS (2024/CRIM/050, 2024/CIV/002), PLAINTIFF (2024/FAM/031)
  -> 2 distinct roles.
- Youssef Gamal (NID-004): PLAINTIFF (2024/COM/010), WITNESS (2024/ADM/040) -> 2 distinct roles.

People excluded because they only ever hold one distinct role code, even across several cases:
Nadia Fouad and Omar Sherif (JUDGE only), Tarek Younis (DEFENDANT only), Khaled Reda (DEFENDANT
only), Hany Tawfik and Laila Fahmy (LAWYER only, per D7 - a pure lawyer with no other recorded
role has exactly one role type).

Expected: 9 rows - 3 people with 3 roles, then 6 people with 2 roles, in that order, each group
alphabetical by name.

## Q2: appeal chain from case 2024/CIV/001

Case links: 2024/CIV/001 -APPEAL-> 2025/CIV/050 -APPEAL-> 2026/CIV/009. Unaffected by the new
rows (no new APPEAL links were added).

Expected: 3 rows (depth 0, 1, 2).

## Q3: judges on a panel whose ruling was overturned

Overturned rulings are unchanged: ruling "Judgment for plaintiff, damages awarded" (Civil
Chamber I panel: Nadia Fouad, Omar Sherif) and "Judgment dismissing the commercial claim"
(Commercial Chamber I panel: Karim Adel, Omar Sherif). No new OVERTURNS rows were added for the
new cases.

Expected: 4 rows.

## Q4: cases with a hearing postponed more than twice

Only the 2024/CIV/001 hearing has 3 postponements; none of the new hearings have any
postponements.

Expected: 1 row.

## Q5: documents with 3 or more versions

Only DOC-001 (Complaint) has 3 versions; all 14 other documents (including the 9 new ones) have
exactly 1 version.

Expected: 1 row.

## Q6: cases involved in a merge or a split

Unchanged: SPLIT (2024/COM/012 -> 2024/COM/013), MERGE (2024/COM/011 -> 2024/COM/010). The new
RETRIAL link (2024/CRIM/050 -> 2024/CRIM/051) is excluded by this query's filter
(`link_type IN ('MERGE', 'SPLIT')`) on purpose - RETRIAL is checked separately, see the note
on case_link coverage in `problems_person5.md`.

Expected: 2 rows.

## Q7: visible cases per role

With 15 cases the confidentiality mix is: 9 PUBLIC, 2 RESTRICTED (2024/CRIM/050, 2024/CIV/002),
3 CONFIDENTIAL (2024/FAM/030, 2024/CRIM/051, 2024/FAM/031), 1 SEALED (2024/ADM/040).

- WITNESS (PUBLIC only): 9
- PLAINTIFF / DEFENDANT / APPELLANT / RESPONDENT (up to CONFIDENTIAL): 9 + 2 + 3 = 14
- JUDGE / LAWYER (up to SEALED): 9 + 2 + 3 + 1 = 15

Expected: 7 rows, ordered by visible_cases then role_code: WITNESS (9); APPELLANT, DEFENDANT,
PLAINTIFF, RESPONDENT (14 each, alphabetical); JUDGE, LAWYER (15 each, alphabetical).

## Q8: documents visible to LAWYER vs WITNESS (corrected)

Original Q8 only checked the document's own confidentiality level against `role_access`. A team
review found this does not implement BR11, which requires the role to be permitted for **both**
the case's level and the document's level. It was also missing the per-case holder check that
the real security model (`fn_can_access_case()` in Person 4's schema) applies: access is decided
per case where someone actually holds that role, not from the abstract role_access matrix alone.

**Which cases actually have a WITNESS:** 2024/CIV/001, 2024/CRIM/050, 2024/CRIM/051,
2024/ADM/040, 2024/CIV/002.

- 2024/CIV/001 is PUBLIC (passes for WITNESS) -> its documents DOC-001 (PUBLIC) and DOC-005
  (PUBLIC) both pass the document-level check too -> 2 visible documents.
- 2024/CRIM/050 is RESTRICTED -> fails the case-level check for WITNESS (PUBLIC only) -> DOC-007
  and DOC-008 excluded, regardless of their own level.
- 2024/CRIM/051 is CONFIDENTIAL -> fails the case-level check -> DOC-009 excluded.
- 2024/ADM/040 is SEALED -> fails the case-level check -> DOC-003 excluded.
- 2024/CIV/002 is RESTRICTED -> fails the case-level check -> DOC-014 and DOC-015 excluded, even
  though DOC-015 itself is PUBLIC (this is exactly the scenario the old query got wrong: a loose
  document level inside a case the role cannot access at all).

WITNESS expected: 2 documents (DOC-001, DOC-005).

**Which cases actually have a LAWYER (via `representation`):** 2024/CIV/001, 2025/CIV/050,
2024/COM/010. (No representation rows were added for the new cases, so lawyer coverage is
unchanged from the original dataset.)

- 2024/CIV/001 (PUBLIC case): DOC-001 and DOC-005, both PUBLIC -> both pass (LAWYER is permitted
  at every level) -> 2 documents.
- 2025/CIV/050: no documents filed in this case -> 0.
- 2024/COM/010 (PUBLIC case): DOC-004, PUBLIC -> passes -> 1 document.

LAWYER expected: 3 documents (DOC-001, DOC-005, DOC-004).

Expected: 2 rows (LAWYER=3, WITNESS=2).

Note on why these numbers are smaller than the earlier (incorrect) run's LAWYER=5/WITNESS=3:
the earlier query counted every document whose own level matched role_access, with no regard to
whether the document's case actually had a lawyer or witness in it, and no regard to the case's
own level. The corrected numbers are smaller because they reflect only the cases that really
have that role, intersected with the two-level BR11 check - which is what the question
("documents a LAWYER/WITNESS may see") actually asks.
