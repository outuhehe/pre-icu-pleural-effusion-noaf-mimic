# Pre-ICU CT-Reported Pleural Effusion and New-Onset Atrial Fibrillation in Critically Ill Adults

Extraction and analysis code for the article "Pre-ICU CT-Reported Pleural Effusion and New-Onset Atrial Fibrillation in Critically Ill Adults: A Retrospective Cohort Study". The study compared critically ill adults with and without pleural effusion on a chest CT report in the 24 hours before ICU admission. The primary outcome was new-onset atrial fibrillation during the ICU stay in MIMIC-IV; eICU-CRD supports a diagnosis-level external consistency analysis. No raw patient records or clinical text are included. The manual override table contains only MIMIC stay_id keys and parser decisions. A holder of PhysioNet credentials can rebuild every reported number and CSV from local Parquet or CSV files of the two databases, read through in-process DuckDB. No database server, port or password is required.

The results are reported in the article and its Additional files. The analyses used MIMIC-IV 3.1 (with MIMIC-IV-Note 2.2) and eICU-CRD 2.0, available to credentialed researchers through PhysioNet. Derived concept tables come from MIT-LCP/mimic-code pinned to commit `a817804b714960e485d29e5507f06c7fddd76459` as recorded in docs/DERIVED_CONCEPTS.md and docs/VERSIONS.md. MIMIC-CXR metadata and CheXpert labels are not used.

Target journal: BMC Cardiovascular Disorders

Package version: 1.11 (2026-12-21)

## Five-second reproducibility check

- Data and environment: MIMIC-IV v3.1, MIMIC-IV-Note v2.2,
  eICU-CRD v2.0; Python 3.8+ with
  `duckdb==1.4.3`; R 4.6.1 (renv.lock); official MIT-LCP/mimic-code pinned
  to commit `a817804b714960e485d29e5507f06c7fddd76459` (2026-06-24; see
  docs/DERIVED_CONCEPTS.md and docs/VERSIONS.md).
- Input: a local data folder of Parquet or CSV files (`mimiciv_hosp`,
  `mimiciv_icu`, `mimiciv_note`, `mimiciv_derived`, `eicu_crd`); see
  docs/DATA_SETUP.md. DuckDB opens these files as views in
  memory and writes all intermediate tables inside its own in-memory database.
- Expected outputs: 30 aggregate CSV files in expected_output/; a successful
  run ends with `VERIFY RESULT: PASS` and copies the verified files to
  results/, while row-level intermediate CSVs stay locally under out/.
- Cohort anchors: MIMIC-IV 4,791 primary-cohort patients (686 NOAF events;
  4,787 and 685 events in complete-covariate models) under the primary
  chart-based NOAF definition; strict chart-based sensitivity definition 4,462
  patients and 293 events; eICU-CRD 125,063 patients, 10,708 events and 188
  hospitals.
- Fast check (read-only): `python3 code/run_noaf_all.py --preflight` prints
  `PREFLIGHT RESULT: PASS` when the package, DuckDB and input files pass; full
  runs execute this check automatically.
- Package self-check (no database, no patient data): `python3 -m unittest discover -s code/tests -v`
  checks the manifest, ASCII-only files, expected-output count, verifier helpers
  and CLI.
- Synthetic self-test (no database, no patient data): `python3 code/tests/pipeline_selftest.py`
  builds temporary synthetic reports and CSVs, tests the CT report parser,
  verifier, flow-count contracts, DuckDB data-folder loader and the R helper
  self-test, prints PASS/FAIL lines and exits non-zero on failure.
  `Rscript code/tests/r_selftest.R` runs the R helper self-test directly, including
  an end-to-end synthetic run of code/R/194_ct_noaf_models.R.
  `python3 code/tests/sql_bind_check.py` checks runner-to-file bindings and SQL
  schema prefixes offline; add `--live --data-dir <dir>` to bind both SQL
  chains against zero-row views built from the real file schemas in DuckDB.
- Mapping: ANALYSIS_PLAN.md and `Where the numbers come from` section below.

## Contents

| Folder or file | What it holds |
|---|---|
| root | four platform launchers, `run_noaf_config.ini.example`, `Dockerfile`, `README.md`, `ANALYSIS_PLAN.md`, `renv.lock`, `LICENSE`, `CITATION.cff`, `CHANGELOG.md`, `.gitignore`, `.github/workflows/ci.yml` |
| `code/` | extraction and analysis scripts: master pipeline (`run_noaf_all.py`), SQL, R analysis, figure scripts, helper modules and tests | 16 DuckDB SQL scripts called by the pipeline: MIMIC-IV cohort and exposure chain, eICU-CRD external consistency analysis chain, flow counts, total source denominator and assertions |
| `code/R/` | analysis scripts using MIMIC_PROJ/out paths with stopifnot checks, plus `noaf_cov_helpers.R` and `999_session_info.R` |
| `code/figures/` | cross-platform base R scripts for Figure 1, Figure 3 and Figure S1 |
| `code/tools/helpers/` | clause-level CT report parser and expected-output verifier |
| `code/tests/` | `test_package.py`, `pipeline_selftest.py`, `r_selftest.R` and `sql_bind_check.py`; offline checks need no database or patient data, and `--live --data-dir` binds against local data files in DuckDB |
| `environment/` | `requirements-analysis.txt` and `README.md` mapping Python and R environments to scripts |
| `docs/` | version records, derived-concept record, data-setup guide, real sessionInfo and manual report overrides |
| `expected_output/` | 30 final-run aggregate CSV outputs matching the manuscript |

## Scripts

`code/run_noaf_all.py` holds the master pipeline and the other analyses follow the manuscript numbering in `code/sql/` and `code/R/`.

| Script | What it does |
|---|---|
| `code/run_noaf_all.py`, `run_noaf_all.cmd`, `run_noaf_all.ps1`, `run_noaf_all.sh` | Cross-platform one-command pipeline with selectable stages (`--stage all/mimic/eicu/r/figures/verify`): preflight, DuckDB views over local files, SQL chain, deterministic exports, parser, assertions, R analyses, figures, expected-output verification and results/ collection |
| `.github/workflows/ci.yml` | Optional GitHub Actions workflow running the offline Python and R self-tests on Ubuntu |
| `run_noaf_config.ini.example` | Optional local data-folder and executable path template; copy to `run_noaf_config.ini` locally |
| `Dockerfile` | Optional container with R 4.6.1, Python 3 and DuckDB; mount the local data folder at `/data` |
| `code/sql/cxr_probe_01_build.sql`, `code/sql/cxr_main_01_build.sql`, `code/sql/142_build_pre24.sql` | Base adult first-ICU-stay cohort and 48 h AKI flag, ventilation and vasoactive flags, last pre-ICU CT report body per stay |
| `code/sql/142a_create_report_flags.sql`, `code/sql/142_ct_all_exposure.sql` | Load parser output and build the pre-ICU CT effusion exposure table |
| `code/sql/143_ct_cohort_base.sql`, `code/sql/144_ct_cohort_outcomes.sql`, `code/sql/152_ct_pre_icu_aki.sql` | CT cohort base, ICU outcomes and pre-ICU AKI sensitivity flag |
| `code/sql/192_ct_noaf_gate.sql`, `code/sql/206_noaf_cov_extra.sql`, `code/sql/215_noaf_cov_prior.sql`, `code/sql/217_noaf_flow_counts.sql` | NOAF analytic gate, extra and prior-admission covariates, flow counts including the 65,366-adult source denominator, and SQL assertions |
| `code/sql/140_eicu_pleural_effusion_make30.sql`, `code/sql/196_eicu_noaf_gate.sql`, `code/sql/207_eicu_noaf_cov_extra.sql`, `code/sql/218_eicu_noaf_assert.sql` | eICU-CRD diagnosis-level external consistency analysis chain and assertions |
| `code/tools/helpers/142_parse_ct_reports_v2.py` | Clause-level CT report parser with stable-wording handling and manual override fallback |
| `code/tools/helpers/verify_expected_outputs.py` | Numeric comparison of generated `out/` CSVs with `expected_output/` (tolerance 1e-9, row order ignored) |
| `code/R/noaf_cov_helpers.R` | Shared covariate derivations, logistic wrapper, E-value helper, SMD functions, cluster-robust SE helper and step-curve helper used across MIMIC-IV and eICU-CRD scripts |
| `code/R/193_noaf_table1.R`, `code/R/214_noaf_baseline_pvalues.R` | Table 1 (MIMIC-IV baseline) and Table 5 (eICU-CRD baseline) characteristics and P values |
| `code/R/194_ct_noaf_models.R`, `code/R/206_noaf_cov_models.R` | Primary MIMIC-IV crude and adjusted models, stepwise (Table 2) and full (Table 3) models, prior-admission model and E-values |
| `code/R/197_eicu_noaf_models.R`, `code/R/198_eicu_noaf_table1.R` | eICU-CRD models with hospital-clustered SE, E-values and baseline table |
| `code/R/199_noaf_ct_size.R`, `code/R/200_noaf_excl_chf.R`, `code/R/201_noaf_after24.R`, `code/R/202_noaf_early24.R`, `code/R/208_noaf_age_valve_sens.R` | Sensitivity analyses: CT size, CHF or malignancy exclusion, timing windows, age and valvular disease |
| `code/R/210_eicu_hospital_sens.R` | eICU-CRD hospital-level description and sensitivity excluding the largest hospital |
| `code/R/220_noaf_extra_sens.R` | Infection-exclusion sensitivity (Table 4) and cause-specific Cox model for time to NOAF (Additional file 3: Table S7) |
| `code/R/221_noaf_altdef_7d.R` | Alternative 7-day NOAF definition sensitivity analysis (Table 4) |
| `code/R/203_noaf_missing_tables.R`, `code/R/204_noaf_fig3_cif.R`, `code/R/205_noaf_subgroups.R`, `code/R/216_noaf_timing.R`, `code/R/999_session_info.R` | Included-versus-excluded table, competing-risk cumulative incidence, subgroups, timing summary and sessionInfo |
| `code/figures/make_noaf_flow.R`, `code/figures/make_noaf_forest.R`, `code/figures/make_noaf_subgroup_forest.R` | Figure 1 flow diagram, Figure 3 forest plot and Figure S1 subgroup forest plot |
| `code/tests/test_package.py`, `code/tests/pipeline_selftest.py`, `code/tests/r_selftest.R`, `code/tests/sql_bind_check.py` | Package unit tests, synthetic Python and R self-tests, offline SQL runner binding checks and optional live DuckDB schema binding checks |

## Software requirements

Required on the reviewer's computer:

- Python 3.8 or newer plus `duckdb==1.4.3`
  (`python -m pip install -r environment/requirements-analysis.txt`).
  `environment/requirements-analysis.txt` records the exact pin.
- R with the analysis packages ggplot2, gridExtra, cmprsk, survival and splines.
  `renv.lock` records the R 4.6.1 package versions used on the author machine;
  `environment/README.md` maps environment files to scripts. The scripts in
  code/figures use base R graphics only; code/R/204_noaf_fig3_cif.R
  uses ggplot2, gridExtra and cmprsk.
- A local data folder containing the MIMIC-IV, MIMIC-IV-Note,
  mimiciv_derived and eICU-CRD tables as Parquet or CSV files (see
  docs/DATA_SETUP.md). No PostgreSQL server or client tools are required.

Data preparation steps are in docs/DATA_SETUP.md. Version records are in
docs/VERSIONS.md and docs/session_info.txt; derived-concept details are in
docs/DERIVED_CONCEPTS.md. Offline checks (no database or patient data
required): `python3 -m unittest discover -s code/tests -v`,
`python3 code/tests/pipeline_selftest.py`, `Rscript code/tests/r_selftest.R` and
`python3 code/tests/sql_bind_check.py`.

## One-command reproduction on a new computer

Prerequisites: Python 3 with `duckdb==1.4.3`, R with the listed packages, and
the local data folder described in docs/DATA_SETUP.md. Put the folder at
`./data` inside the package (the default, no arguments needed), or point to it
with one of:

1. `--data-dir /path/to/data` on the command line;
2. environment variable `NOAF_DATA_DIR`;
3. `[data] dir = /path/to/data` in `run_noaf_config.ini` (copy
   `run_noaf_config.ini.example`).

Then extract the ZIP into a writable folder and run one launcher from that
folder. No arguments are needed when the data are in `./data`.

Windows (Command Prompt or double-click):

    run_noaf_all.cmd

Windows (PowerShell):

    .\run_noaf_all.ps1

macOS or Linux (bash or zsh):

    bash run_noaf_all.sh
    ./run_noaf_all.sh

Any operating system (direct Python call):

    python3 code/run_noaf_all.py

The launcher discovers Python and Rscript from PATH and common install
locations, prints the DuckDB version and data directory at startup, and reads
the local Parquet/CSV files through in-process DuckDB. If Rscript is installed
in an unusual place, set it once in run_noaf_config.ini (or pass `--rscript`,
or set the `RSCRIPT` environment variable). If `python` is not the command on
your system, use `python3 code/run_noaf_all.py` or edit the launcher.

### Data folder and options

The data folder may use the schema names `mimiciv_hosp`, `mimiciv_icu`,
`mimiciv_note`, `mimiciv_derived` and `eicu_crd`, or the
aliases `hosp`, `icu`, `note`, `derived` and `eicu`/`eicu-crd`. Files may be `.parquet`, `.csv.gz` or `.csv`. The runner
checks every required table before starting and prints the expected layout for
any missing table.

Use `--dry-run` to print planned actions without touching outputs;
`--skip-preflight` skips the automatic check; use `--skip-verify` only for
debugging. Use `--stage mimic|eicu|r|figures|verify` to rerun one stage;
`--stage verify` checks existing out/ and copies the verified CSVs to
results/. An existing verified results/run_summary.json or PASS
logs/run_summary.json blocks a second all or verify run unless `--overwrite`
is passed. Run `python3 code/run_noaf_all.py --help` for all options.

All logs are written to logs/ under the package folder; generated CSVs and
figures are written to out/, and the 30 verified aggregate CSVs are copied to
results/ after verification.

### Automatic verification

At the end the pipeline calls code/tools/helpers/verify_expected_outputs.py. It compares every
expected CSV in expected_output/ with the generated file in out/ using numeric
tolerance 1e-9; row order is ignored and every file must be present. The run
exits with code 0 only when all 30 aggregate files pass and prints
VERIFY RESULT: PASS. A missing file, a changed row count, a changed identifier
or a numeric difference above 1e-9 makes the run exit non-zero.

Each DuckDB export uses `SELECT * ... ORDER BY ALL` so SQL export row order is
deterministic across machines. Each pipeline stage prints its elapsed time,
appends tag,seconds rows to logs/timings.csv and records START, DONE and
FINISHED lines in logs/run.log for reporting the reproduction cost on another
computer. After verification the runner copies the 30 aggregate CSVs to
results/ and writes logs/run_summary.json plus a copy at
results/run_summary.json with status, stage, elapsed time, engine version, data
directory, per-step timings and the byte size and SHA256 of each CSV in
results/.

## SQL order and DuckDB behavior

MIMIC-IV:
cxr_probe_01_build.sql -> cxr_main_01_build.sql -> 142_build_pre24.sql ->
export ct_all_pre24 report bodies -> code/tools/helpers/142_parse_ct_reports_v2.py ->
142a_create_report_flags.sql -> load ct_report_flags -> 142_ct_all_exposure.sql ->
143_ct_cohort_base.sql -> 144_ct_cohort_outcomes.sql -> 152_ct_pre_icu_aki.sql ->
192_ct_noaf_gate.sql -> 206_noaf_cov_extra.sql -> 215_noaf_cov_prior.sql ->
217_noaf_flow_counts.sql. Exports:
cxr_192_ct_noaf_gate.csv, cxr_192_ct_noaf_gate_incl_esrd.csv,
cxr_206_noaf_cov_extra.csv, cxr_215_noaf_cov_prior.csv, cxr_217_noaf_flow_counts.csv
and cxr_152_ct_sens_preaki.csv.

eICU-CRD:
140_eicu_pleural_effusion_make30.sql -> 196_eicu_noaf_gate.sql ->
207_eicu_noaf_cov_extra.sql -> 218_eicu_noaf_assert.sql. Exports are
cxr_196_eicu_noaf_gate.csv and cxr_207_eicu_noaf_cov_extra.csv.

The SQL scripts use DuckDB syntax and run in one in-memory connection per
stage. Work schemas `work_cxr` and `work_cxr_eicu` are created by the scripts
inside DuckDB; no external database or ANALYZE step is needed. The SQL
conversion preserves the exact half-away-from-zero hour rounding used in the
original PostgreSQL analysis by computing microsecond differences and rounding
in decimal arithmetic before export.

## Assertions

- 192_ct_noaf_gate.sql builds the MIMIC-IV analytic gate; the runner asserts
  that flutter hits after trimming are non-zero.
- 217_noaf_flow_counts.sql builds work_cxr.noaf_flow_counts; the runner
  asserts the MIMIC-IV flow counts, arm and event totals, and relational
  conservation (arms sum to analytic N, events sum to total). Values are in
  expected_output/cxr_217_noaf_flow_counts.csv.
- 218_eicu_noaf_assert.sql builds work_cxr_eicu.noaf_assert with observed,
  expected and passed flags; the runner fails the run if any flag is false.
- R scripts contain stopifnot assertions for key cohort counts, events and
  model rows.

## R order

Run R scripts in this order: 193, 194, 197, 198, 199, 200, 201, 202, 203, 204,
205, 206, 208, 210, 214, 216, 220, 221, then 999_session_info. Scripts that need shared
covariate derivations or E-values source noaf_cov_helpers.R. Then run
code/figures/make_noaf_flow.R,
code/figures/make_noaf_forest.R and code/figures/make_noaf_subgroup_forest.R. Note that
206 reads cxr_215_noaf_cov_prior.csv and writes
cxr_215_noaf_prior_comorb_model.csv; 216 writes the timing summary; 197 writes
the hospital-clustered robust SE result to cxr_197_eicu_noaf_cluster.csv.

## Where the numbers come from

- 192: MIMIC-IV NOAF analytic cohort (cxr_192_ct_noaf_gate.csv).
- 193 + 214: Table 1 (MIMIC-IV baseline characteristics and P values).
- 206 + 194: Table 2 (stepwise models), Table 3 (full adjusted model), and E-value.
- 194, 199, 200, 201, 202, 208, 206 (prior model), 220 (infection exclusion) and
  221 (alternative definition): Table 4 sensitivity analyses, including the 7-day
  (168 h) NOAF window and the alternative 7-day NOAF definition; 199 also gives
  the CT size trend; 208 gives age non-linearity and valvular interaction; 220
  gives the cause-specific Cox model in Additional file 3 Table S7.
- 203 + 214: Table S3 (included vs excluded).
- 197: Table 6 (eICU-CRD models, E-value) and hospital-cluster sensitivity.
- 198 + 214: Table 5 (eICU-CRD baseline characteristics and P values).
- 205: Figure S1 subgroup forest input and Additional file 3 Table S4.
- 210: Additional file 3 Table S5 eICU-CRD hospital size description and sensitivity excluding the largest hospital.
- 216: timing summary (median, quartiles, counts within 24 h and 48 h).
- 217 + code/figures/make_noaf_flow.R: Figure 1 patient flow including the 65,366-adult source denominator and 5,187 qualifying CT reports (7.9%).
- 220: Table 4 infection-exclusion row and Additional file 3 Table S7 cause-specific Cox result.
- 204: Figure 2 competing-risk cumulative incidence.
- code/figures/make_noaf_forest.R: Figure 3 forest plot including the
  prior-admission-only comorbidity, alternative NOAF definition, AF-or-flutter, retained-ESRD and 7-day rows.
- code/figures/make_noaf_subgroup_forest.R: Additional file 3 Figure S1.

## Notes

- All scripts are plain ASCII with English comments.
- Comorbidity definitions and the prior-admission-only sensitivity analysis are described in the manuscript Methods and Table S1; comorbidity distributions are shown in Table 1 (MIMIC-IV) and Table 5 (eICU-CRD).
- E-values use OR + sqrt(OR * (OR - 1)) on the odds ratio scale; the lower
  confidence limit is set to 1 when the interval crosses 1.
- The 197 cluster model uses Liang-Zeger cluster-robust standard errors by
  hospitalid.

## Licence

The code in this package is released under the MIT License (see LICENSE). That
license covers code only and does not extend to MIMIC-IV, eICU-CRD or any table
derived from them, which remain governed by PhysioNet credentialing and the
data-use agreement. Citation metadata is in CITATION.cff. Please cite the
accompanying manuscript and the MIMIC-IV and eICU-CRD data resources.