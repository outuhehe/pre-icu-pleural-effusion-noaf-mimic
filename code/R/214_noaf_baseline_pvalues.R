# 214_noaf_baseline_pvalues.R
# Recompute P values for Table 1, Table 5 and Table S1 using the same
# populations and row order as scripts 193, 198 and 203.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
fmt <- function(p) {
  if (is.na(p)) return("")
  if (p < 0.001) return("<0.001")
  sprintf("%.3f", p)
}
p_cont <- function(x0, x1) {
  x0 <- x0[!is.na(x0)]; x1 <- x1[!is.na(x1)]
  if (length(x0) < 3 || length(x1) < 3) return(NA_real_)
  tryCatch(t.test(x1, x0)$p.value, error = function(e) NA_real_)
}
p_bin <- function(v0, v1) {
  tb <- table(factor(c(v0, v1), levels = c(0, 1)), c(rep(0, length(v0)), rep(1, length(v1))))
  if (any(tb == 0) || sum(tb) == 0) return(NA_real_)
  ex <- suppressWarnings(chisq.test(tb)$expected)
  if (any(ex < 5)) return(tryCatch(fisher.test(tb)$p.value, error = function(e) NA_real_))
  suppressWarnings(chisq.test(tb, correct = FALSE)$p.value)
}
p_multi <- function(f0, f1) {
  f0 <- droplevels(factor(f0)); f1 <- droplevels(factor(f1))
  lv <- union(levels(f0), levels(f1))
  f0 <- factor(f0, levels = lv); f1 <- factor(f1, levels = lv)
  tb <- rbind(table(f0), table(f1))
  ex <- suppressWarnings(chisq.test(tb)$expected)
  if (any(ex < 5)) return(NA_real_)
  suppressWarnings(chisq.test(tb, correct = FALSE)$p.value)
}

# Table 1: MIMIC primary-analysis cohort, row order matches 193.
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]
d <- add_noaf_covariates(d)
d$sofa <- as.numeric(d$sofa)
d$age <- as.numeric(d$age)
d$noaf_24h <- as.integer(d$af_icu == 1 & !is.na(d$af_hours_from_intime) & d$af_hours_from_intime <= 24)
d$noaf_48h <- as.integer(d$af_icu == 1 & d$af_hours_from_intime <= 48)
d$noaf_7d <- as.integer(d$af_icu == 1 & d$af_hours_from_intime <= 168)
vars <- c("af_icu", "ct_effusion_pos", "age", "female", "race4", "apsiii",
          "sofa", "scr_baseline", "admission_type", "first_careunit")
d <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
g0 <- d[d$ct_effusion_pos == 0, , drop = FALSE]
g1 <- d[d$ct_effusion_pos == 1, , drop = FALSE]
cat("Table1 n:", nrow(d), "n0:", nrow(g0), "n1:", nrow(g1), "\n")

p1 <- c(fmt(p_cont(g0$age, g1$age)),
        fmt(p_bin(g0$female, g1$female)),
        fmt(p_bin(as.integer(g0$race4 == "White"), as.integer(g1$race4 == "White"))),
        fmt(p_bin(as.integer(g0$race4 == "Black"), as.integer(g1$race4 == "Black"))),
        fmt(p_bin(as.integer(g0$race4 == "Hispanic"), as.integer(g1$race4 == "Hispanic"))),
        fmt(p_bin(as.integer(g0$race4 == "Other"), as.integer(g1$race4 == "Other"))),
        fmt(p_bin(as.integer(g0$admission_type == "Emergency/urgent"), as.integer(g1$admission_type == "Emergency/urgent"))),
        fmt(p_bin(as.integer(g0$admission_type == "Elective"), as.integer(g1$admission_type == "Elective"))),
        fmt(p_bin(as.integer(g0$admission_type == "Other"), as.integer(g1$admission_type == "Other"))),
        fmt(p_bin(as.integer(g0$first_careunit == "MICU"), as.integer(g1$first_careunit == "MICU"))),
        fmt(p_bin(as.integer(g0$first_careunit == "SICU"), as.integer(g1$first_careunit == "SICU"))),
        fmt(p_bin(as.integer(g0$first_careunit == "Cardiac ICU"), as.integer(g1$first_careunit == "Cardiac ICU"))),
        fmt(p_bin(as.integer(g0$first_careunit == "Other"), as.integer(g1$first_careunit == "Other"))),
        fmt(p_cont(g0$apsiii, g1$apsiii)),
        fmt(p_cont(g0$sofa, g1$sofa)),
        fmt(p_cont(g0$scr_baseline, g1$scr_baseline)),
        fmt(p_bin(g0$af_icu, g1$af_icu)),
        fmt(p_bin(g0$noaf_24h, g1$noaf_24h)),
        fmt(p_bin(g0$noaf_48h, g1$noaf_48h)),
        fmt(p_bin(g0$noaf_7d, g1$noaf_7d)))
t1 <- data.frame(idx = seq_along(p1), label = NA_character_, p = p1,
                 table = "Table1", stringsAsFactors = FALSE)
t1$label <- read.csv(file.path(OUT_DIR, "cxr_193_noaf_table1.csv"),
                     stringsAsFactors = FALSE)$characteristic

# Table 5: eICU complete-covariate cohort, row order matches 198.
e2 <- read.csv(file.path(OUT_DIR, "cxr_196_eicu_noaf_gate.csv"),
               stringsAsFactors = FALSE, check.names = FALSE)
e3 <- read.csv(file.path(OUT_DIR, "cxr_207_eicu_noaf_cov_extra.csv"),
               stringsAsFactors = FALSE, check.names = FALSE)
e2 <- merge(e2, e3, by = "patientunitstayid", all.x = TRUE, sort = FALSE)
e2$race4 <- factor(e2$race4, levels = c("White", "Black", "Hispanic", "Other"))
for (v in c("age", "apachescore", "scr_baseline")) e2[[v]] <- as.numeric(e2[[v]])
vars2 <- c("noaf", "exp_group", "age", "female", "race4", "chf", "copd", "ckd",
           "diabetes", "hypertension", "cad_mi", "valvular",
           "cirrhosis", "malignancy", "immunosupp", "apachescore", "scr_baseline")
e2 <- e2[complete.cases(e2[, vars2, drop = FALSE]), , drop = FALSE]
h0 <- e2[e2$exp_group == 0, , drop = FALSE]
h1 <- e2[e2$exp_group == 1, , drop = FALSE]
cat("Table5 n:", nrow(e2), "n0:", nrow(h0), "n1:", nrow(h1), "\n")

p5 <- c(fmt(p_cont(h0$age, h1$age)),
        fmt(p_bin(h0$female, h1$female)),
        fmt(p_bin(as.integer(h0$race4 == "White"), as.integer(h1$race4 == "White"))),
        fmt(p_bin(as.integer(h0$race4 == "Black"), as.integer(h1$race4 == "Black"))),
        fmt(p_bin(as.integer(h0$race4 == "Hispanic"), as.integer(h1$race4 == "Hispanic"))),
        fmt(p_bin(as.integer(h0$race4 == "Other"), as.integer(h1$race4 == "Other"))),
        fmt(p_bin(h0$chf, h1$chf)), fmt(p_bin(h0$copd, h1$copd)),
        fmt(p_bin(h0$ckd, h1$ckd)), fmt(p_bin(h0$diabetes, h1$diabetes)),
        fmt(p_bin(h0$hypertension, h1$hypertension)), fmt(p_bin(h0$cad_mi, h1$cad_mi)),
        fmt(p_bin(h0$valvular, h1$valvular)), fmt(p_bin(h0$cirrhosis, h1$cirrhosis)),
        fmt(p_bin(h0$malignancy, h1$malignancy)), fmt(p_bin(h0$immunosupp, h1$immunosupp)),
        fmt(p_cont(h0$apachescore, h1$apachescore)),
        fmt(p_cont(h0$scr_baseline, h1$scr_baseline)), fmt(p_bin(h0$noaf, h1$noaf)))
t5 <- data.frame(idx = seq_along(p5), label = NA_character_, p = p5,
                 table = "Table5", stringsAsFactors = FALSE)
t5$label <- read.csv(file.path(OUT_DIR, "cxr_198_eicu_noaf_table1.csv"),
                     stringsAsFactors = FALSE)$characteristic

# Table S1: included vs excluded, row order matches 203.
d2 <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
               stringsAsFactors = FALSE, check.names = FALSE)
d2 <- add_noaf_covariates(d2)
d2$sofa <- as.numeric(d2$sofa)
vars3 <- c("age", "female", "race4", "apsiii", "admission_type",
           "first_careunit", "scr_baseline")
d2$complete <- complete.cases(d2[, vars3, drop = FALSE])
d2$included <- d2$prior_af == 0 & d2$complete
inc <- d2[d2$included, , drop = FALSE]
exc <- d2[!d2$included, , drop = FALSE]
cat("TableS1 included:", nrow(inc), "excluded:", nrow(exc), "\n")

ps1 <- c(fmt(p_cont(inc$age, exc$age)),
         fmt(p_bin(inc$female, exc$female)),
         fmt(p_bin(as.integer(inc$race4 == "White"), as.integer(exc$race4 == "White"))),
         fmt(p_bin(as.integer(inc$race4 == "Black"), as.integer(exc$race4 == "Black"))),
         fmt(p_bin(as.integer(inc$race4 == "Hispanic"), as.integer(exc$race4 == "Hispanic"))),
         fmt(p_bin(as.integer(inc$race4 == "Other"), as.integer(exc$race4 == "Other"))),
         fmt(p_bin(as.integer(inc$admission_type == "Emergency/urgent"), as.integer(exc$admission_type == "Emergency/urgent"))),
         fmt(p_bin(as.integer(inc$admission_type == "Elective"), as.integer(exc$admission_type == "Elective"))),
         fmt(p_bin(as.integer(inc$admission_type == "Other"), as.integer(exc$admission_type == "Other"))),
         fmt(p_bin(as.integer(inc$first_careunit == "MICU"), as.integer(exc$first_careunit == "MICU"))),
         fmt(p_bin(as.integer(inc$first_careunit == "SICU"), as.integer(exc$first_careunit == "SICU"))),
         fmt(p_bin(as.integer(inc$first_careunit == "Cardiac ICU"), as.integer(exc$first_careunit == "Cardiac ICU"))),
         fmt(p_bin(as.integer(inc$first_careunit == "Other"), as.integer(exc$first_careunit == "Other"))),
         fmt(p_cont(inc$apsiii, exc$apsiii)),
         fmt(p_cont(inc$sofa, exc$sofa)),
         fmt(p_cont(inc$scr_baseline, exc$scr_baseline)),
         fmt(p_bin(inc$ct_effusion_pos, exc$ct_effusion_pos)))
ts1 <- data.frame(idx = seq_along(ps1), label = NA_character_, p = ps1,
                  table = "TableS1", stringsAsFactors = FALSE)
ts1$label <- read.csv(file.path(OUT_DIR, "cxr_203_noaf_included_excluded.csv"),
                      stringsAsFactors = FALSE)$characteristic

out <- rbind(t1, t5, ts1)
write.csv(out, file.path(OUT_DIR, "cxr_214_noaf_baseline_p.csv"), row.names = FALSE)
print(out[out$p != "", , drop = FALSE], row.names = FALSE)