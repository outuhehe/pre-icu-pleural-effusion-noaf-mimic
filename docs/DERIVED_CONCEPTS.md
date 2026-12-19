# Official derived concepts used by the SQL chain

Version: 1.0 (2026-12-19; upstream version reconstructed 2026-12-19)

The MIMIC-IV analysis reads prebuilt derived tables from the
`mimiciv_derived` schema. Those tables are produced by the official MIT-LCP
`mimic-code` MIMIC-IV concepts for MIMIC-IV v3.1. This package does not
rebuild raw MIMIC-IV or `mimiciv_derived`; it expects them to be exported as
Parquet or CSV files under `mimiciv_derived/` before `code/run_noaf_all.py` is
started.

## Reconstructed upstream version

The original analytic environment did not store a git checkout or commit hash
with the package. The version was reconstructed on 2026-12-19 by comparing the
local `mimiciv_derived` tables (63 tables, generated 2026-08-16 03:39-03:41)
with row-level rebuilds from official MIT-LCP/mimic-code PostgreSQL concepts
at historical commits:

| Diagnostic check | Local `mimiciv_derived` behavior | Upstream implication |
| --- | --- | --- |
| Table set | 63 tables; no `arb`, no `code_status` | Before 2026-07-05 (`3572b0c4`) and before the 65-table transpilation |
| `cardiac_marker.troponin_t` | Populated from `labevents.valuenum` (for example, `value` is text `___` while local `troponin_t` is numeric) | At or after `c18e49df` (2024-08-26), which changed `value` to `valuenum` |
| `charlson.age_score` | Age 60 has `age_score = 1` (old `<=` boundary rule); range 546,028 rows | Before `25f6c47c` (2026-08-09) |
| `icustay_detail` | Fractional `admission_age` and fractional `los_hospital` | Before `332f0aa1` (2026-06-30), which changed these to integer year/date differences |
| `first_day_sofa` | Exact row match (symmetric difference 0 rows) with pre-`6ccc81fa` SQL; 2026-07-01 SQL differs in 16,282 rows | Before `6ccc81fa` (2026-07-01) |
| `ventilation` | 144,812 rows; exact row match (symmetric difference 0) with pre-`332f0aa1` SQL (`a817804b`); `332f0aa1` SQL produces 144,921 rows (909-row difference) | Before `332f0aa1` (2026-06-30) |
| `oxygen_delivery` | 794,232 rows; retains pre-`15ae2cfd` non-deterministic tie resolution on 65 same-time `223834`/`227582` pairs (lower value retained) | Before `15ae2cfd` (2026-07-06) |
| `height` | Exact row match with both pre- and post-`a817804b` SQL | The only post-`c18e49df` change before `332f0aa1` was the height join fix; its output is identical on this dataset |

Between `c18e49df1779841f3559b39919ad34ac3bced76a` (2024-08-26) and
`a817804b714960e485d29e5507f06c7fddd76459` (2026-06-24), the only change to
the PostgreSQL concept output on MIMIC-IV v3.1 was the `height` join fix, and
the local `height` table is consistent with both versions. The local schema is
therefore data-identical to any commit in the range `c18e49df` through
`a817804b`; the exact commit within that range cannot be separated from the
data alone.

**Rebuild pin:** use commit
`a817804b714960e485d29e5507f06c7fddd76459` (2026-06-24) of
`MIT-LCP/mimic-code`, which is the latest commit before the 2026-06-30
transpilation rerun and reproduces the local 63-table derived schema on
MIMIC-IV v3.1. This is the version recorded in `docs/VERSIONS.md`. Do not use
`303d26c` or later: those versions change `charlson`, `first_day_sofa`,
`ventilation`, `kdigo_stages` and other concepts, and will not reproduce the
published cohort counts.

## Required `mimiciv_derived` tables

The packaged SQL chain references the following 13 derived tables:

| Derived table | Packaged SQL scripts that reference it |
| --- | --- |
| age | cxr_probe_01_build.sql |
| apsiii | 143_ct_cohort_base.sql |
| charlson | 143_ct_cohort_base.sql, 206_noaf_cov_extra.sql, 215_noaf_cov_prior.sql |
| chemistry | 144_ct_cohort_outcomes.sql |
| creatinine_baseline | 143_ct_cohort_base.sql |
| first_day_bg | 143_ct_cohort_base.sql |
| first_day_lab | 143_ct_cohort_base.sql |
| first_day_sofa | 143_ct_cohort_base.sql |
| kdigo_stages | 152_ct_pre_icu_aki.sql, cxr_probe_01_build.sql |
| rrt | 144_ct_cohort_outcomes.sql |
| sapsii | 143_ct_cohort_base.sql |
| vasoactive_agent | cxr_main_01_build.sql |
| ventilation | cxr_main_01_build.sql |

The eICU-CRD scripts use the standard eICU-CRD v2.0 tables and create their
analytic intermediate tables inside `work_cxr_eicu`; no external eICU derived
schema is required.

## Recommended fresh rebuild check

1. Obtain MIMIC-IV v3.1 access through PhysioNet and restore the raw files
   following the official `MIT-LCP/mimic-code` instructions.
2. Check out `MIT-LCP/mimic-code` at
   `a817804b714960e485d29e5507f06c7fddd76459` and build the
   `mimiciv_derived` concepts with `mimic-iv/concepts_postgres` (or the
   official DuckDB concepts if you prefer DuckDB throughout).
3. Export the required derived tables plus the raw MIMIC-IV, MIMIC-IV-Note
   and eICU-CRD tables as Parquet or CSV in the `data/` layout in
   docs/DATA_SETUP.md. Record `git rev-parse HEAD` from that checkout in
   docs/VERSIONS.md on the machine that produced the analytic results.
4. Run the pipeline and compare the result with expected_output using
   code/tools/helpers/verify_expected_outputs.py. The cohort flow counts and assertions are the
   first place where a concept-version difference will appear.