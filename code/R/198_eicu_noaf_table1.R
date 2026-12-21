# 198_eicu_noaf_table1.R
# eICU NOAF external consistency Table 1 (complete cases).
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- read.csv(file.path(OUT_DIR, "cxr_196_eicu_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
e <- read.csv(file.path(OUT_DIR, "cxr_207_eicu_noaf_cov_extra.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- merge(d, e, by = "patientunitstayid", all.x = TRUE, sort = FALSE)
stopifnot(nrow(d) == 154903L, sum(d$noaf) == 12631L)
d$race4 <- factor(d$race4, levels = c("White", "Black", "Hispanic", "Other"))
for (v in c("age", "apachescore", "scr_baseline")) d[[v]] <- as.numeric(d[[v]])
vars <- c("noaf", "exp_group", "age", "female", "race4", "chf", "copd", "ckd",
          "diabetes", "hypertension", "cad_mi", "valvular",
          "cirrhosis", "malignancy", "immunosupp", "apachescore", "scr_baseline")
d <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
stopifnot(nrow(d) == 125063L, sum(d$noaf) == 10708L)
g0 <- d[d$exp_group == 0, , drop = FALSE]
g1 <- d[d$exp_group == 1, , drop = FALSE]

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
    smd = round(smd_cont(x0, x1), 3), stringsAsFactors = FALSE)
}
add_bin <- function(label, v) {
  p0 <- mean(g0[[v]] == 1); p1 <- mean(g1[[v]] == 1); po <- mean(d[[v]] == 1)
  rows[[length(rows) + 1]] <<- data.frame(
    characteristic = label,
    overall = sprintf("%d (%.1f)", sum(d[[v]] == 1), 100 * po),
    negative = sprintf("%d (%.1f)", sum(g0[[v]] == 1), 100 * p0),
    positive = sprintf("%d (%.1f)", sum(g1[[v]] == 1), 100 * p1),
    smd = round(smd_bin(p0, p1), 3), stringsAsFactors = FALSE)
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
    smd = round(smd_bin(p0, p1), 3), stringsAsFactors = FALSE)
}
add_bin("CHF", "chf")
add_bin("COPD", "copd")
add_bin("CKD", "ckd")
add_bin("Diabetes mellitus", "diabetes")
add_bin("Hypertension", "hypertension")
add_bin("Coronary artery disease or myocardial infarction", "cad_mi")
add_bin("Valvular heart disease", "valvular")
add_bin("Cirrhosis", "cirrhosis")
add_bin("Malignancy", "malignancy")
add_bin("Immunosuppression", "immunosupp")
add_cont("APACHE IV score", "apachescore")
add_cont("Baseline creatinine, mg/dL", "scr_baseline")
add_bin("NOAF during ICU", "noaf")

tab <- do.call(rbind, rows)
write.csv(tab, file.path(OUT_DIR, "cxr_198_eicu_noaf_table1.csv"), row.names = FALSE)
print(tab, row.names = FALSE)