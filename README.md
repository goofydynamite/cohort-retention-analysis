# Cohort Retention Analysis (Online Retail II)

How long do customers stay active after their first purchase?

I grouped every customer of a UK online gift shop by the month of their first purchase and tracked how many bought again at 30, 60 and 90 days, and month by month for a year. All the cohort logic is in SQL with window functions. The heatmap and dashboard are in Excel.

Short answer: 40.7% of new customers buy again within 90 days, and 72% buy again at some point. Retention depends heavily on when a customer first buys. Customers won in July or August retained best (47.5% across both summers), because their first 90 days run into the September to November rush when this shop's customers stock up for Christmas. Customers won in November and December retained worst (Dec 2010: 15.8%). They buy for Christmas and mostly don't come back until the next one.

The full write-up is in [reports/findings.md](reports/findings.md).

Tools: SQL (SQLite, window functions), Python (pandas, openpyxl) to run the queries and build the workbook, Excel for the heatmap and dashboard.

| | |
|---|---|
| Raw invoice lines | 1,067,371 |
| Clean lines / orders / customers | 776,579 / 36,594 / 5,852 |
| Cohorts compared (Jan 2010 to Aug 2011) | 20 cohorts, 4,273 customers |
| Back within 90 days | 40.7% |
| Best cohort I trust / worst cohort | Jul 2011 50.5% / Dec 2010 15.8% |

Contents: [Data](#data) · [Every step](#every-step-start-to-finish) · [How it is built](#how-it-is-built) · [Checks](#checks) · [Results](#results)

![Monthly cohort heatmap](reports/figures/01_cohort_heatmap.png)

## Data

[Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii) from the UCI Machine Learning Repository. Every invoice line from a UK online retailer of giftware, 1 Dec 2009 to 9 Dec 2011. Many of its customers are small shops buying to resell. The original is an Excel file with one sheet per year. I combined both sheets into `data/raw/online_retail_ii.csv.gz` without changing any values (step 1 below).

Cleaning, all done in [sql/00_clean.sql](sql/00_clean.sql):

| Rule, in order | Lines removed | % of raw | Why |
|---|---|---|---|
| 1. no customer ID | 243,007 | 22.8% | can't follow a person over time |
| 2. cancellations (invoice starts with C) | 18,744 | 1.8% | not a purchase |
| 3. quantity 0 or less | 0 | 0.0% | all returns were already caught by rule 2 |
| 4. price 0 or less | 71 | 0.0% | free samples and adjustments |
| 5. non-product codes | 2,915 | 0.3% | postage, carriage, manual entries, bank charges, Amazon fees, test lines, gift vouchers |
| 6. exact duplicate lines | 26,055 | 2.4% | same line keyed in twice |
| kept | 776,579 | 72.8% | |

Each line is counted under the first rule it breaks, so the rows add up to the 1,067,371 raw lines. The 776,579 clean lines group into 36,594 orders from 5,852 customers.

Two things about this data change the results if you miss them:

- The data starts on 1 Dec 2009, but the shop was trading long before. Every existing customer shows up with a "first" purchase in Dec 2009. I treat Dec 2009 as an existing-customer group and leave it out of all comparisons. Jan and Feb 2010 are probably affected too (see the findings).
- Two invoices from the same customer on the same day count as one purchase, not a repeat visit.

## Every step, start to finish

### 1. Raw data

1. Downloaded the zip from UCI. It holds one Excel file, `online_retail_II.xlsx`, with two sheets: "Year 2009-2010" (525,461 rows) and "Year 2010-2011" (541,910 rows).
2. Stacked the two sheets into one table of 1,067,371 rows with [src/prepare_raw.py](src/prepare_raw.py). No rows dropped, no values changed.
3. Saved Customer ID as a whole number. Excel stores it as a decimal (12346.0) because some rows are blank.
4. Saved the result as `data/raw/online_retail_ii.csv.gz` (15 MB instead of 45 MB), so the rest of the project never has to open the Excel file.

### 2. Loading

5. [src/run_sql.py](src/run_sql.py) reads the CSV and loads it into a SQLite database (`data/retail.db`) as one table, `raw_transactions`.
6. Renamed the columns to lower case with underscores (`Customer ID` becomes `customer_id`, `InvoiceDate` becomes `invoice_date`, and so on). Nothing else changes at this stage.

### 3. Cleaning ([sql/00_clean.sql](sql/00_clean.sql))

7. Checked the rules below in order and counted how many lines each one removes, including the duplicates and the lines kept. The counts are saved to `outputs/data_quality.csv` and add up to the raw total.
8. Removed lines with no customer ID (243,007 lines, 22.8%).
9. Removed cancellations, invoices starting with "C" (18,744 lines, 1.8%). Once lines without a customer ID are gone, every line with a negative quantity is on a cancellation invoice, so returns go here too.
10. Removed lines with a price of 0 or less (71 lines).
11. Removed lines that aren't products (2,915 lines): POST, DOT and C2 (postage and carriage), M and m (manual entries), D and S (discounts and samples), B (bad debt), BANK CHARGES, AMAZONFEE, PADS, CRUK (charity donations), anything starting ADJUST or TEST, and gift vouchers (gift_...).
12. Removed exact duplicate lines, where every column is the same (26,055 lines). Found with `ROW_NUMBER()` over all columns, keeping the first copy.
13. Added a line value: quantity times price.
14. Grouped the 776,579 clean lines into one row per invoice (36,594 orders): customer, country, date and time, number of lines, number of different products, units, and order value.

### 4. Cohorts ([sql/01_first_purchase.sql](sql/01_first_purchase.sql), [sql/02_cohort_assignment.sql](sql/02_cohort_assignment.sql))

15. Found each customer's first purchase date with `MIN(order_date)` and `GROUP BY`, then got the same result a second way with `MIN() OVER (PARTITION BY customer_id)` as a check. Mismatches: 0.
16. Gave each customer a cohort, the year and month of their first purchase. It never changes.
17. For every order, worked out the days since that customer's first purchase and the months since their cohort month.
18. Numbered each customer's purchase days with `DENSE_RANK()`, so two invoices on the same day are one purchase day.
19. Marked Dec 2009 as the existing-customer group (the data starts on 1 Dec 2009, so everyone already trading looks new that month).

### 5. Retention ([sql/03_retention_30_60_90.sql](sql/03_retention_30_60_90.sql), [sql/04_monthly_cohort_grid.sql](sql/04_monthly_cohort_grid.sql))

20. For every customer, used `LEAD()` to find the date of their next purchase day and the gap in days.
21. Counted a customer as retained at 30, 60 or 90 days if that gap is 1 to N days.
22. Only gave a cohort an N-day figure once its last day plus N days is on or before 9 Dec 2011 (the last day in the data). So Aug 2011 is the last cohort with a 90-day figure.
23. Left Dec 2009 out of all the averages and rankings.
24. Built the monthly grid: for each cohort and each month 0 to 12, the share of the cohort that placed at least one order in that month.
25. Left Dec 2011 out of the grid (only 9 days of it), and left cells blank where the month hadn't happened yet.
26. Ranked cohorts with `RANK()`, compared each with the customer-weighted average using `SUM() OVER ()`, and added a 3-month rolling average.

### 6. Looking for reasons ([sql/05_cohort_drivers.sql](sql/05_cohort_drivers.sql))

27. Compared 90-day retention for the same calendar month in 2010 and 2011.
28. Split customers into four equal groups by the size of their first order with `NTILE(4)` and compared retention.
29. Compared retention by country, folding countries with fewer than 30 new customers into "Other".
30. Counted existing customers buying in each calendar month, to see the shop's busy season.
31. For each cohort, worked out what share of its 90-day returns happened in September to November.

All query results are saved as CSVs in `outputs/`, one file per query.

### 7. Excel workbook ([src/build_excel.py](src/build_excel.py))

The workbook is built from the CSVs in `outputs/`. These are the steps, written so they can be repeated by hand in Excel.

Cohorts sheet (the heatmap):

32. Title in A1. Headers in row 4: Cohort, Customers, M0 to M12. Grey fill, bold, thin borders.
33. Pasted `outputs/cohort_grid_wide.csv` into A5:O28 (24 cohorts, Dec 2009 to Nov 2011). Number format `0.0%` on C5:O28.
34. Put Dec 2009 in italics, with a note in A2 saying it is existing customers.
35. Average row in row 29, one formula per month. For month 1: `=SUMPRODUCT($B$6:$B$28,D6:D28)/SUMPRODUCT($B$6:$B$28,--(D6:D28<>""))`. This weights each cohort by its size, skips blank cells (months not reached yet) and starts at row 6, so Dec 2009 isn't included.
36. Medium top border on the average row to separate it.
37. Conditional formatting > Color Scales > White - Blue on D5:O28 (months 1 to 12). Month 0 is left out because it is always 100% and would wash out every other colour.
38. Freeze panes at C5, so cohort names and headers stay visible while scrolling.

30-60-90 sheet:

39. Pasted `outputs/retention_30_60_90.csv` joined with the rank and difference from `outputs/cohort_ranking.csv`. Insert > Table on A1:G23, style Table Style Medium 2.
40. Format `0.0%` on the 30, 60 and 90 day columns. Custom format `+0.0%;-0.0%;0.0%` on "vs avg", so above-average cohorts show a plus sign.
41. White - Blue colour scale on each of the 30, 60 and 90 day columns separately (C2:C23, D2:D23, E2:E23).
42. Red - White - Green colour scale on "vs avg" (G2:G23), with the midpoint set to the number 0, so below average is red and above is green.
43. Average row in row 25 with the same `SUMPRODUCT` formula as the Cohorts sheet.
44. Second table at I1:L9 from `outputs/days_to_return_distribution.csv`: how long returning customers took to come back.

Drivers sheet:

45. Five tables, all Table Style Medium 2: retention by month of first purchase, 2010 against 2011 (A1:C13); by first order size (A16:D20); by country (A23:D27); the cohort profile (G1:M21); and returning customers per calendar month (O1:R24).
46. White - Blue colour scale on the retention column of each table, on "Returned Sep-Nov" in the cohort profile, and on the returning-customer index.

Data sheet:

47. `outputs/cohort_grid_long.csv` as a table (A1:E301) with filter buttons, for anyone who wants to filter or build a pivot table.

Dashboard sheet (first sheet in the file):

48. Summary block in A4:B9, all formulas pointing at the 30-60-90 sheet: new customers `=SUM('30-60-90'!B2:B21)` and the 30, 60 and 90 day rates, each weighted by cohort size, for example `=SUMPRODUCT('30-60-90'!$B$2:$B$21,'30-60-90'!E2:E21)/SUM('30-60-90'!$B$2:$B$21)`. Rows 2 to 21 are the Jan 2010 to Aug 2011 cohorts, the ones with a full 90 days. Best and worst cohort typed in from the ranking.
49. Line chart, "Back within 30 / 60 / 90 days, by cohort": Insert > Line on '30-60-90'!A1:A21 and C1:E21.
50. Clustered column chart, "90-day retention by month of first purchase": Drivers!A1:C13, one series for 2010 and one for 2011.
51. Column chart, "90-day retention by first order size": Drivers!A16:A20 and D16:D20.
52. Line chart, "Existing customers buying each month": Drivers!O1:O24 and P1:P24.
53. Percentage axis format `0%` on the three retention charts, legends on the right, straight lines (no smoothing).

Whole file:

54. Widened columns so headers aren't cut off, and set the file's author to my name.
55. Opened the file in Excel with [src/excel_recalc.ps1](src/excel_recalc.ps1) to calculate the formulas, turned off gridlines on the Dashboard and Cohorts sheets, and saved. The script prints the month 1 and month 12 averages and the dashboard's 90-day figure, which should match `outputs/grid_column_average.csv` (21.0% and 18.4%) and `outputs/retention_overall.csv` (40.7%).

### 8. Pictures for this README

56. The same script exports each Dashboard chart as a PNG (Chart > Export) to `reports/figures/02` to `05`.
57. It also copies the Cohorts grid (A4:O29) as a picture and saves it as `reports/figures/01_cohort_heatmap.png`, so the heatmap at the top of this page is the actual Excel sheet.

## How it is built

```
data/raw/online_retail_ii.csv.gz  the raw data, both Excel sheets stacked (15 MB)
sql/
  00_clean.sql                 data quality counts, clean invoice lines, one row per invoice
  01_first_purchase.sql        Day 1: first purchase date per customer (GROUP BY, then checked with MIN() OVER)
  02_cohort_assignment.sql     Day 2: cohort month per customer, every order placed against its cohort
  03_retention_30_60_90.sql    Day 3: retention within 30/60/90 days, cohort ranking, days to return
  04_monthly_cohort_grid.sql   month-by-month grid, long and wide, plus the average row
  05_cohort_drivers.sql        why: season, first order size, country, the early-2010 check
src/
  prepare_raw.py               turns the UCI Excel download into data/raw/online_retail_ii.csv.gz (run once)
  run_sql.py                   loads the data into SQLite and runs every query, results to outputs/
  build_excel.py               builds excel/cohort_retention.xlsx from outputs/
  excel_recalc.ps1             opens the workbook in Excel, calculates the formulas, exports the charts as PNGs
run_all.py                     runs run_sql.py, build_excel.py and excel_recalc.ps1 (under a minute)
outputs/                       one CSV per query (18 files)
excel/cohort_retention.xlsx    the workbook
reports/                       findings, interview notes, chart pictures
```

To rebuild everything:

```
py run_all.py
```

Needs Python with pandas and openpyxl. SQLite comes with Python. The last step needs Excel on Windows; without it the formulas still calculate when you open the file, but the PNGs in `reports/figures/` aren't refreshed.

### The SQL

Every CTE has a comment saying what it does. This is the core of the 30/60/90 day view, from [sql/03_retention_30_60_90.sql](sql/03_retention_30_60_90.sql). `LEAD()` looks one row ahead in each customer's own timeline to find their next purchase day:

```sql
WITH purchase_days AS (
    -- one row per customer per day they bought something
    SELECT DISTINCT customer_id, cohort_month, first_order_date, order_date
    FROM   order_activity
), with_next AS (
    SELECT  customer_id, cohort_month, first_order_date, order_date,
            LEAD(order_date) OVER (PARTITION BY customer_id ORDER BY order_date) AS next_order_date,
            ROW_NUMBER()     OVER (PARTITION BY customer_id ORDER BY order_date) AS day_seq
    FROM    purchase_days
)
SELECT  customer_id, cohort_month, first_order_date, next_order_date,
        CAST(julianday(next_order_date) - julianday(first_order_date) AS INTEGER) AS days_to_return
FROM    with_next
WHERE   day_seq = 1;   -- keep the first purchase day; days_to_return is NULL if they never came back
```

The window functions used across the project:

| Function | Where | What for |
|---|---|---|
| `ROW_NUMBER() OVER (PARTITION BY every column)` | 00 | finding exact duplicate lines |
| `MIN() OVER (PARTITION BY customer)` | 01 | first purchase date on every order row, as a check against the GROUP BY version |
| `DENSE_RANK() OVER (PARTITION BY customer ORDER BY order_date)` | 02 | numbering each customer's purchase days, so same-day invoices share rank 1 |
| `LEAD(order_date) OVER (PARTITION BY customer ...)` | 03 | date of the customer's next purchase, which gives days to return |
| `RANK() OVER (ORDER BY retention DESC)` | 03 | cohort league table |
| `SUM() OVER ()` | 00, 03 | totals on every row, for "% of" and "vs average" |
| `AVG() OVER (ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)` | 03 | 3-month rolling average |
| `SUM(COUNT(*)) OVER (ORDER BY ...)` | 03 | cumulative % of returners by days to return |
| `NTILE(4) OVER (ORDER BY first_order_value)` | 05 | splitting customers into four equal groups by first order size |
| `COUNT(*) OVER (PARTITION BY country)` | 05 | folding small countries into "Other" |

SQLite has no `DATE_TRUNC`, so the cohort month is `strftime('%Y-%m', first_order_date)`. In PostgreSQL that line would be `DATE_TRUNC('month', first_order_date)`. It also has no `PIVOT`, so the wide grid uses one `MAX(CASE WHEN month_number = n ...)` per column.

Recent cohorts have had less time to come back, so they would look worse for no real reason. A cohort only gets a 90-day number once every customer in it has had 90 full days. With the data ending 9 Dec 2011, Aug 2011 is the last cohort with a 90-day figure. In the monthly grid, Dec 2011 is left out (only 9 days of it), and months that hadn't happened yet are blank, which is different from 0%.

### The Excel workbook

`excel/cohort_retention.xlsx` has five sheets:

- Dashboard: a summary block (new customers and 30, 60 and 90 day retention, all formulas) and four charts: retention by cohort, by month of first purchase, by first order size, and existing customers buying each month.
- Cohorts: cohorts down the side, months 0 to 12 across, a white-to-blue colour scale on months 1 to 12 (month 0 is always 100% and would wash out the rest), and an average row built with `SUMPRODUCT` so each month only averages the cohorts that have reached it. Dec 2009 is shown but not in the average.
- 30-60-90: retention within 30, 60 and 90 days per cohort, a colour scale on each column, rank, and a red-to-green column for points above or below average. A small table beside it shows how long returners took to come back.
- Drivers: 90-day retention by month of first purchase (2010 against 2011), by first order size and by country, a cohort profile table, and returning customers per calendar month.
- Data: the long-format grid as an Excel table, for filtering or pivoting.

## Checks

Things I checked so the numbers can be trusted:

- The cleaning counts in `outputs/data_quality.csv` add up to the 1,067,371 raw lines, and the "kept" count matches the clean line count in `outputs/clean_summary.csv`.
- First purchase date found two ways (`GROUP BY` and `MIN() OVER`): 0 customers differ (`outputs/first_purchase_window_check.csv`).
- `src/prepare_raw.py` rebuilds `data/raw/online_retail_ii.csv.gz` from the UCI download byte for byte.
- The Excel formulas give the same figures as the SQL: month 1 average 21.0%, month 12 average 18.4%, 90-day retention 40.7%.
- Jan and Feb 2010 retain much better than Jan and Feb 2011 (52.4% and 47.7% against 40.3% and 32.0%), while Mar and Apr are within 2 points across the two years. That is why I flag Jan and Feb 2010 as partly existing customers (`outputs/early_2010_check.csv`).

## Results

![Retention at 30, 60 and 90 days](reports/figures/02_retention_30_60_90.png)

Jan 2010 to Aug 2011 cohorts, 4,273 customers:

| Window | % who bought again |
|---|---|
| within 30 days | 16.3% |
| within 60 days | 30.8% |
| within 90 days | 40.7% |
| ever (by Dec 2011) | 71.9% |

- Best at 90 days, leaving out Jan to Feb 2010: Jul 2011 50.5%, Aug 2010 49.7%, Aug 2011 48.6%.
- Worst: Dec 2010 15.8%, Nov 2010 30.1%, Feb 2011 32.0%.
- For the August cohorts, 83% to 90% of the people who came back within 90 days came back in September to November.
- 25.2% of the Nov 2010 cohort bought again in Nov 2011, their best month since joining.

![90-day retention by month of first purchase](reports/figures/03_retention_by_first_month.png)

![90-day retention by first order size](reports/figures/04_retention_by_order_size.png)

![Existing customers buying each month](reports/figures/05_buying_season.png)

Monthly grid, average share of a cohort buying in each month after joining (new-customer cohorts that have reached that month, weighted by size):

| Month | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Active | 21.0% | 21.5% | 21.1% | 19.4% | 18.6% | 18.4% | 18.6% | 16.4% | 15.0% | 13.5% | 14.0% | 18.4% |

About a fifth of a cohort buys in each of the first three months. It drifts down to 13.5% by month 10, then jumps back to 18.4% at month 12, when the same time of year comes round again.

- The same calendar months come out high (summer) and low (Nov to Dec) in both years.
- First order over £450: 49.5% came back within 90 days. Under £167: 30.0%.
- Existing customers buying in a month: 1,280 in Nov 2010 and 1,469 in Nov 2011, against 632 to 667 in Jan to Feb 2011.

What I would do with it, and the limits of the data, are in [reports/findings.md](reports/findings.md). Answers to the usual interview questions about this project are in [reports/interview_notes.md](reports/interview_notes.md).
