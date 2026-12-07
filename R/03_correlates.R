# 03_correlates.R
# What tracks secondary enrolment? Compare
#   pooled OLS (mostly BETWEEN-country differences) with
#   two-way fixed effects (WITHIN-country changes, net of common year shocks).
# If the pooled coefficients shrink under FE, the cross-country correlations mostly
# reflect stable differences between countries, not what changes when a country grows.

suppressPackageStartupMessages({library(readr); library(dplyr); library(tidyr); library(ggplot2); library(sandwich); library(lmtest)})
source("R/theme.R")

panel <- read_csv("data/processed/africa_panel.csv", show_col_types = FALSE)

# rescale so coefficients read as: per +10% GDP pc, per +10 pp electricity/internet,
# per +10 child deaths per 1,000 live births
prep <- function(d, lag = FALSE) {
  sfx <- if (lag) "_l1" else ""
  d |> transmute(iso3, year, sec_enrol,
                 gdp10   = .data[[paste0("log_gdp_pc", sfx)]] / log(1.1),  # +1 unit = +10% GDP pc
                 elec10  = .data[[paste0("electricity", sfx)]] / 10,
                 net10   = .data[[paste0("internet", sfx)]] / 10,
                 cmort10 = .data[[paste0("child_mort", sfx)]] / 10) |>
    drop_na()
}

fit <- function(d, label) {
  f_pool <- sec_enrol ~ gdp10 + elec10 + net10 + cmort10 + factor(year)
  f_fe   <- sec_enrol ~ gdp10 + elec10 + net10 + cmort10 + factor(year) + factor(iso3)
  out <- list()
  f_tr   <- sec_enrol ~ gdp10 + elec10 + net10 + cmort10 + factor(year) + factor(iso3) + factor(iso3):year
  specs <- list("Pooled OLS (between + within)" = f_pool,
                "Two-way fixed effects (within country)" = f_fe,
                "Two-way FE + country-specific linear trends" = f_tr)
  for (spec in names(specs)) {
    m <- lm(specs[[spec]], data = d)
    ct <- coeftest(m, vcov = vcovCL(m, cluster = ~ iso3))
    keep <- c("gdp10", "elec10", "net10", "cmort10")
    out[[spec]] <- data.frame(sample = label, model = spec, term = keep,
                              estimate = ct[keep, 1], se = ct[keep, 2], p = ct[keep, 4],
                              n_obs = nobs(m), n_countries = n_distinct(d$iso3), row.names = NULL)
  }
  bind_rows(out)
}

d_main <- prep(panel)
d_lag  <- prep(panel, lag = TRUE)
heavy  <- panel |> group_by(iso3) |> filter(sum(!is.na(sec_enrol)) >= 10) |> ungroup()
d_heavy <- prep(heavy)
d_cap  <- prep(panel |> filter(sec_enrol <= 100))

res <- bind_rows(fit(d_main, "Main"),
                 fit(d_lag, "Robustness: covariates lagged 1 year"),
                 fit(d_heavy, "Robustness: countries with >= 10 years reported"),
                 fit(d_cap, "Robustness: drop GER > 100"))
write_csv(res, "output/correlates_models.csv")

terms_lab <- c(gdp10 = "GDP per capita +10%", elec10 = "Electricity access +10 pp",
               net10 = "Internet use +10 pp", cmort10 = "Under-5 mortality +10 per 1,000")
mods <- c("Pooled OLS (between + within)", "Two-way fixed effects (within country)",
          "Two-way FE + country-specific linear trends")
pd <- res |> filter(sample == "Main") |>
  mutate(model = factor(model, levels = mods),
         ypos = (length(terms_lab) + 1 - match(term, names(terms_lab))) - (as.integer(model) - 2) * 0.22,
         lo = estimate - 1.96 * se, hi = estimate + 1.96 * se)

p <- ggplot(pd, aes(y = ypos, colour = model)) +
  geom_vline(xintercept = 0, colour = "#bbbbbb") +
  geom_segment(aes(x = lo, xend = hi, yend = ypos), linewidth = 0.9) +
  geom_point(aes(x = estimate), size = 2.8) +
  scale_y_continuous(breaks = length(terms_lab):1, labels = unname(terms_lab)) +
  scale_colour_manual(values = setNames(c(SERIES_2, SERIES_1, "#00a888"), mods), name = NULL) +
  labs(title = "Cross-country correlates of enrolment fade once each country is compared with itself",
       subtitle = sprintf("Change in gross secondary enrolment (pp) per unit shown; 95%% CI, SEs clustered by country.\nn = %d country-years, %d countries; all models include year effects.",
                          pd$n_obs[1], pd$n_countries[1]),
       x = "Percentage points of gross secondary enrolment", y = NULL,
       caption = "Associations, not causal effects. Source: Kaggle, Global Development Analysis (2000-2020)") +
  theme_report() + theme(legend.position = "top", legend.justification = "left") +
  guides(colour = guide_legend(nrow = 3))
ggsave("figures/04_pooled_vs_fe.png", p, width = 8.5, height = 5, dpi = 200, bg = "white")

# share of outcome variance that is between countries (intra-class style decomposition)
obs <- panel |> filter(!is.na(sec_enrol))
between_share <- var(ave(obs$sec_enrol, obs$iso3)) / var(obs$sec_enrol)
write_csv(data.frame(between_country_variance_share = between_share), "output/variance_decomposition.csv")

print(res |> mutate(across(c(estimate, se, p), ~ round(.x, 3))))
cat(sprintf("\nShare of enrolment variance that is between countries: %.2f\n", between_share))
