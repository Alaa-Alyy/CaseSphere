# Problems Log - Person 5

## P5-1: Manual calculation for Q1 missed a participant

**What happened:** The first manual trace of "people with more than one role" (Q1) listed 4 expected people. The actual query returned 5, adding Sara Ibrahim.

**Why:** Sara Ibrahim appears in 5 different case_participant rows across 5 cases (WITNESS, DEFENDANT x3, PLAINTIFF). Tracing 23 case_participant rows by eye missed one of her rows.

**How it was fixed:** Ran a targeted verification query joining `case_participant`, `person`, `role_type`, and `court_case` filtered to her `national_id`, confirmed all 5 rows, and corrected the manual calculation document (`docs/manual_calculations.md`) to match.

**What we learned:** Manual verification by eye does not scale past a handful of rows; use a small targeted SQL check to confirm a specific person's or case's data before trusting a hand count.

## P5-2: Q8 did not implement BR11's two-level confidentiality check

**What happened:** During the team's final-submission review, Person 6 reported that Query 8
(`documents a LAWYER may see vs a WITNESS may see`) only joined `document.confidentiality_level_id`
to `role_access`, with no check against the confidentiality level of the document's own case.
BR11, as documented in Person 2's handoff, requires a role to be permitted for **both** the
case's level and the document's level before a document counts as visible.

**Why this was not caught earlier:** every document in the original sample happened to have a
confidentiality level identical to its case's level, so the missing case-level check never
produced a wrong number - the bug was present in the query logic from the start but invisible in
that dataset. It only surfaces once a document's level differs from its case's level.

**How it was fixed:** Two changes, not one.
1. Added documents whose level differs from their case's level (e.g. DOC-006: a PUBLIC document
   inside the CONFIDENTIAL case 2024/FAM/030; DOC-008: a CONFIDENTIAL document inside the
   RESTRICTED case 2024/CRIM/050; DOC-015: a PUBLIC document inside the RESTRICTED case
   2024/CIV/002) so the two-level rule is actually exercised by the data.
2. Rewrote Q8 to require an `EXISTS` match in `role_access` against the case's level AND a
   separate `EXISTS` match against the document's own level, and restricted each role to the
   cases where that role is actually held by a participant (WITNESS) or a represented party
   (LAWYER via `representation`) - matching how Person 4's `fn_can_access_case()` function
   decides real access, rather than treating `role_access` as a flat capability list.

**What we learned:** a query can look correct and return plausible numbers while still missing a
documented business rule, if the sample data happens not to exercise the case the rule was
written for. A query that depends on more than one table's confidentiality level needs at least
one row in the test data where those levels genuinely differ, or the check is untested even
when it compiles and runs.

## P5-3: sample data did not meet the >=15-rows-per-main-table target

**What happened:** The same team review flagged that `02_data.sql` fell short of the Person 5
handoff's row-count target (>=15 rows in each main table: `party`, `person`, `court_case`,
`case_participant`, `hearing`, `document`, `document_version`, `ruling`) and was missing a
RETRIAL example, even though RETRIAL is one of the four case-link types the schema accepts.

**Why:** the original data was sized around "one row per awkward case to prove," not against the
handoff's explicit numeric target, so several tables (person, court_case, hearing, document,
document_version, ruling) ended up below 15 once counted directly.

**How it was fixed:** added 5 more persons, 6 more cases (including a RETRIAL pair -
2024/CRIM/050 retried as 2024/CRIM/051), their case participants, hearings, documents, document
versions and rulings, bringing every listed table to 15 or more rows, and used the extra cases to
also exercise the CRIMINAL case type and the RESTRICTED confidentiality level, neither of which
appeared in the original sample.

**What we learned:** "enough awkward cases" and "the stated minimum row count" are two separate
requirements; satisfying one does not guarantee the other, so both need to be checked explicitly
against the handoff document, not estimated by eye.

## P5-4: sample data still had four untested scenarios after the first review round

**What happened:** A second, more detailed team audit found four remaining gaps that the first
round of fixes had not covered:
1. `hearing.scheduled_at` for 2024/CIV/001 and 2024/COM/010 held the last postponed-to date
   instead of the original scheduled date, contradicting decision D-O10 (the hearing keeps its
   original date; each postponement records the move separately via `postponed_from`/`new_date`).
2. No lawyer in the sample ever also appeared as a witness, so the data never exercised a person
   holding two unrelated roles across different cases in the specific LAWYER/WITNESS combination
   Q1 and Q8 both care about.
3. No person held two different roles within the *same* case, even though the schema's
   `case_participant` unique constraint (`case_id, party_id, role_type_id, start_date`) clearly
   permits it.
4. Q8's WITNESS branch was never tested for the "case is visible, but this particular document
   is not" direction of BR11 - every witness-visible case only ever had PUBLIC documents in it.

**Why:** the first round of fixes focused on satisfying the row-count target and fixing Q8's
join logic, not on auditing every scenario the handoff's decisions (D-O10, D7) and BR11 actually
require sample data to demonstrate. A query or trigger being written correctly is not the same
as the sample data proving it is correct.

**How it was fixed:**
1. Changed `hearing.scheduled_at` to the original date for both hearings (2024-02-01 for
   2024/CIV/001, 2024-04-15 for 2024/COM/010) and simplified the `hearing_postponement` lookups
   to match by `case_id` alone instead of by the now-stale `scheduled_at` value.
2. Added Hany Tawfik (NID-009, lawyer BAR-001) as a WITNESS participant in 2024/COM/011, a case
   where he does not represent anyone.
3. Added Reem Shawky (NID-015) as a WITNESS participant in 2024/ADM/041, the same case where she
   is already the PLAINTIFF.
4. Added DOC-016, a CONFIDENTIAL document filed in 2024/CIV/001 (a PUBLIC case that already has
   two witnesses), so the WITNESS branch of Q8 now has a document it correctly excludes while
   still counting the case itself as visible.

Each fix changed the expected results of Q1 and/or Q8; `docs/manual_calculations.md` was
re-derived by hand for both queries before the rebuild, and the rebuild's actual output was
checked against that hand-derivation, not the other way around.

**What we learned:** a review that says "the logic is correct" and a review that says "the data
proves the logic is correct" are different checks, and passing the first does not imply passing
the second. Each documented decision or business rule (D-O10, D7, BR11) is worth re-reading
specifically to ask "does our sample data contain a row where this rule's two possible outcomes
would actually differ?" rather than just "does the query/trigger implement it?".
