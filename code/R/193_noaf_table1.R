# 193_noaf_table1.R
# Table 1 for the NOAF cohort (no prior AF) by CT pleural effusion.
# Baseline characteristics are limited to information available at ICU admission.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]
stopifnot(nrow(d) == 4791L, sum(d$af_icu) == 686L)
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- add_noaf_covariates(d)

d$noaf_48h <- as.integer(d$af_icu == 1 & d$af_hours_from_intime <= 48)
d$noaf_7d <- as.integer(d$af_icu == 1 & d$af_hours_from_intime <= 168)
d$noaf_24h <- as.integer(d$af_icu == 1 & !is.na(d$af_hours_from_intime) & d$af_hours_from_intime <= 24)
d$sofa <- as.numeric(d$sofa)
d$age <- as.numeric(d$age)
vars <- c("af_icu", "ct_effusion_pos", "age", "female", "race4", "apsiii",
          "sofa", "scr_baseline", "admission_type", "first_careunit")
d <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
stopifnot(nrow(d) == 4787L, sum(d$af_icu) == 685L)
cat("NOAF Table 1 analytic n:", nrow(d), "\n")
cat("n0:", sum(d$ct_effusion_pos == 0), "n1:", sum(d$ct_effusion_pos == 1), "\n")

g0 <- d[d$ct_effusion_pos == 0, , drop = FALSE]
g1 <- d[d$ct_effusion_pos == 1, , drop = FALSE]

smd_cont <- noaf_smd_cont
smd_bin <- noaf_smd_bin

rows <- list()
add_cont <- function(label, v) {
  x0 <- g0[[v]]; x1 <- g1[[v]]
  rows[[length(rows) + 1]] <<- data.frame(
    characteristic = label,
    overall = sprintf("%.1f (%.1f)", mean(d[[v]]), sd(d[[v]])),
    negative = sprintf("%.1f (%.1f)", mean(x0), sd(x0)),
    positive = sprintf("%.1f (%.1f)", mean(x1), sd(x1)),
    smd = round(smd_cont(x0, x1), 3),
    stringsAsFactors = FALSE)
}
add_bin <- function(label, v) {
  p0 <- mean(g0[[v]]); p1 <- mean(g1[[v]]); po <- mean(d[[v]])
  rows[[length(rows) + 1]] <<- data.frame(
    characteristic = label,
    overall = sprintf("%d (%.1f)", sum(d[[v]] == 1), 100 * po),
    negative = sprintf("%d (%.1f)", sum(g0[[v]] == 1), 100 * p0),
    positive = sprintf("%d (%.1f)", sum(g1[[v]] == 1), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}

add_cont("Age, years", "age")
add_bin("Female", "female")
for (lv in levels(d$race4)) {
  p0 <- mean(g0$race4 == lv); p1 <- mean(g1$race4 == lv); po <- mean(d$race4 == lv)
  rows[[length(rows) + 1]] <- data.frame(
    characteristic = paste0("Race/ethnicity: ", lv),
    overall = sprintf("%d (%.1f)", sum(d$race4 == lv), 100 * po),
    negative = sprintf("%d (%.1f)", sum(g0$race4 == lv), 100 * p0),
    positive = sprintf("%d (%.1f)", sum(g1$race4 == lv), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}
for (lv in levels(d$admission_type)) {
  p0 <- mean(g0$admission_type == lv); p1 <- mean(g1$admission_type == lv); po <- mean(d$admission_type == lv)
  rows[[length(rows) + 1]] <- data.frame(
    characteristic = paste0("Admission type: ", lv),
    overall = sprintf("%d (%.1f)", sum(d$admission_type == lv), 100 * po),
    negative = sprintf("%d (%.1f)", sum(g0$admission_type == lv), 100 * p0),
    positive = sprintf("%d (%.1f)", sum(g1$admission_type == lv), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}
for (lv in levels(d$first_careunit)) {
  p0 <- mean(g0$first_careunit == lv); p1 <- mean(g1$first_careunit == lv); po <- mean(d$first_careunit == lv)
  rows[[length(rows) + 1]] <- data.frame(
    characteristic = paste0("First ICU care unit: ", lv),
    overall = sprintf("%d (%.1f)", sum(d$first_careunit == lv), 100 * po),
    negative = sprintf("%d (%.1f)", sum(g0$first_careunit == lv), 100 * p0),
    positive = sprintf("%d (%.1f)", sum(g1$first_careunit == lv), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}
add_cont("APS III score", "apsiii")
add_cont("SOFA score", "sofa")
add_cont("Baseline creatinine, mg/dL", "scr_baseline")
add_bin("NOAF during ICU", "af_icu")
add_bin("NOAF within 24 h", "noaf_24h")
add_bin("NOAF within 48 h", "noaf_48h")
add_bin("NOAF within 7 days", "noaf_7d")

tab <- do.call(rbind, rows)
write.csv(tab, file.path(OUT_DIR, "cxr_193_noaf_table1.csv"), row.names = FALSE)
print(tab, row.names = FALSE)