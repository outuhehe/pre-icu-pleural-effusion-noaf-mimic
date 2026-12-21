# 204_noaf_fig3_cif.R
# Publication-size competing-risk CIF figure for the NOAF cohort.
# Canvas: 180 mm at 300 dpi = 2126 px wide. All text >= 8 pt.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
source(file.path(PROJ, "code", "R", "noaf_cov_helpers.R"))
library(ggplot2)
library(grid)
library(gridExtra)
library(cmprsk)

d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- d[d$prior_af == 0, , drop = FALSE]
stopifnot(nrow(d) == 4791L, sum(d$af_icu) == 686L)
d$intime <- as.POSIXct(d$intime, tz = "UTC")
d$outtime <- as.POSIXct(d$outtime, tz = "UTC")
d$los_hr <- as.numeric(difftime(d$outtime, d$intime, units = "hours"))
d$event_time <- ifelse(d$af_icu == 1, d$af_hours_from_intime, d$los_hr)
d$event_time[is.na(d$event_time) | d$event_time < 0.01] <- 0.01
d$time_days <- d$event_time / 24
d$status <- ifelse(d$af_icu == 1, 1, 2)
d$status[d$time_days > 14] <- 0
d$time_days[d$time_days > 14] <- 14

fit <- cuminc(ftime = d$time_days, fstatus = d$status,
              group = d$ct_effusion_pos, cencode = 0)
cat("Gray's test:\n")
print(fit$Tests)
gray_p <- fit$Tests[1, 2]
cat("Gray p:", format.pval(gray_p, eps = 1e-4), "\n")

extract_curve <- function(key) {
  x <- fit[[key]]
  data.frame(time = c(0, x$time), est = c(0, x$est))
}

c0 <- extract_curve("0 1")
c1 <- extract_curve("1 1")
c0$group <- "No effusion"
c1$group <- "Effusion"
curves <- rbind(c0, c1)
curves$group <- factor(curves$group, levels = c("No effusion", "Effusion"))

times <- c(0, 2, 7, 14)
est_at <- noaf_step_at
pts <- data.frame(
  time = rep(times, 2),
  group = rep(c("No CT pleural effusion", "CT pleural effusion"), each = length(times)),
  est = c(sapply(times, function(t) est_at(c0, t)),
          sapply(times, function(t) est_at(c1, t))),
  stringsAsFactors = FALSE
)
write.csv(pts, file.path(OUT_DIR, "cxr_204_noaf_cif_points.csv"), row.names = FALSE)

risk <- data.frame(
  time = rep(times, 2),
  group = rep(c(0, 1), each = length(times)),
  n = c(sapply(times, function(t) sum(d$time_days[d$ct_effusion_pos == 0] >= t)),
        sapply(times, function(t) sum(d$time_days[d$ct_effusion_pos == 1] >= t)))
)
risk$group_label <- ifelse(risk$group == 0, "No effusion", "Effusion")
risk$group_label <- factor(risk$group_label, levels = c("No effusion", "Effusion"))
write.csv(risk, file.path(OUT_DIR, "cxr_204_noaf_cif_risk.csv"), row.names = FALSE)

p_lab <- if (gray_p < 0.001) "Gray's test P < 0.001" else paste0("Gray's test P = ", formatC(gray_p, format = "f", digits = 3))

risk$hjust <- 0.5

p1 <- ggplot(curves, aes(x = time, y = est * 100, linetype = group)) +
  geom_step(aes(linetype = group), linewidth = 0.8, color = "black") +
  scale_linetype_manual(values = c("No effusion" = "dashed",
                                   "Effusion" = "solid")) +
  scale_x_continuous(limits = c(0, 14), breaks = c(0, 2, 7, 14),
                     expand = expansion(mult = c(0.01, 0.03))) +
  scale_y_continuous(limits = c(0, 30), breaks = seq(0, 30, 5),
                     expand = expansion(mult = c(0, 0.02))) +
  coord_cartesian(clip = "off") +
  labs(x = "Days since ICU admission",
       y = "Cumulative incidence of NOAF (%)",
       linetype = NULL) +
  annotate("text", x = 0.2, y = 28.7, label = p_lab, hjust = 0, size = 3.8) +
  theme_classic(base_size = 12) +
  theme(
    legend.position = "bottom",
    legend.direction = "horizontal",
    legend.key.width = unit(1.4, "cm"),
    legend.box.margin = margin(t = 3, r = 0, b = 0, l = 0),
    axis.text = element_text(color = "black", size = 10),
    axis.title = element_text(color = "black", size = 12),
    legend.text = element_text(color = "black", size = 10),
    plot.margin = margin(12, 26, 4, 12)
  )

p2 <- ggplot(risk, aes(x = time, y = group_label, label = n)) +
  geom_text(aes(hjust = hjust), size = 3.6, color = "black") +
  scale_x_continuous(limits = c(0, 14), breaks = c(0, 2, 7, 14),
                     expand = expansion(mult = c(0.01, 0.03))) +
  coord_cartesian(clip = "off") +
  labs(x = NULL, y = NULL) +
  ggtitle("Number at risk") +
  coord_cartesian(clip = "off") +
  theme_classic(base_size = 11) +
  theme(
    plot.title = element_text(color = "black", size = 11, hjust = 0),
    axis.line = element_blank(),
    axis.ticks = element_blank(),
    axis.text.x = element_blank(),
    axis.text.y = element_text(color = "black", size = 10, margin = margin(r = 12)),
    axis.title.y = element_blank(),
    axis.title.x = element_blank(),
    plot.margin = margin(0, 26, 10, 12)
  )

g1 <- ggplotGrob(p1)
g2 <- ggplotGrob(p2)
common_widths <- unit.pmax(g1$widths, g2$widths)
g1$widths <- common_widths
g2$widths <- common_widths
g <- arrangeGrob(g1, g2, ncol = 1, heights = c(4.6, 0.9))
out <- file.path(OUT_DIR, "cxr_noaf_fig3_cif.png")
if (capabilities("cairo")) {
  png(out, width = 2126, height = 2025, res = 300, type = "cairo", bg = "white")
} else {
  png(out, width = 2126, height = 2025, res = 300, bg = "white")
}
grid.draw(g)
dev.off()
cat("Wrote", out, "\n")
print(pts)
print(risk[, c("time", "group_label", "n")])