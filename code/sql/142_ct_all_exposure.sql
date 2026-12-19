-- 142_ct_all_exposure.sql
-- Pre-ICU chest CT report-based pleural effusion in all adult ICU stays.
-- Flags are loaded into work_cxr.ct_report_flags from the sentence-level parser output.
-- ct_all_pre24 is built and indexed by 142_build_pre24.sql.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_all_effusion;
CREATE TABLE work_cxr.ct_all_effusion AS
SELECT p.stay_id, p.subject_id, p.hadm_id, p.intime, p.note_id, p.charttime,
       p.exam_name, p.body,
       regexp_matches(p.body, 'pleural\s+effusion', 'i') AS any_mention,
       CASE WHEN f.final_pos = 0 THEN 1 ELSE 0 END AS negated,
       f.final_pos AS ct_effusion_pos,
       f.final_uncertain AS ct_uncertain,
       f.final_size AS ct_size,
       f.final_laterality AS ct_laterality,
       f.review_status
FROM work_cxr.ct_all_pre24 p
JOIN work_cxr.ct_report_flags f ON f.stay_id = p.stay_id;
CREATE UNIQUE INDEX ct_all_effusion_stay_idx ON work_cxr.ct_all_effusion (stay_id);

SELECT ct_effusion_pos, count(*) AS n
FROM work_cxr.ct_all_effusion
GROUP BY ct_effusion_pos
ORDER BY ct_effusion_pos;

SELECT ct_effusion_pos, ct_uncertain, count(*) AS n
FROM work_cxr.ct_all_effusion
GROUP BY ct_effusion_pos, ct_uncertain
ORDER BY 1,2;

SELECT ct_effusion_pos, ct_size, count(*) AS n
FROM work_cxr.ct_all_effusion
GROUP BY ct_effusion_pos, ct_size
ORDER BY 1,2;

SELECT ct_effusion_pos, ct_laterality, count(*) AS n
FROM work_cxr.ct_all_effusion
GROUP BY ct_effusion_pos, ct_laterality
ORDER BY 1,2;
