# 220_noaf_extra_sens.R
# Additional sensitivity analyses: exclusion of infection as principal
# diagnosis and cause-specific Cox model for time to NOAF.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
library(survival)

d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
e <- read.csv(file.path(OUT_DIR, "cxr_206_noaf_cov_extra.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- merge(d, e, by = "stay_id", all.x = TRUE, sort = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]
stopifnot(nrow(d) == 4791L, sum(d$af_icu) == 686L)
d <- add_noaf_covariates(d)

covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")

# 1. Exclude infection as the principal diagnosis group.
d_inf <- d[d$dx_group != "infection", , drop = FALSE]
inf_res <- noaf_fit_logit(d_inf, "af_icu", "excl_infection_principal_dx",
                          expvar = "ct_effusion_pos", adjusted = TRUE,
                          covars = covars)
write.csv(inf_res, file.path(OUT_DIR, "cxr_220_noaf_infection_sens.csv"),
          row.names = FALSE)

# 2. Cause-specific Cox model, censoring at ICU discharge or death.
d$intime <- as.POSIXct(d$intime, tz = "UTC")
d$outtime <- as.POSIXct(d$outtime, tz = "UTC")
d$los_hr <- as.numeric(difftime(d$outtime, d$intime, units = "hours"))
d$event_time <- ifelse(d$af_icu == 1, d$af_hours_from_intime, d$los_hr)
d$event_time[is.na(d$event_time) | d$event_time < 0.01] <- 0.01
vars <- c("event_time", "af_icu", "ct_effusion_pos", covars)
d <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
d$ct_effusion_pos <- as.integer(d$ct_effusion_pos)
d$af_icu <- as.integer(d$af_icu)
f <- as.formula(paste0("Surv(event_time, af_icu) ~ ct_effusion_pos + ",
                       paste(covars, collapse = " + ")))
m <- coxph(f, data = d, ties = "efron")
co <- summary(m)$coefficients
coef_ci <- summary(m)$conf.int
b <- co["ct_effusion_pos", "coef"]
se <- co["ct_effusion_pos", "se(coef)"]
p <- co["ct_effusion_pos", "Pr(>|z|)"]
cox_res <- data.frame(
  model = "cause_specific_cox_primary_adjustment",
  outcome = "time_to_noaf_icu",
  n = nrow(d),
  events = sum(d$af_icu == 1),
  HR = exp(b),
  LCL = exp(b - 1.96 * se),
  UCL = exp(b + 1.96 * se),
  p = p,
  person_hours = sum(d$event_time),
  stringsAsFactors = FALSE
)
write.csv(cox_res, file.path(OUT_DIR, "cxr_220_noaf_cox.csv"),
          row.names = FALSE)

cat("Infection exclusion:\n")
print(inf_res[, c("model", "n", "events", "OR", "LCL", "UCL", "p")])
cat("Cause-specific Cox:\n")
print(cox_res)
cat("Wrote out/cxr_220_noaf_infection_sens.csv\n")
cat("Wrote out/cxr_220_noaf_cox.csv\n")