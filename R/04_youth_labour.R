# 04_youth_labour.R
# Part 2: youth labour outcomes (ages 15-24) from the Kaggle dataset
# "Global Youth NEET and Unemployment (2000-2025)" (jasondtao/global-youth-neet-and-unemployment-2000-2025).
# data/raw/youth_neet_unemployment_africa.csv is the African subset of its annual_panel.csv
# (same 54 countries as Part 1; columns iso3, year, female/male NEET %, female/male youth unemployment %).
#
# Questions
#  (a) How large is the gender gap in NEET (not in employment, education or training)?
#  (b) Does youth unemployment tell the same story as NEET? If not, which one tracks
#      national income, and what does that mean for using unemployment as a youth outcome?

suppressPackageStartupMessages({library(readr); library(dplyr); library(tidyr); library(ggplot2); library(sandwich); library(lmtest)})
source("R/theme.R")

yl <- read_csv("data/raw/youth_neet_unemployment_africa.csv", show_col_types = FALSE) |>
  mutate(neet = (f_neet + m_neet) / 2, unemp = (f_unemp + m_unemp) / 2,   # simple average of the sexes
         neet_gap = f_neet - m_neet)
panel <- read_csv("data/processed/africa_panel.csv", show_col_types = FALSE)
names_tbl <- panel |> distinct(iso3, country, subregion)
yl <- yl |> left_join(names_tbl, by = "iso3")

neet_obs <- yl |> filter(!is.na(f_neet), !is.na(m_neet))

# ---- (0) coverage ----
cov <- neet_obs |> count(iso3, country, name = "neet_years") |>
  right_join(names_tbl, by = c("iso3", "country")) |>
  mutate(neet_years = coalesce(neet_years, 0L)) |> arrange(neet_years)
write_csv(cov, "output/neet_coverage_by_country.csv")
cov_summary <- tibble(
  neet_country_years = nrow(neet_obs),
  countries_with_any = sum(cov$neet_years > 0),
  countries_with_le2 = sum(cov$neet_years > 0 & cov$neet_years <= 2),
  unemp_country_years = sum(!is.na(yl$unemp)),
  unemp_share_of_rows = mean(!is.na(yl$unemp)))
write_csv(cov_summary, "output/neet_coverage_summary.csv")

# ---- (a) gender gap ----
gap_all <- neet_obs |> summarise(
  n = n(), share_female_higher = mean(neet_gap > 0),
  mean_gap = mean(neet_gap), median_gap = median(neet_gap),
  mean_female = mean(f_neet), mean_male = mean(m_neet))
# country-clustered CI for the mean gap (intercept-only model)
m_gap <- lm(neet_gap ~ 1, data = neet_obs)
ci_gap <- coefci(m_gap, vcov = vcovCL(m_gap, cluster = ~ iso3))
gap_all <- gap_all |> mutate(gap_ci_lo = ci_gap[1, 1], gap_ci_hi = ci_gap[1, 2])
write_csv(gap_all, "output/neet_gender_gap_summary.csv")

latest <- neet_obs |> filter(year >= 2015) |> group_by(iso3) |> slice_max(year, n = 1) |> ungroup()
write_csv(latest |> select(iso3, country, subregion, year, f_neet, m_neet, neet_gap, f_unemp, m_unemp),
          "output/neet_latest_2015plus.csv")

ord <- latest |> arrange(neet_gap) |> pull(country)
db <- latest |> mutate(lab = paste0(country, " (", year, ")"), lab = factor(lab, levels = paste0(ord, " (", year[match(ord, country)], ")")))
db_long <- db |> select(lab, Female = f_neet, Male = m_neet) |> pivot_longer(-lab, names_to = "sex", values_to = "neet")
p5 <- ggplot(db) +
  geom_segment(aes(x = m_neet, xend = f_neet, y = lab, yend = lab), colour = "#c8c8c8", linewidth = 1.2) +
  geom_point(data = db_long, aes(neet, lab, colour = sex), size = 2.6) +
  scale_colour_manual(values = c(Female = SERIES_2, Male = SERIES_1), name = NULL) +
  labs(title = "Young women are more often out of work and school than young men",
       subtitle = sprintf("Share of 15-24 year-olds not in employment, education or training (NEET), latest year 2015-2025.\n%d countries, sorted by gap. Across all %d country-years, female NEET is higher in %.0f%%; mean gap %.1f pp (95%% CI %.1f to %.1f).",
                          nrow(db), gap_all$n, 100 * gap_all$share_female_higher, gap_all$mean_gap, gap_all$gap_ci_lo, gap_all$gap_ci_hi),
       x = "NEET rate (%)", y = NULL,
       caption = "Source: Kaggle, Global Youth NEET and Unemployment (2000-2025). CI uses country-clustered SEs.") +
  theme_report() + theme(legend.position = "top", legend.justification = "left",
                         axis.text.y = element_text(size = 8))
ggsave("figures/05_neet_gender_gap.png", p5, width = 8.5, height = 10, dpi = 200, bg = "white")

# ---- (b) NEET versus youth unemployment, and which one tracks income ----
# country means over the years where NEET is observed (unemployment taken from the same years)
cm <- neet_obs |> filter(!is.na(unemp)) |>
  group_by(iso3, country, subregion) |>
  summarise(neet = mean(neet), unemp = mean(unemp), years = n(), .groups = "drop")
# income: mean log GDP per capita (Part 1 data, 2000-2020) over the same country-years
inc <- neet_obs |> select(iso3, year) |>
  inner_join(panel |> select(iso3, year, log_gdp_pc, sec_enrol), by = c("iso3", "year")) |>
  group_by(iso3) |> summarise(log_gdp_pc = mean(log_gdp_pc, na.rm = TRUE),
                              sec_enrol = mean(sec_enrol, na.rm = TRUE), .groups = "drop") |>
  mutate(across(c(log_gdp_pc, sec_enrol), ~ ifelse(is.nan(.x), NA, .x)))
cm <- cm |> left_join(inc, by = "iso3")
write_csv(cm, "output/neet_vs_unemployment_country_means.csv")

spear <- function(x, y) {
  ok <- complete.cases(x, y); ct <- suppressWarnings(cor.test(x[ok], y[ok], method = "spearman"))
  c(rho = unname(ct$estimate), p = ct$p.value, n = sum(ok))
}
cors <- rbind(
  "NEET vs youth unemployment" = spear(cm$neet, cm$unemp),
  "Youth unemployment vs log GDP per capita" = spear(cm$unemp, cm$log_gdp_pc),
  "NEET vs log GDP per capita" = spear(cm$neet, cm$log_gdp_pc),
  "Youth unemployment vs secondary enrolment" = spear(cm$unemp, cm$sec_enrol),
  "NEET vs secondary enrolment" = spear(cm$neet, cm$sec_enrol))
cors <- data.frame(pair = rownames(cors), cors, row.names = NULL)
write_csv(cors, "output/neet_unemployment_correlations.csv")

# bootstrap the difference between the two income correlations (countries resampled)
set.seed(2026)
cc <- cm |> filter(!is.na(log_gdp_pc))
boot <- replicate(4000, {
  b <- cc[sample(nrow(cc), replace = TRUE), ]
  suppressWarnings(cor(b$unemp, b$log_gdp_pc, method = "spearman") - cor(b$neet, b$log_gdp_pc, method = "spearman"))
})
boot_tab <- tibble(diff = suppressWarnings(cor(cc$unemp, cc$log_gdp_pc, method = "spearman") -
                                             cor(cc$neet, cc$log_gdp_pc, method = "spearman")),
                   lo = quantile(boot, 0.025, na.rm = TRUE), hi = quantile(boot, 0.975, na.rm = TRUE), n = nrow(cc))
write_csv(boot_tab, "output/income_correlation_difference_bootstrap.csv")

# the countries where the two measures disagree most (rank difference)
cm <- cm |> mutate(rank_neet = rank(-neet), rank_unemp = rank(-unemp), rank_diff = rank_unemp - rank_neet)
lab <- cm |> filter(rank(-abs(rank_diff)) <= 7 | rank(-unemp) <= 2)
lim <- c(0, max(c(cm$neet, cm$unemp)) * 1.05)
p6 <- ggplot(cm, aes(neet, unemp)) +
  geom_abline(slope = 1, intercept = 0, colour = "#bbbbbb", linetype = "dashed") +
  geom_point(shape = 21, size = 2.8, colour = SERIES_1, fill = "#84b9f3", stroke = 0.6) +
  geom_text(data = lab, aes(label = country), size = 3, colour = TEXT_2, vjust = -0.9) +
  annotate("text", x = lim[2] * 0.97, y = lim[2] * 0.93, label = "equal rates", colour = TEXT_2, size = 3, hjust = 1) +
  coord_equal(xlim = lim, ylim = lim) +
  labs(title = "Low youth unemployment does not mean young people are in work or school",
       subtitle = sprintf("Country averages over years with NEET data (n = %d). Spearman rho = %.2f.\nYouth unemployment tracks income closely (rho = %.2f with log GDP per capita); NEET much less (rho = %.2f).",
                          nrow(cm), cors$rho[1], cors$rho[2], cors$rho[3]),
       x = "NEET rate, ages 15-24 (%)", y = "Youth unemployment rate, ages 15-24 (%)",
       caption = "Unemployment is a share of the youth labour force; NEET is a share of all youth, so the two can cross.\nAverages of female and male rates. Source: Kaggle, Global Youth NEET and Unemployment (2000-2025); GDP from Part 1 data.") +
  theme_report()
ggsave("figures/06_neet_vs_unemployment.png", p6, width = 8, height = 7.5, dpi = 200, bg = "white")

# ---- does the gender gap shrink with development? (country level, cross-section) ----
gap_c <- neet_obs |> group_by(iso3) |> summarise(gap = mean(neet_gap), years = n(), .groups = "drop") |>
  left_join(inc, by = "iso3") |> left_join(names_tbl, by = "iso3")
m_gdp <- lm(gap ~ log_gdp_pc + subregion, data = gap_c)
m_enr <- lm(gap ~ sec_enrol + subregion, data = gap_c)
tidy_hc <- function(m, lbl) {ct <- coeftest(m, vcov = vcovHC(m, type = "HC3"))
  data.frame(model = lbl, term = rownames(ct), estimate = ct[, 1], se = ct[, 2], p = ct[, 4], n = nobs(m), row.names = NULL)}
gap_models <- bind_rows(tidy_hc(m_gdp, "gap ~ log GDP pc + subregion"), tidy_hc(m_enr, "gap ~ secondary enrolment + subregion"))
write_csv(gap_models, "output/neet_gap_models.csv")

cat("Coverage:\n"); print(cov_summary)
cat("\nGender gap:\n"); print(gap_all)
cat("\nCorrelations:\n"); print(cors, digits = 3)
cat("\nBootstrap difference (unemp-income rho minus NEET-income rho):\n"); print(boot_tab)
cat("\nGap models:\n"); print(gap_models, digits = 3)
cat("\nBiggest disagreements:\n"); print(cm |> arrange(desc(abs(rank_diff))) |> select(country, neet, unemp, rank_diff) |> head(8))
