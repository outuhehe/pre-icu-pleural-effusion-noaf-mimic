-- 206_noaf_cov_extra.sql
-- Add baseline cardiovascular/metabolic comorbidities to the NOAF cohort.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_noaf_cov_extra;
CREATE TABLE work_cxr.ct_noaf_cov_extra AS
WITH base AS (
  SELECT stay_id, hadm_id
  FROM work_cxr.ct_noaf_gate
),
ch AS (
  SELECT hadm_id,
         max(CASE WHEN coalesce(diabetes_with_cc, 0) = 1
                    OR coalesce(diabetes_without_cc, 0) = 1
                  THEN 1 ELSE 0 END) AS diabetes,
         max(CASE WHEN coalesce(myocardial_infarct, 0) = 1
                  THEN 1 ELSE 0 END) AS charlson_mi
  FROM mimiciv_derived.charlson
  WHERE hadm_id IN (SELECT DISTINCT hadm_id FROM base)
  GROUP BY hadm_id
),
dx AS (
  SELECT b.stay_id,
         max(CASE
               WHEN (d.icd_version = 9 AND left(d.icd_code, 3) IN ('401','402','403','404','405'))
                 OR (d.icd_version = 10 AND left(d.icd_code, 3) IN ('I10','I11','I12','I13','I15'))
               THEN 1 ELSE 0 END) AS hypertension,
         max(CASE
               WHEN (d.icd_version = 9 AND left(d.icd_code, 3) BETWEEN '410' AND '414')
                 OR (d.icd_version = 10 AND left(d.icd_code, 3) BETWEEN 'I20' AND 'I25')
               THEN 1 ELSE 0 END) AS cad_mi,
         max(CASE
               WHEN (d.icd_version = 9 AND (
                        left(d.icd_code, 3) IN ('394','395','396','397')
                        OR left(d.icd_code, 4) IN ('4240','4241','4242','4243')
                        OR d.icd_code IN ('V422','V433')))
                 OR (d.icd_version = 10 AND (
                        left(d.icd_code, 3) IN ('I05','I06','I07','I08','I09','I34','I35','I36','I37','I38')
                        OR left(d.icd_code, 4) IN ('Z952','Z953','Z954')))
               THEN 1 ELSE 0 END) AS valvular
  FROM base b
  JOIN mimiciv_hosp.diagnoses_icd d ON d.hadm_id = b.hadm_id
  GROUP BY b.stay_id
)
SELECT b.stay_id,
       coalesce(ch.diabetes, 0) AS diabetes,
       coalesce(dx.hypertension, 0) AS hypertension,
       coalesce(dx.cad_mi, ch.charlson_mi, 0) AS cad_mi,
       coalesce(dx.valvular, 0) AS valvular
FROM base b
LEFT JOIN ch ON ch.hadm_id = b.hadm_id
LEFT JOIN dx ON dx.stay_id = b.stay_id;

CREATE UNIQUE INDEX ct_noaf_cov_extra_stay_idx ON work_cxr.ct_noaf_cov_extra (stay_id);

SELECT count(*) AS n, count(DISTINCT stay_id) AS d_stay
FROM work_cxr.ct_noaf_cov_extra;

SELECT count(*) AS n,
       sum(e.diabetes) AS diabetes,
       sum(e.hypertension) AS hypertension,
       sum(e.cad_mi) AS cad_mi,
       sum(e.valvular) AS valvular
FROM work_cxr.ct_noaf_cov_extra e
JOIN work_cxr.ct_noaf_gate g ON g.stay_id = e.stay_id
WHERE g.prior_af = 0;
