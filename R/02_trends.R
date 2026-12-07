# 02_trends.R
# How did secondary enrolment change 2000-2020?
# (a) naive median of whichever countries reported each year, versus
# (b) a composition-adjusted trend: year effects from a country fixed-effects model,
#     so a year's value is not dragged around by WHICH countries happened to report.
# (c) convergence: did countries that started low grow faster?

suppressPackageStartupMessages({library(readr); library(dplyr); library(tidyr); library(ggplot2); library(sandwich); library(lmtest)})
source("R/theme.R")

panel <- read_csv("data/processed/africa_panel.csv", show_col_types = FALSE)
obs <- panel |> filter(!is.na(sec_enrol))

# (a) naive
naive <- obs |> group_by(year) |> summarise(value = mean(sec_enrol), n = n(), .groups = "drop")

# (b) country FE + year dummies; year effects re-centred on the 2000 cross-country mean
m_fe <- lm(sec_enrol ~ factor(iso3) + factor(year), data = obs)
yr <- coef(m_fe)[grepl("^factor\\(year\\)", names(coef(m_fe)))]
V <- vcovCL(m_fe, cluster = ~ iso3)[names(yr), names(yr)]
# predicted 2000 level averaged over ALL countries in the model (each country weighted once)
base <- mean(predict(m_fe, newdata = data.frame(iso3 = unique(obs$iso3), year = 2000)))
adj <- tibble(year = 2000:2020,
              effect = c(0, unname(yr)),
              se = c(0, sqrt(diag(V)))) |>
  mutate(value = base + effect, lo = value - 1.96 * se, hi = value + 1.96 * se)

trend_tab <- adj |> select(year, adjusted = value, lo, hi) |>
  left_join(naive |> rename(naive_mean = value, n_reporting = n), by = "year")
write_csv(trend_tab, "output/trend_naive_vs_adjusted.csv")

# average within-country gain per year (linear trend with country FE)
m_lin <- lm(sec_enrol ~ factor(iso3) + year, data = obs)
ct_lin <- coeftest(m_lin, vcov = vcovCL(m_lin, cluster = ~ iso3))["year", ]
write_csv(data.frame(term = "year", estimate = ct_lin[1], se = ct_lin[2], p = ct_lin[4]),
          "output/within_country_annual_gain.csv")

plot_df <- bind_rows(
  adj |> transmute(year, value, lo, hi, series = "Composition-adjusted (country fixed effects)"),
  naive |> transmute(year, value, lo = NA, hi = NA, series = "Naive mean of reporting countries")
)
gain_adj <- adj$value[adj$year == 2019] - adj$value[adj$year == 2000]
gain_naive <- naive$value[naive$year == 2019] - naive$value[naive$year == 2000]
TREND_TITLE <- sprintf("Enrolment rose %.0f pp in 2000-19; averaging only reporters shows %.0f pp", gain_adj, gain_naive)
p <- ggplot(plot_df, aes(year, value, colour = series)) +
  geom_ribbon(data = filter(plot_df, !is.na(lo)), aes(ymin = lo, ymax = hi), fill = SERIES_1,
              alpha = 0.12, colour = NA) +
  geom_line(linewidth = 1) + geom_point(size = 1.8) +
  scale_colour_manual(values = c("Composition-adjusted (country fixed effects)" = SERIES_1,
                                 "Naive mean of reporting countries" = SERIES_2), name = NULL) +
  labs(title = TREND_TITLE,
       subtitle = "Gross secondary enrolment ratio (%), 54 African countries. Band = 95% CI, SEs clustered by country.\nThe naive mean averages whichever countries reported each year; early reporters were better-off, so it starts too high.",
       x = NULL, y = "Gross secondary enrolment (%)",
       caption = "Source: Kaggle, Global Development Analysis (2000-2020)") +
  theme_report() + theme(legend.position = "top", legend.justification = "left")
ggsave("figures/02_trend_naive_vs_adjusted.png", p, width = 8.5, height = 5, dpi = 200, bg = "white")

# (c) convergence: start = first value 2000-2003, end = last value 2014-2020, >= 10 years apart
conv <- obs |> group_by(iso3, country, subregion) |>
  summarise(y0 = first(year[year <= 2003]), v0 = first(sec_enrol[year <= 2003]),
            y1 = last(year[year >= 2014]),  v1 = last(sec_enrol[year >= 2014]), .groups = "drop") |>
  filter(!is.na(v0), !is.na(v1), y1 - y0 >= 10) |>
  mutate(gain_pp_per_year = (v1 - v0) / (y1 - y0))
write_csv(conv, "output/convergence_countries.csv")
m_conv <- lm(gain_pp_per_year ~ v0, data = conv)
ct_conv <- coeftest(m_conv, vcov = vcovHC(m_conv, type = "HC3"))
write_csv(data.frame(term = rownames(ct_conv), estimate = ct_conv[, 1], se = ct_conv[, 2], p = ct_conv[, 4],
                     n = nrow(conv), row.names = NULL), "output/convergence_model.csv")

# spread over time among the convergence countries (sigma convergence)
sigma <- tibble(start_sd = sd(conv$v0), end_sd = sd(conv$v1),
                start_iqr = IQR(conv$v0), end_iqr = IQR(conv$v1), n = nrow(conv))
write_csv(sigma, "output/sigma_convergence.csv")

lab <- conv |> filter(rank(-gain_pp_per_year) <= 4 | rank(gain_pp_per_year) <= 3 | rank(-v0) <= 2)
p2 <- ggplot(conv, aes(v0, gain_pp_per_year)) +
  geom_hline(yintercept = 0, colour = "#bbbbbb") +
  geom_smooth(method = "lm", formula = y ~ x, colour = SERIES_1, fill = SERIES_1, alpha = 0.12, linewidth = 0.8) +
  geom_point(colour = SERIES_1, size = 2.6, stroke = 0.6, shape = 21, fill = "#84b9f3") +
  geom_text(data = lab, aes(label = country), size = 3, colour = TEXT_2, vjust = -0.9) +
  labs(title = "Little catch-up: low starters gained about as fast as high starters",
       subtitle = sprintf("Each dot is a country (n = %d) with a start value in 2000-03 and an end value in 2014-20.\nSlope = %.3f pp/yr per pp of starting level (HC3 SE %.3f, p = %.2f).",
                          nrow(conv), ct_conv[2, 1], ct_conv[2, 2], ct_conv[2, 4]),
       x = "Starting gross secondary enrolment (%)", y = "Average gain (percentage points per year)",
       caption = "Source: Kaggle, Global Development Analysis (2000-2020)") +
  theme_report()
ggsave("figures/03_convergence.png", p2, width = 8, height = 5.5, dpi = 200, bg = "white")

print(trend_tab, n = 21); print(ct_lin); print(ct_conv); print(sigma); cat(gain_adj, gain_naive, "\n")
