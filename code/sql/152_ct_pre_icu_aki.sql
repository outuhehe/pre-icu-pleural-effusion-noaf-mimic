-- 152_ct_pre_icu_aki.sql
-- Pre-ICU AKI in the CT cohort: KDIGO stage >=1 in the 7 days before ICU intime.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.ct_pre_icu_aki;
CREATE TABLE work_cxr.ct_pre_icu_aki AS
SELECT o.stay_id,
       max(CASE WHEN k.aki_stage >= 1 THEN k.aki_stage ELSE 0 END) AS pre_icu_aki_stage,
       max(CASE WHEN k.aki_stage >= 1 THEN 1 ELSE 0 END) AS pre_icu_aki
FROM work_cxr.ct_cohort_outcomes o
LEFT JOIN mimiciv_derived.kdigo_stages k
  ON k.stay_id = o.stay_id
 AND k.charttime >= o.intime - interval '7 days'
 AND k.charttime < o.intime
GROUP BY o.stay_id;
CREATE UNIQUE INDEX ct_pre_icu_aki_stay_idx ON work_cxr.ct_pre_icu_aki (stay_id);

DROP TABLE IF EXISTS work_cxr.ct_sens_preaki;
CREATE TABLE work_cxr.ct_sens_preaki AS
SELECT o.*,
       coalesce(a.pre_icu_aki, 0) AS pre_icu_aki,
       coalesce(a.pre_icu_aki_stage, 0) AS pre_icu_aki_stage
FROM work_cxr.ct_cohort_outcomes o
LEFT JOIN work_cxr.ct_pre_icu_aki a ON a.stay_id = o.stay_id;
CREATE UNIQUE INDEX ct_sens_preaki_stay_idx ON work_cxr.ct_sens_preaki (stay_id);

SELECT count(*) AS n, count(DISTINCT stay_id) AS d_stay,
       sum(pre_icu_aki) AS pre_aki,
       count(*) FILTER (WHERE pre_icu_aki_stage >= 2) AS pre_aki_ge2
FROM work_cxr.ct_pre_icu_aki;

SELECT count(*) AS formal_n,
       sum(pre_icu_aki) AS formal_pre_aki,
       sum(CASE WHEN pre_icu_aki = 1 AND ct_effusion_pos = 1 THEN 1 ELSE 0 END) AS pre_aki_ct_pos,
       sum(CASE WHEN pre_icu_aki = 1 AND ct_effusion_pos = 0 THEN 1 ELSE 0 END) AS pre_aki_ct_neg,
       sum(CASE WHEN pre_icu_aki = 1 AND make30 = 1 THEN 1 ELSE 0 END) AS pre_aki_make30
FROM work_cxr.ct_sens_preaki
WHERE esrd_dx = 0 AND rrt_pre24 = 0;

CREATE TABLE IF NOT EXISTS work_cxr.ledger (table_name text, n_rows integer, events integer, note text, file_path text);
DELETE FROM work_cxr.ledger WHERE table_name = 'work_cxr.ct_sens_preaki';
INSERT INTO work_cxr.ledger
SELECT 'work_cxr.ct_sens_preaki',
       count(*)::int,
       sum(pre_icu_aki)::int,
       'CT cohort with pre-ICU AKI flag (KDIGO >=1 in 7d before intime)',
       'out/cxr_152_ct_sens_preaki.csv'
FROM work_cxr.ct_sens_preaki;