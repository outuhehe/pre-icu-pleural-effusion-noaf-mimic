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