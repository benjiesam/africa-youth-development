# Youth development outcomes in Africa: schooling, NEET and unemployment across 54 countries

A reproducible R analysis of two youth development domains, **education** and **work**, across all 54 African countries, built on two Kaggle datasets:

| Part | Outcome | Kaggle dataset |
|---|---|---|
| 1 | Gross secondary enrolment ratio, 2000 to 2020 | **Global Development Analysis (2000-2020)**, [michaelmatta0/global-development-indicators-2000-2020](https://www.kaggle.com/datasets/michaelmatta0/global-development-indicators-2000-2020) (MIT; World Bank WDI via BigQuery) |
| 2 | Youth (15-24) NEET and unemployment by sex, 2000 to 2025 | **Global Youth NEET and Unemployment (2000-2025)**, [jasondtao/global-youth-neet-and-unemployment-2000-2025](https://www.kaggle.com/datasets/jasondtao/global-youth-neet-and-unemployment-2000-2025) (CC BY 4.0) |

The gaps in the data are treated as a finding in their own right rather than something to clean away.

**Part 1, schooling**
1. **Coverage.** How much of the record actually exists, and does missingness follow a pattern?
2. **Trend.** How much did enrolment rise once we stop letting the set of reporting countries change from year to year? Are lagging countries catching up?
3. **Correlates.** Do the familiar cross-country correlates (income, electricity, internet, child mortality) also track enrolment *within* a country over time?

**Part 2, work**
4. **Gender.** How large is the gap between young women and young men in NEET (not in employment, education or training)?
5. **Measurement.** Does youth unemployment tell the same story as NEET, and which one simply tracks national income?

## Key findings: Part 1, schooling

| | Result |
|---|---|
| Coverage | Secondary enrolment is observed in **644 of 1,134 country-years (57%)**. Only **9 countries** report a 2020 value; Zambia reports none at all. The odds that a country reports in a given year fall by about **10% per year** (OR 0.90, p < 0.001). Reporting is only weakly related to development: higher child mortality goes with less reporting (OR 0.99 per death per 1,000, p = 0.06), and GDP per capita is not a significant predictor. |
| Trend | Composition-adjusted enrolment rose from **33% to 58%** (2000 to 2019), about **1.5 pp per year** within countries (SE 0.13). A naive average of whichever countries reported shows a smaller gain (22 pp vs 25 pp) because the early reporters were better off, so the naive series starts too high. |
| Convergence | Among 34 countries with a start (2000-03) and end (2014-20) value, low starters gained only slightly faster: slope **-0.008 pp/yr per pp** of starting level (HC3 SE 0.004, p = 0.07). The cross-country SD did not shrink (23.1 to 23.5) and the IQR widened (22.5 to 38.5). |
| Correlates | **86%** of the variance in enrolment is between countries. In pooled OLS, +10% GDP per capita goes with +0.8 pp enrolment and +10 under-5 deaths per 1,000 with -2.1 pp. Within countries (two-way FE) these shrink to +0.2 and -0.5 pp and lose significance. (Part of the GDP shrinkage may be measurement noise: GDP here is in current US$, so devaluations show up as income falls; see Limitations.) Electricity access looks strong within countries (+3.4 pp per +10 pp, p = 0.002), **but this disappears once each country's own linear trend is allowed for** (+0.3 pp, p = 0.75): electrification and enrolment were simply both rising. |

## Key findings: Part 2, work

| | Result |
|---|---|
| Coverage | Youth unemployment is available for **1,373 of 1,378** country-years, a near-complete series that matches the World Bank's *modeled ILO estimate* exactly (see Data validation), so it is model output, not survey data. NEET is observed in only **298** country-years: 51 countries have at least one value, but 13 of them have just one or two. |
| Gender gap | Female NEET exceeds male NEET in **95% of country-years**. The mean gap is **11.4 pp** (95% CI 8.9 to 13.9, country-clustered): about 31.5% of young women versus 20.1% of young men. Weighting each country once instead of each survey gives 11.1 pp (bootstrap CI 9.1 to 13.3); 2015-2025 only, 10.1 pp (8.1 to 12.3). The largest recent gaps are in the Sahel and North Africa (Sudan, Mali, Mauritania, Algeria, Egypt, Chad). In only four countries (Burundi, The Gambia, Seychelles, Tunisia) do the latest values show young men ahead, and only by a few points. |
| Does the gap close? | Across countries, the gap is not significantly related to income (-1.3 pp per log unit of GDP per capita, p = 0.37). It is weakly smaller where secondary enrolment is higher (-1.0 pp per +10 pp enrolment, p = 0.08, n = 35). |
| Unemployment vs NEET | The two measures only moderately agree (Spearman rho = **0.50**, 50 countries). Youth unemployment rises with income (rho = **0.70** with log GDP per capita), whereas NEET does so much less (rho = **0.38**). The difference is 0.32 (bootstrap 95% CI 0.11 to 0.55), and it holds on a common 2010-2020 window (0.39, CI 0.16 to 0.64) and with year-demeaned values (0.29, CI 0.07 to 0.51), so it is not an artefact of countries being surveyed in different years. Chad (NEET 39%, unemployment 1.4%) and Niger (30% vs 0.6%) are the starkest cases. |

**Bottom line.** African secondary enrolment grew steadily and broadly, but the data cannot tell us *why* at the country level: the classic correlates mainly describe which countries are ahead, not what moves a country forward. And the record is thinning just when recent values matter most. On the work side, youth unemployment is a poor headline indicator for poorer African countries: it largely tracks national income, and low unemployment can sit alongside high NEET, especially among young women. A plausible explanation, not tested here, is that where there is little social protection few young people can afford to be openly unemployed, so non-participation shows up as NEET rather than unemployment. NEET is the more informative outcome, but it is measured rarely.

## Figures

![Reporting heatmap](figures/01_reporting_heatmap.png)

![Naive vs adjusted trend](figures/02_trend_naive_vs_adjusted.png)

![Convergence](figures/03_convergence.png)

![Pooled vs fixed effects](figures/04_pooled_vs_fe.png)

![NEET gender gap](figures/05_neet_gender_gap.png)

![NEET vs youth unemployment](figures/06_neet_vs_unemployment.png)

## Methods

**Sample.** The World Bank Sub-Saharan Africa region plus the six African members of the Middle East & North Africa region (Algeria, Djibouti, Egypt, Libya, Morocco, Tunisia): 54 countries, 2000 to 2020, made rectangular so that missing years are explicit rows.

**Outcome.** `school_enrollment_secondary`, the gross secondary enrolment ratio (WDI SE.SEC.ENRR). Gross ratios count over-age and repeating students and can exceed 100%.

**Coverage model.** Logistic regression of "reported this year" on log GDP per capita, under-5 mortality, year and subregion; a second model uses the previous year's enrolment level. Standard errors clustered by country.

**Composition-adjusted trend.** OLS of enrolment on country and year dummies. The year effects are added to the predicted 2000 level averaged over all countries, so each year's value is what the *same* set of countries would show, rather than whichever ones reported. Confidence bands use country-clustered SEs.

**Convergence.** Beta convergence: annual gain regressed on starting level (HC3 SEs). Sigma convergence: change in SD and IQR between start and end values.

**Correlates.** Three nested specifications, all with year effects and country-clustered SEs: pooled OLS; two-way fixed effects (country + year); and two-way FE with country-specific linear trends. Coefficients are scaled to +10% GDP per capita, +10 pp electricity access, +10 pp internet use and +10 under-5 deaths per 1,000.

**Robustness** (`output/correlates_models.csv`): covariates lagged one year; only countries with at least 10 reported years (33 countries); dropping gross ratios above 100. The pattern (pooled associations that shrink within countries, and an electricity coefficient that vanishes under country trends) holds in every variant.

**Part 2, NEET and unemployment.** The African rows (the same 54 countries) of the dataset's `annual_panel.csv`, keeping female and male NEET and youth unemployment (ages 15-24). Sex-specific rates are averaged with equal weight. The gender gap is female minus male NEET; its mean has a country-clustered CI. NEET and unemployment are compared using country averages over the years where NEET is observed, with Spearman correlations. Their link to income uses mean log GDP per capita from the Part 1 data over the same country-years (to 2020), with a 4,000-draw country bootstrap for the difference between the two correlations. The gap's relation to income and enrolment uses country-level OLS with a subregion dummy and HC3 SEs.

## Robustness added after review

| Concern | Check | Result |
|---|---|---|
| Gender gap driven by heavily surveyed countries | Country-weighted mean; 2015-2025 only | 11.1 pp and 10.1 pp; female NEET higher in 98% / 92% of countries |
| Correlations confounded by survey year | Common 2010-2020 window; year-demeaned values | Unemployment-income rho 0.70 / 0.68 vs NEET-income 0.31 / 0.40; gap stays significant |
| Late trend rests on few reporters | Countries with >= 10 reported years | Gain 2000-2019 of 25.6 pp vs 25.2 pp; trend 1.57 vs 1.51 pp/yr |
| Regression to the mean in convergence | Window averages as start and end values | Slope -0.007 (p = 0.15): still no meaningful catch-up |

Tables: `output/robust_*.csv`. Package versions: `output/sessionInfo.txt`.

## Data validation

Spot checks against the live World Bank API (December 2026):

- **Youth unemployment** (Part 2) for Chad, Niger and Gabon, 2018-2022, matches `SL.UEM.1524.FE.ZS` (*modeled ILO estimate*) to three decimals.
- **Female NEET** (Part 2) for Egypt, Ghana and South Africa, 2013-2019, matches `SL.UEM.NEET.FE.ZS` exactly, including Ghana's missing years.
- **Secondary enrolment** (Part 1) for Ghana and Kenya, 2008-2012: same missing years as `SE.SEC.ENRR`; values differ by about 1 pp (older vintage).

To confirm the committed Part 2 subset against the full Kaggle file, see `R/prep_neet_subset.R`.

## Limitations

- **Two domains, not a full youth development index.** Youth health and civic participation are not covered. The total `unemployment_rate` in the Part 1 file is not used, and neither are its composite indices (for example `human_development_index`), which are the dataset author's own constructions.
- **Part 2 dataset provenance.** The NEET dataset is recent and lightly used on Kaggle, and its status columns are empty for every African row. Its near-complete youth unemployment series, including values to 2025, is almost certainly modelled (ILO-style) rather than observed; recent years may be projections. Spot checks against official ILO or World Bank figures are advisable before citing country values. Single-year jumps (for example Mauritius 2020, Niger 2017) are kept as published.
- **NEET is sparse and cross-sectional.** With a median of 4 observations per country (among the 51 with any), Part 2 does not attempt within-country models; its income and enrolment comparisons are between-country associations only.
- **Older WDI vintage in Part 1.** Missing years match the live World Bank series (Ghana 2010 and Kenya 2010-2012 are missing there too), but values differ slightly because WDI revises its back data (Ghana 2009: 48.8 here vs 47.9 in the current release). Results describe this snapshot.
- **GDP is in current US dollars.** Devaluations (for example Nigeria, 3,099 to 1,969 US$ per head between 2014 and 2017) appear as income falls. This adds noise to the within-country GDP coefficients, biasing them toward zero, so the "GDP fades within countries" result is weaker evidence than its standard errors suggest. The file has no constant-price series.
- **Specification search.** Part 1 reports 12 model variants and Part 2 several correlations; no multiple-testing correction is applied. Borderline results (p = 0.06 to 0.08) should be read as suggestive.
- **Sex averages are unweighted.** Combined NEET and unemployment rates are the simple mean of the female and male rates, not population-weighted.
- **Country-trend model is demanding.** Countries with only a handful of reported years contribute little once a country-specific trend is added; the result holds in the 33 countries with at least 10 years.
- **Gross, not net, enrolment.** Rising GER can partly reflect over-age enrolment and repetition rather than more young people reaching secondary school on time.
- **Associations only.** Fixed effects remove stable country differences and common shocks, not time-varying confounding or reverse causation.
- **Missingness.** The models use observed years only. The coverage audit suggests reporting depends mostly on calendar time, which country fixed effects absorb, but values are unlikely to be missing completely at random.

## Reproduce

Requires R (≥ 4.3) with `readr`, `dplyr`, `tidyr`, `ggplot2`, `scales`, `sandwich`, `lmtest`.

```r
# from the repository root
source("R/run_all.R")
```

```
data/raw/        Part 1 Kaggle CSV (unmodified); Part 2 African subset of annual_panel.csv
data/processed/  africa_panel.csv (built by 00_clean.R)
R/               00_clean, 01_coverage, 02_trends, 03_correlates, 04_youth_labour, 05_robustness,
                 theme, run_all, prep_neet_subset (optional)
output/          every table behind the numbers above (CSV)
figures/         PNG figures
```

## Data credit

Michael Matta, *Global Development Analysis (2000-2020)*, Kaggle, 2025 (MIT licence). Underlying data: World Bank, World Development Indicators.

jasondtao, *Global Youth NEET and Unemployment (2000-2025)*, Kaggle (CC BY 4.0). `data/raw/youth_neet_unemployment_africa.csv` keeps the African rows and the six columns used here; download the full `annual_panel.csv` from Kaggle to rebuild it.

Author: Benjamin Sam
