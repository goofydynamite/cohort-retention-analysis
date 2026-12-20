-- 04_monthly_cohort_grid.sql
-- The classic cohort grid: cohorts as rows, months since first purchase as columns,
-- % of the cohort that bought something in that month in each cell.
--
-- This is a different question from file 03. File 03 asks "did they come back at all within N days".
-- This grid asks "were they active in month N". A customer can show up in month 2, skip month 3
-- and come back in month 5.
-- Month 0 is the cohort month itself, so it is always 100%.
-- The last full month in the data is Nov 2011 (Dec 2011 only has 9 days), so a cell is only
-- filled if its calendar month is Nov 2011 or earlier. Blank means "not reached yet", not 0%.
-- Dec 2009 is in the grid for reference (existing customers) but not in the average row.


-- name: cohort_grid_long
-- Long format: one row per cohort per month_number. Easy to filter, chart or pivot elsewhere.
WITH cohort_size AS (
    -- denominator: customers in each cohort
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM   customer_cohort
    WHERE  cohort_month <= '2011-11'
    GROUP BY cohort_month
), active AS (
    -- numerator: distinct customers from the cohort who bought in each month_number
    SELECT  cohort_month, month_number,
            COUNT(DISTINCT customer_id) AS active_customers
    FROM    order_activity
    WHERE   cohort_month <= '2011-11'
      AND   order_month  <= '2011-11'
    GROUP BY cohort_month, month_number
)
SELECT  a.cohort_month,
        s.cohort_size,
        a.month_number,
        a.active_customers,
        ROUND(100.0 * a.active_customers / s.cohort_size, 1) AS active_pct
FROM    active a
JOIN    cohort_size s USING (cohort_month)
ORDER BY a.cohort_month, a.month_number;


-- name: cohort_grid_wide
-- Wide format for the Excel heatmap: months 0-12 as columns.
-- SQLite has no PIVOT, so each column is a conditional aggregate.
WITH RECURSIVE months(month_number) AS (
    -- the numbers 0 to 12, one row each
    SELECT 0 UNION ALL SELECT month_number + 1 FROM months WHERE month_number < 12
), cohort_size AS (
    -- denominator: customers in each cohort
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM   customer_cohort
    WHERE  cohort_month <= '2011-11'
    GROUP BY cohort_month
), active AS (
    -- numerator: distinct active customers per cohort per month_number
    SELECT  cohort_month, month_number,
            COUNT(DISTINCT customer_id) AS active_customers
    FROM    order_activity
    WHERE   cohort_month <= '2011-11'
      AND   order_month  <= '2011-11'
    GROUP BY cohort_month, month_number
), grid AS (
    -- every cohort x month 0-12, so months with zero buyers show 0 instead of disappearing.
    -- months_observable = how many months after the cohort month the data still covers (to Nov 2011).
    SELECT  s.cohort_month, s.cohort_size, m.month_number,
            (2011 - CAST(substr(s.cohort_month, 1, 4) AS INTEGER)) * 12
          + (11   - CAST(substr(s.cohort_month, 6, 2) AS INTEGER))       AS months_observable
    FROM    cohort_size s
    CROSS JOIN months m
), filled AS (
    -- % active, or NULL where the month has not happened yet
    SELECT  g.cohort_month, g.cohort_size, g.month_number,
            CASE WHEN g.month_number <= g.months_observable
                 THEN ROUND(100.0 * COALESCE(a.active_customers, 0) / g.cohort_size, 1) END AS active_pct
    FROM    grid g
    LEFT JOIN active a ON a.cohort_month = g.cohort_month AND a.month_number = g.month_number
)
SELECT  cohort_month,
        cohort_size,
        MAX(CASE WHEN month_number = 0  THEN active_pct END) AS m0,
        MAX(CASE WHEN month_number = 1  THEN active_pct END) AS m1,
        MAX(CASE WHEN month_number = 2  THEN active_pct END) AS m2,
        MAX(CASE WHEN month_number = 3  THEN active_pct END) AS m3,
        MAX(CASE WHEN month_number = 4  THEN active_pct END) AS m4,
        MAX(CASE WHEN month_number = 5  THEN active_pct END) AS m5,
        MAX(CASE WHEN month_number = 6  THEN active_pct END) AS m6,
        MAX(CASE WHEN month_number = 7  THEN active_pct END) AS m7,
        MAX(CASE WHEN month_number = 8  THEN active_pct END) AS m8,
        MAX(CASE WHEN month_number = 9  THEN active_pct END) AS m9,
        MAX(CASE WHEN month_number = 10 THEN active_pct END) AS m10,
        MAX(CASE WHEN month_number = 11 THEN active_pct END) AS m11,
        MAX(CASE WHEN month_number = 12 THEN active_pct END) AS m12
FROM    filled
GROUP BY cohort_month, cohort_size
ORDER BY cohort_month;


-- name: grid_column_average
-- Customer-weighted average for each month_number, only over new-customer cohorts (Jan 2010 on)
-- that have reached that month. This is the bottom "average" row of the heatmap.
WITH RECURSIVE months(month_number) AS (
    SELECT 1 UNION ALL SELECT month_number + 1 FROM months WHERE month_number < 12
), cohort_size AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM   customer_cohort
    WHERE  cohort_month BETWEEN '2010-01' AND '2011-11'
    GROUP BY cohort_month
), active AS (
    SELECT  cohort_month, month_number, COUNT(DISTINCT customer_id) AS active_customers
    FROM    order_activity
    WHERE   cohort_month BETWEEN '2010-01' AND '2011-11'
      AND   order_month <= '2011-11'
    GROUP BY cohort_month, month_number
), reached AS (
    -- pair each month_number with every cohort that has been observed that long
    SELECT  s.cohort_month, s.cohort_size, m.month_number
    FROM    cohort_size s
    JOIN    months m
      ON    m.month_number <= (2011 - CAST(substr(s.cohort_month, 1, 4) AS INTEGER)) * 12
                            + (11   - CAST(substr(s.cohort_month, 6, 2) AS INTEGER))
)
SELECT  r.month_number,
        COUNT(*)                                                                     AS cohorts_included,
        ROUND(100.0 * SUM(COALESCE(a.active_customers, 0)) / SUM(r.cohort_size), 1)  AS avg_active_pct
FROM    reached r
LEFT JOIN active a ON a.cohort_month = r.cohort_month AND a.month_number = r.month_number
GROUP BY r.month_number
ORDER BY r.month_number;
