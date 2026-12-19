# 199_noaf_ct_size.R
# NOAF by CT effusion size category (none, small, moderate, large), adjusted
# for information available at ICU admission.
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
d$ct_size <- factor(d$ct_size, levels = c("none", "small", "moderate", "large", "unknown"))
d <- d[d$ct_size %in% c("none", "small", "moderate", "large"), , drop = FALSE]
d$size_ord <- as.integer(d$ct_size) - 1L

covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")
vars <- c("af_icu", "ct_size", covars)
dc <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
cat("CT size cohort n:", nrow(dc), "events:", sum(dc$af_icu), "\n")

fit <- glm(as.formula(paste0("af_icu ~ ct_size + ",
                             paste(covars, collapse = " + "))),
           data = dc, family = binomial)
s <- summary(fit)$coefficients
rows <- list()
for (lv in c("small", "moderate", "large")) {
  nm <- paste0("ct_size", lv)
  b <- s[nm, "Estimate"]; se <- s[nm, "Std. Error"]
  rows[[length(rows) + 1]] <- data.frame(
    group = lv, n = sum(dc$ct_size == lv), events = sum(dc$af_icu[dc$ct_size == lv]),
    OR = exp(b), LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se),
    p = s[nm, "Pr(>|z|)"], stringsAsFactors = FALSE)
}
res <- do.call(rbind, rows)
res$OR_CI <- sprintf("%.3f (%.3f-%.3f)", res$OR, res$LCL, res$UCL)
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
write.csv(res, file.path(OUT_DIR, "cxr_199_noaf_ct_size_models.csv"), row.names = FALSE)
print(res)

fit_t <- glm(as.formula(paste0("af_icu ~ size_ord + ",
                               paste(covars, collapse = " + "))),
             data = dc, family = binomial)
st <- summary(fit_t)$coefficients
cat("p_trend:", formatC(st["size_ord", "Pr(>|z|)"], format = "e", digits = 3),
    "OR_per_step:", round(exp(st["size_ord", "Estimate"]), 3), "\n")
cat("n:", nrow(dc), "events:", sum(dc$af_icu), "\n")
tr <- data.frame(n = nrow(dc), events = sum(dc$af_icu),
                 OR_per_step = exp(st["size_ord", "Estimate"]),
                 LCL = exp(st["size_ord", "Estimate"] - 1.96 * st["size_ord", "Std. Error"]),
                 UCL = exp(st["size_ord", "Estimate"] + 1.96 * st["size_ord", "Std. Error"]),
                 p_trend = st["size_ord", "Pr(>|z|)"], stringsAsFactors = FALSE)
write.csv(tr, file.path(OUT_DIR, "cxr_199_noaf_ct_size_trend.csv"), row.names = FALSE)
print(tr)