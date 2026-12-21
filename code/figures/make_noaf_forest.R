# make_noaf_forest.R
# Publication-size grouped forest plot for NOAF models (Figure 3).
# Canvas: 180 mm at 300 dpi = 2126 px wide. All text >= 8 pt.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
out_dir <- file.path(PROJ, "out")
rd <- function(name) read.csv(file.path(out_dir, name), stringsAsFactors = FALSE, check.names = FALSE)
mimic <- rd("cxr_194_ct_noaf_models.csv")
eicu <- rd("cxr_197_eicu_noaf_models.csv")
excl <- rd("cxr_200_noaf_excl_comorb.csv")
after24 <- rd("cxr_201_noaf_after24.csv")
early24 <- rd("cxr_202_noaf_early24.csv")
sens208 <- rd("cxr_208_noaf_age_valve_sens.csv")
prior <- rd("cxr_215_noaf_prior_comorb_model.csv")
altdef <- rd("cxr_221_noaf_altdef_7d.csv")

get_row <- function(src, key) {
  hit <- rep(FALSE, nrow(src))
  if ("model" %in% names(src)) hit <- hit | (src$model == key)
  if ("label" %in% names(src)) hit <- hit | (src$label == key)
  idx <- which(hit)
  if (length(idx) == 0) stop(paste("Missing model row:", key))
  src[idx[1], , drop = FALSE]
}

items <- list(
  list(type = "group", text = "MIMIC-IV"),
  list(type = "sub", text = "Primary analysis"),
  list(type = "row", label = "Crude model", r = get_row(mimic, "crude")),
  list(type = "row", label = "Adjusted model (primary)", r = get_row(mimic, "adjusted")),
  list(type = "sub", text = "Timing of NOAF"),
  list(type = "row", label = "NOAF within 24 h", r = get_row(early24, "noaf_24h_adjusted")),
  list(type = "row", label = "NOAF within 48 h", r = get_row(mimic, "noaf_48h")),
  list(type = "row", label = "NOAF within 7 days", r = get_row(mimic, "noaf_7d")),
  list(type = "row", label = "NOAF after 24 h", r = get_row(after24, "noaf_after24_los24")),
  list(type = "sub", text = "Sensitivity analyses"),
  list(type = "row", label = "Prior-admission-only comorbidities", r = get_row(prior, "Prior-admission-only comorbidities")),
  list(type = "row", label = "Strict-positive exposure", r = get_row(mimic, "strict_positive")),
  list(type = "row", label = "Alternative 7-day NOAF definition", r = get_row(altdef, "alt_noaf_def_7d")),
  list(type = "row", label = "Excluding CHF (index admission)", r = get_row(excl, "excl_chf")),
  list(type = "row", label = "Excluding malignancy (index admission)", r = get_row(excl, "excl_malignancy")),
  list(type = "row", label = "Excluding valvular disease (index admission)", r = get_row(sens208, "Excluding valvular disease")),
  list(type = "row", label = "Excluding age 80 years or older", r = get_row(sens208, "Excluding age >=80")),
  list(type = "row", label = "Age as restricted cubic spline", r = get_row(sens208, "Age modeled as restricted cubic spline")),
  list(type = "row", label = "Excluding pre-ICU AKI", r = get_row(mimic, "excl_pre_icu_aki")),
  list(type = "row", label = "AF diagnosis code (current admission)", r = get_row(mimic, "af_icd_current")),
  list(type = "row", label = "Excluding cardiac ICU", r = get_row(mimic, "excl_cardiac_unit")),
  list(type = "row", label = "AF or atrial flutter as outcome", r = get_row(mimic, "af_or_flutter")),
  list(type = "row", label = "Including ESRD or pre-ICU RRT", r = get_row(mimic, "incl_esrd")),
  list(type = "group", text = "eICU-CRD"),
  list(type = "sub", text = "External consistency analysis"),
  list(type = "row", label = "Adjusted model", r = get_row(eicu, "adjusted"))
)

W <- 2126; H <- 1980; RES <- 300
out <- file.path(out_dir, "cxr_noaf_forest.png")
if (capabilities("cairo")) {
  png(out, width = W, height = H, res = RES, type = "cairo", bg = "white")
} else {
  png(out, width = W, height = H, res = RES, bg = "white")
}
par(mar = c(0, 0, 0, 0), family = "sans")
plot(0, 0, type = "n", xlim = c(0, W), ylim = c(H, 0), axes = FALSE,
     xlab = "", ylab = "", xaxs = "i", yaxs = "i")

leftX <- 50; labelX <- 100
x0 <- 830; x1 <- 1520
orX <- 1545; orW <- 390
top <- 115
minVal <- 0.7; maxVal <- 3.5
logMin <- log(minVal); logMax <- log(maxVal)
map_x <- function(v) x0 + ((log(v) - logMin) / (logMax - logMin)) * (x1 - x0)

text(leftX, 74, "Analysis", adj = c(0, 0.5), cex = 9.0 / 12, font = 2)
text(orX + orW / 2, 74, "OR (95% CI)", adj = c(0.5, 0.5), cex = 9.0 / 12, font = 2)

y <- top
for (it in items) {
  if (it$type == "group") {
    y <- y + 58
    text(leftX, y, it$text, adj = c(0, 0.5), cex = 9.2 / 12, font = 2)
    segments(leftX, y + 16, W - 55, y + 16, col = "gray60", lwd = 1.5)
    y <- y + 18
  } else if (it$type == "sub") {
    y <- y + 60
    text(leftX + 25, y, it$text, adj = c(0, 0.5), cex = 8.9 / 12, font = 2)
  } else {
    y <- y + 64
    r <- it$r
    orv <- as.numeric(r$OR); lcl <- as.numeric(r$LCL); ucl <- as.numeric(r$UCL)
    text(labelX, y, it$label, adj = c(0, 0.5), cex = 8.7 / 12, font = 1)
    xl <- map_x(lcl); xu <- map_x(ucl); xp <- map_x(orv)
    segments(xl, y, xu, y, lwd = 2.8)
    segments(xl, y - 9, xl, y + 9, lwd = 2.8)
    segments(xu, y - 9, xu, y + 9, lwd = 2.8)
    rect(xp - 7, y - 7, xp + 7, y + 7, col = "black", border = "black", lwd = 2.8)
    txt <- sprintf("%.3f (%.3f\u2013%.3f)", orv, lcl, ucl)
    text(orX + orW / 2, y, txt, adj = c(0.5, 0.5), cex = 8.8 / 12)
  }
}

yAxis <- y + 42
refX <- map_x(1.0)
segments(refX, 100, refX, yAxis, col = "gray50", lwd = 1.4, lty = 2)
segments(x0, yAxis, x1, yAxis, lwd = 2)
ticks <- c(0.7, 0.8, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0, 3.5)
for (t in ticks) {
  xt <- map_x(t)
  segments(xt, yAxis, xt, yAxis + 9, lwd = 1.5)
  tickText <- if (t == 1.0) "1.0" else format(t, digits = 3, trim = TRUE)
  text(xt, yAxis + 32, tickText, adj = c(0.5, 0.5), cex = 8.4 / 12)
}
text((x0 + x1) / 2, yAxis + 104, "Odds ratio (log scale)", adj = c(0.5, 0.5), cex = 8.5 / 12)
text(x0 - 10, yAxis + 64, "Lower odds of NOAF", adj = c(0, 0.5), cex = 8.5 / 12)
text(x1, yAxis + 64, "Higher odds of NOAF", adj = c(1, 0.5), cex = 8.5 / 12)
dev.off()
cat("Wrote", out, "\n")

