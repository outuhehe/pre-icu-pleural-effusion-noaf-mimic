## v1.11 - 2026-12-21

- Synchronized the self-check figure fixes into the packaged scripts: `code/figures/make_noaf_flow.R`, `code/figures/make_noaf_forest.R` and `code/figures/make_noaf_subgroup_forest.R` now draw boxes, arrows and confidence intervals at lwd = 2.8 (about 2.1 pt); Figure 3 labels the eICU-CRD panel "External consistency analysis" and the age row "Excluding age 80 years or older"; Figure 3 and Figure S1 join 95% CI bounds with an en dash.
- Aligned documentation and code comments with the term external consistency analysis and added script 221 to the README R execution order.
- No analysis logic, cohort definition, estimate or expected aggregate CSV changed from v1.10.

## v1.10 - 2026-12-21

- Synchronized `code/figures/make_noaf_forest.R` with the Figure 3 row label "Alternative 7-day NOAF definition".
- Fixed Figure 2 so the number-at-risk table columns align with the 0, 2, 7 and 14 day axis ticks by sharing gtable column widths between the two panels; no new R package dependency was added.
- Regenerated submission Figure 2 and Figure 3; all analysis numbers and expected outputs are unchanged.

## v1.9 - 2026-12-20

- Restored the primary MIMIC-IV NOAF outcome to the broad chart-based
  definition: first charted AF during the ICU stay after exclusion of prior AF
  (4,791 patients; 686 events; complete covariates 4,787 patients and 685
  events; adjusted OR 1.92, 95% CI 1.59-2.31, P < 0.001).
- Kept the strict chart-based definition (documented sinus rhythm before the
  first AF record; first ICU rhythm not AF) as a sensitivity analysis
  (4,462 patients; 293 events; adjusted OR 1.51, 95% CI 1.16-1.97, P = 0.002),
  together with the 7-day outcome-window analysis (4,787 patients; 663 events;
  adjusted OR 1.95, 95% CI 1.61-2.35) and the alternative 7-day NOAF definition
  (4,672 patients; 581 events; adjusted OR 1.90, 95% CI 1.56-2.32).
- Updated `code/sql/192_ct_noaf_gate.sql`, `code/R/194_ct_noaf_models.R`,
  analysis scripts, flow counts, figures and all 30 expected aggregate CSV
  outputs.
- Updated the English and Chinese manuscripts, Tables 1-4 and footnotes,
  Additional file 3 Tables S1-S7, Cover letter, RECORD checklist and figure
  legends to the v1.9 primary definition and numbers.

## v1.8 - 2026-12-20

- Added the alternative 7-day (168 h) NOAF definition sensitivity analysis in
  `code/R/221_noaf_altdef_7d.R` and `expected_output/cxr_221_noaf_altdef_7d.csv`.
  Prior AF/flutter is excluded using previous-admission ICD codes plus
  AF/flutter rhythm records before ICU intime in the same ICU stay; current
  admission ICD diagnoses are not used. Patients without any rhythm record in
  the 7-day window are excluded (n = 4,672; 581 events; adjusted OR 1.90,
  95% CI 1.56-2.32; P < 0.001). The primary strict analysis is unchanged.
- Extended `code/sql/192_ct_noaf_gate.sql` with `pre_icu_af_rhythm`,
  `prior_af_alt`, `rhythm_any_7d` and `af_alt_7d` fields.
- Updated Table 4, Methods, Results, table footnotes, Figure 3 and Additional
  file 3 Table S1 in the English and Chinese manuscripts.
- Updated expected_output to 30 aggregate CSV files, synchronized tests and
  documentation, and rebuilt the code package as v1.8.

## v1.7 - 2026-12-20

- Added a 7-day (168 h) NOAF outcome-window sensitivity analysis to
  `code/R/194_ct_noaf_models.R` (n = 4,462; 271 events; adjusted OR 1.55,
  95% CI 1.18-2.04; P = 0.002).
- Added the 7-day row to Table 1 and Table 4 in the English and Chinese
  manuscripts and to the Figure 3 forest plot; updated the Methods, Results,
  table footnotes and Additional file 3 Table S1.
- Updated expected_output, results and the submission Figure 3, and rebuilt
  the code package as v1.7.

## v1.6 - 2026-12-20

- Switched the primary MIMIC-IV NOAF definition to the strict chart-based
  definition: excluded AF as the first recorded ICU rhythm and required a
  documented sinus rhythm before the first AF record.
- Updated 192 SQL gates, all dependent R scripts, flow counts, Figure 1,
  subgroup and sensitivity outputs, and all 29 expected CSV files.
- Updated the English manuscript, Chinese manuscript, Additional file 3, cover
  letter, figures and internal analysis documentation to the strict primary
  cohort (4,465 patients; 293 events; complete-covariate n = 4,462).

# Changelog

## v1.5 - 2026-12-20

- Removed the negative-control scripts and expected output
  (`code/sql/219_noaf_negative_control.sql`,
  `code/R/209_noaf_negative_control.R`,
  `expected_output/cxr_209_noaf_negative_control.csv`) that were no longer part
  of the manuscript.
- Added `code/R/220_noaf_extra_sens.R` for the infection-exclusion sensitivity
  analysis and the cause-specific Cox model for time to NOAF.
- Added the 65,366 adult first ICU source denominator and 5,187 qualifying CT
  reports (7.9%) to `code/sql/217_noaf_flow_counts.sql` and Figure 1.
- Updated expected_output to 29 aggregate CSV files and synchronized README,
  ANALYSIS_PLAN, CITATION.cff and the version record.

## v1.4 - 2026-12-19

- Updated the figure scripts to write publication-size PNGs at 2126 px wide
  and 300 dpi: Figure 1 flow diagram, Figure 2 competing-risk cumulative
  incidence, Figure 3 forest plot and Figure S1 subgroup forest plot.
- Reflowed Figure 1, Figure 3 and Figure S1 with larger labels so that all
  text is at least 8 pt at 180 mm print width; Figure 2 uses >= 10 pt text.
- Adjusted the Additional file 3 placement aspect ratio for Figure S1 and
  synced the submission figures without changing any figure data.

## v1.3 - 2026-12-19

- Added a negative-control outcome (first-day minimum glucose below 70 mg/dL)
  through `code/sql/219_noaf_negative_control.sql` and
  `code/R/209_noaf_negative_control.R`.
- Added eICU-CRD hospital-level description and a sensitivity model excluding
  the largest hospital through `code/R/210_eicu_hospital_sens.R`.
- Updated expected_output to 28 aggregate CSV files and updated offline tests,
  README, ANALYSIS_PLAN and VERSIONS.

## v1.2 - 2026-12-19

- Reorganized the repository in the klierto style: a single `code/` folder
  with `sql/`, `R/`, `figures/`, `tools/helpers/` and `tests/`, alongside
  root `README.md`, `LICENSE`, `.gitignore`, `environment/`, `docs/` and
  `expected_output/`.
- Kept the root launchers (`run_noaf_all.cmd`, `run_noaf_all.ps1`,
  `run_noaf_all.sh`) and added project-root detection so a reviewer can still
  extract the package and run it with no arguments.
- Updated all internal path references in the runner, R scripts, tests and
  documentation for the new layout.
## v1.1 - 2026-12-19

- Removed the residual MIMIC-CXR analysis chain from the NOAF CT package:
  `cxr_probe_01_build.sql` and `cxr_main_01_build.sql` now build only the
  tables used by the CT analysis (`cohort_base`, `aki_flag`, `vent_flag`,
  `vaso_flag`). MIMIC-CXR metadata, CheXpert labels and `mimiciv_derived.sepsis3`
  are no longer required; `docs/DATA_SETUP.md` now lists 27 input tables (20
  MIMIC-IV/MIMIC-IV-Note/mimiciv_derived plus 7 eICU-CRD).
- Replaced the PostgreSQL server dependency with file input plus in-process
  DuckDB, following the klierto/ppi-famotidine-delirium pattern. The package
  reads local Parquet, CSV.gz or CSV files from `--data-dir` (default `./data`,
  environment variable `NOAF_DATA_DIR`, or `[data] dir` in the local INI), with
  common PhysioNet and schema-folder aliases accepted.
- Added `sql_duckdb/` as the source for the 16 packaged DuckDB SQL scripts.
  The conversions preserve the original cohort logic and the exact
  half-away-from-zero hour rounding by computing microsecond differences and
  rounding in decimal arithmetic. PostgreSQL procedural `DO` assertion blocks
  were replaced by DuckDB check tables and runner assertions.
- `run_noaf_all.py` now builds in-memory DuckDB views over the input files,
  executes each SQL statement, exports CSVs deterministically with
  `ORDER BY ALL`, runs the CT report parser, loads parser flags into DuckDB,
  runs the assertions, then runs the R analysis and figure stages and final
  expected-output verification. No `psql`, host, port or password handling is
  required.
- Updated `environment/requirements-analysis.txt` to pin `duckdb==1.4.3`;
  updated `environment/README.md`, `run_noaf_config.ini.example`, `Dockerfile`,
  `.github/workflows/ci.yml`, `docs/DATA_SETUP.md`, `docs/DERIVED_CONCEPTS.md`
  and `README_package.md` for the file-plus-DuckDB workflow.
- Verified on local test data exported to Parquet: the DuckDB intermediate
  exports match the PostgreSQL intermediate exports row for row and value for
  value, and the full pipeline passes `VERIFY RESULT: PASS` (25/25 aggregate
  outputs; 21 exact bytes, 4 within 1e-9 numeric tolerance due to R version
  last digits/row order).

## v1.0 - 2026-12-19

- Cross-platform Python master pipeline (`run_noaf_all.py`) replacing the
  Windows-only PowerShell pipeline as the primary entry point.
- Windows launchers (`run_noaf_all.cmd`, `run_noaf_all.ps1`) and a POSIX shell
  launcher (`run_noaf_all.sh`) all call the same Python pipeline.
- Automatic discovery of `psql` and `Rscript` from PATH and common installation
  locations on Windows, macOS, and Linux.
- Automatic PostgreSQL port detection (5431, 5432, 5433) and password handling
  through `PGPASSWORD`, the local INI config, `.pgpass`/trust, or an interactive
  prompt. Passwords are never printed or written to logs.
- Deterministic CSV exports: every table export now has an explicit `ORDER BY`
  over all columns.
- Cross-platform R base-graphics figure scripts (`figures/make_noaf_*.R`)
  replacing Windows-only `System.Drawing` scripts. No extra R packages are
  required for the figures.
- Added `run_noaf_config.ini.example`, `environment/requirements-analysis.txt`,
  `LICENSE`, and this changelog.
- Final automatic verification of all 25 aggregate expected output files remains enabled
  by default (`py/verify_expected_outputs.py`); row-level intermediate CSVs are
  generated locally and are not included in the package.
- Added `ANALYSIS_PLAN.md` mapping each primary analysis, sensitivity analysis,
  eICU-CRD validation, table and figure to its script and output file.
- Added `renv.lock` recording the R 4.6.1 environment and 22 CRAN packages.
- Added `docs/DERIVED_CONCEPTS.md` listing the 14 official `mimiciv_derived`
  tables referenced by the SQL chain with the reconstructed upstream commit
  evidence.
- Reconstructed the upstream `mimic-code` version by row-level comparison:
  the local derived schema is data-identical to commits from
  `c18e49df1779841f3559b39919ad34ac3bced76a` through
  `a817804b714960e485d29e5507f06c7fddd76459`; pinned to
  `a817804b714960e485d29e5507f06c7fddd76459` for rebuild and recorded the
  evidence in `docs/DERIVED_CONCEPTS.md` and `docs/VERSIONS.md`.
- Added a five-second reproducibility block at the top of README and a
  `--preflight` mode that checks tools, database connection, required schemas
  and tables and the derived-concept fingerprint without modifying data; the
  same preflight runs automatically before a full pipeline run. README facts
  were consolidated to avoid repeating version, count and assertion details.
- Removed unused legacy SQL scripts, the duplicate manual-override copy in
  expected_output, and redundant model CSV outputs (leaving 30 expected files
  at that step).
- Added a standard-library package test suite (`tests/test_package.py`), an
  optional Dockerfile with external database connection, and
  `docs/DATA_SETUP.md` describing PhysioNet source links and schema setup.
- Removed row-level intermediate CSVs from expected_output to keep only
  aggregate manuscript outputs (25 files) and added a test rejecting row
  identifiers in expected outputs.
- Mirrored the klierto/ppi-famotidine-delirium reproducibility layout:
  added `.gitignore`, pinned environment note under `environment/`,
  `tests/pipeline_selftest.py` (synthetic reports and CSVs, PASS/FAIL output,
  flow-count conservation), `tests/sql_bind_check.py` (offline runner and SQL
  schema binding checks), and renamed the script mapping section to
  `Where the numbers come from`.
- Completed the klierto-style package structure: README study abstract,
  `Contents`, `Scripts`, `Where the numbers come from` and `Licence` sections;
  `environment/README.md` mapping environment files to scripts;
  shared `noaf_evalue` and `noaf_evalue_ci` helpers in `R/noaf_cov_helpers.R`
  used by the MIMIC-IV and eICU-CRD model scripts; and
  `tests/r_selftest.R` with synthetic covariate, E-value symmetry and logistic
  direction-recovery checks. Model output hashes are unchanged.
- Added per-stage elapsed-time logging to `logs/timings.csv`, a run summary in
  `logs/run.log`, row-order invariance and R syntax checks in
  `tests/r_selftest.R`, and a Python syntax compile test in
  `tests/test_package.py`.
- Extracted the complete-case logistic helper `noaf_fit_logit` into
  `R/noaf_cov_helpers.R`, used it in `R/194_ct_noaf_models.R`, and covered it
  in `tests/r_selftest.R` while keeping model output hashes unchanged.
- Added klierto-style remaining reproducibility pieces: `--stage` selection
  (all/mimic/eicu/r/figures/verify), verified `results/` directory separate from
  private `out/`, structured `logs/run_summary.json` (also copied to
  `results/run_summary.json`) with timings and per-file SHA256, an overwrite
  gate for an existing PASS summary, and a synthetic end-to-end run of
  `R/194_ct_noaf_models.R` inside `tests/r_selftest.R`.
- Consolidated shared SMD, cluster-robust SE and step-curve helpers in
  `R/noaf_cov_helpers.R` and reused them across R scripts; all affected output
  CSV hashes are unchanged.
- Extended `tests/sql_bind_check.py` with `--live` to execute both SQL chains
  in rolled-back transactions against local PostgreSQL (data-dependent
  assertion blocks omitted from the empty-parser-input MIMIC bind copy), and
  added `.github/workflows/ci.yml` for offline Ubuntu self-tests.
- New-computer reproduction hardening: when `localhost` resolves to an
  unusable IPv6 endpoint, `run_noaf_all.py` now falls back to `127.0.0.1`
  before failing, with the selected host and port printed at startup.

## Earlier internal build

- v1.0 study pipeline: MIMIC-IV and eICU-CRD SQL chain, R analysis scripts,
  flow and forest figures, expected outputs, and documentation.