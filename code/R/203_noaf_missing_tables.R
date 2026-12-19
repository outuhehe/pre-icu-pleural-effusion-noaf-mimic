# 203_noaf_missing_tables.R
# Included-vs-excluded baseline comparison for Table S2.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- add_noaf_covariates(d)
d$noaf_24h <- as.integer(d$af_icu == 1 & !is.na(d$af_hours_from_intime) & d$af_hours_from_intime <= 24)
d$noaf_48h <- as.integer(d$af_icu == 1 & !is.na(d$af_hours_from_intime) & d$af_hours_from_intime <= 48)
d$sofa <- as.numeric(d$sofa)

vars <- c("age", "female", "race4", "apsiii", "admission_type",
          "first_careunit", "scr_baseline")
d$complete <- complete.cases(d[, vars, drop = FALSE])
d$included <- d$prior_af == 0 & d$complete

cat("All CT cohort:", nrow(d), "\n")
cat("Prior AF:", sum(d$prior_af == 1), "\n")
cat("No prior AF:", sum(d$prior_af == 0), "\n")
cat("No prior AF with missing covariates:", sum(d$prior_af == 0 & !d$complete), "\n")
cat("Included:", sum(d$included), "\n")
stopifnot(nrow(d) == 5073L, sum(d$prior_af == 1) == 282L,
          sum(d$prior_af == 0) == 4791L,
          sum(d$prior_af == 0 & !d$complete) == 4L)

inc <- d[d$included, , drop = FALSE]
exc <- d[!d$included, , drop = FALSE]
exc_af <- d[d$prior_af == 1, , drop = FALSE]
exc_miss <- d[d$prior_af == 0 & !d$complete, , drop = FALSE]
cat("\nExcluded overall:", nrow(exc), "prior AF:", nrow(exc_af), "missing covariates:", nrow(exc_miss), "\n")

smd_cont <- noaf_smd_cont
smd_bin <- noaf_smd_bin

rows <- list()
add_cont <- function(label, v) {
  x0 <- inc[[v]]; x1 <- exc[[v]]
  rows[[length(rows) + 1]] <<- data.frame(
    characteristic = label,
    included = sprintf("%.1f (%.1f)", mean(x0, na.rm = TRUE), sd(x0, na.rm = TRUE)),
    excluded = sprintf("%.1f (%.1f)", mean(x1, na.rm = TRUE), sd(x1, na.rm = TRUE)),
    smd = round(smd_cont(x0, x1), 3),
    stringsAsFactors = FALSE)
}
add_bin <- function(label, v) {
  p0 <- mean(inc[[v]] == 1, na.rm = TRUE); p1 <- mean(exc[[v]] == 1, na.rm = TRUE)
  rows[[length(rows) + 1]] <<- data.frame(
    characteristic = label,
    included = sprintf("%d (%.1f)", sum(inc[[v]] == 1, na.rm = TRUE), 100 * p0),
    excluded = sprintf("%d (%.1f)", sum(exc[[v]] == 1, na.rm = TRUE), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}

add_cont("Age, years", "age")
add_bin("Female sex", "female")
for (lv in levels(d$race4)) {
  p0 <- mean(inc$race4 == lv, na.rm = TRUE); p1 <- mean(exc$race4 == lv, na.rm = TRUE)
  rows[[length(rows) + 1]] <- data.frame(
    characteristic = paste0("Race/ethnicity: ", lv),
    included = sprintf("%d (%.1f)", sum(inc$race4 == lv, na.rm = TRUE), 100 * p0),
    excluded = sprintf("%d (%.1f)", sum(exc$race4 == lv, na.rm = TRUE), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}
for (lv in levels(d$admission_type)) {
  p0 <- mean(inc$admission_type == lv, na.rm = TRUE); p1 <- mean(exc$admission_type == lv, na.rm = TRUE)
  rows[[length(rows) + 1]] <- data.frame(
    characteristic = paste0("Admission type: ", lv),
    included = sprintf("%d (%.1f)", sum(inc$admission_type == lv, na.rm = TRUE), 100 * p0),
    excluded = sprintf("%d (%.1f)", sum(exc$admission_type == lv, na.rm = TRUE), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}
for (lv in levels(d$first_careunit)) {
  p0 <- mean(inc$first_careunit == lv, na.rm = TRUE); p1 <- mean(exc$first_careunit == lv, na.rm = TRUE)
  rows[[length(rows) + 1]] <- data.frame(
    characteristic = paste0("First ICU care unit: ", lv),
    included = sprintf("%d (%.1f)", sum(inc$first_careunit == lv, na.rm = TRUE), 100 * p0),
    excluded = sprintf("%d (%.1f)", sum(exc$first_careunit == lv, na.rm = TRUE), 100 * p1),
    smd = round(smd_bin(p0, p1), 3),
    stringsAsFactors = FALSE)
}
add_cont("APS III score", "apsiii")
add_cont("SOFA score", "sofa")
add_cont("Baseline creatinine, mg/dL", "scr_baseline")
add_bin("CT pleural effusion positive", "ct_effusion_pos")

tabs1 <- do.call(rbind, rows)
write.csv(tabs1, file.path(OUT_DIR, "cxr_203_noaf_included_excluded.csv"), row.names = FALSE)
print(tabs1, row.names = FALSE)
cat("Wrote out/cxr_203_noaf_included_excluded.csv\n")