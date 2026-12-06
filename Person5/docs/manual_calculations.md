# Person 5 - Manual Expected Results

Dataset: `Person5/sql/02_data.sql` (9 cases, 23 case_participant rows, 9 hearings, 7 rulings, 4 case_links).

## Q1: people with more than one role

Traced by hand from `case_participant`, `panel_member`, and `representation`:

- Karim Adel: JUDGE (panel member), WITNESS (case 2024/CIV/001), PLAINTIFF (case 2024/FAM/030) -> 3 distinct roles.
- Sara Ibrahim: WITNESS (2024/CIV/001), DEFENDANT (2024/COM/011, 012, 013), PLAINTIFF (2024/ADM/040) -> 3 distinct roles.
- Ahmed Nabil: DEFENDANT (2024/CIV/001, 2024/FAM/030), APPELLANT (2025/CIV/050, 2026/CIV/009) -> 2 distinct roles.
- Mona Hassan: PLAINTIFF (2024/CIV/001), RESPONDENT (2025/CIV/050, 2026/CIV/009) -> 2 distinct roles.
- Youssef Gamal: PLAINTIFF (2024/COM/010), WITNESS (2024/ADM/040) -> 2 distinct roles.

Expected: 5 rows, matching actual output.

Note: the first manual pass missed Sara Ibrahim (see problem log). Recount after re-tracing all 23 case_participant rows confirmed 5 rows.

## Q2: appeal chain from case 2024/CIV/001

Case links: 2024/CIV/001 -APPEAL-> 2025/CIV/050 -APPEAL-> 2026/CIV/009.

Expected: 3 rows (depth 0, 1, 2). Matched.

## Q3: judges on a panel whose ruling was overturned

Overturned rulings: ruling_id 1 (Civil Chamber I panel: Nadia Fouad, Omar Sherif), ruling_id 4 (Commercial Chamber I panel: Karim Adel, Omar Sherif).

Expected: 4 rows. Matched.

## Q4: cases with a hearing postponed more than twice

Hearing in 2024/CIV/001 has 3 postponements (> 2). Hearing in 2024/COM/010 has exactly 2 (not > 2, excluded by design).

Expected: 1 row. Matched.

## Q5: documents with 3 or more versions

Only DOC-001 (Complaint) has 3 versions; all others have 1.

Expected: 1 row. Matched.

## Q6: cases involved in a merge or a split

Case links: SPLIT (2024/COM/012 -> 2024/COM/013), MERGE (2024/COM/011 -> 2024/COM/010).

Expected: 2 rows. Matched.

## Q7: visible cases per role

Case confidentiality mix: 7 PUBLIC, 1 CONFIDENTIAL (2024/FAM/030), 1 SEALED (2024/ADM/040), 0 RESTRICTED.

- WITNESS (PUBLIC only): 7
- PLAINTIFF / DEFENDANT / APPELLANT / RESPONDENT (up to CONFIDENTIAL): 7 + 1 = 8
- JUDGE / LAWYER (up to SEALED): 7 + 1 + 1 = 9

Expected: 7 rows with those values. Matched.

## Q8: documents visible to LAWYER vs WITNESS

5 documents: DOC-001 PUBLIC, DOC-002 CONFIDENTIAL, DOC-003 SEALED, DOC-004 PUBLIC, DOC-005 PUBLIC.

- WITNESS (PUBLIC only): 3
- LAWYER (up to SEALED): 5

Expected: 2 rows (LAWYER=5, WITNESS=3). Matched.
