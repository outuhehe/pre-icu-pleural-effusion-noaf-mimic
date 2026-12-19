-- 143_ct_cohort_base.sql
-- Build all-adult-ICU pre-ICU CT cohort with covariates.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_cohort_base;
CREATE TABLE work_cxr.ct_cohort_base AS
WITH keys AS (
  SELECT b.subject_id, b.hadm_id, b.stay_id, b.intime, b.outtime, b.los,
         b.first_careunit, b.age, b.gender, b.admittime, b.dischtime,
         b.deathtime, b.dod, b.hospital_expire_flag, b.death_28d, b.death_90d,
         p.note_id AS ct_note_id, p.charttime AS ct_charttime,
         p.exam_name AS ct_exam_name,
         p.ct_effusion_pos, p.ct_uncertain, p.ct_size, p.ct_laterality
  FROM work_cxr.cohort_base b
  JOIN work_cxr.ct_all_effusion p ON p.stay_id = b.stay_id
),
aps AS (
  SELECT stay_id, max(apsiii) AS apsiii
  FROM mimiciv_derived.apsiii
  GROUP BY stay_id
),
saps AS (
  SELECT stay_id, max(sapsii) AS sapsii
  FROM mimiciv_derived.sapsii
  GROUP BY stay_id
),
sofa AS (
  SELECT stay_id, max(sofa) AS sofa
  FROM mimiciv_derived.first_day_sofa
  GROUP BY stay_id
),
lab AS (
  SELECT stay_id,
         max(creatinine_max) AS creatinine_max,
         max(bun_max) AS bun_max,
         max(albumin_min) AS albumin_min
  FROM mimiciv_derived.first_day_lab
  GROUP BY stay_id
),
bg AS (
  SELECT stay_id, max(lactate_max) AS lactate_max
  FROM mimiciv_derived.first_day_bg
  GROUP BY stay_id
),
cirr AS (
  SELECT d.hadm_id,
         max(CASE
               WHEN d.icd_version = 9 AND d.icd_code IN ('5712', '5715', '5716') THEN 1
               WHEN d.icd_version = 10 AND (
                    left(d.icd_code, 4) IN ('K703', 'K743', 'K744', 'K745', 'K746')
                    OR left(d.icd_code, 3) = 'K74') THEN 1
               ELSE 0 END) AS cirrhosis
  FROM mimiciv_hosp.diagnoses_icd d
  WHERE d.hadm_id IN (SELECT DISTINCT hadm_id FROM keys)
  GROUP BY d.hadm_id
),
dx_immuno AS (
  SELECT d.hadm_id,
         max(CASE
             WHEN d.icd_version = 9 AND (
                  left(d.icd_code, 3) IN ('042', 'V42', '279')
                  OR left(d.icd_code, 4) = 'V581') THEN 1
             WHEN d.icd_version = 10 AND (
                  left(d.icd_code, 3) IN ('B20', 'Z94')
                  OR left(d.icd_code, 4) = 'Z511'
                  OR left(d.icd_code, 3) BETWEEN 'D80' AND 'D89') THEN 1
             ELSE 0 END) AS immuno_dx
  FROM mimiciv_hosp.diagnoses_icd d
  WHERE d.hadm_id IN (SELECT DISTINCT hadm_id FROM keys)
  GROUP BY d.hadm_id
),
pdx AS (
  SELECT DISTINCT ON (d.hadm_id)
         d.hadm_id, d.icd_version, d.icd_code,
         CASE WHEN d.icd_version = 9 AND regexp_matches(d.icd_code, '^[0-9]')
              THEN TRY_CAST(left(d.icd_code, 3) AS INTEGER) ELSE NULL END AS code3
  FROM mimiciv_hosp.diagnoses_icd d
  WHERE d.seq_num = 1
    AND d.hadm_id IN (SELECT DISTINCT hadm_id FROM keys)
  ORDER BY d.hadm_id, d.icd_version, d.icd_code
),
dx_group AS (
  SELECT hadm_id,
         CASE
           WHEN (icd_version = 10 AND left(icd_code, 1) IN ('A', 'B'))
             OR (icd_version = 9 AND code3 BETWEEN 1 AND 139) THEN 'infection'
           WHEN (icd_version = 10 AND left(icd_code, 1) = 'C')
             OR (icd_version = 9 AND code3 BETWEEN 140 AND 239) THEN 'neoplasm'
           WHEN (icd_version = 10 AND left(icd_code, 1) = 'I')
             OR (icd_version = 9 AND code3 BETWEEN 390 AND 459) THEN 'cardiovascular'
           WHEN (icd_version = 10 AND left(icd_code, 1) = 'J')
             OR (icd_version = 9 AND code3 BETWEEN 460 AND 519) THEN 'respiratory'
           WHEN (icd_version = 10 AND left(icd_code, 1) = 'K')
             OR (icd_version = 9 AND code3 BETWEEN 520 AND 579) THEN 'digestive'
           WHEN (icd_version = 10 AND left(icd_code, 1) = 'N')
             OR (icd_version = 9 AND code3 BETWEEN 580 AND 629) THEN 'renal_gu'
           WHEN (icd_version = 10 AND left(icd_code, 1) = 'G')
             OR (icd_version = 9 AND code3 BETWEEN 320 AND 389) THEN 'neuro'
           ELSE 'other'
         END AS dx_group
  FROM pdx
)
SELECT k.subject_id, k.hadm_id, k.stay_id, k.intime, k.outtime, k.los,
       k.first_careunit, k.age, k.gender, k.admittime, k.dischtime,
       k.deathtime, k.dod, k.hospital_expire_flag, k.death_28d, k.death_90d,
       k.ct_note_id, k.ct_charttime, k.ct_exam_name,
       k.ct_effusion_pos, k.ct_uncertain, k.ct_size, k.ct_laterality,
       adm.race,
       ch.charlson_comorbidity_index AS charlson,
       s.sofa,
       ap.apsiii,
       sa.sapsii,
       l.creatinine_max AS creatinine,
       l.bun_max AS bun,
       bg.lactate_max AS lactate,
       l.albumin_min AS albumin,
       coalesce(v.inv_vent_24h, 0) AS inv_vent_24h,
       coalesce(va.vaso_24h, 0) AS vaso_24h,
       coalesce(ch.congestive_heart_failure, 0) AS chf,
       coalesce(ch.chronic_pulmonary_disease, 0) AS copd,
       coalesce(cb.ckd, 0) AS ckd,
       cb.scr_baseline,
       cb.mdrd_est AS baseline_egfr,
       coalesce(cr.cirrhosis, 0) AS cirrhosis,
       CASE WHEN coalesce(ch.malignant_cancer, 0) = 1
              OR coalesce(ch.metastatic_solid_tumor, 0) = 1
            THEN 1 ELSE 0 END AS malignancy,
       CASE WHEN coalesce(ch.aids, 0) = 1
              OR coalesce(ch.malignant_cancer, 0) = 1
              OR coalesce(ch.metastatic_solid_tumor, 0) = 1
              OR coalesce(ch.rheumatic_disease, 0) = 1
              OR coalesce(di.immuno_dx, 0) = 1
            THEN 1 ELSE 0 END AS immunosupp,
       coalesce(dxg.dx_group, 'other') AS dx_group
FROM keys k
LEFT JOIN mimiciv_hosp.admissions adm ON adm.hadm_id = k.hadm_id
LEFT JOIN mimiciv_derived.charlson ch ON ch.hadm_id = k.hadm_id
LEFT JOIN aps ap ON ap.stay_id = k.stay_id
LEFT JOIN saps sa ON sa.stay_id = k.stay_id
LEFT JOIN sofa s ON s.stay_id = k.stay_id
LEFT JOIN lab l ON l.stay_id = k.stay_id
LEFT JOIN bg ON bg.stay_id = k.stay_id
LEFT JOIN mimiciv_derived.creatinine_baseline cb ON cb.hadm_id = k.hadm_id
LEFT JOIN cirr cr ON cr.hadm_id = k.hadm_id
LEFT JOIN dx_immuno di ON di.hadm_id = k.hadm_id
LEFT JOIN dx_group dxg ON dxg.hadm_id = k.hadm_id
LEFT JOIN work_cxr.vent_flag v ON v.stay_id = k.stay_id
LEFT JOIN work_cxr.vaso_flag va ON va.stay_id = k.stay_id;

CREATE UNIQUE INDEX ct_cohort_base_stay_idx ON work_cxr.ct_cohort_base (stay_id);

SELECT count(*) AS n, count(DISTINCT stay_id) AS d_stay,
       sum(ct_effusion_pos) AS ct_pos
FROM work_cxr.ct_cohort_base;

SELECT count(*) AS n,
       count(sofa) AS sofa_n,
       count(apsiii) AS apsiii_n,
       count(charlson) AS charlson_n,
       count(scr_baseline) AS baseline_n,
       count(creatinine) AS creat_n,
       count(dx_group) AS dx_n
FROM work_cxr.ct_cohort_base;
