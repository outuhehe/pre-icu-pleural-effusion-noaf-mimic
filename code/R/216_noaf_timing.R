# 216_noaf_timing.R
# Distribution of time from ICU admission to first documented NOAF.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
OUT_DIR <- file.path(PROJ, "out")
d <- read.csv(file.path(OUT_DIR, "cxr_192_ct_noaf_gate.csv"),
              stringsAsFactors = FALSE, check.names = FALSE)
d <- d[d$prior_af == 0 & d$af_icu == 1, , drop = FALSE]
stopifnot(nrow(d) == 686L)
x <- as.numeric(d$af_hours_from_intime)
stopifnot(all(!is.na(x)), all(x >= 0))
q <- quantile(x, probs = c(0.25, 0.5, 0.75), names = FALSE, type = 7)
out <- data.frame(
  n_events = length(x),
  median_hours = q[2],
  q1_hours = q[1],
  q3_hours = q[3],
  min_hours = min(x),
  max_hours = max(x),
  n_within_24h = sum(x <= 24),
  n_within_48h = sum(x <= 48),
  stringsAsFactors = FALSE)
write.csv(out, file.path(OUT_DIR, "cxr_216_noaf_timing.csv"), row.names = FALSE)
print(out)
cat(sprintf("Median %.2f h (IQR %.2f-%.2f); <=24 h %d/%d; <=48 h %d/%d\n",
            out$median_hours, out$q1_hours, out$q3_hours,
            out$n_within_24h, out$n_events, out$n_within_48h, out$n_events))