# Problems Log - Person 5

## P5-1: Manual calculation for Q1 missed a participant

**What happened:** The first manual trace of "people with more than one role" (Q1) listed 4 expected people. The actual query returned 5, adding Sara Ibrahim.

**Why:** Sara Ibrahim appears in 5 different case_participant rows across 5 cases (WITNESS, DEFENDANT x3, PLAINTIFF). Tracing 23 case_participant rows by eye missed one of her rows.

**How it was fixed:** Ran a targeted verification query joining `case_participant`, `person`, `role_type`, and `court_case` filtered to her `national_id`, confirmed all 5 rows, and corrected the manual calculation document (`docs/manual_calculations.md`) to match.

**What we learned:** Manual verification by eye does not scale past a handful of rows; use a small targeted SQL check to confirm a specific person's or case's data before trusting a hand count.
