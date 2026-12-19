-- Base adult first-ICU-stay cohort and 48 h AKI flag for the NOAF CT analysis
-- Schema: work_cxr
-- Source tables: mimiciv_icu.icustays, mimiciv_hosp.patients/admissions,
--                mimiciv_derived.age, mimiciv_derived.kdigo_stages

CREATE SCHEMA IF NOT EXISTS work_cxr;
DROP TABLE IF EXISTS work_cxr.aki_flag;
DROP TABLE IF EXISTS work_cxr.cohort_base;

-- 1. Adult first ICU stay cohort
CREATE TABLE work_cxr.cohort_base AS
WITH first_icu AS (
  SELECT i.*,
         row_number() OVER (PARTITION BY i.subject_id ORDER BY i.intime, i.stay_id) AS rn
  FROM mimiciv_icu.icustays i
)
SELECT f.subject_id,
       f.hadm_id,
       f.stay_id,
       f.intime,
       f.outtime,
       f.los,
       f.first_careunit,
       a.age::int AS age,
       p.gender,
       adm.admittime,
       adm.dischtime,
       adm.deathtime,
       adm.hospital_expire_flag,
       p.dod,
       CASE WHEN p.dod IS NOT NULL AND (p.dod - f.intime::date) <= 28 THEN 1 ELSE 0 END AS death_28d,
       CASE WHEN p.dod IS NOT NULL AND (p.dod - f.intime::date) <= 90 THEN 1 ELSE 0 END AS death_90d
FROM first_icu f
JOIN mimiciv_hosp.patients p ON p.subject_id = f.subject_id
JOIN mimiciv_derived.age a ON a.subject_id = f.subject_id AND a.hadm_id = f.hadm_id
JOIN mimiciv_hosp.admissions adm ON adm.hadm_id = f.hadm_id
WHERE f.rn = 1
  AND a.age >= 18;

CREATE INDEX cxr_cohort_stay_idx ON work_cxr.cohort_base (stay_id);
CREATE INDEX cxr_cohort_subj_idx ON work_cxr.cohort_base (subject_id);

-- 2. AKI within first 48h (KDIGO stage >= 1) per stay
CREATE TABLE work_cxr.aki_flag AS
SELECT kg.stay_id,
       max(kg.aki_stage) AS max_aki_stage_48h
FROM mimiciv_derived.kdigo_stages kg
JOIN work_cxr.cohort_base c ON c.stay_id = kg.stay_id
WHERE kg.charttime >= c.intime - interval '6 hours'
  AND kg.charttime <= c.intime + interval '48 hours'
GROUP BY kg.stay_id;

CREATE INDEX cxr_aki_stay_idx ON work_cxr.aki_flag (stay_id);