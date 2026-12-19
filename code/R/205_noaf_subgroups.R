# 205_noaf_subgroups.R
# Exploratory subgroup analyses for the adjusted MIMIC-IV NOAF model.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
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
vars <- c("af_icu", "ct_effusion_pos", covars)
d <- d[complete.cases(d[, vars, drop = FALSE]), , drop = FALSE]
cat("Analytic n:", nrow(d), "events:", sum(d$af_icu), "\n")

fit_stratum <- function(dd, exclude) {
  dd <- droplevels(dd)
  if (nrow(dd) < 20 || length(unique(dd$ct_effusion_pos)) < 2 || sum(dd$af_icu) == 0) {
    return(data.frame(n = nrow(dd), events = sum(dd$af_icu), OR = NA_real_,
                      LCL = NA_real_, UCL = NA_real_, p = NA_real_))
  }
  cv <- setdiff(covars, exclude)
  cv <- cv[vapply(cv, function(v) !is.factor(dd[[v]]) || nlevels(dd[[v]]) >= 2, logical(1))]
  f <- as.formula(paste0("af_icu ~ ct_effusion_pos + ", paste(cv, collapse = " + ")))
  m <- tryCatch(glm(f, data = dd, family = binomial()),
                error = function(e) NULL)
  if (is.null(m)) {
    return(data.frame(n = nrow(dd), events = sum(dd$af_icu), OR = NA_real_,
                      LCL = NA_real_, UCL = NA_real_, p = NA_real_))
  }
  s <- summary(m)$coefficients
  if (!("ct_effusion_pos" %in% rownames(s))) {
    return(data.frame(n = nrow(dd), events = sum(dd$af_icu), OR = NA_real_,
                      LCL = NA_real_, UCL = NA_real_, p = NA_real_))
  }
  b <- s["ct_effusion_pos", "Estimate"]
  se <- s["ct_effusion_pos", "Std. Error"]
  p <- s["ct_effusion_pos", "Pr(>|z|)"]
  data.frame(n = nrow(dd), events = sum(dd$af_icu), OR = exp(b),
             LCL = exp(b - 1.96 * se), UCL = exp(b + 1.96 * se), p = p,
             stringsAsFactors = FALSE)
}

fit_interaction <- function(sg, exclude) {
  dd <- droplevels(d)
  dd$sg <- as.integer(sg)
  cv <- setdiff(covars, exclude)
  cv <- cv[vapply(cv, function(v) !is.factor(dd[[v]]) || nlevels(dd[[v]]) >= 2, logical(1))]
  f <- as.formula(paste0("af_icu ~ ct_effusion_pos * sg + ", paste(cv, collapse = " + ")))
  m <- glm(f, data = dd, family = binomial())
  s <- summary(m)$coefficients
  term <- "ct_effusion_pos:sg"
  if (!(term %in% rownames(s))) return(NA_real_)
  s[term, "Pr(>|z|)"]
}

specs <- list(
  list(group = "Age", exclude = "age",
       levels = list(
         list(label = "<65 years", idx = d$age < 65),
         list(label = ">=65 years", idx = d$age >= 65))),
  list(group = "Sex", exclude = "female",
       levels = list(
         list(label = "Male", idx = d$female == 0),
         list(label = "Female", idx = d$female == 1))),
  list(group = "CHF", exclude = "chf",
       levels = list(
         list(label = "No CHF", idx = d$chf == 0),
         list(label = "CHF", idx = d$chf == 1))),
  list(group = "CKD", exclude = "ckd",
       levels = list(
         list(label = "No CKD", idx = d$ckd == 0),
         list(label = "CKD", idx = d$ckd == 1))),
  list(group = "Malignancy", exclude = "malignancy",
       levels = list(
         list(label = "No malignancy", idx = d$malignancy == 0),
         list(label = "Malignancy", idx = d$malignancy == 1))),
  list(group = "Valvular heart disease", exclude = "valvular",
       levels = list(
         list(label = "No valvular disease", idx = d$valvular == 0),
         list(label = "Valvular disease", idx = d$valvular == 1))),
  list(group = "Admission type", exclude = "admission_type",
       levels = list(
         list(label = "Emergency/urgent", idx = as.character(d$admission_type) == "Emergency/urgent"),
         list(label = "Elective or other", idx = as.character(d$admission_type) != "Emergency/urgent"))),
  list(group = "Race/ethnicity", exclude = "race4",
       levels = list(
         list(label = "White", idx = d$race4 == "White"),
         list(label = "Non-White", idx = d$race4 != "White")))
)

out <- list()
for (sp in specs) {
  if (sp$group == "Admission type") {
    sg <- as.integer(as.character(d$admission_type) == "Emergency/urgent")
  } else if (sp$group == "Race/ethnicity") {
    sg <- as.integer(d$race4 == "White")
  } else if (sp$group == "Age") {
    sg <- as.integer(d$age >= 65)
  } else if (sp$group == "Sex") {
    sg <- d$female
  } else if (sp$group == "CHF") {
    sg <- d$chf
  } else if (sp$group == "CKD") {
    sg <- d$ckd
  } else if (sp$group == "Malignancy") {
    sg <- d$malignancy
  } else if (sp$group == "Valvular heart disease") {
    sg <- d$valvular
  }
  p_int <- fit_interaction(sg, sp$exclude)
  for (lv in sp$levels) {
    r <- fit_stratum(d[lv$idx, , drop = FALSE], sp$exclude)
    out[[length(out) + 1]] <- data.frame(
      group = sp$group, level = lv$label,
      n = r$n, events = r$events,
      OR = r$OR, LCL = r$LCL, UCL = r$UCL, p = r$p,
      p_interaction = p_int, stringsAsFactors = FALSE)
  }
}
res <- do.call(rbind, out)
res$OR_CI <- sprintf("%.3f (%.3f-%.3f)", res$OR, res$LCL, res$UCL)
res$p_fmt <- formatC(res$p, format = "e", digits = 3)
res$p_int_fmt <- formatC(res$p_interaction, format = "e", digits = 3)
write.csv(res, file.path(OUT_DIR, "cxr_205_noaf_subgroups.csv"), row.names = FALSE)
print(res[, c("group", "level", "n", "events", "OR_CI", "p_fmt", "p_int_fmt")], row.names = FALSE)
cat("Wrote out/cxr_205_noaf_subgroups.csv\n")