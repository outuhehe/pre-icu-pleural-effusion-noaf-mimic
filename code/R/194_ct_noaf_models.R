# 194_ct_noaf_models.R
# Crude and adjusted logistic models for ICU-acquired NOAF in the formal CT cohort.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d_all <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate_incl_esrd.csv"),
                  stringsAsFactors = FALSE, check.names = FALSE)
e <- read.csv(file.path(OUT_DIR, "cxr_206_noaf_cov_extra.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- merge(d, e, by = "stay_id", all.x = TRUE, sort = FALSE)
d_all <- merge(d_all, e, by = "stay_id", all.x = TRUE, sort = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]
d_all <- d_all[d_all$prior_af == 0, , drop = FALSE]
stopifnot(nrow(d) == 4791L, sum(d$af_icu) == 686L)
cat("No prior AF cohort:", nrow(d), "\n")

d$noaf_48h <- as.integer(d$af_icu == 1 & d$af_hours_from_intime <= 48)
d$noaf_7d <- as.integer(d$af_icu == 1 & d$af_hours_from_intime <= 168)
d$cardiac_unit <- as.integer(grepl("CVICU|Coronary|Cardiac", d$first_careunit))
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- add_noaf_covariates(d)
d_all <- add_noaf_covariates(d_all)

covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")

fit_one <- function(dd, outcome, label, expvar = "ct_effusion_pos", adjusted = TRUE) {
  noaf_fit_logit(dd, outcome, label, expvar = expvar, adjusted = adjusted, covars = covars)
}

res <- list()
res[["crude"]] <- fit_one(d, "af_icu", "crude", adjusted = FALSE)
res[["adjusted"]] <- fit_one(d, "af_icu", "adjusted", adjusted = TRUE)
stopifnot(res[["adjusted"]]$n == 4787L, res[["adjusted"]]$events == 685L)
res[["strict_positive"]] <- fit_one(d[d$ct_uncertain == 0, , drop = FALSE],
                                    "af_icu", "strict_positive", adjusted = TRUE)
res[["excl_pre_icu_aki"]] <- fit_one(d[d$pre_icu_aki == 0, , drop = FALSE],
                                     "af_icu", "excl_pre_icu_aki", adjusted = TRUE)
res[["los_ge24"]] <- fit_one(d[d$los_ge24 == 1, , drop = FALSE],
                             "af_icu", "los_ge24", adjusted = TRUE)
res[["noaf_48h"]] <- fit_one(d, "noaf_48h", "noaf_48h", adjusted = TRUE)
res[["noaf_7d"]] <- fit_one(d, "noaf_7d", "noaf_7d", adjusted = TRUE)
res[["af_or_flutter"]] <- fit_one(d, "af_flutter_icu", "af_or_flutter", adjusted = TRUE)
res[["af_icd_current"]] <- fit_one(d, "af_icd_current", "af_icd_current", adjusted = TRUE)
res[["excl_cardiac_unit"]] <- fit_one(d[d$cardiac_unit == 0, , drop = FALSE],
                                      "af_icu", "excl_cardiac_unit", adjusted = TRUE)
res[["excl_boundary_ct"]] <- fit_one(d[d$ct_hrs_before_icu > -24 & d$ct_hrs_before_icu < 0, , drop = FALSE],
                                     "af_icu", "excl_boundary_ct", adjusted = TRUE)
res[["incl_esrd"]] <- fit_one(d_all, "af_icu", "incl_esrd", adjusted = TRUE)
d_strict <- d[d$first_rhythm_af == 0, , drop = FALSE]
stopifnot(nrow(d_strict) == 4465L, sum(d_strict$af_strict) == 293L)
res[["strict_chart_definition"]] <- fit_one(d_strict, "af_strict",
                                            "strict_chart_definition", adjusted = TRUE)
stopifnot(res[["strict_chart_definition"]]$n == 4462L,
          res[["strict_chart_definition"]]$events == 293L)

out <- do.call(rbind, res)
out$OR_CI <- paste0(formatC(out$OR, format = "f", digits = 3), " (",
                    formatC(out$LCL, format = "f", digits = 3), "-",
                    formatC(out$UCL, format = "f", digits = 3), ")")
out$p_fmt <- formatC(out$p, format = "e", digits = 3)
print(out[, c("model", "outcome", "n", "events", "n0", "e0", "pct0",
              "n1", "e1", "pct1", "OR_CI", "p_fmt")], row.names = FALSE)
write.csv(out, file.path(OUT_DIR, "cxr_194_ct_noaf_models.csv"),
          row.names = FALSE)
cat("Wrote out/cxr_194_ct_noaf_models.csv\n")

# E-values for adjusted model and sensitivity models with OR > 1.
e <- out[out$model != "crude", , drop = FALSE]
stopifnot(nrow(e) == 12L, all(e$n > 0L))
e$e_point <- ifelse(e$OR > 1 & !is.na(e$OR), noaf_evalue(e$OR), NA_real_)
e$e_lcl <- ifelse(e$LCL > 1 & !is.na(e$LCL), noaf_evalue(e$LCL), 1)
e$e_point <- round(e$e_point, 3)
e$e_lcl <- round(e$e_lcl, 3)
write.csv(e[, c("model", "outcome", "OR", "LCL", "UCL", "e_point", "e_lcl")],
          file.path(OUT_DIR, "cxr_195_ct_noaf_evalue.csv"),
          row.names = FALSE)
print(e[, c("model", "OR", "LCL", "UCL", "e_point", "e_lcl")], row.names = FALSE)
cat("Wrote out/cxr_195_ct_noaf_evalue.csv\n")