-- 219_noaf_negative_control.sql
-- Negative-control outcome: first-day minimum glucose below 70 mg/dL.
-- Uses official first-day lab and blood-gas glucose minima; no itemid hardcoding.
-- ASCII only.

DROP TABLE IF EXISTS work_cxr.ct_noaf_negative_control;
CREATE TABLE work_cxr.ct_noaf_negative_control AS
WITH src AS (
  SELECT g.stay_id,
         LEAST(l.glucose_min, b.glucose_min) AS glucose_min_first_day
  FROM work_cxr.ct_noaf_gate g
  LEFT JOIN mimiciv_derived.first_day_lab l ON l.stay_id = g.stay_id
  LEFT JOIN mimiciv_derived.first_day_bg b ON b.stay_id = g.stay_id
  WHERE g.prior_af = 0
)
SELECT stay_id,
       glucose_min_first_day,
       CASE WHEN glucose_min_first_day < 70 THEN 1
            WHEN glucose_min_first_day IS NULL THEN NULL
            ELSE 0 END AS hypoglycemia_first_day
FROM src;

CREATE UNIQUE INDEX ct_noaf_negative_control_stay_idx
  ON work_cxr.ct_noaf_negative_control (stay_id);

SELECT count(*) AS n,
       count(glucose_min_first_day) AS glucose_available,
       sum(hypoglycemia_first_day) AS hypoglycemia_events
FROM work_cxr.ct_noaf_negative_control;