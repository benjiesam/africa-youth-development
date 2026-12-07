# 01_coverage.R
# Missing-data audit: who reports secondary enrolment, when, and is reporting related
# to how developed a country is? If it is, "latest value" league tables are biased.

suppressPackageStartupMessages({library(readr); library(dplyr); library(ggplot2); library(sandwich); library(lmtest)})
source("R/theme.R")

panel <- read_csv("data/processed/africa_panel.csv", show_col_types = FALSE)

# ---- coverage by country and by year ----
by_country <- panel |>
  group_by(iso3, country, subregion) |>
  summarise(years_reported = sum(reported),
            first = if (any(reported == 1)) min(year[reported == 1]) else NA_real_,
            last  = if (any(reported == 1)) max(year[reported == 1]) else NA_real_, .groups = "drop") |>
  arrange(years_reported)
write_csv(by_country, "output/coverage_by_country.csv")

by_year <- panel |> group_by(year) |> summarise(countries_reporting = sum(reported), .groups = "drop")
write_csv(by_year, "output/coverage_by_year.csv")

# ---- does reporting depend on development? logistic model, country-clustered SEs ----
m_rep <- glm(reported ~ log_gdp_pc + child_mort + I(year - 2010) + subregion,
             family = binomial, data = panel)
ct <- coeftest(m_rep, vcov = vcovCL(m_rep, cluster = ~ iso3))
rep_tab <- data.frame(term = rownames(ct), estimate = ct[, 1], se = ct[, 2], p = ct[, 4],
                      odds_ratio = exp(ct[, 1]), row.names = NULL)
write_csv(rep_tab, "output/reporting_model.csv")

# Does the *level* of enrolment predict whether next year's value is missing?
# (a direct check that low-enrolment countries go dark more often)
lagged <- panel |>
  group_by(iso3) |>
  mutate(enrol_lag = dplyr::lag(sec_enrol), reported_now = reported) |>
  ungroup() |>
  filter(!is.na(enrol_lag))
m_lag <- glm(reported_now ~ I(enrol_lag / 10) + I(year - 2010), family = binomial, data = lagged)
ct2 <- coeftest(m_lag, vcov = vcovCL(m_lag, cluster = ~ iso3))
write_csv(data.frame(term = rownames(ct2), estimate = ct2[, 1], se = ct2[, 2], p = ct2[, 4],
                     odds_ratio = exp(ct2[, 1]), row.names = NULL),
          "output/reporting_vs_prior_level.csv")

# ---- figure: reporting heatmap (country x year) ----
ord <- by_country |> arrange(years_reported, country) |> pull(country)
hm <- panel |> mutate(country = factor(country, levels = ord),
                      status = if_else(reported == 1, "Reported", "Missing"))
p <- ggplot(hm, aes(year, country, fill = status)) +
  geom_tile(colour = "white", linewidth = 0.6) +
  scale_fill_manual(values = c(Reported = SEQ_DARK, Missing = GRID_GREY), name = NULL) +
  scale_x_continuous(breaks = seq(2000, 2020, 4), expand = c(0, 0)) +
  labs(title = "Secondary enrolment is reported in barely half of African country-years",
       subtitle = sprintf("%d of %d country-years observed; only %d countries reported in 2020. Countries sorted by years reported.",
                          sum(panel$reported), nrow(panel), by_year$countries_reporting[by_year$year == 2020]),
       x = NULL, y = NULL,
       caption = "Source: Kaggle, Global Development Analysis (2000-2020), World Bank WDI via BigQuery") +
  theme_report() + theme(axis.text.y = element_text(size = 7), legend.position = "top",
                         panel.grid = element_blank())
ggsave("figures/01_reporting_heatmap.png", p, width = 8, height = 10, dpi = 200, bg = "white")

cat("Reporting model (odds ratios, clustered SEs):\n"); print(rep_tab, digits = 3)
cat("\nReporting vs previous enrolment level (per 10 pp):\n"); print(ct2, digits = 3)
