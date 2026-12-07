# 00_clean.R
# Build the African country-year panel from the Kaggle file
# "Global Development Analysis (2000-2020)" (michaelmatta0/global-development-indicators-2000-2020).

suppressPackageStartupMessages({library(readr); library(dplyr)})

raw <- read_csv("data/raw/Global_Development_Indicators_2000_2020.csv", show_col_types = FALSE)

# Africa = World Bank Sub-Saharan Africa region + the African members of the MENA region
north_africa <- c("DZA", "EGY", "LBY", "MAR", "TUN", "DJI")

panel <- raw |>
  filter(region == "Sub-Saharan Africa" | country_code %in% north_africa) |>
  transmute(
    iso3 = country_code,
    country = country_name,
    subregion = if_else(country_code %in% north_africa, "North Africa & Djibouti", "Sub-Saharan Africa"),
    income_group,
    year,
    # outcome: gross secondary enrolment ratio (% of the official secondary-age population)
    sec_enrol = school_enrollment_secondary,
    gdp_pc = gdp_per_capita,
    log_gdp_pc = log(gdp_per_capita),
    electricity = electricity_access_pct,
    internet = internet_usage_pct,
    child_mort = child_mortality,
    unemployment = unemployment_rate,   # total (15+), ILO modelled; context only
    population
  ) |>
  # make the panel rectangular so every country has a row for every year
  tidyr::complete(tidyr::nesting(iso3, country, subregion), year = 2000:2020) |>
  arrange(iso3, year) |>
  group_by(iso3) |>
  tidyr::fill(income_group, .direction = "downup") |>
  mutate(
    reported = as.integer(!is.na(sec_enrol)),
    # one-year lags of the covariates for the robustness model
    across(c(log_gdp_pc, electricity, internet, child_mort), ~ dplyr::lag(.x), .names = "{.col}_l1")
  ) |>
  ungroup()

dir.create("data/processed", showWarnings = FALSE, recursive = TRUE)
write_csv(panel, "data/processed/africa_panel.csv")

cat(sprintf("Panel: %d countries, %d country-years, %d-%d\n",
            n_distinct(panel$iso3), nrow(panel), min(panel$year), max(panel$year)))
cat(sprintf("Secondary enrolment observed in %d of %d country-years (%.0f%%)\n",
            sum(panel$reported), nrow(panel), 100 * mean(panel$reported)))
