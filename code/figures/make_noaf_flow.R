# make_noaf_flow.R
# Data-driven patient flow diagram for the MIMIC-IV NOAF cohort.
# All counts are read from cxr_217_noaf_flow_counts.csv. ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
out_dir <- file.path(PROJ, "out")
in_csv <- file.path(out_dir, "cxr_217_noaf_flow_counts.csv")
if (!file.exists(in_csv)) stop(paste("Missing flow count CSV:", in_csv))
rows <- read.csv(in_csv, stringsAsFactors = FALSE, check.names = FALSE)
d <- setNames(as.numeric(rows$value), rows$key)

fmt_n <- function(v) formatC(as.numeric(v), format = "d", big.mark = ",")
fmt_pct <- function(a, b) sprintf("%.1f", 100.0 * as.numeric(a) / as.numeric(b))

draw_text <- function(txt, x, y, px = 22, bold = FALSE, adj = 0.5) {
  lines <- strsplit(as.character(txt), "\n", fixed = TRUE)[[1]]
  if (length(lines) == 0) lines <- ""
  lh <- px * 1.18
  y0 <- y - lh * (length(lines) - 1) / 2
  for (i in seq_along(lines)) {
    text(x, y0 + (i - 1) * lh, lines[i], cex = px / 12, font = if (bold) 2 else 1, adj = c(adj, 0.5))
  }
}

draw_box <- function(x, y, bw, bh, txt, bold = FALSE, px = 22) {
  rect(x, y, x + bw, y + bh, border = "black", lwd = 2)
  draw_text(txt, x + bw / 2, y + bh / 2, px = if (bold) px + 1 else px, bold = bold)
}

draw_arrow <- function(x1, y1, x2, y2) {
  segments(x1, y1, x2, y2, lwd = 1.5)
  ang <- atan2(y2 - y1, x2 - x1)
  len <- 17
  p1x <- x2 - len * cos(ang - 0.45); p1y <- y2 - len * sin(ang - 0.45)
  p2x <- x2 - len * cos(ang + 0.45); p2y <- y2 - len * sin(ang + 0.45)
  segments(x2, y2, p1x, p1y, lwd = 1.5)
  segments(x2, y2, p2x, p2y, lwd = 1.5)
}

draw_elbow <- function(xs, ys) {
  for (i in seq_len(length(xs) - 1)) segments(xs[i], ys[i], xs[i + 1], ys[i + 1], lwd = 1.5)
}

w <- 1800; h <- 1320
out <- file.path(out_dir, "cxr_noaf_fig1_flow.png")
if (capabilities("cairo")) {
  png(out, width = w, height = h, res = 72, type = "cairo")
} else {
  png(out, width = w, height = h, res = 72)
}
par(mar = c(0, 0, 0, 0))
plot(0, 0, type = "n", xlim = c(0, w), ylim = c(h, 0), axes = FALSE, xlab = "", ylab = "", xaxs = "i", yaxs = "i")

cx <- 760
hist_n <- fmt_n(d[["ct_cohort_outcomes_n"]])
ex_esrd <- fmt_n(d[["excluded_esrd_rrt_n"]])
gate <- fmt_n(d[["gate_n"]])
ex_af <- fmt_n(d[["excluded_prior_af_n"]])
noaf <- fmt_n(d[["no_prior_af_n"]])
ex_miss <- fmt_n(d[["excluded_missing_cov_n"]])
pos_n <- fmt_n(d[["exposed_n"]]); pos_e <- fmt_n(d[["exposed_events"]])
neg_n <- fmt_n(d[["unexposed_n"]]); neg_e <- fmt_n(d[["unexposed_events"]])
pos_pct <- fmt_pct(d[["exposed_events"]], d[["exposed_n"]])
neg_pct <- fmt_pct(d[["unexposed_events"]], d[["unexposed_n"]])
an_n <- fmt_n(d[["analytic_n"]]); an_e <- fmt_n(d[["complete_noaf_events"]])
an_pct <- fmt_pct(d[["complete_noaf_events"]], d[["analytic_n"]])
c_pos_n <- fmt_n(d[["complete_exposed_n"]]); c_pos_e <- fmt_n(d[["complete_exposed_events"]])
c_neg_n <- fmt_n(d[["complete_unexposed_n"]]); c_neg_e <- fmt_n(d[["complete_unexposed_events"]])

draw_box(180, 50, 1100, 110,
         paste0("Adult first ICU admissions with a chest CT report\nwithin 24 h before ICU admission (n = ", hist_n, ")"),
         bold = FALSE)
draw_arrow(cx, 160, cx, 250)
draw_elbow(c(cx, 1340), c(205, 205))
draw_box(1340, 160, 420, 90,
         paste0("Excluded: ESRD (index admission)\nor pre-ICU RRT (n = ", ex_esrd, ")"),
         bold = FALSE)

draw_box(180, 250, 1100, 100, paste0("Eligible chest CT cohort (n = ", gate, ")"), bold = TRUE)
draw_arrow(cx, 350, cx, 440)
draw_elbow(c(cx, 1340), c(395, 395))
draw_box(1340, 350, 420, 90,
         paste0("Excluded: prior atrial\nfibrillation (n = ", ex_af, ")"),
         bold = FALSE)

draw_box(180, 440, 1100, 100, paste0("No prior atrial fibrillation\n(n = ", noaf, ")"), bold = TRUE)

draw_elbow(c(cx, cx, 460), c(540, 600, 600))
draw_elbow(c(cx, 1060), c(600, 600))
draw_arrow(460, 600, 460, 660)
draw_arrow(1060, 600, 1060, 660)
draw_box(160, 660, 600, 140,
         paste0("CT pleural effusion positive\nn = ", pos_n, "\nNOAF ", pos_e, " (", pos_pct, "%)"),
         bold = FALSE)
draw_box(760, 660, 600, 140,
         paste0("CT pleural effusion negative\nn = ", neg_n, "\nNOAF ", neg_e, " (", neg_pct, "%)"),
         bold = FALSE)

draw_elbow(c(460, 460, 1060), c(800, 860, 860))
draw_elbow(c(1060, 1060), c(800, 860))
draw_arrow(cx, 860, cx, 920)
draw_box(180, 920, 1100, 150,
         paste0("Complete-covariate analytic cohort\nn = ", an_n, "; NOAF ", an_e, " (", an_pct, "%)\n",
                "CT positive ", c_pos_n, " (NOAF ", c_pos_e, "); CT negative ", c_neg_n, " (NOAF ", c_neg_e, ")"),
         bold = TRUE)
draw_elbow(c(cx, 1340), c(880, 880))
draw_box(1340, 830, 420, 100,
         paste0("Excluded: missing\ncovariates (n = ", ex_miss, ")"),
         bold = FALSE)

note <- paste0("Exposure: pleural effusion on the last chest CT report within 24 h before ICU admission.\n",
               "Outcome: first documented atrial fibrillation during the ICU stay.")
draw_text(note, 730, 1165, px = 19, bold = FALSE)
dev.off()
cat("Wrote", out, "\n")