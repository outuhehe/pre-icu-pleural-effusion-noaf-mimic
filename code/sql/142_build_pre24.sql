-- 142_build_pre24.sql
-- Build and index the last pre-ICU chest CT report body per stay (ct_all_pre24).
-- This runs before exporting report bodies for sentence-level parsing.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_all_pre24;
CREATE TABLE work_cxr.ct_all_pre24 AS
WITH coh AS (
  SELECT stay_id, subject_id, hadm_id, intime
  FROM work_cxr.cohort_base
),
cand AS (
  SELECT c.stay_id, c.subject_id, c.hadm_id, c.intime,
         r.note_id, r.charttime, d.field_value AS exam_name, r.text,
         row_number() OVER (PARTITION BY c.stay_id ORDER BY r.charttime DESC, r.note_id DESC) AS rn
  FROM coh c
  JOIN mimiciv_note.radiology r
    ON r.subject_id = c.subject_id
   AND r.note_type = 'RR'
   AND r.charttime BETWEEN c.intime - interval '24 hours' AND c.intime
  JOIN mimiciv_note.radiology_detail d
    ON d.note_id = r.note_id
   AND d.field_name = 'exam_name'
  WHERE d.field_value ILIKE 'CT CHEST%'
     OR d.field_value ILIKE 'CTA CHEST%'
     OR d.field_value ILIKE 'CT OF THE CHEST%'
     OR d.field_value ILIKE 'CHEST CT%'
)
SELECT stay_id, subject_id, hadm_id, intime, note_id, charttime, exam_name, text,
       CASE WHEN strpos(lower(text), 'findings:') > 0
            THEN substr(text, strpos(lower(text), 'findings:'))
            ELSE substr(text, strpos(lower(text), 'impression:'))
       END AS body
FROM cand
WHERE rn = 1;
CREATE UNIQUE INDEX ct_all_pre24_stay_idx ON work_cxr.ct_all_pre24 (stay_id);

SELECT count(*) AS ct_reports, count(DISTINCT stay_id) AS ct_stays,
       count(*) FILTER (WHERE body IS NULL OR length(trim(body)) = 0) AS no_body
FROM work_cxr.ct_all_pre24;
