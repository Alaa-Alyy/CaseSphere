BEGIN;

INSERT INTO court (court_level_id, court_name) VALUES
  ((SELECT court_level_id FROM court_level WHERE rank_no = 1), 'Cairo First Instance Court'),
  ((SELECT court_level_id FROM court_level WHERE rank_no = 2), 'Cairo Court of Appeal'),
  ((SELECT court_level_id FROM court_level WHERE rank_no = 3), 'Court of Cassation');

INSERT INTO chamber (court_id, chamber_name, specialization) VALUES
  ((SELECT court_id FROM court WHERE court_name = 'Cairo First Instance Court'), 'Civil Chamber I', 'Civil'),
  ((SELECT court_id FROM court WHERE court_name = 'Cairo First Instance Court'), 'Commercial Chamber I', 'Commercial'),
  ((SELECT court_id FROM court WHERE court_name = 'Cairo Court of Appeal'), 'Appeal Civil Chamber', 'Civil'),
  ((SELECT court_id FROM court WHERE court_name = 'Court of Cassation'), 'Cassation Chamber', 'Civil');

INSERT INTO panel (chamber_id, panel_no, formed_on) VALUES
  ((SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'), 1, '2023-01-01'),
  ((SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I'), 1, '2023-01-01'),
  ((SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber'), 1, '2023-01-01'),
  ((SELECT chamber_id FROM chamber WHERE chamber_name = 'Cassation Chamber'), 1, '2023-01-01');

COMMIT;

BEGIN;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-001', 'Karim Adel' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-002', 'Nadia Fouad' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-003', 'Omar Sherif' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-004', 'Youssef Gamal' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-005', 'Mona Hassan' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-006', 'Ahmed Nabil' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-007', 'Sara Ibrahim' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-008', 'Tarek Younis' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-009', 'Hany Tawfik' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-010', 'Laila Fahmy' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-011', 'Dalia Mostafa' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-012', 'Khaled Reda' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-013', 'Yasmin Adly' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-014', 'Mostafa Lotfy' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('P') RETURNING party_id
)
INSERT INTO person (party_id, national_id, full_name)
SELECT party_id, 'NID-015', 'Reem Shawky' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('O') RETURNING party_id
)
INSERT INTO organization (party_id, registration_no, org_name)
SELECT party_id, 'REG-001', 'Nile Trading Co' FROM new_party;

WITH new_party AS (
  INSERT INTO party (party_kind) VALUES ('O') RETURNING party_id
)
INSERT INTO organization (party_id, registration_no, org_name)
SELECT party_id, 'REG-002', 'Al-Fahmy & Partners' FROM new_party;

INSERT INTO judge (party_id, judge_code, appointed_on)
SELECT party_id, 'J01', '2015-01-01' FROM person WHERE national_id = 'NID-001';

INSERT INTO judge (party_id, judge_code, appointed_on)
SELECT party_id, 'J02', '2016-03-01' FROM person WHERE national_id = 'NID-002';

INSERT INTO judge (party_id, judge_code, appointed_on)
SELECT party_id, 'J03', '2017-06-01' FROM person WHERE national_id = 'NID-003';

INSERT INTO lawyer (party_id, bar_no, firm_party_id)
SELECT party_id, 'BAR-001', NULL FROM person WHERE national_id = 'NID-009';

INSERT INTO lawyer (party_id, bar_no, firm_party_id)
SELECT p.party_id, 'BAR-002', o.party_id
FROM person p, organization o
WHERE p.national_id = 'NID-010' AND o.registration_no = 'REG-002';

COMMIT;

BEGIN;

INSERT INTO panel_member (panel_id, judge_id, is_presiding) VALUES
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT party_id FROM judge WHERE judge_code = 'J02'), true),
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT party_id FROM judge WHERE judge_code = 'J03'), false),
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   (SELECT party_id FROM judge WHERE judge_code = 'J01'), true),
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   (SELECT party_id FROM judge WHERE judge_code = 'J03'), false),
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber')),
   (SELECT party_id FROM judge WHERE judge_code = 'J03'), true),
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber')),
   (SELECT party_id FROM judge WHERE judge_code = 'J02'), false),
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Cassation Chamber')),
   (SELECT party_id FROM judge WHERE judge_code = 'J02'), true),
  ((SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Cassation Chamber')),
   (SELECT party_id FROM judge WHERE judge_code = 'J01'), false);

INSERT INTO court_case (case_number, chamber_id, case_type_id, confidentiality_level_id, title, filing_date) VALUES
  ('2024/CIV/001',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'CIVIL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Hassan v. Nabil - Breach of Contract', '2024-01-10'),
  ('2025/CIV/050',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'CIVIL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Appeal of Hassan v. Nabil', '2025-02-01'),
  ('2026/CIV/009',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Cassation Chamber'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'CIVIL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Cassation of Hassan v. Nabil Appeal', '2026-01-15'),
  ('2024/COM/010',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'COMMERCIAL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Nile Trading Co v. Younis Est.', '2024-02-15'),
  ('2024/COM/011',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'COMMERCIAL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Related Commercial Claim', '2024-03-01'),
  ('2024/COM/012',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'COMMERCIAL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Nile Trading Co v. Multiple Defendants', '2024-04-01'),
  ('2024/COM/013',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'COMMERCIAL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Nile Trading Co v. Defendant B (split)', '2024-05-01'),
  ('2024/FAM/030',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'FAMILY'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   'Family Custody Dispute', '2024-06-01'),
  ('2024/ADM/040',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'ADMINISTRATIVE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'SEALED'),
   'Sealed Administrative Matter', '2024-07-01'),
  ('2024/CRIM/050',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'CRIMINAL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'RESTRICTED'),
   'State v. Khaled Reda - Fraud', '2024-08-01'),
  ('2024/CRIM/051',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'CRIMINAL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   'State v. Khaled Reda - Retrial', '2024-09-15'),
  ('2024/FAM/031',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'FAMILY'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   'Custody Dispute II', '2024-09-01'),
  ('2024/ADM/041',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'ADMINISTRATIVE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Administrative Appeal', '2024-09-20'),
  ('2024/COM/014',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'COMMERCIAL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   'Nile Trading Co v. New Debtor', '2024-10-01'),
  ('2024/CIV/002',
   (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I'),
   (SELECT case_type_id FROM case_type WHERE type_code = 'CIVIL'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'RESTRICTED'),
   'Property Dispute', '2024-10-15');

COMMIT;

BEGIN;

INSERT INTO case_participant (case_id, party_id, role_type_id, start_date) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   (SELECT party_id FROM person WHERE national_id = 'NID-005'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-01-10'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   (SELECT party_id FROM person WHERE national_id = 'NID-006'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-01-10'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   (SELECT party_id FROM person WHERE national_id = 'NID-001'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-01-10'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   (SELECT party_id FROM person WHERE national_id = 'NID-007'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-01-10'),

  ((SELECT case_id FROM court_case WHERE case_number = '2025/CIV/050'),
   (SELECT party_id FROM person WHERE national_id = 'NID-006'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'APPELLANT'), '2025-02-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2025/CIV/050'),
   (SELECT party_id FROM person WHERE national_id = 'NID-005'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'RESPONDENT'), '2025-02-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2026/CIV/009'),
   (SELECT party_id FROM person WHERE national_id = 'NID-006'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'APPELLANT'), '2026-01-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2026/CIV/009'),
   (SELECT party_id FROM person WHERE national_id = 'NID-005'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'RESPONDENT'), '2026-01-15'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/010'),
   (SELECT party_id FROM organization WHERE registration_no = 'REG-001'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-02-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/010'),
   (SELECT party_id FROM person WHERE national_id = 'NID-008'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-02-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/010'),
   (SELECT party_id FROM person WHERE national_id = 'NID-004'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-02-15'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/011'),
   (SELECT party_id FROM organization WHERE registration_no = 'REG-001'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-03-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/011'),
   (SELECT party_id FROM person WHERE national_id = 'NID-007'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-03-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/011'),
   (SELECT party_id FROM person WHERE national_id = 'NID-009'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-03-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/012'),
   (SELECT party_id FROM organization WHERE registration_no = 'REG-001'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-04-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/012'),
   (SELECT party_id FROM person WHERE national_id = 'NID-008'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-04-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/012'),
   (SELECT party_id FROM person WHERE national_id = 'NID-007'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-04-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/013'),
   (SELECT party_id FROM organization WHERE registration_no = 'REG-001'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-05-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/013'),
   (SELECT party_id FROM person WHERE national_id = 'NID-007'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-05-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030'),
   (SELECT party_id FROM person WHERE national_id = 'NID-001'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-06-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030'),
   (SELECT party_id FROM person WHERE national_id = 'NID-006'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-06-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/040'),
   (SELECT party_id FROM person WHERE national_id = 'NID-007'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-07-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/040'),
   (SELECT party_id FROM person WHERE national_id = 'NID-008'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-07-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/040'),
   (SELECT party_id FROM person WHERE national_id = 'NID-004'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-07-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   (SELECT party_id FROM person WHERE national_id = 'NID-011'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-08-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   (SELECT party_id FROM person WHERE national_id = 'NID-012'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-08-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   (SELECT party_id FROM person WHERE national_id = 'NID-013'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-08-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051'),
   (SELECT party_id FROM person WHERE national_id = 'NID-011'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-09-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051'),
   (SELECT party_id FROM person WHERE national_id = 'NID-012'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-09-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051'),
   (SELECT party_id FROM person WHERE national_id = 'NID-014'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-09-15'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/031'),
   (SELECT party_id FROM person WHERE national_id = 'NID-013'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-09-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/031'),
   (SELECT party_id FROM person WHERE national_id = 'NID-014'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-09-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041'),
   (SELECT party_id FROM person WHERE national_id = 'NID-015'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-09-20'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041'),
   (SELECT party_id FROM person WHERE national_id = 'NID-011'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-09-20'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041'),
   (SELECT party_id FROM person WHERE national_id = 'NID-015'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-09-22'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/014'),
   (SELECT party_id FROM organization WHERE registration_no = 'REG-001'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-10-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/014'),
   (SELECT party_id FROM person WHERE national_id = 'NID-012'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-10-01'),

  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   (SELECT party_id FROM person WHERE national_id = 'NID-014'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'), '2024-10-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   (SELECT party_id FROM person WHERE national_id = 'NID-015'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'DEFENDANT'), '2024-10-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   (SELECT party_id FROM person WHERE national_id = 'NID-013'),
   (SELECT role_type_id FROM role_type WHERE role_code = 'WITNESS'), '2024-10-15');

COMMIT;

BEGIN;

INSERT INTO representation (participant_id, lawyer_id, start_date) VALUES
  ((SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-005')),
   (SELECT party_id FROM lawyer WHERE bar_no = 'BAR-001'), '2024-01-10'),
  ((SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-006')),
   (SELECT party_id FROM lawyer WHERE bar_no = 'BAR-002'), '2024-01-10'),
  ((SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2025/CIV/050')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-006')),
   (SELECT party_id FROM lawyer WHERE bar_no = 'BAR-002'), '2025-02-01'),
  ((SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/010')
        AND party_id = (SELECT party_id FROM organization WHERE registration_no = 'REG-001')),
   (SELECT party_id FROM lawyer WHERE bar_no = 'BAR-001'), '2024-02-15');

INSERT INTO hearing (case_id, panel_id, scheduled_at, status, hearing_outcome_id) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   '2024-02-01 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'GRANTED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/010'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   '2024-04-15 11:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'DISMISSED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2025/CIV/050'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber')),
   '2025-04-01 09:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'GRANTED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2026/CIV/009'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Cassation Chamber')),
   '2026-02-01 09:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'PARTLY_GRANTED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/011'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   '2024-04-01 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'SETTLED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/012'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   '2024-05-01 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'PARTLY_GRANTED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/013'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   '2024-06-15 10:00:00+02', 'SCHEDULED', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   '2024-07-01 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'RESERVED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/040'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   '2024-08-01 10:00:00+02', 'CANCELLED', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   '2024-09-01 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'GRANTED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   '2024-10-01 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'PARTLY_GRANTED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/031'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   '2024-10-01 10:00:00+02', 'SCHEDULED', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber')),
   '2024-10-10 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'DISMISSED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/014'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   '2024-10-20 10:00:00+02', 'HELD', (SELECT hearing_outcome_id FROM hearing_outcome WHERE outcome_code = 'SETTLED')),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   '2024-11-01 10:00:00+02', 'CANCELLED', NULL);

INSERT INTO hearing_postponement (hearing_id, postponement_no, postponed_from, new_date, reason, decision_date) VALUES
  ((SELECT hearing_id FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   1, '2024-02-01 10:00:00+02', '2024-03-01 10:00:00+02', 'Judge illness', '2024-01-25'),
  ((SELECT hearing_id FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   2, '2024-03-01 10:00:00+02', '2024-04-01 10:00:00+02', 'Missing documents', '2024-02-25'),
  ((SELECT hearing_id FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   3, '2024-04-01 10:00:00+02', '2024-05-15 10:00:00+02', 'Defendant request', '2024-03-28'),
  ((SELECT hearing_id FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/010')),
   1, '2024-04-15 11:00:00+02', '2024-05-01 11:00:00+02', 'Lawyer unavailable', '2024-04-10'),
  ((SELECT hearing_id FROM hearing WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/010')),
   2, '2024-05-01 11:00:00+02', '2024-06-01 11:00:00+02', 'Additional evidence requested', '2024-04-28');

COMMIT;

BEGIN;

INSERT INTO document (case_id, document_no, title, document_type_id, confidentiality_level_id, filed_by_participant_id) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   'DOC-001', 'Complaint',
   (SELECT document_type_id FROM document_type WHERE type_code = 'PLEADING'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-005'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030'),
   'DOC-002', 'Custody Report',
   (SELECT document_type_id FROM document_type WHERE type_code = 'EXPERT_REPORT'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-001'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/040'),
   'DOC-003', 'Sealed Evidence Report',
   (SELECT document_type_id FROM document_type WHERE type_code = 'EVIDENCE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'SEALED'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/ADM/040')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-007'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/010'),
   'DOC-004', 'Commercial Contract',
   (SELECT document_type_id FROM document_type WHERE type_code = 'CONTRACT'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/010')
        AND party_id = (SELECT party_id FROM organization WHERE registration_no = 'REG-001')));

INSERT INTO document_version (document_id, version_no, created_by_person_id) VALUES
  ((SELECT document_id FROM document WHERE document_no = 'DOC-001' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-001' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   2, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-001' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   3, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-002' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-001')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-003' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/ADM/040')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-007')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-004' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/010')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-009'));

COMMIT;

BEGIN;

INSERT INTO document (case_id, document_no, title, document_type_id, confidentiality_level_id, filed_by_participant_id) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   'DOC-005', 'Final Judgment',
   (SELECT document_type_id FROM document_type WHERE type_code = 'JUDGMENT'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-005')));

INSERT INTO document_version (document_id, version_no, created_by_person_id) VALUES
  ((SELECT document_id FROM document WHERE document_no = 'DOC-005' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-002'));

INSERT INTO document (case_id, document_no, title, document_type_id, confidentiality_level_id, filed_by_participant_id) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030'),
   'DOC-006', 'Public Hearing Notice',
   (SELECT document_type_id FROM document_type WHERE type_code = 'CORRESPONDENCE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-001')));

INSERT INTO document_version (document_id, version_no, created_by_person_id) VALUES
  ((SELECT document_id FROM document WHERE document_no = 'DOC-006' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-001'));

INSERT INTO document (case_id, document_no, title, document_type_id, confidentiality_level_id, filed_by_participant_id) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   'DOC-007', 'Fraud Complaint',
   (SELECT document_type_id FROM document_type WHERE type_code = 'PLEADING'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'RESTRICTED'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-011'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   'DOC-008', 'Forensic Audit Report',
   (SELECT document_type_id FROM document_type WHERE type_code = 'EXPERT_REPORT'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-011'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051'),
   'DOC-009', 'Retrial Petition',
   (SELECT document_type_id FROM document_type WHERE type_code = 'PLEADING'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-011'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/031'),
   'DOC-010', 'Mediation Record',
   (SELECT document_type_id FROM document_type WHERE type_code = 'CORRESPONDENCE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/FAM/031')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-013'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041'),
   'DOC-011', 'Administrative Appeal Brief',
   (SELECT document_type_id FROM document_type WHERE type_code = 'PLEADING'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-015')
        AND role_type_id = (SELECT role_type_id FROM role_type WHERE role_code = 'PLAINTIFF'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/014'),
   'DOC-012', 'Supply Agreement',
   (SELECT document_type_id FROM document_type WHERE type_code = 'CONTRACT'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/014')
        AND party_id = (SELECT party_id FROM organization WHERE registration_no = 'REG-001'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/014'),
   'DOC-013', 'Invoice Records',
   (SELECT document_type_id FROM document_type WHERE type_code = 'EVIDENCE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/014')
        AND party_id = (SELECT party_id FROM organization WHERE registration_no = 'REG-001'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   'DOC-014', 'Property Deed',
   (SELECT document_type_id FROM document_type WHERE type_code = 'EVIDENCE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'RESTRICTED'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-014'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   'DOC-015', 'Survey Report',
   (SELECT document_type_id FROM document_type WHERE type_code = 'EXPERT_REPORT'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'PUBLIC'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-014'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   'DOC-016', 'Witness Protection Statement',
   (SELECT document_type_id FROM document_type WHERE type_code = 'EVIDENCE'),
   (SELECT confidentiality_level_id FROM confidentiality_level WHERE level_code = 'CONFIDENTIAL'),
   (SELECT participant_id FROM case_participant
      WHERE case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')
        AND party_id = (SELECT party_id FROM person WHERE national_id = 'NID-006')));

INSERT INTO document_version (document_id, version_no, created_by_person_id) VALUES
  ((SELECT document_id FROM document WHERE document_no = 'DOC-007' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-008' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-009' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-010' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/FAM/031')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-001')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-011' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-010')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-012' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/014')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-013' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/COM/014')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-009')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-014' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-010')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-015' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-010')),
  ((SELECT document_id FROM document WHERE document_no = 'DOC-016' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001')),
   1, (SELECT party_id FROM person WHERE national_id = 'NID-002'));

INSERT INTO ruling (case_id, panel_id, ruling_type_id, summary, document_id) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Judgment for plaintiff, damages awarded',
   (SELECT document_id FROM document WHERE document_no = 'DOC-005' AND case_id = (SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'))),
  ((SELECT case_id FROM court_case WHERE case_number = '2025/CIV/050'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'APPEAL_DECISION'),
   'Appeal partly amends damages amount', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2026/CIV/009'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Cassation Chamber')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'APPEAL_DECISION'),
   'Cassation overturns the judgment entirely', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/010'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Judgment dismissing the commercial claim', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/012'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Subsequent ruling overturning prior commercial judgment', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/030'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Custody awarded to plaintiff', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/013'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'INTERIM'),
   'Interim ruling for split-off case', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Defendant convicted of fraud', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'COSTS'),
   'Costs awarded against defendant', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Retrial judgment: conviction upheld with reduced sentence', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/FAM/031'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'INTERIM'),
   'Interim custody arrangement pending mediation', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/ADM/041'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Appeal Civil Chamber')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Administrative appeal dismissed', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/014'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Commercial Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Judgment for plaintiff on supply agreement', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'COSTS'),
   'Costs ruling in property dispute', NULL),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/002'),
   (SELECT panel_id FROM panel WHERE chamber_id = (SELECT chamber_id FROM chamber WHERE chamber_name = 'Civil Chamber I')),
   (SELECT ruling_type_id FROM ruling_type WHERE type_code = 'FINAL'),
   'Judgment on property dispute merits', NULL);

INSERT INTO ruling_action (target_ruling_id, by_ruling_id, action_type, action_date) VALUES
  ((SELECT ruling_id FROM ruling WHERE summary = 'Judgment for plaintiff, damages awarded'),
   (SELECT ruling_id FROM ruling WHERE summary = 'Appeal partly amends damages amount'),
   'AMENDS', '2025-04-01'),
  ((SELECT ruling_id FROM ruling WHERE summary = 'Judgment for plaintiff, damages awarded'),
   (SELECT ruling_id FROM ruling WHERE summary = 'Cassation overturns the judgment entirely'),
   'OVERTURNS', '2026-02-01'),
  ((SELECT ruling_id FROM ruling WHERE summary = 'Judgment dismissing the commercial claim'),
   (SELECT ruling_id FROM ruling WHERE summary = 'Subsequent ruling overturning prior commercial judgment'),
   'OVERTURNS', '2024-07-01');

INSERT INTO case_link (from_case_id, to_case_id, link_type, link_date) VALUES
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CIV/001'),
   (SELECT case_id FROM court_case WHERE case_number = '2025/CIV/050'),
   'APPEAL', '2025-02-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2025/CIV/050'),
   (SELECT case_id FROM court_case WHERE case_number = '2026/CIV/009'),
   'APPEAL', '2026-01-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/011'),
   (SELECT case_id FROM court_case WHERE case_number = '2024/COM/010'),
   'MERGE', '2024-06-01'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/COM/012'),
   (SELECT case_id FROM court_case WHERE case_number = '2024/COM/013'),
   'SPLIT', '2024-05-15'),
  ((SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/050'),
   (SELECT case_id FROM court_case WHERE case_number = '2024/CRIM/051'),
   'RETRIAL', '2024-09-15');

COMMIT;
