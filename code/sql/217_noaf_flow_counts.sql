-- 217_noaf_flow_counts.sql
-- Machine-readable patient flow counts for the MIMIC-IV NOAF cohort.
-- Every number used in Figure 1 is generated here from the database.
-- ASCII only.


DROP TABLE IF EXISTS work_cxr.noaf_flow_counts;
CREATE TABLE work_cxr.noaf_flow_counts AS
WITH cnt AS (
  SELECT
    (SELECT count(*) FROM work_cxr.cohort_base) AS first_icu_adult_n,
    (SELECT count(*) FROM work_cxr.ct_cohort_outcomes) AS ct_cohort_outcomes_n,
    (SELECT count(*) FROM work_cxr.ct_cohort_outcomes
      WHERE esrd_dx <> 0 OR rrt_pre24 <> 0) AS excluded_esrd_rrt_n,
    (SELECT count(*) FROM work_cxr.ct_noaf_gate) AS gate_n,
    (SELECT count(*) FROM work_cxr.ct_noaf_gate WHERE prior_af = 1) AS excluded_prior_af_n,
    (SELECT count(*) FROM work_cxr.ct_noaf_gate WHERE prior_af = 0) AS no_prior_af_n
),
cc AS (
  SELECT g.*,
         (g.age IS NULL OR g.gender IS NULL OR g.race IS NULL
          OR g.apsiii IS NULL OR g.admission_type IS NULL
          OR g.first_careunit IS NULL OR g.scr_baseline IS NULL) AS is_missing
  FROM work_cxr.ct_noaf_gate g
  WHERE g.prior_af = 0
)
SELECT 'first_icu_adult_n' AS key, first_icu_adult_n::bigint AS value FROM cnt
UNION ALL SELECT 'ct_cohort_outcomes_n', ct_cohort_outcomes_n FROM cnt
UNION ALL SELECT 'excluded_esrd_rrt_n', excluded_esrd_rrt_n FROM cnt
UNION ALL SELECT 'gate_n', gate_n FROM cnt
UNION ALL SELECT 'excluded_prior_af_n', excluded_prior_af_n FROM cnt
UNION ALL SELECT 'no_prior_af_n', no_prior_af_n FROM cnt
UNION ALL SELECT 'excluded_missing_cov_n', count(*) FROM cc WHERE is_missing
UNION ALL SELECT 'analytic_n', count(*) FROM cc WHERE NOT is_missing
UNION ALL SELECT 'exposed_n', count(*) FROM cc WHERE ct_effusion_pos = 1
UNION ALL SELECT 'exposed_events', count(*) FROM cc WHERE ct_effusion_pos = 1 AND af_icu = 1
UNION ALL SELECT 'unexposed_n', count(*) FROM cc WHERE ct_effusion_pos = 0
UNION ALL SELECT 'unexposed_events', count(*) FROM cc WHERE ct_effusion_pos = 0 AND af_icu = 1
UNION ALL SELECT 'complete_exposed_n', count(*) FROM cc WHERE NOT is_missing AND ct_effusion_pos = 1
UNION ALL SELECT 'complete_exposed_events', count(*) FROM cc WHERE NOT is_missing AND ct_effusion_pos = 1 AND af_icu = 1
UNION ALL SELECT 'complete_unexposed_n', count(*) FROM cc WHERE NOT is_missing AND ct_effusion_pos = 0
UNION ALL SELECT 'complete_unexposed_events', count(*) FROM cc WHERE NOT is_missing AND ct_effusion_pos = 0 AND af_icu = 1
UNION ALL SELECT 'total_noaf_events', count(*) FROM cc WHERE af_icu = 1
UNION ALL SELECT 'complete_noaf_events', count(*) FROM cc WHERE NOT is_missing AND af_icu = 1;

SELECT key, value FROM work_cxr.noaf_flow_counts;

