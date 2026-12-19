# make_noaf_subgroup_forest.R
# Exploratory subgroup forest plot for the MIMIC-IV NOAF model. Base R graphics.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
out_dir <- file.path(PROJ, "out")
in_csv <- file.path(out_dir, "cxr_205_noaf_subgroups.csv")
if (!file.exists(in_csv)) stop(paste("Missing subgroup CSV:", in_csv))
rows <- read.csv(in_csv, stringsAsFactors = FALSE, check.names = FALSE)

w <- 2240; h <- 1660
out <- file.path(out_dir, "cxr_noaf_subgroup_forest.png")
if (capabilities("cairo")) {
  png(out, width = w, height = h, res = 72, type = "cairo")
} else {
  png(out, width = w, height = h, res = 72)
}
par(mar = c(0, 0, 0, 0))
plot(0, 0, type = "n", xlim = c(0, w), ylim = c(h, 0), axes = FALSE, xlab = "", ylab = "", xaxs = "i", yaxs = "i")

subX <- 40; subW <- 500
nX <- 545; nW <- 230
evX <- 780; evW <- 150
x0 <- 980; x1 <- 1580
orX <- 1610; orW <- 360
pX <- 1985; pW <- 220
top <- 100
y <- top
minVal <- 0.6; maxVal <- 3.0
logMin <- log(minVal); logMax <- log(maxVal)
map_x <- function(v) x0 + ((log(v) - logMin) / (logMax - logMin)) * (x1 - x0)

text(subX, 70, "Subgroup", adj = c(0, 0.5), cex = 26 / 12, font = 2)
text(nX + nW / 2, 70, "No. of patients", adj = c(0.5, 0.5), cex = 26 / 12, font = 2)
text(evX + evW / 2, 70, "Events", adj = c(0.5, 0.5), cex = 26 / 12, font = 2)
text(orX + orW / 2, 70, "OR (95% CI)", adj = c(0.5, 0.5), cex = 26 / 12, font = 2)
text(pX + pW / 2, 70, "P interaction", adj = c(0.5, 0.5), cex = 26 / 12, font = 2)

groups <- list()
for (i in seq_len(nrow(rows))) {
  g <- as.character(rows$group[i])
  if (length(groups) == 0 || groups[[length(groups)]]$name != g) {
    groups[[length(groups) + 1]] <- list(name = g, p = as.character(rows$p_int_fmt[i]), idx = integer(0))
  }
  k <- length(groups)
  groups[[k]]$idx <- c(groups[[k]]$idx, i)
}

for (grp in groups) {
  y <- y + 46
  text(subX, y - 20, grp$name, adj = c(0, 0.5), cex = 26 / 12, font = 2)
  text(pX + pW / 2, y - 20, grp$p, adj = c(0.5, 0.5), cex = 25 / 12, font = 1)
  segments(subX, y + 4, w - 40, y + 4, col = "gray65", lwd = 2)
  y <- y + 8
  for (i in grp$idx) {
    y <- y + 56
    yy <- y - 28
    text(subX, yy, paste0("  ", rows$level[i]), adj = c(0, 0.5), cex = 25 / 12)
    text(nX + nW / 2, yy, as.character(rows$n[i]), adj = c(0.5, 0.5), cex = 25 / 12)
    text(evX + evW / 2, yy, as.character(rows$events[i]), adj = c(0.5, 0.5), cex = 25 / 12)
    orv <- as.numeric(rows$OR[i]); lcl <- as.numeric(rows$LCL[i]); ucl <- as.numeric(rows$UCL[i])
    xl <- map_x(lcl); xu <- map_x(ucl); xp <- map_x(orv)
    segments(xl, yy, xu, yy, lwd = 2)
    segments(xl, yy - 7, xl, yy + 7, lwd = 2)
    segments(xu, yy - 7, xu, yy + 7, lwd = 2)
    rect(xp - 6, yy - 6, xp + 6, yy + 6, col = "black", border = "black")
    txt <- sprintf("%.3f (%.3f-%.3f)", orv, lcl, ucl)
    text(orX + orW / 2, yy, txt, adj = c(0.5, 0.5), cex = 25 / 12)
  }
}

yAxis <- y + 34
refX <- map_x(1.0)
segments(refX, top + 50, refX, yAxis - 10, col = "gray50", lwd = 2, lty = 2)
segments(x0, yAxis, x1, yAxis, lwd = 3)
ticks <- c(0.6, 0.8, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0)
for (t in ticks) {
  xt <- map_x(t)
  segments(xt, yAxis, xt, yAxis + 8, lwd = 2)
  tickText <- if (t == 1.0) "1.0" else format(t, digits = 3, trim = TRUE)
  text(xt, yAxis + 27, tickText, adj = c(0.5, 0.5), cex = 21 / 12)
}
text((x0 + x1) / 2, yAxis + 94, "Odds ratio (log scale)", adj = c(0.5, 0.5), cex = 21 / 12)
text(x0 - 10, yAxis + 58, "Lower odds of NOAF", adj = c(0, 0.5), cex = 21 / 12)
text(x1, yAxis + 58, "Higher odds of NOAF", adj = c(1, 0.5), cex = 21 / 12)
dev.off()
cat("Wrote", out, "\n")