# make_noaf_subgroup_forest.R
# Publication-size exploratory subgroup forest plot (Figure S1).
# Canvas: 180 mm at 300 dpi = 2126 px wide. All text >= 8 pt.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
out_dir <- file.path(PROJ, "out")
in_csv <- file.path(out_dir, "cxr_205_noaf_subgroups.csv")
if (!file.exists(in_csv)) stop(paste("Missing subgroup CSV:", in_csv))
rows <- read.csv(in_csv, stringsAsFactors = FALSE, check.names = FALSE)

W <- 2126; H <- 1860; RES <- 300
out <- file.path(out_dir, "cxr_noaf_subgroup_forest.png")
if (capabilities("cairo")) {
  png(out, width = W, height = H, res = RES, type = "cairo", bg = "white")
} else {
  png(out, width = W, height = H, res = RES, bg = "white")
}
par(mar = c(0, 0, 0, 0), family = "sans")
plot(0, 0, type = "n", xlim = c(0, W), ylim = c(H, 0), axes = FALSE,
     xlab = "", ylab = "", xaxs = "i", yaxs = "i")

subX <- 50
nX <- 528
evX <- 740
x0 <- 805; x1 <- 1510
orX <- 1695
pX <- 1985
minVal <- 0.6; maxVal <- 3.2
logMin <- log(minVal); logMax <- log(maxVal)
map_x <- function(v) x0 + ((log(v) - logMin) / (logMax - logMin)) * (x1 - x0)

text(subX, 66, "Subgroup", adj = c(0, 0.5), cex = 8.9 / 12, font = 2)
text(nX, 66, "No. of patients", adj = c(0.5, 0.5), cex = 8.9 / 12, font = 2)
text(evX, 66, "Events", adj = c(0.5, 0.5), cex = 8.9 / 12, font = 2)
text(orX, 66, "OR (95% CI)", adj = c(0.5, 0.5), cex = 8.9 / 12, font = 2)
text(pX, 66, "P interaction", adj = c(0.5, 0.5), cex = 8.9 / 12, font = 2)

groups <- list()
for (i in seq_len(nrow(rows))) {
  g <- as.character(rows$group[i])
  if (length(groups) == 0 || groups[[length(groups)]]$name != g) {
    groups[[length(groups) + 1]] <- list(name = g, p = as.character(rows$p_int_fmt[i]), idx = integer(0))
  }
  k <- length(groups)
  groups[[k]]$idx <- c(groups[[k]]$idx, i)
}

y <- 100
for (grp in groups) {
  y <- y + 52
  text(subX, y, grp$name, adj = c(0, 0.5), cex = 8.9 / 12, font = 2)
  text(pX, y, grp$p, adj = c(0.5, 0.5), cex = 8.9 / 12, font = 1)
  segments(subX, y + 24, W - 60, y + 24, col = "gray65", lwd = 1.4)
  y <- y + 26
  for (i in grp$idx) {
    y <- y + 58
    text(subX, y, paste0("  ", rows$level[i]), adj = c(0, 0.5), cex = 8.9 / 12)
    text(nX, y, as.character(rows$n[i]), adj = c(0.5, 0.5), cex = 8.9 / 12)
    text(evX, y, as.character(rows$events[i]), adj = c(0.5, 0.5), cex = 8.9 / 12)
    orv <- as.numeric(rows$OR[i]); lcl <- as.numeric(rows$LCL[i]); ucl <- as.numeric(rows$UCL[i])
    xl <- map_x(lcl); xu <- map_x(ucl); xp <- map_x(orv)
    segments(xl, y, xu, y, lwd = 2.8)
    segments(xl, y - 9, xl, y + 9, lwd = 2.8)
    segments(xu, y - 9, xu, y + 9, lwd = 2.8)
    rect(xp - 7, y - 7, xp + 7, y + 7, col = "black", border = "black", lwd = 2.8)
    txt <- sprintf("%.3f (%.3f\u2013%.3f)", orv, lcl, ucl)
    text(orX, y, txt, adj = c(0.5, 0.5), cex = 8.9 / 12)
  }
}

yAxis <- y + 38
refX <- map_x(1.0)
segments(refX, 96, refX, yAxis - 8, col = "gray50", lwd = 1.4, lty = 2)
segments(x0, yAxis, x1, yAxis, lwd = 2)
ticks <- c(0.6, 0.8, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0)
for (t in ticks) {
  xt <- map_x(t)
  segments(xt, yAxis, xt, yAxis + 9, lwd = 1.5)
  tickText <- if (t == 1.0) "1.0" else format(t, digits = 3, trim = TRUE)
  text(xt, yAxis + 32, tickText, adj = c(0.5, 0.5), cex = 8.9 / 12)
}
text((x0 + x1) / 2, yAxis + 100, "Odds ratio (log scale)", adj = c(0.5, 0.5), cex = 8.9 / 12)
text(x0 - 16, yAxis + 62, "Lower odds of NOAF", adj = c(0, 0.5), cex = 8.9 / 12)
text(x1, yAxis + 62, "Higher odds of NOAF", adj = c(1, 0.5), cex = 8.9 / 12)
dev.off()
cat("Wrote", out, "\n")


