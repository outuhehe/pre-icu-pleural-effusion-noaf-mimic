# 221_noaf_altdef_7d.R
# Alternative NOAF definition sensitivity analysis (7-day ICU window).
# Prior AF/flutter is excluded using previous-admission ICD codes plus AF/flutter
# rhythm records before ICU intime in the same ICU stay. Current-admission ICD
# codes are not used. The primary analysis is unchanged.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))

d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
e <- read.csv(file.path(OUT_DIR, "cxr_206_noaf_cov_extra.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- merge(d, e, by = "stay_id", all.x = TRUE, sort = FALSE)
stopifnot(nrow(d) == 5073L)

d <- d[d$prior_af_alt == 0 & d$rhythm_any_7d == 1, , drop = FALSE]
stopifnot(nrow(d) == 4675L, sum(d$af_alt_7d) == 582L)

d <- add_noaf_covariates(d)
covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")
res <- noaf_fit_logit(d, "af_alt_7d", "alt_noaf_def_7d",
                      expvar = "ct_effusion_pos", adjusted = TRUE,
                      covars = covars)
stopifnot(res$n == 4672L, res$events == 581L,
          res$n0 == 3468L, res$e0 == 321L,
          res$n1 == 1204L, res$e1 == 260L)

print(res[, c("model", "outcome", "n", "events", "n0", "e0", "pct0",
              "n1", "e1", "pct1", "OR", "LCL", "UCL", "p")], row.names = FALSE)
write.csv(res, file.path(OUT_DIR, "cxr_221_noaf_altdef_7d.csv"),
          row.names = FALSE)
cat("Wrote out/cxr_221_noaf_altdef_7d.csv\n")