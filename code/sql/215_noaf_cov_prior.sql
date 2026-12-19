-- 215_noaf_cov_prior.sql
-- Prior-admission-only comorbidity flags for the MIMIC NOAF cohort.
-- Sensitivity definition: only hospital admissions with admittime strictly before
-- the index admission are used to ascertain comorbidities.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_noaf_cov_prior;
CREATE TABLE work_cxr.ct_noaf_cov_prior AS
WITH idx AS (
  SELECT g.stay_id, g.subject_id, g.hadm_id
  FROM work_cxr.ct_noaf_gate g
  WHERE g.prior_af = 0
),
prior_adm AS (
  SELECT i.stay_id, ap.hadm_id
  FROM idx i
  JOIN mimiciv_hosp.admissions a ON a.hadm_id = i.hadm_id
  JOIN mimiciv_hosp.admissions ap
    ON ap.subject_id = a.subject_id
   AND ap.admittime < a.admittime
),
any_prior AS (
  SELECT stay_id, count(DISTINCT hadm_id) AS n_prior_hadm
  FROM prior_adm
  GROUP BY stay_id
),
pch AS (
  SELECT pa.stay_id,
         max(CASE WHEN coalesce(c.congestive_heart_failure,0) = 1 THEN 1 ELSE 0 END) AS chf,
         max(CASE WHEN coalesce(c.chronic_pulmonary_disease,0) = 1 THEN 1 ELSE 0 END) AS copd,
         max(CASE WHEN coalesce(c.diabetes_with_cc,0) = 1 OR coalesce(c.diabetes_without_cc,0) = 1 THEN 1 ELSE 0 END) AS diabetes,
         max(CASE WHEN coalesce(c.malignant_cancer,0) = 1 OR coalesce(c.metastatic_solid_tumor,0) = 1 THEN 1 ELSE 0 END) AS malignancy,
         max(CASE WHEN coalesce(c.aids,0) = 1 THEN 1 ELSE 0 END) AS aids,
         max(CASE WHEN coalesce(c.rheumatic_disease,0) = 1 THEN 1 ELSE 0 END) AS rheumatic,
         max(CASE WHEN coalesce(c.renal_disease,0) = 1 THEN 1 ELSE 0 END) AS ckd
  FROM prior_adm pa
  JOIN mimiciv_derived.charlson c ON c.hadm_id = pa.hadm_id
  GROUP BY pa.stay_id
),
pdx AS (
  SELECT pa.stay_id,
         max(CASE
               WHEN (d.icd_version = 9 AND left(d.icd_code,3) IN ('401','402','403','404','405'))
                 OR (d.icd_version = 10 AND left(d.icd_code,3) IN ('I10','I11','I12','I13','I15'))
               THEN 1 ELSE 0 END) AS hypertension,
         max(CASE
               WHEN (d.icd_version = 9 AND left(d.icd_code,3) BETWEEN '410' AND '414')
                 OR (d.icd_version = 10 AND left(d.icd_code,3) BETWEEN 'I20' AND 'I25')
               THEN 1 ELSE 0 END) AS cad_mi,
         max(CASE
               WHEN (d.icd_version = 9 AND (
                        left(d.icd_code,3) IN ('394','395','396','397')
                        OR left(d.icd_code,4) IN ('4240','4241','4242','4243')
                        OR d.icd_code IN ('V422','V433')))
                 OR (d.icd_version = 10 AND (
                        left(d.icd_code,3) IN ('I05','I06','I07','I08','I09','I34','I35','I36','I37','I38')
                        OR left(d.icd_code,4) IN ('Z952','Z953','Z954')))
               THEN 1 ELSE 0 END) AS valvular,
         max(CASE
               WHEN d.icd_version = 9 AND d.icd_code IN ('5712','5715','5716') THEN 1
               WHEN d.icd_version = 10 AND (
                    left(d.icd_code,4) IN ('K703','K743','K744','K745','K746')
                    OR left(d.icd_code,3) = 'K74') THEN 1
               ELSE 0 END) AS cirrhosis,
         max(CASE
               WHEN d.icd_version = 9 AND (
                    left(d.icd_code,3) IN ('042','V42','279')
                    OR left(d.icd_code,4) = 'V581') THEN 1
               WHEN d.icd_version = 10 AND (
                    left(d.icd_code,3) IN ('B20','Z94')
                    OR left(d.icd_code,4) = 'Z511'
                    OR left(d.icd_code,3) BETWEEN 'D80' AND 'D89') THEN 1
               ELSE 0 END) AS immuno_dx
  FROM prior_adm pa
  JOIN mimiciv_hosp.diagnoses_icd d ON d.hadm_id = pa.hadm_id
  GROUP BY pa.stay_id
)
SELECT i.stay_id,
       i.hadm_id,
       coalesce(ap.n_prior_hadm, 0) AS n_prior_hadm,
       CASE WHEN ap.n_prior_hadm IS NULL THEN 1 ELSE 0 END AS no_prior_hadm,
       coalesce(pc.chf, 0) AS chf,
       coalesce(pc.copd, 0) AS copd,
       coalesce(pc.ckd, 0) AS ckd,
       coalesce(pc.diabetes, 0) AS diabetes,
       coalesce(pd.hypertension, 0) AS hypertension,
       coalesce(pd.cad_mi, 0) AS cad_mi,
       coalesce(pd.valvular, 0) AS valvular,
       coalesce(pd.cirrhosis, 0) AS cirrhosis,
       coalesce(pc.malignancy, 0) AS malignancy,
       CASE WHEN coalesce(pc.aids,0) = 1
              OR coalesce(pc.malignancy,0) = 1
              OR coalesce(pc.rheumatic,0) = 1
              OR coalesce(pd.immuno_dx,0) = 1
            THEN 1 ELSE 0 END AS immunosupp
FROM idx i
LEFT JOIN any_prior ap ON ap.stay_id = i.stay_id
LEFT JOIN pch pc ON pc.stay_id = i.stay_id
LEFT JOIN pdx pd ON pd.stay_id = i.stay_id;

CREATE UNIQUE INDEX ct_noaf_cov_prior_stay_idx ON work_cxr.ct_noaf_cov_prior (stay_id);

SELECT count(*) AS n,
       sum(no_prior_hadm) AS no_prior_hadm,
       count(*) FILTER (WHERE n_prior_hadm > 0) AS has_prior_hadm,
       round(avg(n_prior_hadm)::numeric, 2) AS mean_prior_hadm,
       sum(chf) AS chf, sum(copd) AS copd, sum(ckd) AS ckd,
       sum(diabetes) AS diabetes, sum(hypertension) AS hypertension,
       sum(cad_mi) AS cad_mi, sum(valvular) AS valvular,
       sum(cirrhosis) AS cirrhosis, sum(malignancy) AS malignancy,
       sum(immunosupp) AS immunosupp
FROM work_cxr.ct_noaf_cov_prior;
