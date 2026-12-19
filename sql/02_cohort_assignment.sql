-- 02_cohort_assignment.sql  (Day 2)
-- Tag every customer with an acquisition cohort = the month of their first purchase.
-- The cohort never changes. A customer who first bought in March 2010 and again in June 2010
-- stays in the March 2010 cohort; the June order is "month 3" activity for that cohort.
--
-- SQLite has no DATE_TRUNC. strftime('%Y-%m', date) does the same job.
-- In PostgreSQL this would be DATE_TRUNC('month', first_order_date).
--
-- One catch with this data: it starts on 1 Dec 2009, but the shop was trading long before that.
-- Everyone who was already a customer shows up with a "first" purchase in Dec 2009, so the
-- Dec 2009 cohort is really "existing customers", not new ones. It is kept in the grid for
-- reference but left out of every comparison between cohorts.


-- name: customer_cohort
DROP VIEW IF EXISTS customer_cohort;
CREATE VIEW customer_cohort AS
SELECT  customer_id,
        first_order_date,
        strftime('%Y-%m', first_order_date) AS cohort_month,
        lifetime_orders,
        purchase_days
FROM    v_first_purchase;


-- name: order_activity
-- Every invoice, placed against its customer's cohort, with two "time since first purchase" measures:
--   days_since_first  -> used for the 30 / 60 / 90 day view (file 03)
--   month_number      -> used for the month-by-month grid (file 04)
-- purchase_day_rank numbers each customer's distinct purchase days. Day 1 is the first purchase.
-- Two invoices on the same day share a rank, so a second basket on day one is not a "return".
-- Saved as a table, not a view: later queries read it many times.
DROP TABLE IF EXISTS order_activity;
CREATE TABLE order_activity AS
WITH dated AS (
    -- attach cohort info to every invoice
    SELECT  i.invoice,
            i.customer_id,
            i.order_date,
            i.order_month,
            i.order_value,
            c.cohort_month,
            c.first_order_date
    FROM    invoices i
    JOIN    customer_cohort c USING (customer_id)
)
SELECT  invoice,
        customer_id,
        order_date,
        order_month,
        order_value,
        cohort_month,
        first_order_date,
        CAST(julianday(order_date) - julianday(first_order_date) AS INTEGER) AS days_since_first,
        -- whole months between cohort month and order month (Jan -> Mar = 2)
        (CAST(substr(order_month, 1, 4) AS INTEGER) - CAST(substr(cohort_month, 1, 4) AS INTEGER)) * 12
      + (CAST(substr(order_month, 6, 2) AS INTEGER) - CAST(substr(cohort_month, 6, 2) AS INTEGER)) AS month_number,
        DENSE_RANK() OVER (PARTITION BY customer_id ORDER BY order_date) AS purchase_day_rank
FROM    dated;
CREATE INDEX ix_activity_customer ON order_activity(customer_id);


-- name: cohort_sizes
-- How many new customers each month brought in, and how many of them ever came back.
SELECT  cohort_month,
        COUNT(*)                                             AS new_customers,
        SUM(CASE WHEN purchase_days > 1 THEN 1 ELSE 0 END)   AS ever_came_back,
        ROUND(100.0 * SUM(CASE WHEN purchase_days > 1 THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_ever_came_back
FROM    customer_cohort
GROUP BY cohort_month
ORDER BY cohort_month;
