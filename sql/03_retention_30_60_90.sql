-- 03_retention_30_60_90.sql  (Day 3)
-- For each monthly cohort: what % of customers bought again within 30, 60 and 90 days of their first purchase.
--
-- Definitions used here:
--   "Retained at 30 days" = made another purchase on a later day, 1 to 30 days after the first purchase.
--   Same for 60 and 90. These are cumulative: anyone retained at 30 is also retained at 60 and 90.
--   A cohort only gets an N-day number once every customer in it has had N full days to come back.
--   Data ends 9 Dec 2011, so Aug 2011 is the last cohort with a 90-day number, Sep the last with 60,
--   and Oct the last with 30. Without this cut-off, recent cohorts would look worse just because
--   they have had less time.
--   Dec 2009 (existing customers, see 02) is left out of every comparison.


-- name: customer_return
-- One row per customer with the gap (in days) between first purchase and the next one.
-- Saved as a table: later queries read it many times.
DROP TABLE IF EXISTS customer_return;
CREATE TABLE customer_return AS
WITH purchase_days AS (
    -- one row per customer per day they bought something (two invoices on one day collapse here)
    SELECT DISTINCT customer_id, cohort_month, first_order_date, order_date
    FROM   order_activity
), with_next AS (
    -- LEAD looks one row ahead in the customer's own timeline: the date of their next purchase day.
    -- ROW_NUMBER marks the first purchase day so we can keep just that row.
    SELECT  customer_id, cohort_month, first_order_date, order_date,
            LEAD(order_date) OVER (PARTITION BY customer_id ORDER BY order_date) AS next_order_date,
            ROW_NUMBER()     OVER (PARTITION BY customer_id ORDER BY order_date) AS day_seq
    FROM    purchase_days
)
SELECT  customer_id,
        cohort_month,
        first_order_date,
        next_order_date,
        -- NULL when the customer never came back
        CAST(julianday(next_order_date) - julianday(first_order_date) AS INTEGER) AS days_to_return
FROM    with_next
WHERE   day_seq = 1;
CREATE INDEX ix_return_customer ON customer_return(customer_id);


-- name: retention_30_60_90
WITH data_end AS (
    -- last day we have orders for
    SELECT MAX(order_date) AS end_date FROM invoices
), cohort_window AS (
    -- last calendar day of each cohort month; the youngest customer in the cohort started then
    SELECT DISTINCT cohort_month,
           date(cohort_month || '-01', '+1 month', '-1 day') AS cohort_last_day
    FROM   customer_return
), counts AS (
    -- per cohort: size, and how many came back within each window
    SELECT  cohort_month,
            COUNT(*)                                                AS cohort_size,
            SUM(CASE WHEN days_to_return <= 30 THEN 1 ELSE 0 END)   AS back_30,
            SUM(CASE WHEN days_to_return <= 60 THEN 1 ELSE 0 END)   AS back_60,
            SUM(CASE WHEN days_to_return <= 90 THEN 1 ELSE 0 END)   AS back_90
    FROM    customer_return
    WHERE   cohort_month >= '2010-01'          -- Dec 2009 = existing customers
    GROUP BY cohort_month
)
-- turn counts into % and blank out windows that are not complete yet
SELECT  c.cohort_month,
        c.cohort_size,
        CASE WHEN julianday(w.cohort_last_day) + 30 <= julianday(e.end_date)
             THEN ROUND(100.0 * c.back_30 / c.cohort_size, 1) END AS retained_30d_pct,
        CASE WHEN julianday(w.cohort_last_day) + 60 <= julianday(e.end_date)
             THEN ROUND(100.0 * c.back_60 / c.cohort_size, 1) END AS retained_60d_pct,
        CASE WHEN julianday(w.cohort_last_day) + 90 <= julianday(e.end_date)
             THEN ROUND(100.0 * c.back_90 / c.cohort_size, 1) END AS retained_90d_pct,
        c.back_30, c.back_60, c.back_90
FROM    counts c
JOIN    cohort_window w USING (cohort_month)
CROSS JOIN data_end e
WHERE   c.cohort_month <= '2011-10'            -- Nov and Dec 2011 have no complete window at all
ORDER BY c.cohort_month;


-- name: retention_overall
-- Customer-weighted average across all cohorts with a complete 90-day window (Jan 2010 - Aug 2011).
-- This is the "average" each cohort is compared against.
SELECT  COUNT(*)                                                                             AS customers,
        ROUND(100.0 * SUM(CASE WHEN days_to_return <= 30 THEN 1 ELSE 0 END) / COUNT(*), 1)    AS retained_30d_pct,
        ROUND(100.0 * SUM(CASE WHEN days_to_return <= 60 THEN 1 ELSE 0 END) / COUNT(*), 1)    AS retained_60d_pct,
        ROUND(100.0 * SUM(CASE WHEN days_to_return <= 90 THEN 1 ELSE 0 END) / COUNT(*), 1)    AS retained_90d_pct,
        ROUND(100.0 * SUM(CASE WHEN days_to_return IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 1) AS ever_returned_pct
FROM    customer_return
WHERE   cohort_month BETWEEN '2010-01' AND '2011-08';


-- name: cohort_ranking
-- Rank cohorts on 90-day retention and compare each one to the average.
-- Window functions do all the work here:
--   RANK() OVER             -> league table position
--   SUM() OVER () ratios    -> customer-weighted average across all cohorts, on every row
--   AVG() OVER (ROWS ...)   -> 3-month rolling average, to see the trend without month-to-month noise
WITH per_cohort AS (
    -- only cohorts with a complete 90-day window
    SELECT  cohort_month,
            COUNT(*)                                                AS cohort_size,
            SUM(CASE WHEN days_to_return <= 90 THEN 1 ELSE 0 END)   AS back_90
    FROM    customer_return
    WHERE   cohort_month BETWEEN '2010-01' AND '2011-08'
    GROUP BY cohort_month
), r90 AS (
    SELECT *, 100.0 * back_90 / cohort_size AS pct_90 FROM per_cohort
)
SELECT  cohort_month,
        cohort_size,
        back_90,
        ROUND(pct_90, 1)                                                          AS retained_90d_pct,
        RANK() OVER (ORDER BY pct_90 DESC)                                        AS rank_90d,
        ROUND(100.0 * SUM(back_90) OVER () / SUM(cohort_size) OVER (), 1)         AS avg_90d_pct,
        ROUND(pct_90 - 100.0 * SUM(back_90) OVER () / SUM(cohort_size) OVER (), 1) AS diff_vs_avg_pts,
        ROUND(AVG(pct_90) OVER (ORDER BY cohort_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 1) AS rolling_3m_pct
FROM    r90
ORDER BY cohort_month;


-- name: days_to_return_distribution
-- For the people who did come back at some point: how soon? Shows where the drop-off cliff is.
SELECT  CASE WHEN days_to_return <= 7   THEN '01: 1-7 days'
             WHEN days_to_return <= 14  THEN '02: 8-14 days'
             WHEN days_to_return <= 30  THEN '03: 15-30 days'
             WHEN days_to_return <= 60  THEN '04: 31-60 days'
             WHEN days_to_return <= 90  THEN '05: 61-90 days'
             WHEN days_to_return <= 180 THEN '06: 91-180 days'
             WHEN days_to_return <= 365 THEN '07: 181-365 days'
             ELSE                            '08: over 365 days' END AS gap_band,
        COUNT(*)                                                                         AS customers,
        ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)                               AS pct_of_returners,
        ROUND(100.0 * SUM(COUNT(*)) OVER (ORDER BY MIN(days_to_return)) / SUM(COUNT(*)) OVER (), 1) AS cumulative_pct
FROM    customer_return
WHERE   days_to_return IS NOT NULL
  AND   cohort_month >= '2010-01'
GROUP BY 1
ORDER BY 1;
