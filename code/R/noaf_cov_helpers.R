# noaf_cov_helpers.R
# Shared derivations for ICU-admission-available covariates. ASCII only.
# Collapse sparse admission types and ICU care units to stable categories.

add_noaf_covariates <- function(d) {
  race <- toupper(as.character(d$race))
  d$race4 <- ifelse(grepl("WHITE", race), "White",
             ifelse(grepl("BLACK", race), "Black",
             ifelse(grepl("HISPANIC|LATINO", race), "Hispanic", "Other")))
  d$race4 <- factor(d$race4, levels = c("White", "Black", "Hispanic", "Other"))
  d$female <- as.integer(toupper(as.character(d$gender)) == "F")
  at <- toupper(as.character(d$admission_type))
  adm <- ifelse(grepl("EMERGENCY|EW EMER|URGENT", at), "Emergency/urgent",
         ifelse(grepl("ELECTIVE", at), "Elective", "Other"))
  d$admission_type <- factor(adm)
  d$admission_type <- relevel(d$admission_type, ref = "Emergency/urgent")
  fc <- as.character(d$first_careunit)
  cu <- ifelse(grepl("MICU", fc), "MICU",
        ifelse(grepl("SICU", fc), "SICU",
        ifelse(grepl("CVICU|Coronary|Cardiac", fc), "Cardiac ICU", "Other")))
  d$first_careunit <- factor(cu)
  d$first_careunit <- relevel(d$first_careunit, ref = "MICU")
  d$scr_baseline <- as.numeric(d$scr_baseline)
  d$apsiii <- as.numeric(d$apsiii)
  d
}

# E-value for an odds ratio on the risk-ratio approximation scale.
# Symmetric for protective ORs: OR < 1 is replaced by 1 / OR.
noaf_evalue <- function(or) {
  vapply(or, function(x) {
    if (is.na(x) || x <= 0) return(NA_real_)
    if (x < 1) x <- 1 / x
    x + sqrt(x * (x - 1))
  }, numeric(1))
}

# E-value for the confidence limit nearest the null; a limit at or below 1
# maps to 1 (no evidence against the null).
noaf_evalue_ci <- function(lcl) {
  vapply(lcl, function(x) {
    if (is.na(x) || x <= 1) return(1)
    noaf_evalue(x)
  }, numeric(1))
}

# Logistic model for a binary outcome and binary exposure with optional
# complete-case covariate adjustment. Returns the same row shape used by the
# MIMIC-IV model script.
noaf_fit_logit <- function(dd, outcome, label, expvar = "ct_effusion_pos",
                           adjusted = TRUE, covars = character(0)) {
  vars <- if (adjusted) c(outcome, expvar, covars) else c(outcome, expvar)
  dd <- dd[complete.cases(dd[, vars, drop = FALSE]), , drop = FALSE]
  dd[[outcome]] <- as.integer(dd[[outcome]])
  n <- nrow(dd)
  ev <- sum(dd[[outcome]] == 1)
  n1 <- sum(dd[[expvar]] == 1)
  e1 <- sum(dd[[outcome]][dd[[expvar]] == 1] == 1)
  n0 <- sum(dd[[expvar]] == 0)
  e0 <- sum(dd[[outcome]][dd[[expvar]] == 0] == 1)
  f <- as.formula(paste0(outcome, " ~ ", expvar,
                         if (adjusted) paste0(" + ", paste(covars, collapse = " + ")) else ""))
  m <- glm(f, data = dd, family = binomial())
  co <- summary(m)$coefficients
  b <- co[expvar, "Estimate"]
  se <- co[expvar, "Std. Error"]
  p <- co[expvar, "Pr(>|z|)"]
  data.frame(model = label, outcome = outcome, n = n, events = ev,
             n0 = n0, e0 = e0, pct0 = 100 * e0 / n0,
             n1 = n1, e1 = e1, pct1 = 100 * e1 / n1,
             OR = exp(b), LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se), p = p,
             stringsAsFactors = FALSE)
}

# Standardized mean differences for continuous and binary baseline variables.
noaf_smd_cont <- function(x0, x1) {
  x0 <- x0[!is.na(x0)]
  x1 <- x1[!is.na(x1)]
  s <- sqrt((var(x0) + var(x1)) / 2)
  if (!is.finite(s) || s == 0) return(NA_real_)
  (mean(x1) - mean(x0)) / s
}

noaf_smd_bin <- function(p0, p1) {
  den <- sqrt((p0 * (1 - p0) + p1 * (1 - p1)) / 2)
  if (!is.finite(den) || den == 0) return(NA_real_)
  (p1 - p0) / den
}

# Liang-Zeger cluster-robust standard errors for a fitted glm object.
noaf_cluster_se <- function(fit, data, cluster_var) {
  X <- model.matrix(fit)
  mu <- fitted(fit)
  w <- as.numeric(mu * (1 - mu))
  u <- data[[all.vars(formula(fit))[1]]] - mu
  bread <- solve(crossprod(X, X * w))
  grp <- data[[cluster_var]]
  meat <- matrix(0, nrow = ncol(X), ncol = ncol(X))
  for (g in unique(grp)) {
    idx <- which(grp == g)
    sg <- crossprod(X[idx, , drop = FALSE], u[idx])
    meat <- meat + sg %*% t(sg)
  }
  V <- bread %*% meat %*% bread
  G <- length(unique(grp))
  corr <- (G / (G - 1)) * ((nrow(data) - 1) / (nrow(data) - ncol(X)))
  list(se = sqrt(diag(V) * corr), n_clusters = G, corr = corr)
}

# Right-continuous step-function value at time t.
noaf_step_at <- function(curve, t) {
  idx <- which(curve$time <= t)
  if (length(idx) == 0) return(0)
  curve$est[max(idx)]
}