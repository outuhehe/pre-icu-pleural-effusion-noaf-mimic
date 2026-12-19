# 209_noaf_negative_control.R
# Negative-control outcome: first-day minimum glucose below 70 mg/dL.
# Uses the same primary adjustment set as the main NOAF model.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
e <- read.csv(file.path(OUT_DIR, "cxr_206_noaf_cov_extra.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
n <- read.csv(file.path(OUT_DIR, "cxr_219_noaf_negative_control.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- merge(d, e, by = "stay_id", all.x = TRUE, sort = FALSE)
d <- merge(d, n, by = "stay_id", all.x = TRUE, sort = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]
stopifnot(nrow(d) == 4791L, length(unique(d$stay_id)) == 4791L)
stopifnot(sum(!is.na(d$hypoglycemia_first_day)) == 4685L)
d <- add_noaf_covariates(d)

covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")
res <- list()
res[["crude"]] <- noaf_fit_logit(d, "hypoglycemia_first_day",
                                 "crude", adjusted = FALSE)
res[["adjusted"]] <- noaf_fit_logit(d, "hypoglycemia_first_day",
                                    "adjusted", adjusted = TRUE, covars = covars)
stopifnot(res[["crude"]]$n == 4685L, res[["crude"]]$events == 194L)
stopifnot(res[["adjusted"]]$n == 4681L, res[["adjusted"]]$events == 193L)
out <- do.call(rbind, res)
out$OR_CI <- paste0(formatC(out$OR, format = "f", digits = 3), " (",
                    formatC(out$LCL, format = "f", digits = 3), "-",
                    formatC(out$UCL, format = "f", digits = 3), ")")
out$p_fmt <- formatC(out$p, format = "e", digits = 3)
print(out[, c("model", "outcome", "n", "events", "n0", "e0", "pct0",
              "n1", "e1", "pct1", "OR_CI", "p_fmt")], row.names = FALSE)
write.csv(out, file.path(OUT_DIR, "cxr_209_noaf_negative_control.csv"),
          row.names = FALSE)
cat("Wrote out/cxr_209_noaf_negative_control.csv\n")