-- 144_ct_cohort_outcomes.sql
-- Outcomes for all-adult-ICU pre-ICU CT cohort.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_cohort_outcomes;
CREATE TABLE work_cxr.ct_cohort_outcomes AS
WITH rrt AS (
  SELECT b.stay_id,
         max(CASE WHEN r.dialysis_active = 1
                   AND r.charttime >= b.intime
                   AND r.charttime <= least(b.outtime, b.intime + interval '30 days')
                  THEN 1 ELSE 0 END) AS rrt_30d,
         max(CASE WHEN r.dialysis_active = 1
                   AND r.charttime >= b.intime - interval '24 hours'
                   AND r.charttime < b.intime
                  THEN 1 ELSE 0 END) AS rrt_pre24
  FROM work_cxr.ct_cohort_base b
  LEFT JOIN mimiciv_derived.rrt r ON r.stay_id = b.stay_id
  GROUP BY b.stay_id
),
last_creat AS (
  SELECT DISTINCT ON (b.stay_id)
         b.stay_id,
         c.charttime AS last_creat_time,
         c.creatinine AS last_creat
  FROM work_cxr.ct_cohort_base b
  JOIN mimiciv_derived.chemistry c ON c.hadm_id = b.hadm_id
  WHERE c.creatinine IS NOT NULL
    AND c.charttime >= b.intime - interval '6 hours'
    AND c.charttime <= least(b.dischtime, b.intime + interval '30 days')
  ORDER BY b.stay_id, c.charttime DESC, c.specimen_id DESC
),
delir AS (
  SELECT b.stay_id,
         max(CASE WHEN ce.value = 'Positive' THEN 1 ELSE 0 END) AS delirium_cam
  FROM work_cxr.ct_cohort_base b
  JOIN mimiciv_icu.chartevents ce ON ce.stay_id = b.stay_id
  WHERE ce.itemid = 228332
    AND ce.charttime >= b.intime
    AND ce.charttime <= b.outtime
  GROUP BY b.stay_id
),
ards AS (
  SELECT d.hadm_id,
         max(CASE WHEN (d.icd_version = 9 AND d.icd_code = '51882')
                    OR (d.icd_version = 10 AND left(d.icd_code, 3) = 'J80')
                  THEN 1 ELSE 0 END) AS ards_icd
  FROM mimiciv_hosp.diagnoses_icd d
  WHERE d.hadm_id IN (SELECT DISTINCT hadm_id FROM work_cxr.ct_cohort_base)
  GROUP BY d.hadm_id
),
readm AS (
  SELECT b.stay_id,
         max(CASE WHEN i.intime > b.outtime
                   AND i.intime <= b.outtime + interval '30 days'
                  THEN 1 ELSE 0 END) AS icu_readmit_30d
  FROM work_cxr.ct_cohort_base b
  LEFT JOIN mimiciv_icu.icustays i
    ON i.subject_id = b.subject_id AND i.stay_id <> b.stay_id
  GROUP BY b.stay_id
),
aki AS (
  SELECT b.stay_id,
         coalesce(a.max_aki_stage_48h, 0) AS aki_stage_48h,
         CASE WHEN coalesce(a.max_aki_stage_48h, 0) >= 1 THEN 1 ELSE 0 END AS aki_48h
  FROM work_cxr.ct_cohort_base b
  LEFT JOIN work_cxr.aki_flag a ON a.stay_id = b.stay_id
),
esrd AS (
  SELECT b.stay_id,
         max(CASE
               WHEN d.icd_version = 9 AND d.icd_code IN
                    ('5856','V4511','V560','V561','V562','V563','V564','V565','V566','V567','V568')
                 THEN 1
               WHEN d.icd_version = 10 AND (
                    left(d.icd_code, 4) = 'N186'
                    OR left(d.icd_code, 4) = 'Z992'
                    OR left(d.icd_code, 3) = 'Z49')
                 THEN 1
               ELSE 0 END) AS esrd_dx
  FROM work_cxr.ct_cohort_base b
  LEFT JOIN mimiciv_hosp.diagnoses_icd d ON d.hadm_id = b.hadm_id
  GROUP BY b.stay_id
)
SELECT b.stay_id,
       b.subject_id,
       b.hadm_id,
       b.intime,
       b.outtime,
       b.age,
       b.gender,
       b.race,
       b.ct_effusion_pos,
       b.ct_uncertain,
       b.ct_size,
       b.ct_laterality,
       b.death_28d,
       b.death_90d,
       b.hospital_expire_flag,
       b.charlson,
       b.sofa,
       b.apsiii,
       b.chf,
       b.copd,
       b.ckd,
       b.cirrhosis,
       b.malignancy,
       b.immunosupp,
       b.dx_group,
       a.aki_stage_48h,
       a.aki_48h,
       coalesce(r.rrt_30d, 0) AS rrt_30d,
       coalesce(r.rrt_pre24, 0) AS rrt_pre24,
       CASE WHEN coalesce(r.rrt_30d, 0) = 1 AND coalesce(r.rrt_pre24, 0) = 0
            THEN 1 ELSE 0 END AS rrt_new,
       lc.last_creat,
       lc.last_creat_time,
       b.scr_baseline,
       CASE WHEN b.scr_baseline > 0 AND lc.last_creat IS NOT NULL
            THEN CASE WHEN lc.last_creat >= 2.0 * b.scr_baseline THEN 1 ELSE 0 END
            ELSE NULL END AS persistent_renal_dysfunction,
       CASE WHEN b.death_28d = 1
              OR (coalesce(r.rrt_30d, 0) = 1 AND coalesce(r.rrt_pre24, 0) = 0)
              OR (b.scr_baseline > 0 AND lc.last_creat IS NOT NULL
                  AND lc.last_creat >= 2.0 * b.scr_baseline)
            THEN 1 ELSE 0 END AS make30,
       CASE WHEN a.aki_48h = 1
              AND b.hospital_expire_flag = 0
              AND b.scr_baseline > 0
              AND lc.last_creat IS NOT NULL
            THEN CASE WHEN lc.last_creat <= 1.5 * b.scr_baseline THEN 1 ELSE 0 END
            ELSE NULL END AS aki_recovery,
       CASE WHEN a.aki_48h = 1
              AND b.hospital_expire_flag = 0
              AND b.scr_baseline > 0
              AND lc.last_creat IS NOT NULL
            THEN CASE WHEN lc.last_creat <= b.scr_baseline THEN 1 ELSE 0 END
            ELSE NULL END AS aki_recovery_strict,
       coalesce(d.delirium_cam, 0) AS delirium_cam,
       coalesce(rd.icu_readmit_30d, 0) AS icu_readmit_30d,
       coalesce(ar.ards_icd, 0) AS ards_icd,
       coalesce(e.esrd_dx, 0) AS esrd_dx
FROM work_cxr.ct_cohort_base b
JOIN aki a ON a.stay_id = b.stay_id
LEFT JOIN rrt r ON r.stay_id = b.stay_id
LEFT JOIN last_creat lc ON lc.stay_id = b.stay_id
LEFT JOIN delir d ON d.stay_id = b.stay_id
LEFT JOIN readm rd ON rd.stay_id = b.stay_id
LEFT JOIN ards ar ON ar.hadm_id = b.hadm_id
LEFT JOIN esrd e ON e.stay_id = b.stay_id;

CREATE UNIQUE INDEX ct_cohort_outcomes_stay_idx ON work_cxr.ct_cohort_outcomes (stay_id);

SELECT count(*) AS n,
       sum(ct_effusion_pos) AS ct_pos,
       sum(make30) AS make30,
       sum(death_28d) AS death_28d,
       sum(rrt_new) AS rrt_new,
       sum(persistent_renal_dysfunction) AS prd,
       sum(aki_48h) AS aki_48h,
       sum(esrd_dx) AS esrd
FROM work_cxr.ct_cohort_outcomes;

SELECT count(*) AS n,
       sum(ct_effusion_pos) AS ct_pos,
       sum(make30) AS make30,
       sum(aki_48h) AS aki_48h
FROM work_cxr.ct_cohort_outcomes
WHERE esrd_dx = 0 AND rrt_pre24 = 0;
