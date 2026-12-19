# Data setup for a new computer

This package contains code and expected outputs only. It does not redistribute
MIMIC-IV, MIMIC-IV-Note or eICU-CRD. Obtain access through PhysioNet, prepare
local Parquet or CSV files, and run `code/run_noaf_all.py --preflight`. DuckDB runs
in process inside the Python runner; no database server, port or password is
needed.

## Required source versions and links

- MIMIC-IV v3.1: https://physionet.org/content/mimiciv/3.1/
- MIMIC-IV-Note v2.2: https://physionet.org/content/mimic-iv-note/2.2/
- eICU-CRD v2.0: https://physionet.org/content/eicu-crd/2.0/
- Official derived concepts (MIT-LCP/mimic-code pinned commit):
  https://github.com/MIT-LCP/mimic-code/tree/a817804b714960e485d29e5507f06c7fddd76459

## Required file layout

The runner looks under `--data-dir` (default: `./data` inside the package;
environment variable `NOAF_DATA_DIR`; or `[data] dir` in
`run_noaf_config.ini`). It accepts `.parquet`, `.csv.gz` or `.csv` files.
Parquet is recommended for the large tables (`chartevents`, `radiology`,
`chemistry`, `eicu lab`, `diagnosis`, `treatment`) because DuckDB can push
filters into Parquet scans.

    data/
      mimiciv_hosp/
        patients.parquet
        admissions.parquet
        diagnoses_icd.parquet
      mimiciv_icu/
        icustays.parquet
        chartevents.parquet
      mimiciv_note/
        radiology.parquet
        radiology_detail.parquet
      mimiciv_derived/
        age.parquet
        apsiii.parquet
        charlson.parquet
        chemistry.parquet
        creatinine_baseline.parquet
        first_day_bg.parquet
        first_day_lab.parquet
        first_day_sofa.parquet
        kdigo_stages.parquet
        rrt.parquet
        sapsii.parquet
        vasoactive_agent.parquet
        ventilation.parquet
      eicu_crd/
        patient.parquet
        diagnosis.parquet
        lab.parquet
        treatment.parquet
        pasthistory.parquet
        apachepatientresult.parquet
        apachepredvar.parquet

The folder names may be replaced by common aliases: `hosp`, `icu`, `note`,
`derived`, and `eicu` (or `eicu-crd`) for `eicu_crd`.

Column names and types must match the PhysioNet releases and the pinned
`mimic-code` commit. The 13 required `mimiciv_derived` tables are listed in
`docs/DERIVED_CONCEPTS.md`. If `mimiciv_derived/icustay_detail` is supplied,
the runner additionally checks that `admission_age` is fractional rather than
an integer type.

## Steps on a reviewer machine

1. Accept the PhysioNet credentialed data-use agreements and download the
   three datasets listed above.
2. Build the official `mimiciv_derived` concepts from the pinned `mimic-code`
   commit using the official scripts for MIMIC-IV v3.1. Export the 13 required
   concept tables plus the MIMIC-IV, MIMIC-IV-Note and eICU-CRD tables into
   the layout above (Parquet or CSV). Any source database or CSV pipeline is
   acceptable as long as the table names and columns match.
3. Install Python dependencies (Python 3.8 or newer):

       python -m pip install -r environment/requirements-analysis.txt

4. Run the read-only check and fix any reported missing file:

       python code/run_noaf_all.py --preflight --data-dir /path/to/data

5. When preflight prints `PREFLIGHT RESULT: PASS`, run one launcher with no
   arguments if the data folder is the package's `./data` folder. Otherwise
   copy `run_noaf_config.ini.example` to `run_noaf_config.ini` and set
   `[data] dir`, or set `NOAF_DATA_DIR`, or pass `--data-dir`:

       run_noaf_all.cmd
       .\run_noaf_all.ps1
       bash run_noaf_all.sh
       python3 code/run_noaf_all.py

The optional container mounts the data folder at `/data` and still does not
include or download patient data. See README.md for stage selection and logs.