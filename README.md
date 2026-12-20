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

## SQL

```
sql/
  00_clean.sql                 data quality counts, clean invoice lines, one row per invoice
  01_first_purchase.sql        first purchase date per customer (GROUP BY, then checked with MIN() OVER)
  02_cohort_assignment.sql     cohort month per customer, every order placed against its cohort
  03_retention_30_60_90.sql    retention within 30/60/90 days, cohort ranking, days to return
  04_monthly_cohort_grid.sql   month-by-month grid, long and wide, plus the average row
  05_cohort_drivers.sql        why: season, first order size, country, the early-2010 check
src/
  run_sql.py                   loads the data into SQLite and runs every query, results to outputs/
  build_excel.py               builds excel/cohort_retention.xlsx from outputs/
  excel_recalc.ps1             opens the workbook in Excel, calculates the formulas, exports the charts as PNGs
```

SQLite has no `DATE_TRUNC`, so the cohort month is `strftime('%Y-%m', first_order_date)`. In PostgreSQL that line would be `DATE_TRUNC('month', first_order_date)`.

Each customer gets one cohort, the month of their first purchase, and it never changes. Later orders are measured from it as days since first purchase and months since the cohort month. Purchase days are numbered with `DENSE_RANK()` so that two invoices on the same day share rank 1.

A cohort only gets a 90-day number once every customer in it has had 90 full days. With the data ending 9 Dec 2011, Aug 2011 is the last cohort with a 90-day figure. In the monthly grid, Dec 2011 is left out (only 9 days of it), and months that hadn't happened yet are blank, which is different from 0%. SQLite has no `PIVOT`, so the wide grid uses one `MAX(CASE WHEN month_number = n ...)` per column.

Query results are saved as CSVs in `outputs/`.

## First results

Jan 2010 to Aug 2011 cohorts, 4,273 customers:

| Window | % who bought again |
|---|---|
| within 30 days | 16.3% |
| within 60 days | 30.8% |
| within 90 days | 40.7% |
| ever (by Dec 2011) | 71.9% |

Best at 90 days were the summer cohorts (Jul 2011 50.5%, Aug 2010 49.7%, Aug 2011 48.6%). Worst were Dec 2010 (15.8%) and Nov 2010 (30.1%). Jan 2010 comes out top at 52.4%, but I think that is existing customers who skipped December 2009 being counted as new.

## Excel workbook

`excel/cohort_retention.xlsx` has five sheets:

- Dashboard: a summary block (new customers and 30, 60 and 90 day retention, all formulas) and four charts: retention by cohort, by month of first purchase, by first order size, and existing customers buying each month.
- Cohorts: the heatmap. Cohorts down the side, months 0 to 12 across, a White - Blue colour scale on months 1 to 12 (month 0 is always 100% and would wash out the rest), and an average row built with `SUMPRODUCT` so each month only averages the cohorts that have reached it. Dec 2009 is shown but not in the average.
- 30-60-90: retention within 30, 60 and 90 days per cohort, a colour scale on each column, rank, and a red-to-green column for points above or below average.
- Drivers: 90-day retention by month of first purchase (2010 against 2011), by first order size and by country, a cohort profile table, and existing customers buying per month.
- Data: the long-format grid as an Excel table, for filtering or pivoting.

The chart pictures in `reports/figures/` are exported from the Dashboard sheet, and the heatmap picture is a copy of the Cohorts sheet.

![Monthly cohort heatmap](reports/figures/01_cohort_heatmap.png)
