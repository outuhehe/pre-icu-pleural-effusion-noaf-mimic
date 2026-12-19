-- 207_eicu_noaf_cov_extra.sql
-- Add baseline cardiovascular/metabolic comorbidities to the eICU NOAF cohort.
-- Comorbidities are taken from the past medical history documented at or before
-- ICU admission (pasthistoryoffset <= 0); later entries are excluded to avoid look-ahead.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr_eicu.noaf_cov_extra;
CREATE TABLE work_cxr_eicu.noaf_cov_extra AS
WITH ids AS (
  SELECT DISTINCT patientunitstayid
  FROM work_cxr_eicu.noaf_gate
),
ph AS (
  SELECT p.patientunitstayid,
         max(CASE WHEN p.pasthistorypath ILIKE '%diabet%' THEN 1 ELSE 0 END) AS dm_hx,
         max(CASE WHEN p.pasthistorypath ILIKE '%hypertension%' THEN 1 ELSE 0 END) AS htn_hx,
         max(CASE WHEN p.pasthistorypath ILIKE '%myocardial infarction%'
                    OR p.pasthistorypath ILIKE '%coronary artery bypass%'
                    OR p.pasthistorypath ILIKE '%procedural coronary intervention%'
                  THEN 1 ELSE 0 END) AS cad_hx,
         max(CASE WHEN p.pasthistorypath ILIKE '%valve disease%' THEN 1 ELSE 0 END) AS valve_hx
  FROM eicu_crd.pasthistory p
  JOIN ids i ON i.patientunitstayid = p.patientunitstayid
  WHERE p.pasthistoryoffset <= 0
  GROUP BY p.patientunitstayid
)
SELECT i.patientunitstayid,
       coalesce(ph.dm_hx, 0) AS diabetes,
       coalesce(ph.htn_hx, 0) AS hypertension,
       coalesce(ph.cad_hx, 0) AS cad_mi,
       coalesce(ph.valve_hx, 0) AS valvular
FROM ids i
LEFT JOIN ph ON ph.patientunitstayid = i.patientunitstayid;

CREATE UNIQUE INDEX noaf_cov_extra_eicu_pid_idx
  ON work_cxr_eicu.noaf_cov_extra (patientunitstayid);

SELECT count(*) AS n, count(DISTINCT patientunitstayid) AS dp
FROM work_cxr_eicu.noaf_cov_extra;

SELECT count(*) AS n,
       sum(diabetes) AS diabetes,
       sum(hypertension) AS hypertension,
       sum(cad_mi) AS cad_mi,
       sum(valvular) AS valvular
FROM work_cxr_eicu.noaf_cov_extra;
