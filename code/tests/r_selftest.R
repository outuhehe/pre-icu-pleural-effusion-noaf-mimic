# r_selftest.R
# Synthetic-data statistical self-test for the NOAF R helpers.
# No database is needed. Sources code/R/noaf_cov_helpers.R, tests covariate
# derivation, E-value symmetry and a small synthetic logistic model.
# Run from the repository root: Rscript code/tests/r_selftest.R
# ASCII only. Exit status 0 means all checks passed.

args <- commandArgs(trailingOnly = FALSE)
file_arg <- args[grep("^--file=", args)]
if (length(file_arg) == 0L) {
  stop("run with Rscript code/tests/r_selftest.R")
}
script_path <- sub("^--file=", "", file_arg[1])
root <- normalizePath(file.path(dirname(script_path), "..", ".."), winslash = "/")
source(file.path(root, "code", "R", "noaf_cov_helpers.R"))

RESULTS <- logical(0)
check <- function(name, ok, detail = "") {
  ok <- isTRUE(ok)
  RESULTS <<- c(RESULTS, ok)
  cat(sprintf("%s | %s | %s\n", ifelse(ok, "PASS", "FAIL"), name, detail))
}

t0 <- proc.time()[["elapsed"]]

# 1. Covariate helpers on a synthetic data frame.
d <- data.frame(
  race = c("WHITE", "BLACK", "HISPANIC", "ASIAN"),
  gender = c("F", "M", "F", "M"),
  admission_type = c("EMERGENCY", "ELECTIVE", "URGENT", "OBSERVATION"),
  first_careunit = c("MICU", "SICU", "CVICU", "Other"),
  scr_baseline = c("1.0", "2.0", NA, "1.5"),
  apsiii = c("10", "20", "30", "40"),
  stringsAsFactors = FALSE
)
h <- add_noaf_covariates(d)
check("race4 maps four categories",
      identical(as.character(h$race4), c("White", "Black", "Hispanic", "Other")),
      paste(as.character(h$race4), collapse = ","))
check("female is 1 for F and 0 for M",
      identical(as.integer(h$female), c(1L, 0L, 1L, 0L)),
      paste(h$female, collapse = ","))
check("admission_type collapses and uses Emergency/urgent as reference",
      levels(h$admission_type)[1] == "Emergency/urgent" &&
        identical(as.character(h$admission_type),
                  c("Emergency/urgent", "Elective", "Emergency/urgent", "Other")),
      paste(as.character(h$admission_type), collapse = ","))
check("first_careunit collapses and uses MICU as reference",
      levels(h$first_careunit)[1] == "MICU" &&
        identical(as.character(h$first_careunit),
                  c("MICU", "SICU", "Cardiac ICU", "Other")),
      paste(as.character(h$first_careunit), collapse = ","))
check("numeric covariates are coerced",
      is.numeric(h$scr_baseline) && is.numeric(h$apsiii) &&
        abs(h$scr_baseline[1] - 1.0) < 1e-12 && h$apsiii[4] == 40,
      sprintf("scr_baseline=%s apsiii=%s", paste(h$scr_baseline, collapse = ","),
              paste(h$apsiii, collapse = ",")))

# 2. E-value known values, symmetry and null handling.
ev2 <- 2 + sqrt(2)
check("E-value for OR 2", abs(noaf_evalue(2) - ev2) < 1e-12,
      sprintf("%.12f", noaf_evalue(2)))
check("E-value is symmetric for OR 0.5 and OR 2",
      abs(noaf_evalue(0.5) - ev2) < 1e-12,
      sprintf("%.12f", noaf_evalue(0.5)))
check("E-value for OR 1 equals 1", abs(noaf_evalue(1) - 1) < 1e-12,
      sprintf("%.12f", noaf_evalue(1)))
check("E-value is vectorized and keeps NA",
      length(noaf_evalue(c(2, 0.5, 1, NA))) == 4L &&
        abs(noaf_evalue(c(2, 0.5))[1] - ev2) < 1e-12 &&
        is.na(noaf_evalue(NA)),
      paste(noaf_evalue(c(2, 0.5, 1, NA)), collapse = ","))
check("confidence-limit E-value is 1 when the limit crosses null",
      noaf_evalue_ci(0.9) == 1 && noaf_evalue_ci(1) == 1 &&
        abs(noaf_evalue_ci(2) - ev2) < 1e-12,
      sprintf("0.9->%.3f 1->%.3f 2->%.3f", noaf_evalue_ci(0.9),
              noaf_evalue_ci(1), noaf_evalue_ci(2)))

# 3. Synthetic logistic model recovers the direction of a planted effect.
set.seed(20261219)
n <- 4000L
exp_group <- rbinom(n, 1, 0.30)
age <- rnorm(n, 65, 10)
y <- rbinom(n, 1, plogis(-2.2 + 1.1 * exp_group + 0.01 * (age - 65)))
fit <- glm(y ~ exp_group + age, family = binomial())
s <- summary(fit)$coefficients
b <- s["exp_group", "Estimate"]
se <- s["exp_group", "Std. Error"]
or_hat <- exp(b)
lo <- exp(b - 1.96 * se)
hi <- exp(b + 1.96 * se)
check("synthetic logistic model recovers a positive association",
      b > 0 && or_hat > 1.5 && lo > 1,
      sprintf("OR %.3f (%.3f-%.3f)", or_hat, lo, hi))

# 4. Null-exposure synthetic check: exposure unrelated to a synthetic outcome.
y0 <- rbinom(n, 1, plogis(-2.2 + 0.01 * (age - 65)))
fit0 <- glm(y0 ~ exp_group + age, family = binomial())
s0 <- summary(fit0)$coefficients
b0 <- s0["exp_group", "Estimate"]
se0 <- s0["exp_group", "Std. Error"]
lo0 <- exp(b0 - 1.96 * se0)
hi0 <- exp(b0 + 1.96 * se0)
check("null-exposure synthetic interval includes 1",
      lo0 <= 1 && hi0 >= 1,
      sprintf("OR %.3f (%.3f-%.3f)", exp(b0), lo0, hi0))

# 5. Package logistic helper: complete-case drop and direction recovery.
syn <- data.frame(
  y = y,
  x = exp_group,
  z = age,
  stringsAsFactors = FALSE
)
syn$z[1:5] <- NA
res_adj <- noaf_fit_logit(syn, "y", "synthetic_adjusted", "x", TRUE, c("z"))
res_crude <- noaf_fit_logit(syn, "y", "synthetic_crude", "x", FALSE, character(0))
check("package logistic helper drops incomplete covariates",
      res_adj$n == n - 5L && res_crude$n == n &&
        res_adj$OR > 1.5 && res_adj$LCL > 1,
      sprintf("adjusted n=%d OR=%.3f; crude n=%d", res_adj$n, res_adj$OR, res_crude$n))
check("package logistic helper reports counts and confidence interval",
      res_adj$n1 + res_adj$n0 == res_adj$n &&
        res_adj$e1 + res_adj$e0 == res_adj$events &&
        res_adj$LCL < res_adj$OR && res_adj$OR < res_adj$UCL,
      sprintf("n1=%d n0=%d e1=%d e0=%d", res_adj$n1, res_adj$n0,
              res_adj$e1, res_adj$e0))

# 6. Model estimates do not depend on input row order.
ord <- sample.int(n)
fit_shuf <- glm(y[ord] ~ exp_group[ord] + age[ord], family = binomial())
check("logistic estimate is invariant to row order",
      abs(coef(fit_shuf)["exp_group[ord]"] - b) < 1e-10,
      sprintf("max abs diff %.3e", abs(coef(fit_shuf)["exp_group[ord]"] - b)))

# 6b. Shared SMD, cluster-robust SE and step-curve helpers.
check("SMD continuous matches pooled-variance definition",
      abs(noaf_smd_cont(c(1, 2, 3), c(2, 3, 4)) - 1) < 1e-12 &&
        is.na(noaf_smd_cont(c(1, 1), c(2, 2))),
      sprintf("smd=%.6f", noaf_smd_cont(c(1, 2, 3), c(2, 3, 4))))
check("SMD binary matches pooled-proportion definition",
      abs(noaf_smd_bin(0.2, 0.4) - 0.2 / sqrt(0.2)) < 1e-12 &&
        is.na(noaf_smd_bin(0, 0)),
      sprintf("smd=%.6f", noaf_smd_bin(0.2, 0.4)))
syn_cl <- data.frame(y = y, x = exp_group, z = age,
                     hosp = rep(1:20, each = n / 20))
fit_cl <- glm(y ~ x + z, data = syn_cl, family = binomial())
cr <- noaf_cluster_se(fit_cl, syn_cl, "hosp")
check("cluster-robust SE helper returns finite positive SE",
      cr$n_clusters == 20L && is.finite(cr$se["x"]) && cr$se["x"] > 0 &&
        abs(cr$se["z"] - summary(fit_cl)$coefficients["z", "Std. Error"]) < 0.01,
      sprintf("cluster SE x=%.6f; model SE z=%.6f; cluster SE z=%.6f",
              cr$se["x"], summary(fit_cl)$coefficients["z", "Std. Error"], cr$se["z"]))
sc <- data.frame(time = c(0, 1, 3), est = c(0, 0.1, 0.2))
check("step-curve helper returns right-continuous values",
      noaf_step_at(sc, 2) == 0.1 && noaf_step_at(sc, 3) == 0.2 &&
        noaf_step_at(sc, -1) == 0,
      sprintf("t2=%.3f t3=%.3f", noaf_step_at(sc, 2), noaf_step_at(sc, 3)))

# 7. Every package R script parses without syntax errors.
r_files <- sort(list.files(file.path(root, "code", "R"), pattern = "\\.R$", full.names = TRUE))
parse_one <- function(path) {
  ok <- tryCatch({ parse(file = path); TRUE }, error = function(e) FALSE)
  ok
}
bad_r <- r_files[!vapply(r_files, parse_one, logical(1))]
check("all R analysis scripts parse", length(r_files) > 0L && length(bad_r) == 0L,
      sprintf("%d scripts, %d failed", length(r_files), length(bad_r)))
fig_files <- sort(list.files(file.path(root, "code", "figures"), pattern = "\\.R$", full.names = TRUE))
bad_fig <- fig_files[!vapply(fig_files, parse_one, logical(1))]
check("all R figure scripts parse", length(fig_files) > 0L && length(bad_fig) == 0L,
      sprintf("%d scripts, %d failed", length(fig_files), length(bad_fig)))

# 7b. End-to-end synthetic run of R/194_ct_noaf_models.R.
tmp <- tempfile("noaf_r194_")
dir.create(file.path(tmp, "out"), recursive = TRUE)
dir.create(file.path(tmp, "code", "R"), recursive = TRUE)
invisible(file.copy(file.path(root, "code", "R", "noaf_cov_helpers.R"),
                    file.path(tmp, "code", "R", "noaf_cov_helpers.R")))
invisible(file.copy(file.path(root, "code", "R", "194_ct_noaf_models.R"),
                    file.path(tmp, "code", "R", "194_ct_noaf_models.R")))
set.seed(20261220)
n_all <- 4791L
stay_id <- seq_len(n_all)
af_icu <- integer(n_all)
af_icu[1:685] <- 1L
af_icu[4788] <- 1L
exp_group <- integer(n_all)
exp_group[1:685] <- rbinom(685, 1, 0.60)
exp_group[686:4787] <- rbinom(4787 - 685, 1, 0.24)
exp_group[4788:4791] <- rbinom(4, 1, 0.50)
age <- round(rnorm(n_all, 65, 10), 1)
age[c(685L, 4463L, 4464L, 4791L)] <- NA
first_rhythm_af <- as.integer(stay_id >= 4466L)
af_strict <- integer(n_all)
af_strict[1:293] <- 1L
gate <- data.frame(
  stay_id = stay_id,
  ct_effusion_pos = exp_group,
  af_icu = af_icu,
  af_strict = af_strict,
  first_rhythm_af = first_rhythm_af,
  prior_af = 0L,
  age = age,
  gender = sample(c("F", "M"), n_all, replace = TRUE),
  race = sample(c("WHITE", "BLACK", "HISPANIC", "OTHER"), n_all, replace = TRUE),
  apsiii = round(runif(n_all, 20, 80), 1),
  sofa = round(runif(n_all, 0, 12), 1),
  admission_type = sample(c("EMERGENCY", "ELECTIVE", "URGENT"), n_all, replace = TRUE),
  first_careunit = sample(c("MICU", "SICU", "CVICU"), n_all, replace = TRUE),
  scr_baseline = round(runif(n_all, 0.5, 2.0), 2),
  af_hours_from_intime = ifelse(af_icu == 1, round(runif(n_all, 1, 60), 1), NA),
  ct_uncertain = rbinom(n_all, 1, 0.05),
  pre_icu_aki = rbinom(n_all, 1, 0.10),
  los_ge24 = rep(1L, n_all),
  af_flutter_icu = rbinom(n_all, 1, 0.05),
  af_icd_current = rbinom(n_all, 1, 0.05),
  ct_hrs_before_icu = round(runif(n_all, -23, -1), 1),
  stringsAsFactors = FALSE
)
write.csv(gate, file.path(tmp, "out", "cxr_192_ct_noaf_gate.csv"), row.names = FALSE)
write.csv(gate, file.path(tmp, "out", "cxr_192_ct_noaf_gate_incl_esrd.csv"), row.names = FALSE)
write.csv(data.frame(stay_id = stay_id),
          file.path(tmp, "out", "cxr_206_noaf_cov_extra.csv"), row.names = FALSE)
rbin <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
old_proj <- Sys.getenv("MIMIC_PROJ", unset = NA_character_)
Sys.setenv(MIMIC_PROJ = tmp)
script_out <- suppressWarnings(system2(rbin, shQuote(file.path(tmp, "code", "R", "194_ct_noaf_models.R")),
                                       stdout = TRUE, stderr = TRUE))
status <- attr(script_out, "status")
if (is.null(status)) status <- 0L
if (is.na(old_proj)) Sys.unsetenv("MIMIC_PROJ") else Sys.setenv(MIMIC_PROJ = old_proj)
models_csv <- file.path(tmp, "out", "cxr_194_ct_noaf_models.csv")
evalue_csv <- file.path(tmp, "out", "cxr_195_ct_noaf_evalue.csv")
check("194 script runs end to end on synthetic data",
      status == 0L && file.exists(models_csv) && file.exists(evalue_csv),
      sprintf("exit=%d", status))
if (file.exists(models_csv)) {
  m <- read.csv(models_csv, stringsAsFactors = FALSE)
  adj <- m[m$model == "adjusted", , drop = FALSE]
  check("194 synthetic output has 13 models and expected adjusted counts",
        nrow(m) == 13L && nrow(adj) == 1L && adj$n == 4787L && adj$events == 685L,
        sprintf("models=%d n=%d events=%d", nrow(m), adj$n, adj$events))
  check("194 synthetic adjusted association recovers planted direction",
        nrow(adj) == 1L && adj$OR > 1 && adj$LCL > 1,
        sprintf("OR=%.3f (%.3f-%.3f)", adj$OR, adj$LCL, adj$UCL))
} else {
  check("194 synthetic output has 13 models and expected adjusted counts", FALSE, "missing CSV")
  check("194 synthetic adjusted association recovers planted direction", FALSE, "missing CSV")
}
unlink(tmp, recursive = TRUE)

elapsed <- proc.time()[["elapsed"]] - t0
cat(sprintf("%d/%d passed (%.1f s)\n", sum(RESULTS), length(RESULTS), elapsed))
quit(status = ifelse(all(RESULTS), 0L, 1L))