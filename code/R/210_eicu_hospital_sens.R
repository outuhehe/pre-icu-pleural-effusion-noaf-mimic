# 210_eicu_hospital_sens.R
# eICU-CRD hospital-level description and sensitivity excluding the largest hospital.
# Uses the same complete-case cohort and adjustment set as 197_eicu_noaf_models.R.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
d <- read.csv(file.path(OUT_DIR, "cxr_196_eicu_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
e <- read.csv(file.path(OUT_DIR, "cxr_207_eicu_noaf_cov_extra.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- merge(d, e, by = "patientunitstayid", all.x = TRUE, sort = FALSE)
d$race4 <- factor(d$race4, levels = c("White", "Black", "Hispanic", "Other"))
d$age <- as.numeric(d$age)
d$apachescore <- as.numeric(d$apachescore)
d$scr_baseline <- as.numeric(d$scr_baseline)

vars <- c("noaf", "exp_group", "age", "female", "race4", "chf", "copd", "ckd",
          "diabetes", "hypertension", "cad_mi", "valvular",
          "cirrhosis", "malignancy", "immunosupp", "apachescore", "scr_baseline")
dc <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
stopifnot(nrow(dc) == 125063L, sum(dc$noaf) == 10708L)

all_hosp <- unique(d$hospitalid)
cc_hosp <- unique(dc$hospitalid)
hosp_n <- as.integer(table(dc$hospitalid))
stopifnot(length(all_hosp) == 208L, length(cc_hosp) == 188L)

sm <- data.frame(
  metric = c("hospitals_all", "hospitals_complete_case", "hospitals_excluded",
             "patients_per_hospital_min", "patients_per_hospital_q1",
             "patients_per_hospital_median", "patients_per_hospital_q3",
             "patients_per_hospital_max", "largest_hospital_patients",
             "largest_hospital_share_pct"),
  value = c(length(all_hosp), length(cc_hosp), length(setdiff(all_hosp, cc_hosp)),
            min(hosp_n), as.numeric(quantile(hosp_n, 0.25)),
            median(hosp_n), as.numeric(quantile(hosp_n, 0.75)), max(hosp_n),
            max(hosp_n), round(100 * max(hosp_n) / sum(hosp_n), 1)),
  stringsAsFactors = FALSE
)
write.csv(sm, file.path(OUT_DIR, "cxr_210_eicu_hospital_summary.csv"),
          row.names = FALSE)
print(sm, row.names = FALSE)

tab <- sort(table(dc$hospitalid), decreasing = TRUE)
top <- as.integer(names(tab)[1])
dd <- dc[dc$hospitalid != top, , drop = FALSE]
fit <- glm(noaf ~ exp_group + age + female + race4 + chf + copd + ckd +
             diabetes + hypertension + cad_mi + valvular + cirrhosis +
             malignancy + immunosupp + apachescore + scr_baseline,
           data = dd, family = binomial)
s <- summary(fit)$coefficients["exp_group", ]
res <- data.frame(
  model = "adjusted_excl_largest_hospital",
  n = nrow(dd),
  events = sum(dd$noaf),
  n_hospitals = length(unique(dd$hospitalid)),
  OR = exp(s["Estimate"]),
  LCL = exp(s["Estimate"] - 1.96 * s["Std. Error"]),
  UCL = exp(s["Estimate"] + 1.96 * s["Std. Error"]),
  p = s["Pr(>|z|)"],
  stringsAsFactors = FALSE
)
res$OR_CI <- paste0(formatC(res$OR, format = "f", digits = 3), " (",
                    formatC(res$LCL, format = "f", digits = 3), "-",
                    formatC(res$UCL, format = "f", digits = 3), ")")
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
write.csv(res, file.path(OUT_DIR, "cxr_210_eicu_excl_largest_hospital.csv"),
          row.names = FALSE)
print(res, row.names = FALSE)