# 999_session_info.R
# Write the real sessionInfo() after loading every package used by the NOAF pipeline.
# ASCII only.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = getwd())
doc_dir <- file.path(PROJ, "docs")
if (!dir.exists(doc_dir)) dir.create(doc_dir, recursive = TRUE)
pkgs <- c("ggplot2", "grid", "gridExtra", "cmprsk", "splines")
for (p in pkgs) suppressPackageStartupMessages(library(p, character.only = TRUE))
con <- file(file.path(doc_dir, "session_info.txt"), open = "wt")
sink(con)
cat("R session info generated at end of NOAF pipeline\n")
cat("Timestamp (local): ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n\n", sep = "")
print(sessionInfo())
cat("\nExplicit package versions:\n")
print(sapply(pkgs, function(p) as.character(packageVersion(p))))
sink()
close(con)
cat("Wrote", file.path(doc_dir, "session_info.txt"), "\n")