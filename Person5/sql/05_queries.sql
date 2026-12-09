-- RQ1: people with more than one role (across or within cases)

WITH party_roles AS (
    SELECT cp.party_id, cp.case_id, rt.role_code
    FROM case_participant cp
    JOIN role_type rt ON rt.role_type_id = cp.role_type_id
),
judge_roles AS (
    SELECT j.party_id, h.case_id, 'JUDGE'::varchar AS role_code
    FROM judge j
    JOIN panel_member pm ON pm.judge_id = j.party_id
    JOIN hearing h ON h.panel_id = pm.panel_id
    UNION
    SELECT j.party_id, r.case_id, 'JUDGE'::varchar AS role_code
    FROM judge j
    JOIN panel_member pm ON pm.judge_id = j.party_id
    JOIN ruling r ON r.panel_id = pm.panel_id
),
lawyer_roles AS (
    SELECT l.party_id, cp.case_id, 'LAWYER'::varchar AS role_code
    FROM lawyer l
    JOIN representation rep ON rep.lawyer_id = l.party_id
    JOIN case_participant cp ON cp.participant_id = rep.participant_id
),
all_roles AS (
    SELECT * FROM party_roles
    UNION ALL
    SELECT * FROM judge_roles
    UNION ALL
    SELECT * FROM lawyer_roles
)
SELECT
    p.full_name,
    COUNT(DISTINCT ar.role_code) AS distinct_roles,
    COUNT(DISTINCT ar.case_id) AS cases,
    STRING_AGG(DISTINCT ar.role_code, ', ' ORDER BY ar.role_code) AS roles
FROM all_roles ar
JOIN person p ON p.party_id = ar.party_id
GROUP BY p.party_id, p.full_name
HAVING COUNT(DISTINCT ar.role_code) > 1
ORDER BY distinct_roles DESC, p.full_name;

-- RQ2: complete appeal chain starting from a given case

WITH RECURSIVE appeal_chain AS (
    SELECT cc.case_id, cc.case_number, 0 AS depth
    FROM court_case cc
    WHERE cc.case_number = '2024/CIV/001'

    UNION ALL

    SELECT cc2.case_id, cc2.case_number, ac.depth + 1
    FROM appeal_chain ac
    JOIN case_link cl ON cl.from_case_id = ac.case_id AND cl.link_type = 'APPEAL'
    JOIN court_case cc2 ON cc2.case_id = cl.to_case_id
)
SELECT depth, case_number
FROM appeal_chain
ORDER BY depth;

-- RQ3: judges who sat on a panel whose ruling was later overturned

SELECT DISTINCT
    j.judge_code,
    p.full_name,
    r.ruling_id,
    r.summary
FROM ruling_action ra
JOIN ruling r ON r.ruling_id = ra.target_ruling_id
JOIN panel_member pm ON pm.panel_id = r.panel_id
JOIN judge j ON j.party_id = pm.judge_id
JOIN person p ON p.party_id = j.party_id
WHERE ra.action_type = 'OVERTURNS'
ORDER BY r.ruling_id, p.full_name;

-- RQ4: cases with a hearing postponed more than twice

SELECT
    cc.case_number,
    h.hearing_id,
    COUNT(*) AS postponements
FROM hearing_postponement hp
JOIN hearing h ON h.hearing_id = hp.hearing_id
JOIN court_case cc ON cc.case_id = h.case_id
GROUP BY cc.case_number, h.hearing_id
HAVING COUNT(*) > 2
ORDER BY postponements DESC;

-- Q5: documents that have 3 or more versions

SELECT
    d.title,
    COUNT(*) AS versions
FROM document_version dv
JOIN document d ON d.document_id = dv.document_id
GROUP BY d.document_id, d.title
HAVING COUNT(*) >= 3
ORDER BY versions DESC;

-- Q6: cases involved in a merge or a split

SELECT
    cl.link_type,
    fc.case_number AS from_case,
    tc.case_number AS to_case,
    cl.link_date
FROM case_link cl
JOIN court_case fc ON fc.case_id = cl.from_case_id
JOIN court_case tc ON tc.case_id = cl.to_case_id
WHERE cl.link_type IN ('MERGE', 'SPLIT')
ORDER BY cl.link_date;

-- Q7: what each role can see (cases by confidentiality level)

SELECT
    rt.role_code,
    COUNT(DISTINCT cc.case_id) AS visible_cases
FROM role_type rt
JOIN role_access ra ON ra.role_type_id = rt.role_type_id
JOIN court_case cc ON cc.confidentiality_level_id = ra.confidentiality_level_id
GROUP BY rt.role_code
ORDER BY visible_cases, rt.role_code;

-- Q8: documents a LAWYER may see vs a WITNESS may see
-- a document is visible to a role only when that role is permitted for
-- both the case's confidentiality level and the document's own level
-- (BR11), and only in cases where someone actually holds that role,
-- matching fn_can_access_case()'s per-case check rather than the
-- abstract role_access matrix alone

WITH witness_cases AS (
    SELECT DISTINCT cp.case_id
    FROM case_participant cp
    JOIN role_type rt ON rt.role_type_id = cp.role_type_id
    WHERE rt.role_code = 'WITNESS'
),
lawyer_cases AS (
    SELECT DISTINCT cp.case_id
    FROM representation rep
    JOIN case_participant cp ON cp.participant_id = rep.participant_id
)
SELECT
    'WITNESS'::varchar AS role_code,
    COUNT(DISTINCT d.document_id) AS visible_documents
FROM document d
JOIN court_case cc ON cc.case_id = d.case_id
WHERE d.case_id IN (SELECT case_id FROM witness_cases)
  AND EXISTS (
      SELECT 1 FROM role_access ra
      JOIN role_type rt ON rt.role_type_id = ra.role_type_id
      WHERE rt.role_code = 'WITNESS' AND ra.confidentiality_level_id = cc.confidentiality_level_id
  )
  AND EXISTS (
      SELECT 1 FROM role_access ra
      JOIN role_type rt ON rt.role_type_id = ra.role_type_id
      WHERE rt.role_code = 'WITNESS' AND ra.confidentiality_level_id = d.confidentiality_level_id
  )
UNION ALL
SELECT
    'LAWYER'::varchar AS role_code,
    COUNT(DISTINCT d.document_id) AS visible_documents
FROM document d
JOIN court_case cc ON cc.case_id = d.case_id
WHERE d.case_id IN (SELECT case_id FROM lawyer_cases)
  AND EXISTS (
      SELECT 1 FROM role_access ra
      JOIN role_type rt ON rt.role_type_id = ra.role_type_id
      WHERE rt.role_code = 'LAWYER' AND ra.confidentiality_level_id = cc.confidentiality_level_id
  )
  AND EXISTS (
      SELECT 1 FROM role_access ra
      JOIN role_type rt ON rt.role_type_id = ra.role_type_id
      WHERE rt.role_code = 'LAWYER' AND ra.confidentiality_level_id = d.confidentiality_level_id
  )
ORDER BY role_code;
