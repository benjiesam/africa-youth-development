# prep_neet_subset.R  (optional; not run by run_all.R)
# Rebuilds data/raw/youth_neet_unemployment_africa.csv from the full Kaggle file, so anyone
# can confirm the committed subset is faithful.
#   1. Download annual_panel.csv from
#      https://www.kaggle.com/datasets/jasondtao/global-youth-neet-and-unemployment-2000-2025
#   2. Save it as data/raw/annual_panel.csv
#   3. Rscript R/prep_neet_subset.R
# The script rewrites the subset and prints whether it is identical to the committed one.

suppressPackageStartupMessages({library(readr); library(dplyr)})
full <- read_csv("data/raw/annual_panel.csv", show_col_types = FALSE)
africa <- c("AGO","BDI","BEN","BFA","BWA","CAF","CIV","CMR","COD","COG","COM","CPV","DJI","DZA","EGY",
            "ERI","ETH","GAB","GHA","GIN","GMB","GNB","GNQ","KEN","LBR","LBY","LSO","MAR","MDG","MLI",
            "MOZ","MRT","MUS","MWI","NAM","NER","NGA","RWA","SDN","SEN","SLE","SOM","SSD","STP","SWZ",
            "SYC","TCD","TGO","TUN","TZA","UGA","ZAF","ZMB","ZWE")
sub <- full |> filter(iso3 %in% africa) |>
  transmute(iso3, year, f_neet = female_youth_neet_pct, m_neet = male_youth_neet_pct,
            f_unemp = female_youth_unemployment_pct, m_unemp = male_youth_unemployment_pct) |>
  arrange(iso3, year)
old <- read_csv("data/raw/youth_neet_unemployment_africa.csv", show_col_types = FALSE)
cat("Identical to committed subset:", isTRUE(all.equal(as.data.frame(old), as.data.frame(sub), tolerance = 1e-9)), "\n")
write_csv(sub, "data/raw/youth_neet_unemployment_africa.csv", na = "")
