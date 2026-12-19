# 208_noaf_age_valve_sens.R
# Sensitivity analyses for valvular heart disease and age.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
suppressPackageStartupMessages(library(splines))

d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
e <- read.csv(file.path(OUT_DIR, "cxr_206_noaf_cov_extra.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- merge(d, e, by = "stay_id", all.x = TRUE, sort = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]

race <- toupper(as.character(d$race))
d$race4 <- ifelse(grepl("WHITE", race), "White",
           ifelse(grepl("BLACK", race), "Black",
           ifelse(grepl("HISPANIC|LATINO", race), "Hispanic", "Other")))
d$race4 <- factor(d$race4, levels = c("White", "Black", "Hispanic", "Other"))
d$female <- as.integer(toupper(as.character(d$gender)) == "F")
d$first_careunit <- factor(as.character(d$first_careunit))
d$scr_baseline <- as.numeric(d$scr_baseline)
d$age <- as.numeric(d$age)
d$apsiii <- as.numeric(d$apsiii)
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
d <- add_noaf_covariates(d)

covars <- c("age", "female", "race4", "apsiii", "admission_type",
            "first_careunit", "scr_baseline")
allvars <- c("af_icu", "ct_effusion_pos", covars)
dc <- d[complete.cases(d[, allvars, drop = FALSE]), , drop = FALSE]
cat("Analytic n:", nrow(dc), "events:", sum(dc$af_icu),
    "valvular:", sum(dc$valvular == 1), "age>=80:", sum(dc$age >= 80), "\n")

fit_or <- function(dd, cv, expvar = "ct_effusion_pos", out = "af_icu") {
  f <- as.formula(paste0(out, " ~ ", expvar, " + ", paste(cv, collapse = " + ")))
  m <- glm(f, data = dd, family = binomial())
  s <- summary(m)$coefficients
  b <- s[expvar, "Estimate"]; se <- s[expvar, "Std. Error"]
  list(n = nrow(dd), events = sum(dd[[out]]),
       e1 = sum(dd[[out]][dd[[expvar]] == 1] == 1),
       n1 = sum(dd[[expvar]] == 1),
       OR = exp(b), LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se),
       p = s[expvar, "Pr(>|z|)"])
}

mk <- function(label, r) {
  data.frame(label = label, n = r$n, events = r$events,
             exposed_n = r$n1, exposed_events = r$e1,
             OR = r$OR, LCL = r$LCL, UCL = r$UCL, p = r$p,
             stringsAsFactors = FALSE)
}

rows <- list()
rows[[1]] <- mk("Main model (all)", fit_or(dc, covars))
rows[[2]] <- mk("Excluding valvular disease",
                fit_or(dc[dc$valvular == 0, , drop = FALSE], covars))
rows[[3]] <- mk("Valvular disease only",
                fit_or(dc[dc$valvular == 1, , drop = FALSE], covars))
rows[[4]] <- mk("Excluding age >=80",
                fit_or(dc[dc$age < 80, , drop = FALSE], covars))
rows[[5]] <- mk("Age <65 only",
                fit_or(dc[dc$age < 65, , drop = FALSE], covars))
rows[[6]] <- mk("Age >=65 only",
                fit_or(dc[dc$age >= 65, , drop = FALSE], covars))

res <- do.call(rbind, rows)
res$OR_CI <- sprintf("%.3f (%.3f-%.3f)", res$OR, res$LCL, res$UCL)
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
print(res[, c("label", "n", "events", "exposed_n", "exposed_events", "OR_CI", "p_fmt")],
      row.names = FALSE)
write.csv(res, file.path(OUT_DIR, "cxr_208_noaf_age_valve_sens.csv"),
          row.names = FALSE)

# Interaction P for valvular disease and for age >=80.
p_int <- function(sg, cv) {
  dd <- dc
  dd$sg <- as.integer(sg)
  f <- as.formula(paste0("af_icu ~ ct_effusion_pos * sg + ", paste(cv, collapse = " + ")))
  m <- glm(f, data = dd, family = binomial())
  s <- summary(m)$coefficients
  s["ct_effusion_pos:sg", "Pr(>|z|)"]
}

p_valve <- p_int(dc$valvular, covars)
p_age80 <- p_int(dc$age >= 80, setdiff(covars, "age"))
cat("\nP interaction valvular:", formatC(p_valve, format = "e", digits = 3), "\n")
cat("P interaction age >=80:", formatC(p_age80, format = "e", digits = 3), "\n")

int_out <- data.frame(
  term = c("valvular disease", "age >=80 years"),
  p_interaction = c(p_valve, p_age80), stringsAsFactors = FALSE)
write.csv(int_out, file.path(OUT_DIR, "cxr_208_noaf_age_valve_interaction.csv"),
          row.names = FALSE)

# Non-linearity check for age: 3-knot restricted cubic spline vs linear.
m_lin <- glm(as.formula(paste0("af_icu ~ ct_effusion_pos + age + ",
                               paste(setdiff(covars, "age"), collapse = " + "))),
             data = dc, family = binomial())
m_ns <- glm(as.formula(paste0("af_icu ~ ct_effusion_pos + ns(age, df = 3) + ",
                              paste(setdiff(covars, "age"), collapse = " + "))),
            data = dc, family = binomial())
lr <- anova(m_lin, m_ns, test = "Chisq")
cat("\nAge non-linearity LRT:\n")
print(lr)
p_nl <- lr[2, "Pr(>Chi)"]
cat("P non-linearity:", formatC(p_nl, format = "e", digits = 3), "\n")
write.csv(data.frame(comparison = "linear vs ns(age,3)", p = p_nl),
          file.path(OUT_DIR, "cxr_208_noaf_age_nonlinear.csv"),
          row.names = FALSE)

# Exposure OR when age enters as a restricted cubic spline.
s_ns <- summary(m_ns)$coefficients
b_ns <- s_ns["ct_effusion_pos", "Estimate"]
se_ns <- s_ns["ct_effusion_pos", "Std. Error"]
p_ns <- s_ns["ct_effusion_pos", "Pr(>|z|)"]
sp <- data.frame(
  label = "Age modeled as restricted cubic spline",
  n = nrow(dc), events = sum(dc$af_icu),
  OR = exp(b_ns), LCL = exp(b_ns - 1.96 * se_ns), UCL = exp(b_ns + 1.96 * se_ns),
  p = p_ns, stringsAsFactors = FALSE)
sp$OR_CI <- sprintf("%.3f (%.3f-%.3f)", sp$OR, sp$LCL, sp$UCL)
sp$p_fmt <- formatC(sp$p, format = "e", digits = 3)
print(sp[, c("label", "n", "events", "OR_CI", "p_fmt")], row.names = FALSE)
sp2 <- sp
sp2$exposed_n <- NA_real_
sp2$exposed_events <- NA_real_
sp2 <- sp2[, c("label", "n", "events", "exposed_n", "exposed_events",
               "OR", "LCL", "UCL", "p", "OR_CI", "p_fmt")]
write.csv(rbind(res, sp2),
          file.path(OUT_DIR, "cxr_208_noaf_age_valve_sens.csv"),
          row.names = FALSE)
cat("Wrote 208 outputs.\n")