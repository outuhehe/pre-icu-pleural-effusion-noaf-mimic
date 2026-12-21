# 197_eicu_noaf_models.R
# eICU external consistency logistic models: diagnosis-based PE and NOAF.
# Includes hospital-clustered robust standard errors as a sensitivity analysis.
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
d$age <- as.numeric(d$age)
d$apachescore <- as.numeric(d$apachescore)
d$scr_baseline <- as.numeric(d$scr_baseline)

vars <- c("noaf", "exp_group", "age", "female", "race4", "chf", "copd", "ckd",
          "diabetes", "hypertension", "cad_mi", "valvular",
          "cirrhosis", "malignancy", "immunosupp", "apachescore", "scr_baseline")
dc <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
stopifnot(nrow(dc) == 125063L, sum(dc$noaf) == 10708L)

cat("eICU all n:", nrow(d), "events:", sum(d$noaf), "\n")
cat("eICU complete n:", nrow(dc), "events:", sum(dc$noaf), "\n")

fit <- glm(noaf ~ exp_group + age + female + race4 + chf + copd + ckd +
             diabetes + hypertension + cad_mi + valvular + cirrhosis +
             malignancy + immunosupp + apachescore + scr_baseline,
           data = dc, family = binomial)
s <- summary(fit)$coefficients
b <- s["exp_group", "Estimate"]
se <- s["exp_group", "Std. Error"]
OR <- exp(b); LCL <- exp(b - 1.96 * se); UCL <- exp(b + 1.96 * se)
p <- s["exp_group", "Pr(>|z|)"]

crude <- glm(noaf ~ exp_group, data = dc, family = binomial)
sc <- summary(crude)$coefficients
bc <- sc["exp_group", "Estimate"]
sec <- sc["exp_group", "Std. Error"]

res <- data.frame(
  model = c("crude", "adjusted"),
  n = nrow(dc),
  events = sum(dc$noaf),
  exposed_n = sum(dc$exp_group == 1),
  exposed_events = sum(dc$noaf == 1 & dc$exp_group == 1),
  unexposed_n = sum(dc$exp_group == 0),
  unexposed_events = sum(dc$noaf == 1 & dc$exp_group == 0),
  OR = c(exp(bc), OR),
  LCL = c(exp(bc - 1.96 * sec), LCL),
  UCL = c(exp(bc + 1.96 * sec), UCL),
  p = c(sc["exp_group", "Pr(>|z|)"], p),
  stringsAsFactors = FALSE
)
res$OR_CI <- sprintf("%.3f (%.3f-%.3f)", res$OR, res$LCL, res$UCL)
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
write.csv(res, file.path(OUT_DIR, "cxr_197_eicu_noaf_models.csv"), row.names = FALSE)
print(res)

ev <- data.frame(model = "adjusted", OR = OR, LCL = LCL, UCL = UCL,
                 e_point = noaf_evalue(OR), e_lcl = noaf_evalue_ci(LCL))
write.csv(ev, file.path(OUT_DIR, "cxr_198_eicu_noaf_evalue.csv"), row.names = FALSE)
print(ev)

# Liang-Zeger cluster-robust SE by hospitalid.
cr <- noaf_cluster_se(fit, dc, "hospitalid")
G <- cr$n_clusters
se_cr <- cr$se["exp_group"]
b_cr <- b
OR_cr <- exp(b_cr); LCL_cr <- exp(b_cr - 1.96 * se_cr); UCL_cr <- exp(b_cr + 1.96 * se_cr)
p_cr <- 2 * pnorm(-abs(b_cr / se_cr))
cl <- data.frame(model = "adjusted_cluster_hospitalid", n = nrow(dc),
                 events = sum(dc$noaf), n_hospitals = G,
                 OR = OR_cr, LCL = LCL_cr, UCL = UCL_cr, p = p_cr,
                 se_model = se, se_cluster = se_cr,
                 se_ratio_cluster_vs_model = se_cr / se, stringsAsFactors = FALSE)
cl$OR_CI <- sprintf("%.3f (%.3f-%.3f)", cl$OR, cl$LCL, cl$UCL)
cl$p_fmt <- formatC(cl$p, format = "e", digits = 3)
write.csv(cl, file.path(OUT_DIR, "cxr_197_eicu_noaf_cluster.csv"), row.names = FALSE)
print(cl[, c("n_hospitals", "OR_CI", "p_fmt", "se_ratio_cluster_vs_model")],
      row.names = FALSE)