# Environment files

This folder records the language dependencies used by the NOAF code package.

| File | Applies to | Version record |
|---|---|---|
| `requirements-analysis.txt` | `code/run_noaf_all.py`, `code/tools/helpers/142_parse_ct_reports_v2.py`, `code/tools/helpers/verify_expected_outputs.py`, `code/tests/test_package.py`, `code/tests/pipeline_selftest.py`, `code/tests/sql_bind_check.py` | Python 3.13.5 on the author machine; Python 3.8 or newer works; `duckdb==1.4.3` plus standard library |
| `../renv.lock` | `code/R/193_noaf_table1.R` through `code/R/216_noaf_timing.R`, `code/R/999_session_info.R`, `code/R/noaf_cov_helpers.R`, `code/tests/r_selftest.R`, and `code/figures/make_noaf_*.R` | R 4.6.1 with 22 CRAN packages locked in `renv.lock`; figure scripts use base R graphics only |
| `../Dockerfile` | optional container setup | R 4.6.1, Python 3 and DuckDB; mount the local data folder at `/data` |

The full pipeline uses DuckDB through the Python package `duckdb==1.4.3`.
No PostgreSQL server or client tools are required. Data versions and the pinned
mimic-code commit are listed in `docs/VERSIONS.md` and `docs/DERIVED_CONCEPTS.md`.