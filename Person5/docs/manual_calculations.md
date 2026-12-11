# Person 5 - Manual Expected Results

Dataset: `Person5/sql/02_data.sql` (15 cases, 15 persons + 2 organizations, 40 case_participant
rows, 15 hearings, 16 documents, 18 document_versions, 15 rulings, 5 case_links including one
RETRIAL).

This revision follows two rounds of team review. The first found that Q8 was not checking both
the case level and the document level (BR11), and that the sample data did not meet the
>=15-rows-per-main-table target from the Person 5 handoff. The second round found that the data
still had no original `scheduled_at` preserved after postponement (D-O10), no lawyer who also
appears as a witness, no person holding two different roles in the same case, and no document
exercising the "case visible to a role, but this particular document is not" side of BR11. All
of these are fixed below; see `problems_person5.md` for the writeup.

## Q1: people with more than one role

Traced by hand from `case_participant`, `panel_member` (via `hearing`), and `representation`.
This round adds two new `case_participant` rows to close the "lawyer/witness overlap" and
"two roles in the same case" gaps from the team review: Hany Tawfik (NID-009, lawyer BAR-001)
is now also a WITNESS in 2024/COM/011 (a case where he does not represent anyone), and Reem
Shawky (NID-015) is now also a WITNESS in 2024/ADM/041, the same case where she is already the
PLAINTIFF.

- Karim Adel (NID-001): JUDGE (Commercial Chamber I + Cassation Chamber panels), WITNESS
  (2024/CIV/001), PLAINTIFF (2024/FAM/030) -> 3 distinct roles.
- Mostafa Lotfy (NID-014): WITNESS (2024/CRIM/051), DEFENDANT (2024/FAM/031), PLAINTIFF
  (2024/CIV/002) -> 3 distinct roles.
- Reem Shawky (NID-015): PLAINTIFF (2024/ADM/041), WITNESS (2024/ADM/041), DEFENDANT
  (2024/CIV/002) -> 3 distinct roles (was 2 before this round; the new WITNESS row is in the
  same case as her existing PLAINTIFF row, so her case count stays at 2).
- Sara Ibrahim (NID-007): WITNESS (2024/CIV/001), DEFENDANT (2024/COM/011, 012, 013), PLAINTIFF
  (2024/ADM/040) -> 3 distinct roles.
- Ahmed Nabil (NID-006): DEFENDANT (2024/CIV/001, 2024/FAM/030), APPELLANT (2025/CIV/050,
  2026/CIV/009) -> 2 distinct roles.
- Dalia Mostafa (NID-011): PLAINTIFF (2024/CRIM/050, 2024/CRIM/051), DEFENDANT (2024/ADM/041)
  -> 2 distinct roles.
- Hany Tawfik (NID-009): LAWYER (2024/CIV/001, 2024/COM/010, via `representation`), WITNESS
  (2024/COM/011) -> 2 distinct roles (new row; previously LAWYER-only, excluded).
- Mona Hassan (NID-005): PLAINTIFF (2024/CIV/001), RESPONDENT (2025/CIV/050, 2026/CIV/009)
  -> 2 distinct roles.
- Yasmin Adly (NID-013): WITNESS (2024/CRIM/050, 2024/CIV/002), PLAINTIFF (2024/FAM/031)
  -> 2 distinct roles.
- Youssef Gamal (NID-004): PLAINTIFF (2024/COM/010), WITNESS (2024/ADM/040) -> 2 distinct roles.

People excluded because they only ever hold one distinct role code, even across several cases:
Nadia Fouad and Omar Sherif (JUDGE only), Tarek Younis (DEFENDANT only), Khaled Reda (DEFENDANT
only), Laila Fahmy (LAWYER only, per D7 - a pure lawyer with no other recorded role has exactly
one role type).

Expected: 10 rows - 4 people with 3 roles (Karim Adel, Mostafa Lotfy, Reem Shawky, Sara Ibrahim,
alphabetical), then 6 people with 2 roles (Ahmed Nabil, Dalia Mostafa, Hany Tawfik, Mona Hassan,
Yasmin Adly, Youssef Gamal, alphabetical).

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
postponements. This round also fixed `hearing.scheduled_at` for 2024/CIV/001 and 2024/COM/010
to hold the ORIGINAL date rather than the last postponed-to date, per decision D-O10 (the
`hearing_postponement` rows already record each move via `postponed_from`/`new_date`, so the
hearing's own date should not drift forward with every postponement). This only changes the
`scheduled_at` value shown elsewhere; it does not change the postponement count this query
returns.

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

**Which cases actually have a WITNESS:** 2024/CIV/001, 2024/COM/011 (new - Hany Tawfik),
2024/CRIM/050, 2024/CRIM/051, 2024/ADM/040, 2024/ADM/041 (new - Reem Shawky), 2024/CIV/002.

- 2024/CIV/001 is PUBLIC (passes for WITNESS). It now has three documents: DOC-001 (PUBLIC),
  DOC-005 (PUBLIC), and the new DOC-016 "Witness Protection Statement" (CONFIDENTIAL, added to
  exercise the "case visible, this document not" side of BR11). DOC-001 and DOC-005 pass the
  document-level check for WITNESS (PUBLIC only); DOC-016 fails it (CONFIDENTIAL > PUBLIC) and
  is correctly excluded even though the case itself is visible -> 2 visible documents.
- 2024/COM/011 is PUBLIC (passes for WITNESS) but has no documents filed in it -> 0.
- 2024/CRIM/050 is RESTRICTED -> fails the case-level check for WITNESS (PUBLIC only) -> DOC-007
  and DOC-008 excluded, regardless of their own level.
- 2024/CRIM/051 is CONFIDENTIAL -> fails the case-level check -> DOC-009 excluded.
- 2024/ADM/040 is SEALED -> fails the case-level check -> DOC-003 excluded.
- 2024/ADM/041 is PUBLIC (passes for WITNESS) -> DOC-011 (PUBLIC) passes the document-level
  check too, but DOC-011's filer role is unrelated to this count; the query counts all documents
  in witness-accessible cases that also pass the document-level check -> DOC-011 counts here
  too.
- 2024/CIV/002 is RESTRICTED -> fails the case-level check -> DOC-014 and DOC-015 excluded, even
  though DOC-015 itself is PUBLIC (this is exactly the scenario the old query got wrong: a loose
  document level inside a case the role cannot access at all).

WITNESS expected: 3 documents (DOC-001, DOC-005, DOC-011).

**Which cases actually have a LAWYER (via `representation`):** 2024/CIV/001, 2025/CIV/050,
2024/COM/010. (No representation rows were added for the new cases, so lawyer coverage is
unchanged from the original dataset.)

- 2024/CIV/001 (PUBLIC case): DOC-001, DOC-005 and the new DOC-016 all pass (LAWYER is permitted
  at every level, including CONFIDENTIAL) -> 3 documents.
- 2025/CIV/050: no documents filed in this case -> 0.
- 2024/COM/010 (PUBLIC case): DOC-004, PUBLIC -> passes -> 1 document.

LAWYER expected: 4 documents (DOC-001, DOC-005, DOC-016, DOC-004).

Expected: 2 rows (LAWYER=4, WITNESS=3).

Note on why these numbers differ from the first-round corrected run (LAWYER=3/WITNESS=2): this
round added DOC-016 (CONFIDENTIAL) to 2024/CIV/001 specifically to prove the case-visible/
document-not-visible side of BR11 for WITNESS, which only raises the LAWYER count (LAWYER can
see it) and leaves WITNESS unchanged for that case; and it added Reem Shawky as a WITNESS in
2024/ADM/041, a PUBLIC case that already had a PUBLIC document (DOC-011) nobody's WITNESS
coverage had reached before, which raises WITNESS from 2 to 3. Hany Tawfik's new WITNESS role
in 2024/COM/011 does not change either count, since that case has no documents at all - it only
affects Q1.
