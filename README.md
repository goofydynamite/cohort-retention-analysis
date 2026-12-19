# Cohort Retention Analysis (Online Retail II)

How long do customers stay active after their first purchase?

I'm grouping every customer of a UK online gift shop by the month of their first purchase and tracking how many buy again at 30, 60 and 90 days, and month by month for a year. The cohort logic will be in SQL with window functions, and the heatmap in Excel.

Work in progress.

## Data

[Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii) from the UCI Machine Learning Repository. Every invoice line from a UK online retailer of giftware, 1 Dec 2009 to 9 Dec 2011. Many of its customers are small shops buying to resell. The original is an Excel file with one sheet per year. I combined both sheets into `data/raw/online_retail_ii.csv.gz` without changing any values.

Cleaning, all done in [sql/00_clean.sql](sql/00_clean.sql):

| Removed | Lines | Why |
|---|---|---|
| no customer ID | 243,007 | can't follow a person over time |
| cancellations (invoice starts with C) | 18,744 | not a purchase |
| non-product codes | 2,915 | postage, carriage, manual entries, bank charges, Amazon fees, test lines, gift vouchers |
| price 0 or less | 71 | free samples and adjustments |
| exact duplicate lines | 26,055 | same line keyed in twice |

That leaves 776,579 lines, grouped into 36,594 orders from 5,852 customers.

The data starts on 1 Dec 2009, but the shop was trading long before. Every existing customer shows up with a "first" purchase in Dec 2009, so I'll treat Dec 2009 as an existing-customer group rather than a real cohort. Two invoices from the same customer on the same day count as one purchase.

## SQL so far

```
sql/
  00_clean.sql                 data quality counts, clean invoice lines, one row per invoice
  01_first_purchase.sql        first purchase date per customer (GROUP BY, then checked with MIN() OVER)
  02_cohort_assignment.sql     cohort month per customer, every order placed against its cohort
src/
  run_sql.py                   loads the data into SQLite and runs every query, results to outputs/
```

SQLite has no `DATE_TRUNC`, so the cohort month is `strftime('%Y-%m', first_order_date)`. In PostgreSQL that line would be `DATE_TRUNC('month', first_order_date)`.

Each customer gets one cohort, the month of their first purchase, and it never changes. Later orders are measured from it as days since first purchase and months since the cohort month. Purchase days are numbered with `DENSE_RANK()` so that two invoices on the same day share rank 1.
