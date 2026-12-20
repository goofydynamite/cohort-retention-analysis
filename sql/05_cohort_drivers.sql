-- 05_cohort_drivers.sql
-- Why do some cohorts retain better than others?
-- File 03 shows summer cohorts (Jul-Aug) near the top and Nov-Dec 2010 at the bottom.
-- This file checks a few explanations: the season the 90 days fall in, the size of the first order,
-- where the customer is, and whether early 2010 cohorts are really new customers.
-- 90-day numbers use the cohorts with a complete window (Jan 2010 - Aug 2011) unless stated.


-- name: first_purchase_facts
-- What each customer's first purchase day looked like (all invoices on that day added together).
-- Saved as a table: the queries below all read it.
DROP TABLE IF EXISTS first_purchase_facts;
CREATE TABLE first_purchase_facts AS
WITH first_day AS (
    -- invoices placed on the customer's first purchase day
    SELECT  a.customer_id, a.cohort_month, a.invoice, a.order_value
    FROM    order_activity a
    WHERE   a.purchase_day_rank = 1
)
SELECT  f.customer_id,
        f.cohort_month,
        MAX(i.country)            AS country,
        SUM(f.order_value)        AS first_day_value,
        SUM(i.products)           AS first_day_products,
        SUM(i.units)              AS first_day_units
FROM    first_day f
JOIN    invoices i USING (invoice)
GROUP BY f.customer_id, f.cohort_month;
CREATE INDEX ix_facts_customer ON first_purchase_facts(customer_id);


-- name: return_by_first_order_value
-- 90-day return rate by size of the first order, split into four equal-sized groups with NTILE.
-- Big first orders usually mean a shop or reseller buying stock, not a one-off gift.
WITH base AS (
    SELECT  f.first_day_value,
            CASE WHEN r.days_to_return <= 90 THEN 1 ELSE 0 END AS back_90,
            NTILE(4) OVER (ORDER BY f.first_day_value)          AS value_quartile
    FROM    first_purchase_facts f
    JOIN    customer_return r USING (customer_id)
    WHERE   f.cohort_month BETWEEN '2010-01' AND '2011-08'
)
SELECT  value_quartile,
        ROUND(MIN(first_day_value), 0)               AS from_gbp,
        ROUND(MAX(first_day_value), 0)               AS to_gbp,
        COUNT(*)                                     AS customers,
        SUM(back_90)                                 AS back_90,
        ROUND(100.0 * SUM(back_90) / COUNT(*), 1)    AS retained_90d_pct
FROM    base
GROUP BY value_quartile
ORDER BY value_quartile;


-- name: return_by_country
-- 90-day return rate for the UK and the bigger overseas markets (30+ new customers); the rest grouped.
WITH base AS (
    SELECT  f.country,
            CASE WHEN r.days_to_return <= 90 THEN 1 ELSE 0 END AS back_90
    FROM    first_purchase_facts f
    JOIN    customer_return r USING (customer_id)
    WHERE   f.cohort_month BETWEEN '2010-01' AND '2011-08'
), sized AS (
    -- count customers per country on every row, so small countries can be folded into "Other"
    SELECT  country, back_90, COUNT(*) OVER (PARTITION BY country) AS country_customers
    FROM    base
)
SELECT  CASE WHEN country_customers >= 30 THEN country ELSE 'Other' END AS country,
        COUNT(*)                                   AS customers,
        SUM(back_90)                               AS back_90,
        ROUND(100.0 * SUM(back_90) / COUNT(*), 1)  AS retained_90d_pct
FROM    sized
GROUP BY 1
ORDER BY customers DESC;


-- name: return_by_acquisition_season
-- Same calendar month, two different years. If the season drives retention, the pattern
-- should repeat across 2010 and 2011.
WITH base AS (
    SELECT  substr(cohort_month, 6, 2)  AS month_of_year,
            substr(cohort_month, 1, 4)  AS year,
            CASE WHEN days_to_return <= 90 THEN 1 ELSE 0 END AS back_90
    FROM    customer_return
    WHERE   cohort_month BETWEEN '2010-01' AND '2011-08'
)
SELECT  month_of_year,
        ROUND(100.0 * SUM(CASE WHEN year = '2010' THEN back_90 END)
                    / SUM(CASE WHEN year = '2010' THEN 1 END), 1) AS retained_90d_2010,
        ROUND(100.0 * SUM(CASE WHEN year = '2011' THEN back_90 END)
                    / NULLIF(SUM(CASE WHEN year = '2011' THEN 1 END), 0), 1) AS retained_90d_2011
FROM    base
GROUP BY month_of_year
ORDER BY month_of_year;


-- name: active_customers_by_calendar_month
-- How many customers who were already on the books (first purchase before that month) bought
-- in each calendar month. Shows the shop's buying season directly.
WITH monthly AS (
    SELECT  order_month,
            COUNT(DISTINCT CASE WHEN month_number > 0 THEN customer_id END) AS returning_customers,
            COUNT(DISTINCT CASE WHEN month_number = 0 THEN customer_id END) AS new_customers
    FROM    order_activity
    WHERE   order_month <= '2011-11'
    GROUP BY order_month
)
SELECT  order_month,
        returning_customers,
        new_customers,
        -- returning customers this month against the average month, as an index (100 = average)
        ROUND(100.0 * returning_customers / AVG(returning_customers) OVER (), 0) AS returning_index
FROM    monthly
WHERE   order_month >= '2010-01'
ORDER BY order_month;


-- name: early_2010_check
-- Are the Jan-Feb 2010 "new" customers really new? The data starts 1 Dec 2009, so a long-standing
-- customer who skipped December shows up as new in January. If that is happening, Jan-Feb 2010 should
-- retain clearly better than Jan-Feb 2011, while later months (Mar onwards) should match across years.
-- (Lifetime order counts are not compared here: 2010 cohorts have been watched twice as long.)
SELECT  c.cohort_month,
        COUNT(*)                                                     AS customers,
        ROUND(AVG(f.first_day_value), 0)                             AS avg_first_order_gbp,
        ROUND(100.0 * SUM(CASE WHEN r.days_to_return <= 90 THEN 1 ELSE 0 END) / COUNT(*), 1) AS retained_90d_pct
FROM    customer_cohort c
JOIN    first_purchase_facts f USING (customer_id)
JOIN    customer_return r      USING (customer_id)
WHERE   c.cohort_month IN ('2009-12', '2010-01', '2010-02', '2011-01', '2011-02')
GROUP BY c.cohort_month
ORDER BY c.cohort_month;


-- name: cohort_profile
-- One row per cohort: 90-day retention next to the things that might explain it.
-- pct_return_sep_nov = share of the cohort's 90-day returners whose return fell in Sep-Nov,
-- the run-up to Christmas when shops restock gifts.
WITH per_cohort AS (
    SELECT  f.cohort_month,
            COUNT(*)                                                          AS customers,
            SUM(CASE WHEN r.days_to_return <= 90 THEN 1 ELSE 0 END)           AS back_90,
            SUM(CASE WHEN r.days_to_return <= 90
                      AND substr(r.next_order_date, 6, 2) IN ('09', '10', '11') THEN 1 ELSE 0 END) AS back_90_sep_nov,
            AVG(f.first_day_value)                                            AS avg_first_value,
            AVG(f.first_day_products)                                         AS avg_first_products,
            AVG(CASE WHEN f.country = 'United Kingdom' THEN 1.0 ELSE 0 END)   AS share_uk
    FROM    first_purchase_facts f
    JOIN    customer_return r USING (customer_id)
    WHERE   f.cohort_month BETWEEN '2010-01' AND '2011-08'
    GROUP BY f.cohort_month
)
SELECT  cohort_month,
        customers,
        ROUND(100.0 * back_90 / customers, 1)                     AS retained_90d_pct,
        ROUND(100.0 * back_90_sep_nov / NULLIF(back_90, 0), 1)    AS pct_return_sep_nov,
        ROUND(avg_first_value, 0)                                 AS avg_first_order_gbp,
        ROUND(avg_first_products, 0)                              AS avg_first_products,
        ROUND(100.0 * share_uk, 1)                                AS pct_uk
FROM    per_cohort
ORDER BY cohort_month;
