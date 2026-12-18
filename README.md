# County Firearm Fatality Prediction

Which US counties have a high number of firearm deaths, and can you tell from population, migration, income and gun registration data alone? This project merges four public datasets covering 3,141 counties and compares three classifiers in R: Naive Bayes, logistic regression and a decision tree.

It was the final group project for CSE 160 at Lehigh University (Spring 2022).

**[See the full analysis with code, output and plots](analysis.md)**

## Results

A county counts as high-fatality when the source lists more than 200 firearm deaths for it. That is 187 of the 2,238 counties with published data (8.4%). Scores are on a held-out 20% of counties, with high-fatality as the positive class.

| Model | Accuracy | Precision | Recall | F1 | AUC |
|:--|--:|--:|--:|--:|--:|
| Always "not high-fatality" | 0.901 | – | 0.000 | – | 0.500 |
| Population alone (ranking only) | – | – | – | – | 0.982 |
| Naive Bayes | 0.937 | 0.688 | 0.673 | 0.680 | 0.972 |
| Logistic regression | 0.960 | 0.809 | 0.776 | 0.792 | 0.988 |
| Decision tree | 0.966 | 0.833 | 0.816 | 0.825 | 0.976 |

In 10-fold cross-validation, Naive Bayes averages 0.947 accuracy and 0.701 F1.

![ROC curves for Naive Bayes and logistic regression](analysis_files/figure-gfm/nb-lr-1.png)

### What this does and doesn't show

- **Population does most of the work.** The label is a raw count, so big counties are more likely to cross 200. Ranking counties by population alone nearly matches the best model. Predicting deaths per capita would be a harder and more useful question.
- **Accuracy alone is misleading** because 9 in 10 counties are not high-fatality. Precision, recall and F1 are the numbers to compare.
- **Gun data is only state-level.** Each state's registered guns are divided evenly among its counties, and registered guns are a small share of all guns.
- **About 900 counties are excluded** because the source does not publish a count for them. They are mostly small, so the results don't describe small counties well.

## Run it

You need [R](https://www.r-project.org/) 4.x and [Pandoc](https://pandoc.org/) (included with RStudio). From the repository root:

```sh
Rscript -e 'install.packages(c("ggplot2", "ROCR", "e1071", "rpart", "rpart.plot", "rmarkdown"))'
Rscript build_dataset.R
Rscript -e 'rmarkdown::render("analysis.Rmd", output_format = "all")'
```

The second command rebuilds `data/combined_counties.csv` from the raw files. The merged file is already in the repository, so you can skip it. The random seed is fixed, so the results should match the table above.

## Files

| Path | Contents |
|:--|:--|
| `analysis.Rmd` | The analysis: labels, models, evaluation |
| `analysis.md` | The same analysis, rendered for GitHub |
| `build_dataset.R` | Cleans and joins the raw data |
| `data/combined_counties.csv` | Merged dataset, one row per county |
| `data/raw/` | Source data |

## Data sources

| File in `data/raw/` | Source | Notes |
|:--|:--|:--|
| `population_estimates.csv` | [US Census Bureau, county population estimates 2010–2019](https://www2.census.gov/programs-surveys/popest/datasets/2010-2019/counties/totals/) | Population, births, deaths and migration; only 2019 is used |
| `firearm_fatalities.csv` | [County Health Rankings](https://www.countyhealthrankings.org/), firearm fatalities measure | Blank means missing or unreliable |
| `personal_income.csv` | [Bureau of Economic Analysis, personal income by county](https://www.bea.gov/news/2021/personal-income-county-and-metropolitan-area-2020) | 2019, in thousands of dollars |
| `registered_guns.csv` | [World Population Review, gun ownership by state](https://worldpopulationreview.com/state-rankings/gun-ownership-by-state) | State totals averaged over counties |

Washington, DC is left out because the gun and fatality data don't cover it. The BEA reports some Virginia cities together with their neighboring county, and Maui with Kalawao in Hawaii. That combined income is split evenly between them.

## Team

- [Sam Markovich](https://github.com/srm322): data collection, cleaning and merging
- [@Hamzucc](https://github.com/Hamzucc): models and evaluation
- [@mmw423](https://github.com/mmw423): replication write-up
- [@tyr223](https://github.com/tyr223): project team

## Changes since the class submission

In December 2026 the project was cleaned up for publication, with AI assistance. The original submission is in the commit history.

- The original merge lined up firearm fatalities by row order, which gave 182 counties another county's value. `build_dataset.R` now joins by county and also corrects a few mistyped income and gun values.
- Cross-validation now shuffles counties, uses non-overlapping folds and scores the high-fatality class. It previously scored the majority class, which made precision and recall look better than they were.
- All models share one split and a fixed seed, and are compared against simple baselines.
