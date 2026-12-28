-- 00_clean.sql
-- Turn the raw invoice lines into clean purchases. SQLite 3.25+ (needs window functions).
--
-- Raw table: raw_transactions, one row per invoice line, loaded as-is from
-- data/raw/online_retail_ii.csv.gz (UCI Online Retail II, UK online gift shop, Dec 2009 - Dec 2011).
--
-- What gets removed and why:
--   * no customer_id       - can't follow a person over time without it (about 23% of lines)
--   * invoice starts 'C'   - cancellations
--   * quantity <= 0        - returns and stock write-offs
--   * price <= 0           - free samples and adjustments
--   * non-product codes    - postage, carriage, manual entries, bank charges, Amazon fees, test lines, gift vouchers
--   * exact duplicate rows - the same line keyed in twice


-- name: data_quality
-- How many lines each rule removes. Rules are checked in order, so each line is counted once.
-- Every rule is listed, even one that removes nothing.
WITH rules(rule) AS (
    VALUES ('1 no customer id'), ('2 cancellation'), ('3 quantity <= 0'), ('4 price <= 0'),
           ('5 non-product code'), ('6 duplicate line'), ('7 kept')
), tagged AS (
    -- first rule each line breaks, or 'pass'
    SELECT  CASE
                WHEN customer_id IS NULL                       THEN '1 no customer id'
                WHEN invoice LIKE 'C%'                         THEN '2 cancellation'
                WHEN quantity <= 0                             THEN '3 quantity <= 0'
                WHEN price <= 0                                THEN '4 price <= 0'
                WHEN stock_code IN ('POST', 'DOT', 'M', 'm', 'C2', 'D', 'S', 'B', 'BANK CHARGES',
                                    'AMAZONFEE', 'PADS', 'CRUK')
                  OR stock_code LIKE 'ADJUST%' OR stock_code LIKE 'TEST%'
                  OR stock_code LIKE 'gift%'                   THEN '5 non-product code'
                ELSE                                                'pass'
            END AS rule,
            invoice, stock_code, description, quantity, price, customer_id, invoice_date
    FROM    raw_transactions
), passed AS (
    -- same duplicate check as purchase_lines below: second and later copies are duplicates
    SELECT  CASE WHEN ROW_NUMBER() OVER (PARTITION BY invoice, stock_code, description, quantity,
                                                      price, customer_id, invoice_date
                                         ORDER BY invoice) = 1
                 THEN '7 kept' ELSE '6 duplicate line' END AS rule
    FROM    tagged
    WHERE   rule = 'pass'
), counted AS (
    SELECT rule, COUNT(*) AS lines
    FROM  (SELECT rule FROM tagged WHERE rule <> 'pass'
           UNION ALL
           SELECT rule FROM passed)
    GROUP BY rule
)
SELECT  r.rule,
        COALESCE(c.lines, 0)                                             AS lines,
        ROUND(100.0 * COALESCE(c.lines, 0) / SUM(COALESCE(c.lines, 0)) OVER (), 1) AS pct_of_lines
FROM    rules r
LEFT JOIN counted c ON c.rule = r.rule
ORDER BY r.rule;


-- name: purchase_lines
-- Clean invoice lines. Saved as a table because everything else reads from it.
DROP TABLE IF EXISTS purchase_lines;
CREATE TABLE purchase_lines AS
WITH filtered AS (
    -- apply the rules above
    SELECT  invoice, stock_code, description, quantity, price,
            CAST(customer_id AS INTEGER) AS customer_id,
            country, invoice_date
    FROM    raw_transactions
    WHERE   customer_id IS NOT NULL
      AND   invoice NOT LIKE 'C%'
      AND   quantity > 0
      AND   price > 0
      AND   stock_code NOT IN ('POST', 'DOT', 'M', 'm', 'C2', 'D', 'S', 'B', 'BANK CHARGES',
                               'AMAZONFEE', 'PADS', 'CRUK')
      AND   stock_code NOT LIKE 'ADJUST%' AND stock_code NOT LIKE 'TEST%'
      AND   stock_code NOT LIKE 'gift%'
), numbered AS (
    -- number identical lines; anything after the first copy is a duplicate
    SELECT  *,
            ROW_NUMBER() OVER (PARTITION BY invoice, stock_code, description, quantity, price,
                                            customer_id, invoice_date
                               ORDER BY invoice) AS copy_no
    FROM    filtered
)
SELECT  invoice, stock_code, description, quantity, price,
        quantity * price AS line_value,
        customer_id, country, invoice_date
FROM    numbered
WHERE   copy_no = 1;


-- name: invoices
-- One row per invoice (= one order). This is the order table the cohort work runs on.
DROP TABLE IF EXISTS invoices;
CREATE TABLE invoices AS
SELECT  invoice,
        customer_id,
        MAX(country)                        AS country,
        MIN(invoice_date)                   AS invoice_ts,
        date(MIN(invoice_date))             AS order_date,
        strftime('%Y-%m', MIN(invoice_date)) AS order_month,
        COUNT(*)                            AS lines,
        COUNT(DISTINCT stock_code)          AS products,
        SUM(quantity)                       AS units,
        ROUND(SUM(line_value), 2)           AS order_value
FROM    purchase_lines
GROUP BY invoice, customer_id;
CREATE INDEX ix_invoices_customer ON invoices(customer_id, order_date);


-- name: clean_summary
-- clean_lines should equal the "7 kept" count in data_quality.
SELECT  (SELECT COUNT(*) FROM purchase_lines) AS clean_lines,
        COUNT(*)                     AS invoices,
        COUNT(DISTINCT customer_id)  AS customers,
        ROUND(SUM(order_value), 0)   AS revenue_gbp,
        MIN(order_date)              AS first_date,
        MAX(order_date)              AS last_date
FROM    invoices;
