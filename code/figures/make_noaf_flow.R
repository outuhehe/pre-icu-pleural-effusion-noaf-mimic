# make_noaf_flow.R
# Publication-size patient flow diagram for the MIMIC-IV NOAF cohort.
# Canvas: 180 mm at 300 dpi = 2126 px wide. All text >= 8 pt.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
out_dir <- file.path(PROJ, "out")
in_csv <- file.path(out_dir, "cxr_217_noaf_flow_counts.csv")
if (!file.exists(in_csv)) stop(paste("Missing flow count CSV:", in_csv))
rows <- read.csv(in_csv, stringsAsFactors = FALSE, check.names = FALSE)
d <- setNames(as.numeric(rows$value), rows$key)

fmt_n <- function(v) formatC(as.numeric(v), format = "d", big.mark = ",")
fmt_pct <- function(a, b) sprintf("%.1f", 100.0 * as.numeric(a) / as.numeric(b))

W <- 2126; H <- 1760; RES <- 300

draw_text <- function(txt, x, y, pt = 9.2, bold = FALSE, adj = 0.5) {
  lines <- strsplit(as.character(txt), "\n", fixed = TRUE)[[1]]
  if (length(lines) == 0) lines <- ""
  lh <- pt * RES / 72 * 1.20
  y0 <- y - lh * (length(lines) - 1) / 2
  for (i in seq_along(lines)) {
    text(x, y0 + (i - 1) * lh, lines[i], cex = pt / 12,
         font = if (bold) 2 else 1, adj = c(adj, 0.5), xpd = NA)
  }
}

draw_box <- function(x, y, bw, bh, txt, bold = FALSE, pt = 9.2) {
  rect(x, y, x + bw, y + bh, border = "black", lwd = 2.8)
  draw_text(txt, x + bw / 2, y + bh / 2, pt = if (bold) pt + 0.5 else pt, bold = bold)
}

draw_arrow <- function(x1, y1, x2, y2) {
  segments(x1, y1, x2, y2, lwd = 2.8)
  ang <- atan2(y2 - y1, x2 - x1)
  len <- 22
  p1x <- x2 - len * cos(ang - 0.42); p1y <- y2 - len * sin(ang - 0.42)
  p2x <- x2 - len * cos(ang + 0.42); p2y <- y2 - len * sin(ang + 0.42)
  segments(x2, y2, p1x, p1y, lwd = 2.8)
  segments(x2, y2, p2x, p2y, lwd = 2.8)
}

draw_line <- function(x1, y1, x2, y2) segments(x1, y1, x2, y2, lwd = 2.8)

out <- file.path(out_dir, "cxr_noaf_fig1_flow.png")
if (capabilities("cairo")) {
  png(out, width = W, height = H, res = RES, type = "cairo", bg = "white")
} else {
  png(out, width = W, height = H, res = RES, bg = "white")
}
par(mar = c(0, 0, 0, 0), family = "sans")
plot(0, 0, type = "n", xlim = c(0, W), ylim = c(H, 0), axes = FALSE,
     xlab = "", ylab = "", xaxs = "i", yaxs = "i")

cx <- 635
source_n <- fmt_n(d[["first_icu_adult_n"]])
hist_n <- fmt_n(d[["ct_cohort_outcomes_n"]])
ct_pct <- fmt_pct(d[["ct_cohort_outcomes_n"]], d[["first_icu_adult_n"]])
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

# Top: all adult first ICU admissions
draw_box(90, 40, 1090, 120,
         paste0("Adult first ICU admissions\n(n = ", source_n, ")"),
         bold = FALSE, pt = 9.4)
draw_arrow(cx, 160, cx, 250)

# Second: those with a qualifying chest CT within 24 h before ICU admission
draw_box(90, 250, 1090, 140,
         paste0("Chest CT report within 24 h before ICU admission\n",
                "n = ", hist_n, " (", ct_pct, "% of ", source_n, ")"),
         bold = FALSE, pt = 9.0)
draw_arrow(cx, 390, cx, 490)
draw_line(cx, 430, 1350, 430)
draw_box(1350, 365, 710, 140,
         paste0("Excluded: ESRD (index admission)\nor pre-ICU RRT (n = ", ex_esrd, ")"),
         bold = FALSE, pt = 8.9)

draw_box(90, 490, 1090, 100, paste0("Eligible chest CT cohort (n = ", gate, ")"), bold = TRUE, pt = 9.4)
draw_arrow(cx, 590, cx, 690)
draw_line(cx, 640, 1350, 640)
draw_box(1350, 575, 710, 140,
         paste0("Excluded: prior atrial\nfibrillation (n = ", ex_af, ")"),
         bold = FALSE, pt = 8.9)

draw_box(90, 690, 1090, 140, paste0("No prior atrial fibrillation\n(n = ", noaf, ")"), bold = TRUE, pt = 9.4)

# Branch into exposure groups
draw_line(cx, 830, cx, 885)
draw_line(570, 885, 1550, 885)
draw_arrow(570, 885, 570, 940)
draw_arrow(1550, 885, 1550, 940)

draw_box(90, 940, 960, 145,
         paste0("CT pleural effusion positive\nn = ", pos_n, "\nNOAF ", pos_e, " (", pos_pct, "%)"),
         bold = FALSE, pt = 9.2)
draw_box(1070, 940, 960, 145,
         paste0("CT pleural effusion negative\nn = ", neg_n, "\nNOAF ", neg_e, " (", neg_pct, "%)"),
         bold = FALSE, pt = 9.2)

# Merge into complete-covariate analytic cohort
draw_line(570, 1085, 570, 1110)
draw_line(1550, 1085, 1550, 1110)
draw_line(570, 1110, 1550, 1110)
draw_arrow(cx, 1110, cx, 1290)
draw_line(cx, 1220, 1350, 1220)
draw_box(1350, 1150, 710, 140,
         paste0("Excluded: missing\ncovariates (n = ", ex_miss, ")"),
         bold = FALSE, pt = 8.9)

draw_box(90, 1290, 1090, 235,
         paste0("Complete-covariate analytic cohort\nn = ", an_n, "; NOAF ", an_e, " (", an_pct, "%)\n",
                "CT positive ", c_pos_n, " (NOAF ", c_pos_e, ")\n",
                "CT negative ", c_neg_n, " (NOAF ", c_neg_e, ")"),
         bold = TRUE, pt = 9.4)

note <- paste0("Exposure: pleural effusion on the last chest CT report within 24 h before ICU admission.\n",
               "Outcome: first documented atrial fibrillation during the ICU stay.")
draw_text(note, W / 2, 1690, pt = 8.8, bold = FALSE)

dev.off()
cat("Wrote", out, "\n")