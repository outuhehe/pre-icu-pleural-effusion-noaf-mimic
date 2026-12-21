-- 192_ct_noaf_gate.sql
-- Build one-row-per-stay NOAF analysis table in the formal CT pleural effusion cohort.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_noaf_gate_incl_esrd;
CREATE TABLE work_cxr.ct_noaf_gate_incl_esrd AS
WITH base AS (
  SELECT o.stay_id, o.subject_id, o.hadm_id, o.intime, o.outtime,
         o.age, o.gender, o.race, o.ct_effusion_pos, o.ct_uncertain,
         o.ct_size, o.ct_laterality, o.death_28d, o.death_90d,
         o.hospital_expire_flag, o.charlson, o.sofa, o.apsiii,
         o.chf, o.copd, o.ckd, o.cirrhosis, o.malignancy, o.immunosupp,
         o.dx_group, o.scr_baseline, o.esrd_dx, o.rrt_pre24,
         coalesce(p.pre_icu_aki, 0) AS pre_icu_aki,
         coalesce(p.pre_icu_aki_stage, 0) AS pre_icu_aki_stage,
         b.first_careunit, adm.admission_type, b.inv_vent_24h, b.vaso_24h,
         CAST(CASE WHEN date_diff('microsecond', o.intime, b.ct_charttime) >= 0 THEN FLOOR((date_diff('microsecond', o.intime, b.ct_charttime) + 18000000) / 36000000.0) ELSE -FLOOR((-date_diff('microsecond', o.intime, b.ct_charttime) + 18000000) / 36000000.0) END AS BIGINT) * CAST('0.01' AS DECIMAL(18,2)) AS ct_hrs_before_icu
  FROM work_cxr.ct_cohort_outcomes o
  LEFT JOIN work_cxr.ct_sens_preaki p ON p.stay_id = o.stay_id
  LEFT JOIN work_cxr.ct_cohort_base b ON b.stay_id = o.stay_id
  LEFT JOIN mimiciv_hosp.admissions adm ON adm.hadm_id = o.hadm_id
),
prior_af AS (
  SELECT b.stay_id,
         max(CASE WHEN (d.icd_version = 9 AND d.icd_code IN ('42731','42732'))
                    OR (d.icd_version = 10 AND left(d.icd_code, 3) = 'I48')
                  THEN 1 ELSE 0 END) AS prior_af
  FROM base b
  JOIN mimiciv_hosp.admissions a ON a.hadm_id = b.hadm_id
  JOIN mimiciv_hosp.admissions ap ON ap.subject_id = a.subject_id
                                 AND ap.admittime < a.admittime
  JOIN mimiciv_hosp.diagnoses_icd d ON d.hadm_id = ap.hadm_id
  GROUP BY b.stay_id
),
current_af_icd AS (
  SELECT b.stay_id,
         max(CASE WHEN (d.icd_version = 9 AND d.icd_code IN ('42731','42732'))
                    OR (d.icd_version = 10 AND left(d.icd_code, 3) = 'I48')
                  THEN 1 ELSE 0 END) AS af_icd_current
  FROM base b
  JOIN mimiciv_hosp.diagnoses_icd d ON d.hadm_id = b.hadm_id
  GROUP BY b.stay_id
),
af_chart AS (
  SELECT b.stay_id,
         max(CASE WHEN trim(ce.value) = 'AF (Atrial Fibrillation)' THEN 1 ELSE 0 END) AS af_any_icu,
         max(CASE WHEN trim(ce.value) IN ('AF (Atrial Fibrillation)','A Flut (Atrial Flutter)') THEN 1 ELSE 0 END) AS af_flutter_icu,
         min(CASE WHEN trim(ce.value) = 'AF (Atrial Fibrillation)' THEN ce.charttime ELSE NULL END) AS af_first_time
  FROM base b
  JOIN mimiciv_icu.chartevents ce ON ce.stay_id = b.stay_id
  WHERE ce.itemid = 220048
    AND ce.charttime >= b.intime
    AND ce.charttime <= b.outtime
  GROUP BY b.stay_id
),
af_strict_chart AS (
  SELECT a.stay_id,
         max(CASE WHEN trim(ce.value) = 'SR (Sinus Rhythm)'
                   AND ce.charttime < a.af_first_time THEN 1 ELSE 0 END) AS sr_before_af,
         CASE WHEN min(CASE WHEN trim(ce.value) = 'AF (Atrial Fibrillation)'
                             THEN ce.charttime ELSE NULL END) = min(ce.charttime)
              THEN 1 ELSE 0 END AS first_rhythm_af
  FROM af_chart a
  JOIN mimiciv_icu.chartevents ce ON ce.stay_id = a.stay_id
  WHERE ce.itemid = 220048
    AND ce.charttime >= (SELECT intime FROM base WHERE base.stay_id = a.stay_id)
    AND ce.charttime <= (SELECT outtime FROM base WHERE base.stay_id = a.stay_id)
  GROUP BY a.stay_id
),
pre_icu_af_rhythm AS (
  SELECT b.stay_id,
         max(CASE WHEN trim(ce.value) IN ('AF (Atrial Fibrillation)', 'A Flut (Atrial Flutter)')
                  THEN 1 ELSE 0 END) AS pre_icu_af_rhythm
  FROM base b
  JOIN mimiciv_icu.chartevents ce ON ce.stay_id = b.stay_id
  WHERE ce.itemid = 220048
    AND ce.charttime < b.intime
  GROUP BY b.stay_id
),
af_alt_7d AS (
  SELECT b.stay_id,
         max(CASE WHEN ce.itemid = 220048 THEN 1 ELSE 0 END) AS rhythm_any_7d,
         min(CASE WHEN trim(ce.value) = 'AF (Atrial Fibrillation)'
                  THEN ce.charttime ELSE NULL END) AS af_first_7d
  FROM base b
  JOIN mimiciv_icu.chartevents ce ON ce.stay_id = b.stay_id
  WHERE ce.itemid = 220048
    AND ce.charttime >= b.intime
    AND ce.charttime <= LEAST(b.outtime, b.intime + INTERVAL 7 DAY)
  GROUP BY b.stay_id
)
SELECT b.*,
       coalesce(p.prior_af, 0) AS prior_af,
       coalesce(pre.pre_icu_af_rhythm, 0) AS pre_icu_af_rhythm,
       CASE WHEN coalesce(p.prior_af, 0) = 1
                  OR coalesce(pre.pre_icu_af_rhythm, 0) = 1
            THEN 1 ELSE 0 END AS prior_af_alt,
       coalesce(c.af_icd_current, 0) AS af_icd_current,
       coalesce(a.af_any_icu, 0) AS af_any_icu,
       coalesce(a.af_any_icu, 0) AS af_icu,
       coalesce(a.af_flutter_icu, 0) AS af_flutter_icu,
       coalesce(s.sr_before_af, 0) AS sr_before_af,
       coalesce(s.first_rhythm_af, 0) AS first_rhythm_af,
       coalesce(a7.rhythm_any_7d, 0) AS rhythm_any_7d,
       CASE WHEN a7.af_first_7d IS NOT NULL THEN 1 ELSE 0 END AS af_alt_7d,
       CASE WHEN a.af_first_time IS NOT NULL
                 AND coalesce(s.first_rhythm_af, 0) = 0
                 AND coalesce(s.sr_before_af, 0) = 1
            THEN 1 ELSE 0 END AS af_strict,
       a.af_first_time,
       CASE WHEN a.af_first_time IS NOT NULL
            THEN CAST(CASE WHEN date_diff('microsecond', b.intime, a.af_first_time) >= 0 THEN FLOOR((date_diff('microsecond', b.intime, a.af_first_time) + 18000000) / 36000000.0) ELSE -FLOOR((-date_diff('microsecond', b.intime, a.af_first_time) + 18000000) / 36000000.0) END AS BIGINT) * CAST('0.01' AS DECIMAL(18,2))
            ELSE NULL END AS af_hours_from_intime,
       CASE WHEN b.intime IS NOT NULL AND b.outtime IS NOT NULL
             AND b.outtime >= b.intime + interval '24 hours' THEN 1 ELSE 0 END AS los_ge24
FROM base b
LEFT JOIN prior_af p ON p.stay_id = b.stay_id
LEFT JOIN pre_icu_af_rhythm pre ON pre.stay_id = b.stay_id
LEFT JOIN current_af_icd c ON c.stay_id = b.stay_id
LEFT JOIN af_chart a ON a.stay_id = b.stay_id
LEFT JOIN af_strict_chart s ON s.stay_id = b.stay_id
LEFT JOIN af_alt_7d a7 ON a7.stay_id = b.stay_id;

CREATE UNIQUE INDEX ct_noaf_gate_incl_esrd_stay_idx ON work_cxr.ct_noaf_gate_incl_esrd (stay_id);

DROP TABLE IF EXISTS work_cxr.ct_noaf_gate;
CREATE TABLE work_cxr.ct_noaf_gate AS
SELECT *
FROM work_cxr.ct_noaf_gate_incl_esrd
WHERE esrd_dx = 0 AND rrt_pre24 = 0;
CREATE UNIQUE INDEX ct_noaf_gate_stay_idx ON work_cxr.ct_noaf_gate (stay_id);

SELECT count(*) AS n, count(DISTINCT stay_id) AS d_stay,
       count(*) FILTER (WHERE prior_af = 0) AS eligible_no_history_af,
       count(*) FILTER (WHERE prior_af = 0 AND af_icu = 1) AS noaf_events,
       count(*) FILTER (WHERE prior_af = 0 AND ct_effusion_pos = 1) AS exposed_n
FROM work_cxr.ct_noaf_gate;

SELECT ct_effusion_pos,
       count(*) AS n,
       count(*) FILTER (WHERE af_icu = 1) AS noaf,
       round(100.0 * count(*) FILTER (WHERE af_icu = 1) / count(*), 2) AS pct
FROM work_cxr.ct_noaf_gate
WHERE prior_af = 0
GROUP BY ct_effusion_pos
ORDER BY ct_effusion_pos;

SELECT count(*) FILTER (WHERE af_first_time IS NOT NULL) AS af_time_n,
       min(af_hours_from_intime) AS min_hr,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY af_hours_from_intime) AS median_hr,
       max(af_hours_from_intime) AS max_hr
FROM work_cxr.ct_noaf_gate
WHERE prior_af = 0 AND af_icu = 1;

SELECT count(*) FILTER (WHERE pre_icu_af_rhythm = 1) AS pre_icu_af_rhythm_n,
       count(*) FILTER (WHERE prior_af_alt = 0 AND rhythm_any_7d = 1) AS alt_eligible_n,
       count(*) FILTER (WHERE prior_af_alt = 0 AND rhythm_any_7d = 1 AND af_alt_7d = 1) AS alt_events_n
FROM work_cxr.ct_noaf_gate;
