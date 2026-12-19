-- 01_first_purchase.sql  (Day 1)
-- Find the first purchase date of every customer. This date is the anchor for everything else:
-- each customer gets exactly one first purchase date, and all later activity is measured from it.


-- name: first_purchase
-- The plain way: MIN(order_date) with GROUP BY. One row per customer.
DROP VIEW IF EXISTS v_first_purchase;
CREATE VIEW v_first_purchase AS
SELECT  customer_id,
        MIN(order_date)            AS first_order_date,
        COUNT(*)                   AS lifetime_orders,
        COUNT(DISTINCT order_date) AS purchase_days   -- two invoices on the same day count once
FROM    invoices
GROUP BY customer_id;


-- name: first_purchase_window_check
-- Same answer with a window function, to show the two methods agree.
-- MIN() OVER (PARTITION BY customer) keeps every invoice row but stamps each with the customer's first date.
-- If both methods match, mismatched_customers should be 0.
WITH stamped AS (
    -- every invoice, plus the first order date of the customer who placed it
    SELECT  customer_id,
            MIN(order_date) OVER (PARTITION BY customer_id) AS first_by_window
    FROM    invoices
), one_per_customer AS (
    -- collapse back to one row per customer
    SELECT DISTINCT customer_id, first_by_window FROM stamped
)
SELECT  COUNT(*)                                                                  AS customers,
        SUM(CASE WHEN w.first_by_window <> f.first_order_date THEN 1 ELSE 0 END)  AS mismatched_customers
FROM    one_per_customer w
JOIN    v_first_purchase f USING (customer_id);


-- name: dataset_summary
-- Quick sense check before any cohort work: how many customers, how many ever came back.
SELECT  COUNT(*)                                                   AS customers,
        SUM(CASE WHEN purchase_days = 1 THEN 1 ELSE 0 END)         AS bought_on_one_day_only,
        ROUND(100.0 * SUM(CASE WHEN purchase_days = 1 THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_one_day_only,
        ROUND(AVG(lifetime_orders), 1)                             AS avg_orders_per_customer,
        MIN(first_order_date)                                      AS earliest_first_order,
        MAX(first_order_date)                                      AS latest_first_order,
        (SELECT MAX(order_date) FROM invoices)                     AS data_end
FROM    v_first_purchase;
