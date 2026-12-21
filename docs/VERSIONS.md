# Software and data versions

- DuckDB 1.4.3 Python package (in-process; no database server)
- MIMIC-IV v3.1
- MIMIC-IV-Note v2.2 (radiology reports used for the CT exposure)
- eICU-CRD v2.0
- R 4.6.1 (2026-06-24 ucrt), x86_64-w64-mingw32/x64
- R packages: ggplot2 4.0.3, gridExtra 2.3.1, cmprsk 2.2.12, survival 3.8.6, splines 4.6.1
- R environment lockfile: renv.lock (R 4.6.1, 22 CRAN packages; splines is part of base R)
- MIMIC-IV derived concepts: official MIT-LCP/mimic-code PostgreSQL concepts on MIMIC-IV v3.1, reconstructed as commit a817804b714960e485d29e5507f06c7fddd76459 (2026-06-24; data-identical across c18e49df through a817804b on this dataset; see docs/DERIVED_CONCEPTS.md)
- Python 3.13.5 on the author machine; the master pipeline uses Python 3 and duckdb==1.4.3; the verifier, parser and tests otherwise use the standard library
- Cross-platform entry point: code/run_noaf_all.py (Windows, macOS, Linux). Root launchers: run_noaf_all.cmd, run_noaf_all.sh, run_noaf_all.ps1
- Preflight mode: code/run_noaf_all.py --preflight checks tools, DuckDB, local data files and the optional derived-concept fingerprint without modifying data; the same checks run automatically before a full run
- Infection-exclusion sensitivity analysis (principal admission diagnosis ICD-9-CM 001-139 or ICD-10-CM A00-B99), strict chart-based NOAF definition sensitivity (documented sinus rhythm before first AF; first ICU rhythm not AF), 7-day (168 h) NOAF outcome-window sensitivity, alternative 7-day NOAF definition sensitivity and cause-specific Cox model for time to NOAF: code/R/194_ct_noaf_models.R, code/R/220_noaf_extra_sens.R and code/R/221_noaf_altdef_7d.R
- CT characteristics (timing, laterality, size) and total ICU source denominator (65,366 adults; 5,187 with a qualifying CT, 7.9%) summarized in code/sql/217_noaf_flow_counts.sql and code/figures/make_noaf_flow.R
- eICU-CRD hospital description and sensitivity excluding the largest hospital (code/R/210_eicu_hospital_sens.R)
- Figures 1-3 and Figure S1: 2126 px wide at 300 dpi, with text sized for >= 8 pt at 180 mm width; Figure 1, Figure 3 and Figure S1 use base R graphics in code/figures/ with lwd = 2.8 for boxes, arrows and confidence intervals, and Figure 2 uses ggplot2, gridExtra and cmprsk in code/R/204_noaf_fig3_cif.R; Figure 3 labels the eICU-CRD panel as an external consistency analysis

The R session record is in docs/session_info.txt. On another computer, the runner auto-detects Rscript and Python from PATH and common install folders and reads local Parquet/CSV files through in-process DuckDB; R package version differences can change last digits beyond the 1e-9 tolerance check, but all 30 aggregate expected CSV files must pass code/tools/helpers/verify_expected_outputs.py. Row-level intermediate CSVs are generated locally under out/ and are not redistributed.
