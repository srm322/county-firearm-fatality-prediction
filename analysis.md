Predicting High-Fatality Counties from Demographic Data
================
5/2/2022

## Setting up the table

Each row is a US county. A county is labelled `dangerous` when the
source lists more than 200 firearm fatalities for it. Counties with no
published fatality count are dropped. The race columns are dropped first
because most of their values are missing.

``` r
library(ggplot2)
set.seed(160)

data <- read.csv("data/combined_counties.csv", encoding = "UTF-8")
data <- data[, !(names(data) %in% c("AIAN", "Asian", "Black", "Hispanic", "White"))]
data <- na.omit(data)
data$dangerous <- factor(data$NumFirearmFatalities > 200, levels = c(FALSE, TRUE))

nrow(data)
```

    ## [1] 2238

``` r
table(data$dangerous)
```

    ## 
    ## FALSE  TRUE 
    ##  2051   187

``` r
ggplot(data[data$NumFirearmFatalities < 1000, ], aes(NumFirearmFatalities)) +
  geom_histogram(binwidth = 25, boundary = 0, fill = "steelblue") +
  geom_vline(xintercept = 200, linetype = "dashed") +
  labs(title = "Firearm fatalities per county (counties under 1,000)",
       x = "Firearm fatalities", y = "Counties")
```

![](analysis_files/figure-gfm/data-1.png)<!-- -->

## Making the models

All models use the same predictors and the same 80/20 train/test split.

``` r
library(ROCR)
library(e1071)

model_formula <- dangerous ~ POPESTIMATE2019 + NPOPCHG_2019 + BIRTHS2019 +
  NATURALINC2019 + INTERNATIONALMIG2019 + DOMESTICMIG2019 + NETMIG2019 +
  RESIDUAL2019 + GQESTIMATES2019 + RBIRTH2019 + RDEATH2019 + RNATURALINC2019 +
  RINTERNATIONALMIG2019 + RDOMESTICMIG2019 + RNETMIG2019 +
  Personal.income..Thousands.of.dollars. + AVGTotalGuns

split <- sample(2, nrow(data), replace = TRUE, prob = c(.8, .2))
trainData <- data[split == 1, ]
testData <- data[split == 2, ]

# Positive class = "dangerous"
scores <- function(actual, predicted) {
  actual <- actual == "TRUE"
  predicted <- predicted == "TRUE"
  TP <- sum(actual & predicted)
  FP <- sum(!actual & predicted)
  FN <- sum(actual & !predicted)
  precision <- TP / (TP + FP)
  recall <- TP / (TP + FN)
  c(Accuracy = mean(actual == predicted), Precision = precision,
    Recall = recall, F1 = 2 * precision * recall / (precision + recall))
}
auc <- function(p) performance(p, "auc")@y.values[[1]]
```

### Naive Bayes and logistic regression

Some predictors are exact combinations of others (for example, net
migration is international plus domestic migration), and a few large
counties are separated perfectly. Predictions are still usable, but the
individual regression coefficients should not be interpreted.

``` r
nb <- naiveBayes(model_formula, data = trainData)
pNB <- predict(nb, newdata = testData, type = "raw")[, "TRUE"]
curveNB <- prediction(pNB, testData$dangerous)

regressionModel <- glm(model_formula, data = trainData, family = "binomial")
pLR <- predict(regressionModel, testData, type = "response")
curveLR <- prediction(pLR, testData$dangerous)

plot(performance(curveNB, "tpr", "fpr"), col = 1, main = "ROC on held-out counties")
plot(performance(curveLR, "tpr", "fpr"), col = 2, add = TRUE)
legend("bottomright", c("Naive Bayes", "Logistic Regression"), col = 1:2, lty = 1)
```

![](analysis_files/figure-gfm/nb-lr-1.png)<!-- -->

``` r
table(actual = testData$dangerous, naive_bayes = pNB > 0.5)
```

    ##        naive_bayes
    ## actual  FALSE TRUE
    ##   FALSE   430   15
    ##   TRUE     16   33

``` r
table(actual = testData$dangerous, logistic_regression = pLR > 0.5)
```

    ##        logistic_regression
    ## actual  FALSE TRUE
    ##   FALSE   436    9
    ##   TRUE     11   38

### Decision tree

``` r
library(rpart)
library(rpart.plot)

tree <- rpart(model_formula, data = trainData, method = "class")
prp(tree, extra = 1)
```

![](analysis_files/figure-gfm/tree-1.png)<!-- -->

``` r
pTree <- predict(tree, newdata = testData)[, "TRUE"]
table(actual = testData$dangerous, decision_tree = pTree > 0.5)
```

    ##        decision_tree
    ## actual  FALSE TRUE
    ##   FALSE   437    8
    ##   TRUE      9   40

### Test-set comparison

The baseline always predicts “not dangerous”, which is right for most
counties. “Population alone” ranks counties by population with no model,
so it only has an AUC.

``` r
comparison <- rbind(
  "Always \"not dangerous\"" = c(mean(testData$dangerous == "FALSE"), NA, 0, NA),
  "Population alone" = rep(NA, 4),
  "Naive Bayes" = scores(testData$dangerous, pNB > 0.5),
  "Logistic regression" = scores(testData$dangerous, pLR > 0.5),
  "Decision tree" = scores(testData$dangerous, pTree > 0.5)
)
comparison <- cbind(comparison, AUC = c(
  0.5, auc(prediction(testData$POPESTIMATE2019, testData$dangerous)),
  auc(curveNB), auc(curveLR), auc(prediction(pTree, testData$dangerous))))
knitr::kable(comparison, digits = 3)
```

|                        | Accuracy | Precision | Recall |    F1 |   AUC |
|:-----------------------|---------:|----------:|-------:|------:|------:|
| Always “not dangerous” |    0.901 |        NA |  0.000 |    NA | 0.500 |
| Population alone       |       NA |        NA |     NA |    NA | 0.982 |
| Naive Bayes            |    0.937 |     0.688 |  0.673 | 0.680 | 0.972 |
| Logistic regression    |    0.960 |     0.809 |  0.776 | 0.792 | 0.988 |
| Decision tree          |    0.966 |     0.833 |  0.816 | 0.825 | 0.976 |

## 10-fold cross-validation of Naive Bayes

``` r
fold <- sample(rep(1:10, length.out = nrow(data)))
cv <- t(sapply(1:10, function(i) {
  nb <- naiveBayes(model_formula, data = data[fold != i, ])
  scores(data$dangerous[fold == i], predict(nb, newdata = data[fold == i, ]))
}))
knitr::kable(rbind(Mean = colMeans(cv), SD = apply(cv, 2, sd)), digits = 3)
```

|      | Accuracy | Precision | Recall |    F1 |
|:-----|---------:|----------:|-------:|------:|
| Mean |    0.947 |     0.647 |  0.773 | 0.701 |
| SD   |    0.012 |     0.094 |  0.071 | 0.076 |
