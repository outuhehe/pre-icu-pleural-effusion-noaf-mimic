# 206_noaf_cov_models.R
# Sequential and fully adjusted NOAF models using only information available
# at ICU admission: age, sex, race, APS III, baseline creatinine, admission type
# and first ICU care unit. Discharge-diagnosis comorbidities are not included.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(nrow(d) == 5073L, sum(d$prior_af == 0) == 4791L)

race <- toupper(as.character(d$race))
d$race4 <- ifelse(grepl("WHITE", race), "White",
           ifelse(grepl("BLACK", race), "Black",
           ifelse(grepl("HISPANIC|LATINO", race), "Hispanic", "Other")))
d$race4 <- factor(d$race4, levels = c("White", "Black", "Hispanic", "Other"))
d$female <- as.integer(toupper(as.character(d$gender)) == "F")
d$admission_type <- factor(as.character(d$admission_type))
d$first_careunit <- factor(as.character(d$first_careunit))
d$noaf_48h <- as.integer(d$af_icu == 1 & d$af_hours_from_intime <= 48)
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- add_noaf_covariates(d)
d$admission_type <- relevel(d$admission_type, ref = "Emergency/urgent")
d$first_careunit <- relevel(d$first_careunit, ref = "MICU")

model1_vars <- c("age", "female", "race4")
model2_vars <- c(model1_vars, "apsiii", "scr_baseline")
model3_vars <- c(model2_vars, "admission_type", "first_careunit")
d$complete <- complete.cases(d[, c("af_icu", "ct_effusion_pos", model3_vars),
                               drop = FALSE])
d$included <- d$prior_af == 0 & d$complete

cat("All CT cohort:", nrow(d), "\n")
cat("No prior AF:", sum(d$prior_af == 0), "\n")
cat("No prior AF complete with primary covariates:", sum(d$included), "\n")
cat("Events in included:", sum(d$af_icu[d$included] == 1), "\n")
stopifnot(sum(d$included) == 4787L, sum(d$af_icu[d$included] == 1) == 685L)

fit_one <- function(vars, label) {
  dd <- d[d$included, , drop = FALSE]
  f <- as.formula(paste0("af_icu ~ ct_effusion_pos + ",
                         paste(vars, collapse = " + ")))
  m <- glm(f, data = dd, family = binomial())
  co <- summary(m)$coefficients
  b <- co["ct_effusion_pos", "Estimate"]
  se <- co["ct_effusion_pos", "Std. Error"]
  p <- co["ct_effusion_pos", "Pr(>|z|)"]
  data.frame(model = label, n = nrow(dd), events = sum(dd$af_icu == 1),
             OR = exp(b), LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se),
             p = p, AIC = AIC(m), stringsAsFactors = FALSE)
}

res <- rbind(
  fit_one(model1_vars, "Model 1: age, sex, race"),
  fit_one(model2_vars, "Model 2: + APS III and baseline creatinine"),
  fit_one(model3_vars, "Model 3: + admission type and first ICU care unit")
)
res$OR_CI <- sprintf("%.3f (%.3f-%.3f)", res$OR, res$LCL, res$UCL)
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
print(res[, c("model", "n", "events", "OR_CI", "p_fmt", "AIC")], row.names = FALSE)
write.csv(res, file.path(OUT_DIR, "cxr_206_noaf_model_compare.csv"),
          row.names = FALSE)

write_full <- function(vars, label, filename) {
  dd <- d[d$included, , drop = FALSE]
  f <- as.formula(paste0("af_icu ~ ct_effusion_pos + ",
                         paste(vars, collapse = " + ")))
  m <- glm(f, data = dd, family = binomial())
  co <- summary(m)$coefficients
  b <- co[, "Estimate"]; se <- co[, "Std. Error"]; p <- co[, "Pr(>|z|)"]
  out <- data.frame(variable = names(b), OR = exp(b),
                    LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se),
                    p = p, stringsAsFactors = FALSE)
  out$OR_CI <- sprintf("%.3f (%.3f-%.3f)", out$OR, out$LCL, out$UCL)
  out$p_fmt <- formatC(out$p, format = "e", digits = 3)
  write.csv(out, filename, row.names = FALSE)
  cat("\n", label, "n:", nrow(dd), "events:", sum(dd$af_icu == 1), "\n")
  print(out[out$variable != "(Intercept)", c("variable", "OR_CI", "p_fmt")],
        row.names = FALSE)
}
write_full(model3_vars, "Primary Model 3",
           file.path(OUT_DIR, "cxr_206_noaf_main_model.csv"))
cat("\nWrote 206 model outputs.\n")

# Secondary analysis: prior-admission-only comorbidity adjustment.
pr <- read.csv(file.path(OUT_DIR, "cxr_215_noaf_cov_prior.csv"),
               stringsAsFactors = FALSE, check.names = FALSE)
comorb10 <- c("chf", "copd", "ckd", "diabetes", "hypertension", "cad_mi",
              "valvular", "cirrhosis", "malignancy", "immunosupp")
names(pr)[match(comorb10, names(pr))] <- paste0(comorb10, "_prior")
dp <- merge(d, pr[, c("stay_id", paste0(comorb10, "_prior"))],
            by = "stay_id", all.x = TRUE, sort = FALSE)
stopifnot(nrow(dp) == 5073L)
stopifnot(!any(is.na(dp[dp$prior_af == 0, paste0(comorb10, "_prior")])))
dpri <- dp[dp$prior_af == 0, , drop = FALSE]
prior_vars <- c(model3_vars, paste0(comorb10, "_prior"))
dpri$complete_p <- complete.cases(dpri[, c("af_icu", "ct_effusion_pos", prior_vars),
                                       drop = FALSE])
dpcc <- dpri[dpri$complete_p, , drop = FALSE]
stopifnot(nrow(dpcc) == 4787L, sum(dpcc$af_icu) == 685L)
fp <- as.formula(paste0("af_icu ~ ct_effusion_pos + ",
                        paste(prior_vars, collapse = " + ")))
mp <- glm(fp, data = dpcc, family = binomial())
cop <- summary(mp)$coefficients["ct_effusion_pos", ]
or_p <- exp(cop[1]); lcl_p <- exp(cop[1] - 1.96 * cop[2]); ucl_p <- exp(cop[1] + 1.96 * cop[2])
out_p <- data.frame(
  model = "Prior-admission-only comorbidities",
  n = nrow(dpcc), events = sum(dpcc$af_icu),
  OR = or_p, LCL = lcl_p, UCL = ucl_p, p = cop[4], stringsAsFactors = FALSE)
out_p$OR_CI <- sprintf("%.3f (%.3f-%.3f)", out_p$OR, out_p$LCL, out_p$UCL)
out_p$p_fmt <- formatC(out_p$p, format = "e", digits = 3)
write.csv(out_p, file.path(OUT_DIR, "cxr_215_noaf_prior_comorb_model.csv"),
          row.names = FALSE)
cat("\nPrior-admission-only comorbidity model:\n")
print(out_p[, c("model", "n", "events", "OR_CI", "p_fmt")], row.names = FALSE)