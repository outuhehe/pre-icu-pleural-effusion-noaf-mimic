# make_noaf_forest.R
# Grouped forest plot for NOAF models (Figure 3). Base R graphics; cross-platform.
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
  list(type = "row", label = "NOAF after 24 h", r = get_row(after24, "noaf_after24_los24")),
  list(type = "sub", text = "Sensitivity analyses"),
  list(type = "row", label = "Prior-admission-only comorbidities", r = get_row(prior, "Prior-admission-only comorbidities")),
  list(type = "row", label = "Strict-positive exposure", r = get_row(mimic, "strict_positive")),
  list(type = "row", label = "Excluding CHF (index admission)", r = get_row(excl, "excl_chf")),
  list(type = "row", label = "Excluding malignancy (index admission)", r = get_row(excl, "excl_malignancy")),
  list(type = "row", label = "Excluding valvular disease (index admission)", r = get_row(sens208, "Excluding valvular disease")),
  list(type = "row", label = "Excluding age >=80 years", r = get_row(sens208, "Excluding age >=80")),
  list(type = "row", label = "Age as restricted cubic spline", r = get_row(sens208, "Age modeled as restricted cubic spline")),
  list(type = "row", label = "Excluding pre-ICU AKI", r = get_row(mimic, "excl_pre_icu_aki")),
  list(type = "row", label = "AF diagnosis code (current admission)", r = get_row(mimic, "af_icd_current")),
  list(type = "row", label = "Excluding cardiac ICU", r = get_row(mimic, "excl_cardiac_unit")),
  list(type = "row", label = "AF or atrial flutter as outcome", r = get_row(mimic, "af_or_flutter")),
  list(type = "row", label = "Including ESRD or pre-ICU RRT", r = get_row(mimic, "incl_esrd")),
  list(type = "group", text = "eICU-CRD"),
  list(type = "sub", text = "Direction validation"),
  list(type = "row", label = "Adjusted model", r = get_row(eicu, "adjusted"))
)

w <- 2000; h <- 1860
out <- file.path(out_dir, "cxr_noaf_forest.png")
if (capabilities("cairo")) {
  png(out, width = w, height = h, res = 72, type = "cairo")
} else {
  png(out, width = w, height = h, res = 72)
}
par(mar = c(0, 0, 0, 0))
plot(0, 0, type = "n", xlim = c(0, w), ylim = c(h, 0), axes = FALSE, xlab = "", ylab = "", xaxs = "i", yaxs = "i")

leftX <- 40; leftW <- 730
x0 <- 800; x1 <- 1480
orX <- 1535; orW <- 430
top <- 95
y <- top
minVal <- 0.7; maxVal <- 3.5
logMin <- log(minVal); logMax <- log(maxVal)
map_x <- function(v) x0 + ((log(v) - logMin) / (logMax - logMin)) * (x1 - x0)

text(x = leftX, y = 70, "Analysis", adj = c(0, 0.5), cex = 27 / 12, font = 2)
text(x = orX + orW / 2, y = 70, "OR (95% CI)", adj = c(0.5, 0.5), cex = 27 / 12, font = 2)

for (it in items) {
  if (it$type == "group") {
    y <- y + 58
    text(leftX, y - 20, it$text, adj = c(0, 0.5), cex = 27 / 12, font = 2)
    segments(leftX, y + 8, w - 40, y + 8, col = "gray60", lwd = 2)
    y <- y + 10
  } else if (it$type == "sub") {
    y <- y + 50
    text(leftX + 25, y - 16, it$text, adj = c(0, 0.5), cex = 25 / 12, font = 2)
    y <- y + 2
  } else {
    y <- y + 64
    yy <- y - 30
    r <- it$r
    orv <- as.numeric(r$OR); lcl <- as.numeric(r$LCL); ucl <- as.numeric(r$UCL)
    text(leftX + 55, yy, it$label, adj = c(0, 0.5), cex = 26 / 12, font = 1)
    xl <- map_x(lcl); xu <- map_x(ucl); xp <- map_x(orv)
    segments(xl, yy, xu, yy, lwd = 2)
    segments(xl, yy - 8, xl, yy + 8, lwd = 2)
    segments(xu, yy - 8, xu, yy + 8, lwd = 2)
    rect(xp - 7, yy - 7, xp + 7, yy + 7, col = "black", border = "black")
    txt <- sprintf("%.3f (%.3f-%.3f)", orv, lcl, ucl)
    text(orX + orW / 2, yy, txt, adj = c(0.5, 0.5), cex = 26 / 12)
  }
}

yAxis <- y + 38
refX <- map_x(1.0)
segments(refX, top + 45, refX, yAxis, col = "gray50", lwd = 2, lty = 2)
segments(x0, yAxis, x1, yAxis, lwd = 3)
ticks <- c(0.7, 0.8, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0, 3.5)
for (t in ticks) {
  xt <- map_x(t)
  segments(xt, yAxis, xt, yAxis + 8, lwd = 2)
  tickText <- if (t == 1.0) "1.0" else format(t, digits = 3, trim = TRUE)
  text(xt, yAxis + 27, tickText, adj = c(0.5, 0.5), cex = 22 / 12)
}
text((x0 + x1) / 2, yAxis + 96, "Odds ratio (log scale)", adj = c(0.5, 0.5), cex = 22 / 12)
text(x0 - 10, yAxis + 58, "Lower odds of NOAF", adj = c(0, 0.5), cex = 22 / 12)
text(x1, yAxis + 58, "Higher odds of NOAF", adj = c(1, 0.5), cex = 22 / 12)
dev.off()
cat("Wrote", out, "\n")