# Analysis plan and reproduction map

Version: 1.11 (2026-12-21)

This document records the analysis plan implemented in this code package and maps
each primary analysis, sensitivity analysis, table and figure to the script that
produces it and the CSV or PNG that it writes. It is an index of the analyses in
the package, not a separate statistical analysis plan.

## Study design

- Design: retrospective cohort study using MIMIC-IV v3.1 with MIMIC-IV-Note v2.2
  for the CT reports, and eICU-CRD v2.0 for external consistency analysis.
- MIMIC-IV unit of analysis: first ICU admission per adult subject.
- Exposure: pleural effusion on the last chest CT report within 24 hours before
  ICU admission (both ends inclusive; reports with a CT time before ICU intime
  minus 24 hours or after ICU intime are excluded).
- Primary outcome: first charted new-onset atrial fibrillation (NOAF) during the
  ICU stay among patients without prior atrial fibrillation.
- Sensitivity outcome: strict chart-based definition requiring a documented
  sinus rhythm before the first AF record and excluding AF as the first recorded
  ICU rhythm; 7-day outcome window and alternative 7-day NOAF definition.
- External consistency cohort: eICU-CRD ICU stays with diagnosis-coded pleural
  effusion exposure and the same NOAF outcome definition.

## Primary MIMIC-IV analysis

| Step | Script | Main output | Manuscript item |
| --- | --- | --- | --- |
| Build ICU base tables and support flags | code/sql/cxr_probe_01_build.sql, code/sql/cxr_main_01_build.sql | work_cxr.cohort_base, work_cxr.aki_flag, work_cxr.vent_flag, work_cxr.vaso_flag | Methods |
| Extract last pre-ICU CT report and parse flags | code/sql/142_build_pre24.sql, code/tools/helpers/142_parse_ct_reports_v2.py, code/sql/142a_create_report_flags.sql, code/sql/142_ct_all_exposure.sql | work_cxr.ct_all_pre24, out/cxr_142_report_flags_v2.csv, work_cxr.ct_all_effusion | Exposure definition |
| Build cohort and outcomes | code/sql/143_ct_cohort_base.sql, code/sql/144_ct_cohort_outcomes.sql, code/sql/152_ct_pre_icu_aki.sql | work_cxr.ct_cohort_base, work_cxr.ct_cohort_outcomes, work_cxr.ct_pre_icu_aki | Cohort flow |
| Apply NOAF gate and covariates | code/sql/192_ct_noaf_gate.sql, code/sql/206_noaf_cov_extra.sql, code/sql/215_noaf_cov_prior.sql, code/sql/217_noaf_flow_counts.sql | out/cxr_192_ct_noaf_gate.csv, out/cxr_206_noaf_cov_extra.csv, out/cxr_215_noaf_cov_prior.csv, out/cxr_217_noaf_flow_counts.csv | Figure 1 |
| Baseline characteristics | code/R/193_noaf_table1.R, code/R/214_noaf_baseline_pvalues.R | out/cxr_193_noaf_table1.csv, out/cxr_214_noaf_baseline_p.csv | Table 1 |
| Crude and adjusted models | code/R/194_ct_noaf_models.R, code/R/206_noaf_cov_models.R | out/cxr_194_ct_noaf_models.csv, out/cxr_195_ct_noaf_evalue.csv, out/cxr_206_noaf_model_compare.csv, out/cxr_206_noaf_main_model.csv | Tables 2 and 3 |
| Timing summary | code/R/216_noaf_timing.R | out/cxr_216_noaf_timing.csv | Results text |
| Missing-data comparison | code/R/203_noaf_missing_tables.R, code/R/214_noaf_baseline_pvalues.R | out/cxr_203_noaf_included_excluded.csv, out/cxr_214_noaf_baseline_p.csv | Table S3 |
| Infection exclusion and cause-specific Cox model | code/R/220_noaf_extra_sens.R | out/cxr_220_noaf_infection_sens.csv, out/cxr_220_noaf_cox.csv | Table 4; Table S7 |

Final MIMIC-IV analytic cohort: 4,791 patients, 686 NOAF events; complete
covariates 4,787 patients, 685 events. Flow counts are read from
out/cxr_217_noaf_flow_counts.csv; the main flow is 65,366 adult first ICU
admissions screened, 5,187 (7.9%) with a qualifying CT, 114 excluded for ESRD
or pre-ICU RRT, 5,073 eligible, 282 excluded for prior AF, 4,791 without prior
AF, and 4 patients excluded for missing covariates, leaving 4,787 analytic
patients. Under the strict chart-based sensitivity definition, 4,462 patients
and 293 events remained.

## Sensitivity analyses

| Analysis | Script | Main output | Manuscript item |
| --- | --- | --- | --- |
| Strict-positive CT exposure | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| Strict chart-based NOAF definition (preceding sinus rhythm; first ICU rhythm not AF) | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| NOAF within 24 hours | code/R/202_noaf_early24.R | out/cxr_202_noaf_early24.csv | Table 4 |
| NOAF within 48 hours | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| NOAF within 7 days (168 hours) | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| Alternative NOAF definition, 7-day window (previous-admission AF/flutter ICD plus pre-ICU AF/flutter rhythm records; exclude no rhythm record in window) | code/R/221_noaf_altdef_7d.R | out/cxr_221_noaf_altdef_7d.csv | Table 4 |
| NOAF after 24 hours | code/R/201_noaf_after24.R | out/cxr_201_noaf_after24.csv | Table 4 |
| Prior-admission-only comorbidities | code/sql/215_noaf_cov_prior.sql, code/R/206_noaf_cov_models.R | out/cxr_215_noaf_prior_comorb_model.csv | Table 4 |
| Excluding CHF or malignancy recorded during the index admission | code/R/200_noaf_excl_chf.R | out/cxr_200_noaf_excl_comorb.csv | Table 4 |
| Excluding valvular disease, excluding age >=80 years, age restricted cubic spline | code/R/208_noaf_age_valve_sens.R | out/cxr_208_noaf_age_valve_sens.csv, out/cxr_208_noaf_age_nonlinear.csv, out/cxr_208_noaf_age_valve_interaction.csv | Table 4 |
| Excluding pre-ICU AKI | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| AF diagnosis code (current admission) | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| Excluding cardiac ICU | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| AF or atrial flutter composite outcome | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| Including ESRD or pre-ICU RRT | code/R/194_ct_noaf_models.R | out/cxr_194_ct_noaf_models.csv | Table 4 |
| CT effusion size categories and ordinal trend | code/R/199_noaf_ct_size.R | out/cxr_199_noaf_ct_size_models.csv, out/cxr_199_noaf_ct_size_trend.csv | Table 4 |
| Excluding infection as principal admission diagnosis | code/R/220_noaf_extra_sens.R | out/cxr_220_noaf_infection_sens.csv | Table 4 |
| Cause-specific Cox model for time to NOAF | code/R/220_noaf_extra_sens.R | out/cxr_220_noaf_cox.csv | Table S7 |
| Exploratory age and valvular interaction | code/R/208_noaf_age_valve_sens.R | out/cxr_208_noaf_age_valve_interaction.csv | Results text |

## eICU-CRD external consistency analysis

| Step | Script | Main output | Manuscript item |
| --- | --- | --- | --- |
| Build eICU exposure and analytic base | code/sql/140_eicu_pleural_effusion_make30.sql, code/sql/196_eicu_noaf_gate.sql | out/cxr_196_eicu_noaf_gate.csv | Table 6 |
| Covariates and assertions | code/sql/207_eicu_noaf_cov_extra.sql, code/sql/218_eicu_noaf_assert.sql | out/cxr_207_eicu_noaf_cov_extra.csv | Methods, Table 6 |
| Models, E-value and hospital-clustered robust SE | code/R/197_eicu_noaf_models.R | out/cxr_197_eicu_noaf_models.csv, out/cxr_197_eicu_noaf_cluster.csv, out/cxr_198_eicu_noaf_evalue.csv | Table 6 |
| Baseline characteristics | code/R/198_eicu_noaf_table1.R, code/R/214_noaf_baseline_pvalues.R | out/cxr_198_eicu_noaf_table1.csv, out/cxr_214_noaf_baseline_p.csv | Table 5 |
| Hospital size and excluding largest hospital | code/R/210_eicu_hospital_sens.R | out/cxr_210_eicu_hospital_summary.csv, out/cxr_210_eicu_excl_largest_hospital.csv | Table S5; Results text |

Final eICU-CRD analytic cohort: 125,063 patients, 10,708 events; the integrated
hospital-clustered model uses 188 hospitals.

## Figures

| Figure | Input CSV | Generator | Output |
| --- | --- | --- | --- |
| Figure 1 patient flow | out/cxr_217_noaf_flow_counts.csv | code/figures/make_noaf_flow.R | out/cxr_noaf_fig1_flow.png |
| Figure 2 competing-risk cumulative incidence | outputs from code/R/204_noaf_fig3_cif.R | code/R/204_noaf_fig3_cif.R | out/cxr_noaf_fig3_cif.png |
| Figure 3 forest plot | model and sensitivity CSVs | code/figures/make_noaf_forest.R | out/cxr_noaf_forest.png |
| Figure S1 subgroup forest | out/cxr_205_noaf_subgroups.csv | code/figures/make_noaf_subgroup_forest.R | out/cxr_noaf_subgroup_forest.png |

Figure 1, Figure 3 and Figure S1 draw boxes, arrows and confidence intervals
at lwd = 2.8 (about 2.1 pt). Figure 3 labels the eICU-CRD panel as an external
consistency analysis and uses an en dash for 95% CI bounds; Figure S1 uses the
same CI bound separator.

## Analysis order

The master runner implements the following order:

1. MIMIC-IV SQL chain: cxr_probe_01_build, cxr_main_01_build, 142_build_pre24,
   report body export, 142_parse_ct_reports_v2.py, 142a_create_report_flags,
   flag load, 142_ct_all_exposure, 143_ct_cohort_base, 144_ct_cohort_outcomes,
   152_ct_pre_icu_aki, 192_ct_noaf_gate, 206_noaf_cov_extra, 215_noaf_cov_prior,
   217_noaf_flow_counts, with ANALYZE steps after table rebuilds.
2. MIMIC-IV CSV exports with explicit column lists and full-column ORDER BY.
3. eICU-CRD SQL chain: 140, 196, 207, 218, then the two eICU CSV exports.
4. R analysis scripts: 193, 194, 197, 198, 199, 200, 201, 202, 203, 204, 205,
   206, 208, 210, 214, 216, 220, 221, then 999_session_info.
5. R figure scripts: make_noaf_flow.R, make_noaf_forest.R,
   make_noaf_subgroup_forest.R.
6. Automatic comparison of all 30 aggregate expected CSV files in out/ against
   expected_output/ by code/tools/helpers/verify_expected_outputs.py.

## Verification and revision notes

- The verifier requires all 30 aggregate expected files, ignores row order and compares
  numeric values with tolerance 1e-9; any mismatch makes the run exit non-zero.
- The analysis code was corrected during peer-review preparation; the corrected
  values are the values shipped in expected_output/. The version-level change
  record is in CHANGELOG.md.
- The official MIMIC-IV derived concept tables used by the SQL chain and the
  reconstructed upstream commit are documented in docs/DERIVED_CONCEPTS.md.
- The R environment for the full analysis is recorded in renv.lock and
  docs/session_info.txt; the Python master pipeline and verifier use only the
  Python 3 standard library.