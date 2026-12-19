# 201_noaf_after24.R
# Sensitivity: NOAF after 24 h among patients free of AF in first 24 h.
# Primary adjustment uses ICU-admission-available variables only.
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
d$af_hours <- suppressWarnings(as.numeric(as.character(d$af_hours_from_intime)))
d$early_af <- as.integer(d$af_icu == 1 & !is.na(d$af_hours) & d$af_hours <= 24)
d$late_noaf <- as.integer(d$af_icu == 1 & !is.na(d$af_hours) & d$af_hours > 24)

covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")
vars <- c("late_noaf", "early_af", "ct_effusion_pos", covars)
dc <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
dc <- dc[dc$early_af == 0, , drop = FALSE]
dc <- dc[dc$los_ge24 == 1, , drop = FALSE]
cat("late NOAF cohort n:", nrow(dc), "events:", sum(dc$late_noaf),
    "exposed:", sum(dc$ct_effusion_pos == 1),
    "exposed events:", sum(dc$late_noaf == 1 & dc$ct_effusion_pos == 1), "\n")

fit <- glm(as.formula(paste0("late_noaf ~ ct_effusion_pos + ",
                             paste(covars, collapse = " + "))),
           data = dc, family = binomial)
s <- summary(fit)$coefficients
b <- s["ct_effusion_pos", "Estimate"]; se <- s["ct_effusion_pos", "Std. Error"]
res <- data.frame(model = "noaf_after24_los24", n = nrow(dc), events = sum(dc$late_noaf),
                  exposed_n = sum(dc$ct_effusion_pos == 1),
                  exposed_events = sum(dc$late_noaf == 1 & dc$ct_effusion_pos == 1),
                  unexposed_n = sum(dc$ct_effusion_pos == 0),
                  unexposed_events = sum(dc$late_noaf == 1 & dc$ct_effusion_pos == 0),
                  OR = exp(b), LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se),
                  p = s["ct_effusion_pos", "Pr(>|z|)"], stringsAsFactors = FALSE)
res$OR_CI <- sprintf("%.3f (%.3f-%.3f)", res$OR, res$LCL, res$UCL)
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
write.csv(res, file.path(OUT_DIR, "cxr_201_noaf_after24.csv"), row.names = FALSE)
print(res)