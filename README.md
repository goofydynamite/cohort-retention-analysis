# Cohort Retention Analysis (Online Retail II)

How long do customers stay active after their first purchase?

I'm grouping every customer of a UK online gift shop by the month of their first purchase and tracking how many buy again at 30, 60 and 90 days, and month by month for a year. The cohort logic will be in SQL with window functions, and the heatmap in Excel.

Work in progress.

## Data

[Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii) from the UCI Machine Learning Repository. Every invoice line from a UK online retailer of giftware, 1 Dec 2009 to 9 Dec 2011. Many of its customers are small shops buying to resell. The original is an Excel file with one sheet per year. I combined both sheets into `data/raw/online_retail_ii.csv.gz` without changing any values.
