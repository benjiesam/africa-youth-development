# run_all.R - reproduce every output and figure from the raw Kaggle CSV
# Run from the repository root:  Rscript R/run_all.R
for (s in c("R/00_clean.R", "R/01_coverage.R", "R/02_trends.R", "R/03_correlates.R", "R/04_youth_labour.R", "R/05_robustness.R")) {
  message("== ", s); source(s, echo = FALSE)
}
