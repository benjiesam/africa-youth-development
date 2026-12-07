# 05_robustness.R
# Checks added after a self-critique of Parts 1 and 2. Each block targets one weakness.

suppressPackageStartupMessages({library(readr); library(dplyr); library(tidyr); library(sandwich); library(lmtest)})
set.seed(2026)

panel <- read_csv("data/processed/africa_panel.csv", show_col_types = FALSE)
yl <- read_csv("data/raw/youth_neet_unemployment_africa.csv", show_col_types = FALSE) |>
  mutate(neet = (f_neet + m_neet) / 2, unemp = (f_unemp + m_unemp) / 2, neet_gap = f_neet - m_neet)
neet_obs <- yl |> filter(!is.na(f_neet), !is.na(m_neet))
out <- list()

# --- W1. Gender gap: the pooled mean lets countries with many surveys (Egypt, Mauritius,
#         South Africa: 17-24 years each) dominate. Give every country equal weight instead.
cgap <- neet_obs |> group_by(iso3) |> summarise(gap = mean(neet_gap), n = n(), .groups = "drop")
boot_mean <- function(x, B = 4000) quantile(replicate(B, mean(sample(x, replace = TRUE))), c(.025, .975))
ci_c <- boot_mean(cgap$gap)
recent <- neet_obs |> filter(year >= 2015) |> group_by(iso3) |> summarise(gap = mean(neet_gap), .groups = "drop")
ci_r <- boot_mean(recent$gap)
out$gap <- tibble(
  estimate = c("Pooled country-years (main)", "Country-weighted (each country once)", "Country-weighted, 2015-2025 only"),
  mean_gap = c(mean(neet_obs$neet_gap), mean(cgap$gap), mean(recent$gap)),
  lo = c(NA, ci_c[1], ci_r[1]), hi = c(NA, ci_c[2], ci_r[2]),
  share_countries_female_higher = c(mean(neet_obs$neet_gap > 0), mean(cgap$gap > 0), mean(recent$gap > 0)),
  n = c(nrow(neet_obs), nrow(cgap), nrow(recent)))
write_csv(out$gap, "output/robust_gender_gap.csv")

# --- W2. Country averages mix survey years (2004 for one country, 2024 for another), so
#         the NEET/unemployment/income correlations can partly reflect WHEN a country was
#         surveyed. Re-estimate on a common window (2010-2020) and with year-demeaned values.
inc_by_cy <- panel |> select(iso3, year, log_gdp_pc)
corr_set <- function(d, label) {
  cm <- d |> filter(!is.na(unemp)) |> left_join(inc_by_cy, by = c("iso3", "year")) |>
    group_by(iso3) |> summarise(neet = mean(neet), unemp = mean(unemp),
                                gdp = mean(log_gdp_pc, na.rm = TRUE), .groups = "drop") |>
    mutate(gdp = ifelse(is.nan(gdp), NA, gdp))
  s <- function(a, b) suppressWarnings(cor(a, b, method = "spearman", use = "complete.obs"))
  cc <- cm |> filter(!is.na(gdp))
  bd <- replicate(4000, {b <- cc[sample(nrow(cc), replace = TRUE), ]; s(b$unemp, b$gdp) - s(b$neet, b$gdp)})
  tibble(sample = label, n_countries = nrow(cm), n_with_gdp = nrow(cc),
         rho_neet_unemp = s(cm$neet, cm$unemp), rho_unemp_gdp = s(cc$unemp, cc$gdp),
         rho_neet_gdp = s(cc$neet, cc$gdp), diff = s(cc$unemp, cc$gdp) - s(cc$neet, cc$gdp),
         diff_lo = quantile(bd, .025, na.rm = TRUE), diff_hi = quantile(bd, .975, na.rm = TRUE))
}
# year-demeaned: subtract each year's cross-country mean before averaging within country
yd <- neet_obs |> left_join(inc_by_cy, by = c("iso3", "year")) |> group_by(year) |>
  mutate(neet = neet - mean(neet), unemp = unemp - mean(unemp, na.rm = TRUE)) |> ungroup() |> select(-log_gdp_pc)
out$corr <- bind_rows(
  corr_set(neet_obs, "All years (main)"),
  corr_set(neet_obs |> filter(year >= 2010, year <= 2020), "Common window 2010-2020"),
  corr_set(yd, "Year-demeaned NEET and unemployment"))
write_csv(out$corr, "output/robust_neet_unemp_income.csv")

# --- W3. Part 1 trend: late year effects rest on very few reporters. Re-estimate using only
#         countries with >= 10 reported years, and report 2000-2019 gains side by side.
obs <- panel |> filter(!is.na(sec_enrol))
gain <- function(d, label) {
  m <- lm(sec_enrol ~ factor(iso3) + factor(year), data = d)
  b <- coef(m); V <- vcovCL(m, cluster = ~ iso3)
  k <- "factor(year)2019"
  lin <- lm(sec_enrol ~ factor(iso3) + year, data = d)
  ct <- coeftest(lin, vcov = vcovCL(lin, cluster = ~ iso3))["year", ]
  tibble(sample = label, countries = n_distinct(d$iso3), obs = nrow(d),
         gain_2000_2019 = b[k], se = sqrt(V[k, k]), annual_trend = ct[1], annual_se = ct[2])
}
heavy <- obs |> group_by(iso3) |> filter(n() >= 10) |> ungroup()
out$trend <- bind_rows(gain(obs, "All reporting countries (main)"), gain(heavy, "Countries with >= 10 years"))
write_csv(out$trend, "output/robust_trend.csv")

# --- W4. Convergence: regressing gain on a single noisy starting value builds in regression
#         to the mean (biasing toward apparent catch-up). Averaging all values in 2000-03
#         (start) and 2014-20 (end) reduces that measurement noise; a rank correlation is
#         reported as an outlier-resistant check.
conv2 <- obs |> group_by(iso3) |>
  summarise(v0 = mean(sec_enrol[year <= 2003]), t0 = mean(year[year <= 2003]),
            v1 = mean(sec_enrol[year >= 2014]), t1 = mean(year[year >= 2014]), .groups = "drop") |>
  filter(is.finite(v0), is.finite(v1), t1 - t0 >= 10) |>
  mutate(gain = (v1 - v0) / (t1 - t0))
mc <- lm(gain ~ v0, data = conv2); ctc <- coeftest(mc, vcov = vcovHC(mc, type = "HC3"))
out$conv <- tibble(spec = "Start/end = averages of all values in window", n = nrow(conv2),
                   slope = ctc[2, 1], se = ctc[2, 2], p = ctc[2, 4],
                   spearman_start_gain = cor(conv2$v0, conv2$gain, method = "spearman"),
                   sd_start = sd(conv2$v0), sd_end = sd(conv2$v1))
write_csv(out$conv, "output/robust_convergence.csv")

for (x in out) print(as.data.frame(x), digits = 3)
writeLines(capture.output(sessionInfo()), "output/sessionInfo.txt")
