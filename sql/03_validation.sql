-- =====================================================================
-- 03_validation.sql
-- Checks that the database gives the same answers as Python.
--
-- "expected" is the number reported by src/clean_data.py
-- (see docs/data_cleaning.md), or 0 when no bad rows are allowed.
-- "actual" is calculated here with SQL.
-- The results go into a temporary table, so the database is not changed.
-- =====================================================================

DROP TABLE IF EXISTS temp.validation_results;
CREATE TEMP TABLE validation_results (
    check_id    INTEGER PRIMARY KEY,
    check_group TEXT,
    check_name  TEXT,
    expected,
    actual,
    -- Money is rounded to cents, so a gap under half a cent is a match
    result TEXT GENERATED ALWAYS AS
        (CASE WHEN ABS(expected - actual) < 0.005 THEN 'PASS' ELSE 'FAIL' END)
);

-- ---------------------------------------------------------------------
-- 1. Row counts: every cleaned row was loaded
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Row counts', 'orders',               99441,  (SELECT COUNT(*) FROM orders)),
    ('Row counts', 'order_items',          112650, (SELECT COUNT(*) FROM order_items)),
    ('Row counts', 'customers',            99441,  (SELECT COUNT(*) FROM customers)),
    ('Row counts', 'products',             32951,  (SELECT COUNT(*) FROM products)),
    ('Row counts', 'sellers',              3095,   (SELECT COUNT(*) FROM sellers)),
    ('Row counts', 'order_payments',       103886, (SELECT COUNT(*) FROM order_payments)),
    ('Row counts', 'order_reviews',        98673,  (SELECT COUNT(*) FROM order_reviews)),
    ('Row counts', 'geolocation',          19015,  (SELECT COUNT(*) FROM geolocation)),
    ('Row counts', 'category_translation', 74,     (SELECT COUNT(*) FROM category_translation)),
    ('Row counts', 'order_summary',        99441,  (SELECT COUNT(*) FROM order_summary)),
    ('Row counts', 'customer_summary',     96096,  (SELECT COUNT(*) FROM customer_summary)),
    ('Row counts', 'states',               27,     (SELECT COUNT(*) FROM states)),
    ('Row counts', 'dim_date: days in 2016, 2017 and 2018', 1096, (SELECT COUNT(*) FROM dim_date));

-- ---------------------------------------------------------------------
-- 2. Relationships in the tables
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Table relationships', 'rows that break a foreign key', 0,
        (SELECT COUNT(*) FROM pragma_foreign_key_check)),
    ('Table relationships', 'products whose English category differs from the translation table', 0,
        (SELECT COUNT(*) FROM products AS p
         JOIN category_translation AS t ON t.product_category_name = p.product_category_name
         WHERE t.product_category_name_english <> p.product_category_name_english));

-- ---------------------------------------------------------------------
-- 3. Star schema: each view keeps its grain (no lost or repeated rows)
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Star schema grain', 'fact_orders rows',      99441,  (SELECT COUNT(*) FROM fact_orders)),
    ('Star schema grain', 'fact_order_items rows', 112650, (SELECT COUNT(*) FROM fact_order_items)),
    ('Star schema grain', 'fact_payments rows',    103886, (SELECT COUNT(*) FROM fact_payments)),
    ('Star schema grain', 'fact_seller_orders rows = different order and seller pairs',
        (SELECT COUNT(*) FROM (SELECT DISTINCT order_id, seller_id FROM order_items)),
        (SELECT COUNT(*) FROM fact_seller_orders)),
    ('Star schema grain', 'dim_customer: repeated keys', 0,
        (SELECT COUNT(*) - COUNT(DISTINCT customer_unique_id) FROM dim_customer)),
    ('Star schema grain', 'dim_location: repeated keys', 0,
        (SELECT COUNT(*) - COUNT(DISTINCT location_key) FROM dim_location)),
    ('Star schema grain', 'dim_product: repeated keys', 0,
        (SELECT COUNT(*) - COUNT(DISTINCT product_id) FROM dim_product)),
    ('Star schema grain', 'dim_seller: repeated keys', 0,
        (SELECT COUNT(*) - COUNT(DISTINCT seller_id) FROM dim_seller));

-- ---------------------------------------------------------------------
-- 4. Star schema: every fact row finds its dimension row
--    NOT IN lists the keys that have no match.
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Star schema relationships', 'fact_orders -> dim_date', 0,
        (SELECT COUNT(*) FROM fact_orders WHERE purchase_date NOT IN (SELECT date_key FROM dim_date))),
    ('Star schema relationships', 'fact_orders -> dim_customer', 0,
        (SELECT COUNT(*) FROM fact_orders WHERE customer_unique_id NOT IN (SELECT customer_unique_id FROM dim_customer))),
    ('Star schema relationships', 'fact_orders -> dim_location', 0,
        (SELECT COUNT(*) FROM fact_orders WHERE location_key NOT IN (SELECT location_key FROM dim_location))),
    ('Star schema relationships', 'fact_order_items -> dim_date, dim_customer or dim_location', 0,
        (SELECT COUNT(*) FROM fact_order_items
         WHERE purchase_date NOT IN (SELECT date_key FROM dim_date)
            OR customer_unique_id NOT IN (SELECT customer_unique_id FROM dim_customer)
            OR location_key NOT IN (SELECT location_key FROM dim_location))),
    ('Star schema relationships', 'fact_order_items -> dim_product or dim_seller', 0,
        (SELECT COUNT(*) FROM fact_order_items
         WHERE product_id NOT IN (SELECT product_id FROM dim_product)
            OR seller_id NOT IN (SELECT seller_id FROM dim_seller))),
    ('Star schema relationships', 'fact_seller_orders -> dim_date, dim_customer, dim_location or dim_seller', 0,
        (SELECT COUNT(*) FROM fact_seller_orders
         WHERE purchase_date NOT IN (SELECT date_key FROM dim_date)
            OR customer_unique_id NOT IN (SELECT customer_unique_id FROM dim_customer)
            OR location_key NOT IN (SELECT location_key FROM dim_location)
            OR seller_id NOT IN (SELECT seller_id FROM dim_seller))),
    ('Star schema relationships', 'fact_payments -> dim_date, dim_customer or dim_location', 0,
        (SELECT COUNT(*) FROM fact_payments
         WHERE purchase_date NOT IN (SELECT date_key FROM dim_date)
            OR customer_unique_id NOT IN (SELECT customer_unique_id FROM dim_customer)
            OR location_key NOT IN (SELECT location_key FROM dim_location)));

-- ---------------------------------------------------------------------
-- 5. Financial totals (BRL)
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Financial totals', 'item price: order_items',       13591643.70, (SELECT ROUND(SUM(price), 2) FROM order_items)),
    ('Financial totals', 'item price: fact_orders',       13591643.70, (SELECT ROUND(SUM(merchandise_value), 2) FROM fact_orders)),
    ('Financial totals', 'item price: fact_order_items',  13591643.70, (SELECT ROUND(SUM(price), 2) FROM fact_order_items)),
    ('Financial totals', 'item price: fact_seller_orders', 13591643.70, (SELECT ROUND(SUM(merchandise_value), 2) FROM fact_seller_orders)),
    ('Financial totals', 'freight: order_items',          2251909.54,  (SELECT ROUND(SUM(freight_value), 2) FROM order_items)),
    ('Financial totals', 'freight: fact_orders',          2251909.54,  (SELECT ROUND(SUM(freight_value), 2) FROM fact_orders)),
    ('Financial totals', 'freight: fact_seller_orders',   2251909.54,  (SELECT ROUND(SUM(freight_value), 2) FROM fact_seller_orders)),
    ('Financial totals', 'payments: order_payments',      16008872.12, (SELECT ROUND(SUM(payment_value), 2) FROM order_payments)),
    ('Financial totals', 'payments: fact_orders',         16008872.12, (SELECT ROUND(SUM(payment_value), 2) FROM fact_orders)),
    ('Financial totals', 'payments: fact_payments',       16008872.12, (SELECT ROUND(SUM(payment_value), 2) FROM fact_payments));

-- ---------------------------------------------------------------------
-- 6. Business views: each one adds up to the same delivered totals
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Business views', 'delivered sales: vw_monthly_sales',        13221498.11, (SELECT ROUND(SUM(merchandise_sales), 2) FROM vw_monthly_sales)),
    ('Business views', 'delivered sales: vw_sales_by_state',       13221498.11, (SELECT ROUND(SUM(merchandise_sales), 2) FROM vw_sales_by_state)),
    ('Business views', 'delivered sales: vw_customer_sales',       13221498.11, (SELECT ROUND(SUM(merchandise_sales), 2) FROM vw_customer_sales)),
    ('Business views', 'delivered sales: vw_product_performance',  13221498.11, (SELECT ROUND(SUM(merchandise_sales), 2) FROM vw_product_performance)),
    ('Business views', 'delivered sales: vw_category_performance', 13221498.11, (SELECT ROUND(SUM(merchandise_sales), 2) FROM vw_category_performance)),
    ('Business views', 'delivered sales: vw_seller_performance',   13221498.11, (SELECT ROUND(SUM(merchandise_sales), 2) FROM vw_seller_performance)),
    ('Business views', 'delivered orders: vw_monthly_sales',       96478, (SELECT SUM(delivered_orders) FROM vw_monthly_sales)),
    ('Business views', 'delivered orders: vw_sales_by_state',      96478, (SELECT SUM(delivered_orders) FROM vw_sales_by_state)),
    ('Business views', 'measurable orders: vw_delivery_by_month',  96470, (SELECT SUM(measurable_orders) FROM vw_delivery_by_month)),
    ('Business views', 'measurable orders: vw_delivery_by_state',  96470, (SELECT SUM(measurable_orders) FROM vw_delivery_by_state)),
    ('Business views', 'late orders: vw_delivery_by_month',        6534,  (SELECT SUM(late_orders) FROM vw_delivery_by_month)),
    ('Business views', 'late orders: vw_delivery_by_state',        6534,  (SELECT SUM(late_orders) FROM vw_delivery_by_state));

-- ---------------------------------------------------------------------
-- 7. Business rules, calculated again with SQL from the basic columns
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Business rules', 'late orders (delivery date after promised date)', 6534,
        (SELECT COUNT(*) FROM orders WHERE order_status = 'delivered'
         AND date(order_delivered_customer_date) > date(order_estimated_delivery_date))),
    ('Business rules', 'on-time orders', 89936,
        (SELECT COUNT(*) FROM orders WHERE order_status = 'delivered'
         AND date(order_delivered_customer_date) <= date(order_estimated_delivery_date))),
    ('Business rules', 'orders in the trend period', 99092,
        (SELECT COUNT(*) FROM orders
         WHERE date(order_purchase_timestamp) BETWEEN '2017-01-01' AND '2018-08-31')),
    ('Business rules', 'orders where dim_date and orders disagree on the trend period', 0,
        (SELECT COUNT(*) FROM orders AS o JOIN dim_date AS d ON d.date_key = date(o.order_purchase_timestamp)
         WHERE d.is_trend_period <> o.is_trend_period)),
    ('Business rules', 'people with a delivered order', 93358,
        (SELECT COUNT(DISTINCT c.customer_unique_id) FROM orders AS o
         JOIN customers AS c ON c.customer_id = o.customer_id WHERE o.order_status = 'delivered')),
    ('Business rules', 'repeat customers, definition A', 2801,
        (SELECT COUNT(*) FROM (SELECT c.customer_unique_id FROM orders AS o
         JOIN customers AS c ON c.customer_id = o.customer_id WHERE o.order_status = 'delivered'
         GROUP BY c.customer_unique_id HAVING COUNT(*) >= 2))),
    ('Business rules', 'repeat customers, definition B', 2015,
        (SELECT COUNT(*) FROM (SELECT c.customer_unique_id FROM orders AS o
         JOIN customers AS c ON c.customer_id = o.customer_id WHERE o.order_status = 'delivered'
         GROUP BY c.customer_unique_id HAVING COUNT(DISTINCT date(o.order_purchase_timestamp)) >= 2))),
    ('Business rules', 'repeat rate A in vw_repeat_rate (%)', 3.00,
        (SELECT repeat_rate_percent FROM vw_repeat_rate WHERE definition LIKE 'A%')),
    ('Business rules', 'repeat rate B in vw_repeat_rate (%)', 2.16,
        (SELECT repeat_rate_percent FROM vw_repeat_rate WHERE definition LIKE 'B%'));

-- ---------------------------------------------------------------------
-- 8. Summary tables: SQL rebuilds both tables that Python created and
--    counts the rows that differ. "IS NOT" also compares missing values.
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual)
WITH items AS (
    SELECT order_id, COUNT(*) AS item_count, COUNT(DISTINCT seller_id) AS seller_count,
           ROUND(SUM(price), 2) AS merchandise_value, ROUND(SUM(freight_value), 2) AS freight_value
    FROM order_items GROUP BY order_id
),
payments AS (
    SELECT order_id, COUNT(*) AS payment_line_count, ROUND(SUM(payment_value), 2) AS payment_value
    FROM order_payments GROUP BY order_id
)
SELECT 'Summary tables', 'order_summary: rows that differ from SQL', 0, COUNT(*)
FROM orders AS o
JOIN customers     AS c ON c.customer_id = o.customer_id
JOIN order_summary AS s ON s.order_id = o.order_id
LEFT JOIN items         AS i ON i.order_id = o.order_id
LEFT JOIN payments      AS p ON p.order_id = o.order_id
LEFT JOIN order_reviews AS r ON r.order_id = o.order_id
WHERE s.customer_id        IS NOT o.customer_id
   OR s.customer_unique_id IS NOT c.customer_unique_id
   OR s.item_count         IS NOT COALESCE(i.item_count, 0)
   OR s.seller_count       IS NOT COALESCE(i.seller_count, 0)
   OR s.merchandise_value  IS NOT i.merchandise_value
   OR s.freight_value      IS NOT i.freight_value
   OR s.payment_line_count IS NOT COALESCE(p.payment_line_count, 0)
   OR s.payment_value      IS NOT p.payment_value
   OR s.review_score       IS NOT r.review_score
   OR s.payment_difference IS NOT ROUND(p.payment_value - i.merchandise_value - i.freight_value, 2);

INSERT INTO validation_results (check_group, check_name, expected, actual)
WITH person_orders AS (
    SELECT c.customer_unique_id, c.customer_zip_code_prefix, c.customer_city, c.customer_state,
           o.order_purchase_timestamp, o.order_status,
           -- 1 = the person's latest order
           ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                              ORDER BY o.order_purchase_timestamp DESC, o.order_id DESC) AS newest
    FROM customers AS c
    JOIN orders AS o ON o.customer_id = c.customer_id
),
rebuilt AS (
    SELECT customer_unique_id,
           MAX(CASE WHEN newest = 1 THEN customer_zip_code_prefix END) AS zip,
           MAX(CASE WHEN newest = 1 THEN customer_city END)            AS city,
           MAX(CASE WHEN newest = 1 THEN customer_state END)           AS state,
           MIN(order_purchase_timestamp) AS first_order,
           MAX(order_purchase_timestamp) AS last_order,
           COUNT(*) AS total_orders,
           SUM(order_status = 'delivered') AS delivered_orders,
           COUNT(DISTINCT CASE WHEN order_status = 'delivered' THEN date(order_purchase_timestamp) END) AS days
    FROM person_orders GROUP BY customer_unique_id
)
SELECT 'Summary tables', 'customer_summary: rows that differ from SQL', 0, COUNT(*)
FROM customer_summary AS s
LEFT JOIN rebuilt AS r ON r.customer_unique_id = s.customer_unique_id
WHERE s.latest_zip_code_prefix  IS NOT r.zip
   OR s.latest_city             IS NOT r.city
   OR s.latest_state            IS NOT r.state
   OR s.first_order_date        IS NOT r.first_order
   OR s.last_order_date         IS NOT r.last_order
   OR s.total_orders            IS NOT r.total_orders
   OR s.delivered_orders        IS NOT r.delivered_orders
   OR s.delivered_purchase_days IS NOT r.days
   OR s.is_repeat_customer      IS NOT (r.delivered_orders >= 2);

-- ---------------------------------------------------------------------
-- 9. Payments compared with item price plus freight
-- ---------------------------------------------------------------------
INSERT INTO validation_results (check_group, check_name, expected, actual) VALUES
    ('Payment gap', 'full gap = payments - item price - freight',
        ROUND(16008872.12 - 13591643.70 - 2251909.54, 2),
        (SELECT ROUND(SUM(difference), 2) FROM vw_payment_reconciliation)),
    ('Payment gap', 'orders in vw_payment_gap_summary', 99441,
        (SELECT SUM(orders) FROM vw_payment_gap_summary)),
    ('Payment gap', 'orders that differ by more than R$0.01', 303,
        (SELECT SUM(orders) FROM vw_payment_gap_summary WHERE gap_type LIKE '4%' OR gap_type LIKE '5%' OR gap_type LIKE '6%')),
    ('Payment gap', 'orders without items', 775,
        (SELECT orders FROM vw_payment_gap_summary WHERE gap_type LIKE '1%')),
    -- Wrong on purpose: shows how a direct join repeats item prices
    ('Payment gap', 'WRONG total from joining items directly to payments', 14209115.34,
        (SELECT ROUND(SUM(i.price), 2) FROM order_items AS i JOIN order_payments AS p ON p.order_id = i.order_id));

-- Show the results (build_database.py prints them in an easier layout)
SELECT check_group, check_name, expected, actual, result
FROM temp.validation_results
ORDER BY check_id;
