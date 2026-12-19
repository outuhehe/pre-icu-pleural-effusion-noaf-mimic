# 200_noaf_excl_chf.R
# Exploratory sensitivity: exclude patients with discharge-diagnosis CHF or
# malignancy; primary model adjusts only for ICU-admission-available variables.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]
d$race4 <- ifelse(grepl("WHITE", toupper(d$race)), "White",
           ifelse(grepl("BLACK", toupper(d$race)), "Black",
           ifelse(grepl("HISPANIC", toupper(d$race)), "Hispanic", "Other")))
d$race4 <- factor(d$race4, levels = c("White", "Black", "Hispanic", "Other"))
d$female <- as.integer(toupper(d$gender) == "F")
d$admission_type <- factor(d$admission_type)
d$first_careunit <- factor(d$first_careunit)
d$scr_baseline <- as.numeric(d$scr_baseline)
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- add_noaf_covariates(d)

covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")
vars <- c("af_icu", "ct_effusion_pos", covars)
dc <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
stopifnot(nrow(dc) == 4787L, sum(dc$af_icu) == 685L)

run_one <- function(label, dd) {
  fit <- glm(as.formula(paste0("af_icu ~ ct_effusion_pos + ",
                               paste(covars, collapse = " + "))),
             data = dd, family = binomial)
  s <- summary(fit)$coefficients
  b <- s["ct_effusion_pos", "Estimate"]; se <- s["ct_effusion_pos", "Std. Error"]
  data.frame(label = label, n = nrow(dd), events = sum(dd$af_icu),
             exposed_n = sum(dd$ct_effusion_pos == 1),
             exposed_events = sum(dd$af_icu == 1 & dd$ct_effusion_pos == 1),
             OR = exp(b), LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se),
             p = s["ct_effusion_pos", "Pr(>|z|)"], stringsAsFactors = FALSE)
}

r1 <- run_one("excl_chf", dc[dc$chf == 0, , drop = FALSE])
r2 <- run_one("excl_malignancy", dc[dc$malignancy == 0, , drop = FALSE])
res <- rbind(r1, r2)
res$OR_CI <- sprintf("%.3f (%.3f-%.3f)", res$OR, res$LCL, res$UCL)
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
write.csv(res, file.path(OUT_DIR, "cxr_200_noaf_excl_comorb.csv"), row.names = FALSE)
print(res)