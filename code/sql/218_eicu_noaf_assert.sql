-- 218_eicu_noaf_assert.sql
-- Row-count assertions for the eICU NOAF validation cohort.
-- DuckDB has no procedural DO block; this script writes a check table and
-- run_noaf_all.py fails the run if any passed flag is false.
-- ASCII only.

DROP TABLE IF EXISTS work_cxr_eicu.noaf_assert;
CREATE TABLE work_cxr_eicu.noaf_assert AS
WITH actual AS (
  SELECT
    (SELECT count(*) FROM work_cxr_eicu.eicu_pe_base) AS pe_base_n,
    (SELECT count(*) FROM work_cxr_eicu.noaf_gate) AS gate_n,
    (SELECT coalesce(sum(noaf::int), 0) FROM work_cxr_eicu.noaf_gate) AS noaf_events,
    (SELECT count(*) FROM work_cxr_eicu.noaf_gate WHERE exp_group = 1) AS exposed_n,
    (SELECT coalesce(sum(noaf::int), 0) FROM work_cxr_eicu.noaf_gate WHERE exp_group = 1) AS exposed_events,
    (SELECT count(*) FROM work_cxr_eicu.noaf_gate WHERE exp_group = 0) AS unexposed_n,
    (SELECT coalesce(sum(noaf::int), 0) FROM work_cxr_eicu.noaf_gate WHERE exp_group = 0) AS unexposed_events,
    (SELECT count(*) FROM work_cxr_eicu.noaf_cov_extra) AS cov_extra_n
),
checks AS (
  SELECT 'eicu_pe_base_n' AS check_name, pe_base_n AS observed, 157883 AS expected FROM actual
  UNION ALL SELECT 'eicu_noaf_gate_n', gate_n, 154903 FROM actual
  UNION ALL SELECT 'eicu_noaf_events', noaf_events, 12631 FROM actual
  UNION ALL SELECT 'eicu_exposed_n', exposed_n, 2226 FROM actual
  UNION ALL SELECT 'eicu_exposed_events', exposed_events, 447 FROM actual
  UNION ALL SELECT 'eicu_unexposed_n', unexposed_n, 152677 FROM actual
  UNION ALL SELECT 'eicu_exposure_arms_sum', exposed_n + unexposed_n, gate_n FROM actual
  UNION ALL SELECT 'eicu_event_arms_sum', exposed_events + unexposed_events, noaf_events FROM actual
  UNION ALL SELECT 'eicu_cov_extra_n', cov_extra_n, 154903 FROM actual
)
SELECT check_name, observed, expected, (observed = expected) AS passed
FROM checks;

SELECT check_name, observed, expected, passed
FROM work_cxr_eicu.noaf_assert
ORDER BY check_name;