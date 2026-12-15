-- =====================================================================
-- 02_create_views.sql
-- A view is a saved query. It stores no data and always shows the
-- current content of the tables.
--
-- Part A: star schema for Power BI (names start with dim_ and fact_)
-- Part B: ready-made business views (names start with vw_)
--
-- Rules used everywhere
--   Sales      = item price of delivered orders, without freight
--   AOV        = sales / number of delivered orders
--   Late       = delivered after the promised calendar date
--   Late rate  = late orders / delivered orders with a delivery date
-- =====================================================================

-- =====================================================================
-- PART A: STAR SCHEMA
-- dim_date is a table and is created in 01_create_tables.sql.
-- =====================================================================

-- Grain: one row per person.
CREATE VIEW dim_customer AS
SELECT
    customer_unique_id,
    latest_city,
    latest_state,
    date(first_order_date) AS first_order_date,
    date(last_order_date)  AS last_order_date,
    total_orders,
    delivered_orders,
    delivered_purchase_days,
    CASE WHEN delivered_orders > 0 THEN 1 ELSE 0 END        AS has_delivered_order,
    is_repeat_customer,                                      -- 2+ delivered orders
    CASE WHEN delivered_purchase_days > 1 THEN 1 ELSE 0 END AS is_repeat_on_different_days
FROM customer_summary;

-- Grain: one row per customer ZIP prefix and city.
-- This is where the order was delivered to, so regional sales stay
-- correct even for people who moved.
CREATE VIEW dim_location AS
SELECT DISTINCT
    c.customer_zip_code_prefix || '-' || c.customer_city AS location_key,
    c.customer_zip_code_prefix AS zip_code_prefix,
    c.customer_city            AS city,
    c.customer_state           AS state_code,
    s.state_name,
    s.region,
    g.latitude,
    g.longitude
FROM customers AS c
JOIN states AS s ON s.state_code = c.customer_state
LEFT JOIN geolocation AS g ON g.zip_code_prefix = c.customer_zip_code_prefix;

-- Grain: one row per product.
CREATE VIEW dim_product AS
SELECT
    product_id,
    product_category_name_english AS category,
    product_category_name         AS category_portuguese,
    product_photos_qty,
    product_weight_g
FROM products;

-- Grain: one row per seller.
CREATE VIEW dim_seller AS
SELECT
    se.seller_id,
    se.seller_city,
    se.seller_state AS seller_state_code,
    st.state_name   AS seller_state_name,
    st.region       AS seller_region
FROM sellers AS se
JOIN states AS st ON st.state_code = se.seller_state;

-- Grain: one row per order.
CREATE VIEW fact_orders AS
SELECT
    o.order_id,
    date(o.order_purchase_timestamp) AS purchase_date,
    c.customer_unique_id,
    c.customer_zip_code_prefix || '-' || c.customer_city AS location_key,
    o.order_status,
    o.is_delivered,
    o.is_delivery_measurable,
    o.is_late,
    o.delivery_days,
    o.days_after_promise,
    s.item_count,
    s.seller_count,
    s.merchandise_value,
    s.freight_value,
    s.payment_value,
    s.review_score
FROM orders AS o
JOIN customers     AS c ON c.customer_id = o.customer_id
JOIN order_summary AS s ON s.order_id = o.order_id;

-- Grain: one row per item in an order.
CREATE VIEW fact_order_items AS
SELECT
    i.order_id,
    i.order_item_id,
    f.purchase_date,
    f.customer_unique_id,
    f.location_key,
    i.product_id,
    i.seller_id,
    f.order_status,
    f.is_delivered,
    i.price,
    i.freight_value
FROM order_items AS i
JOIN fact_orders AS f ON f.order_id = i.order_id;

-- Grain: one row per seller in an order.
-- An order with two sellers has two rows, but a seller with five items in
-- an order has one row. This stops delivery results and review scores
-- being repeated for every item.
CREATE VIEW fact_seller_orders AS
WITH seller_order AS (
    SELECT
        order_id,
        seller_id,
        COUNT(*)           AS item_count,
        SUM(price)         AS merchandise_value,
        SUM(freight_value) AS freight_value
    FROM order_items
    GROUP BY order_id, seller_id
)
SELECT
    so.order_id,
    so.seller_id,
    f.purchase_date,
    f.customer_unique_id,
    f.location_key,
    f.order_status,
    f.is_delivered,
    f.is_delivery_measurable,
    f.is_late,
    f.delivery_days,
    f.review_score,
    CASE WHEN f.seller_count > 1 THEN 1 ELSE 0 END AS is_multi_seller_order,
    so.item_count,
    so.merchandise_value,
    so.freight_value
FROM seller_order AS so
JOIN fact_orders  AS f ON f.order_id = so.order_id;

-- Grain: one row per payment line.
CREATE VIEW fact_payments AS
SELECT
    p.order_id,
    p.payment_sequential,
    f.purchase_date,
    f.customer_unique_id,
    f.location_key,
    f.order_status,
    f.is_delivered,
    p.payment_type,
    p.payment_installments,
    p.payment_value
FROM order_payments AS p
JOIN fact_orders    AS f ON f.order_id = p.order_id;

-- =====================================================================
-- PART B: BUSINESS VIEWS
-- =====================================================================

-- ---------- Sales ----------

-- Grain: one row per purchase month. Filter is_trend_period = 1 for trends.
CREATE VIEW vw_monthly_sales AS
SELECT
    d.month_start,
    d.is_trend_period,
    COUNT(*)                                     AS delivered_orders,
    ROUND(SUM(f.merchandise_value), 2)            AS merchandise_sales,
    ROUND(SUM(f.freight_value), 2)                AS freight,
    ROUND(SUM(f.merchandise_value) / COUNT(*), 2) AS average_order_value
FROM fact_orders AS f
JOIN dim_date    AS d ON d.date_key = f.purchase_date
WHERE f.is_delivered = 1
GROUP BY d.month_start, d.is_trend_period;

-- Grain: one row per customer state.
CREATE VIEW vw_sales_by_state AS
SELECT
    l.state_code,
    l.state_name,
    l.region,
    COUNT(*)                                     AS delivered_orders,
    ROUND(SUM(f.merchandise_value), 2)            AS merchandise_sales,
    ROUND(SUM(f.merchandise_value) / COUNT(*), 2) AS average_order_value
FROM fact_orders  AS f
JOIN dim_location AS l ON l.location_key = f.location_key
WHERE f.is_delivered = 1
GROUP BY l.state_code, l.state_name, l.region;

-- ---------- Customers ----------

-- Grain: one row per person with at least one delivered order.
CREATE VIEW vw_customer_sales AS
SELECT
    c.customer_unique_id,
    c.latest_state,
    c.delivered_orders,
    c.delivered_purchase_days,
    c.is_repeat_customer,
    c.is_repeat_on_different_days,
    ROUND(SUM(f.merchandise_value), 2) AS merchandise_sales
FROM dim_customer AS c
JOIN fact_orders  AS f ON f.customer_unique_id = c.customer_unique_id AND f.is_delivered = 1
GROUP BY c.customer_unique_id;

-- Grain: one row per definition of "repeat customer".
CREATE VIEW vw_repeat_rate AS
SELECT
    'A: two or more delivered orders' AS definition,
    SUM(is_repeat_customer)           AS repeat_customers,
    COUNT(*)                          AS customers,
    ROUND(100.0 * SUM(is_repeat_customer) / COUNT(*), 2) AS repeat_rate_percent
FROM dim_customer
WHERE has_delivered_order = 1
UNION ALL
SELECT
    'B: delivered orders bought on two or more different days',
    SUM(is_repeat_on_different_days),
    COUNT(*),
    ROUND(100.0 * SUM(is_repeat_on_different_days) / COUNT(*), 2)
FROM dim_customer
WHERE has_delivered_order = 1;

-- ---------- Products ----------

-- Grain: one row per product with a delivered sale.
CREATE VIEW vw_product_performance AS
SELECT
    p.product_id,
    p.category,
    COUNT(*)                   AS items_sold,
    COUNT(DISTINCT i.order_id) AS delivered_orders,
    ROUND(SUM(i.price), 2)     AS merchandise_sales,
    ROUND(AVG(i.price), 2)     AS average_item_price
FROM fact_order_items AS i
JOIN dim_product      AS p ON p.product_id = i.product_id
WHERE i.is_delivered = 1
GROUP BY p.product_id, p.category;

-- Grain: one row per category.
-- Do not add up delivered_orders across categories: an order with items
-- from two categories is counted once in each.
CREATE VIEW vw_category_performance AS
SELECT
    p.category,
    COUNT(DISTINCT i.product_id) AS products_sold,
    COUNT(*)                     AS items_sold,
    COUNT(DISTINCT i.order_id)   AS delivered_orders,
    ROUND(SUM(i.price), 2)       AS merchandise_sales,
    ROUND(AVG(i.price), 2)       AS average_item_price,
    ROUND(100.0 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 2) AS sales_share_percent
FROM fact_order_items AS i
JOIN dim_product      AS p ON p.product_id = i.product_id
WHERE i.is_delivered = 1
GROUP BY p.category;

-- ---------- Sellers ----------

-- Grain: one row per seller with a delivered order.
-- Check measurable_orders before comparing rates: a rate based on a few
-- orders is not reliable. Orders with several sellers count for each one.
CREATE VIEW vw_seller_performance AS
SELECT
    s.seller_id,
    s.seller_city,
    s.seller_state_code,
    COUNT(*)                           AS delivered_orders,
    SUM(f.is_multi_seller_order)       AS multi_seller_orders,
    SUM(f.item_count)                  AS items_sold,
    ROUND(SUM(f.merchandise_value), 2) AS merchandise_sales,
    SUM(f.is_delivery_measurable)      AS measurable_orders,
    SUM(f.is_late)                     AS late_orders,
    ROUND(100.0 * SUM(f.is_late) / SUM(f.is_delivery_measurable), 2) AS late_rate_percent,
    ROUND(AVG(f.delivery_days), 2)     AS average_delivery_days,
    COUNT(f.review_score)              AS reviewed_orders,
    ROUND(AVG(f.review_score), 2)      AS average_review_score
FROM fact_seller_orders AS f
JOIN dim_seller         AS s ON s.seller_id = f.seller_id
WHERE f.is_delivered = 1
GROUP BY s.seller_id, s.seller_city, s.seller_state_code;

-- ---------- Delivery ----------

-- Grain: one row per purchase month.
CREATE VIEW vw_delivery_by_month AS
SELECT
    d.month_start,
    d.is_trend_period,
    COUNT(*)                                     AS measurable_orders,
    SUM(f.is_late)                               AS late_orders,
    ROUND(100.0 * SUM(f.is_late) / COUNT(*), 2)  AS late_rate_percent,
    ROUND(AVG(f.delivery_days), 2)               AS average_delivery_days,
    ROUND(AVG(f.review_score), 2)                AS average_review_score
FROM fact_orders AS f
JOIN dim_date    AS d ON d.date_key = f.purchase_date
WHERE f.is_delivery_measurable = 1
GROUP BY d.month_start, d.is_trend_period;

-- Grain: one row per customer state.
CREATE VIEW vw_delivery_by_state AS
SELECT
    l.state_code,
    l.state_name,
    l.region,
    COUNT(*)                                     AS measurable_orders,
    SUM(f.is_late)                               AS late_orders,
    ROUND(100.0 * SUM(f.is_late) / COUNT(*), 2)  AS late_rate_percent,
    ROUND(AVG(f.delivery_days), 2)               AS average_delivery_days,
    ROUND(AVG(f.review_score), 2)                AS average_review_score
FROM fact_orders  AS f
JOIN dim_location AS l ON l.location_key = f.location_key
WHERE f.is_delivery_measurable = 1
GROUP BY l.state_code, l.state_name, l.region;

-- ---------- Payments compared with items ----------

-- Grain: one row per order.
CREATE VIEW vw_payment_reconciliation AS
WITH installments AS (
    SELECT order_id, MAX(payment_installments) AS max_installments
    FROM order_payments
    GROUP BY order_id
)
SELECT
    o.order_id,
    o.order_status,
    n.max_installments,
    s.merchandise_value,
    s.freight_value,
    s.payment_value,
    -- A missing side counts as 0, so the differences add up to the full gap
    ROUND(COALESCE(s.payment_value, 0) - COALESCE(s.merchandise_value, 0)
          - COALESCE(s.freight_value, 0), 2) AS difference,
    CASE
        WHEN s.item_count = 0                   THEN '1 Paid, but no items recorded'
        WHEN s.payment_line_count = 0           THEN '2 Items, but no payment recorded'
        WHEN ABS(s.payment_difference) < 0.015  THEN '3 Match (within R$0.01)'
        WHEN ABS(s.payment_difference) < 0.105  THEN '4 Small rounding (R$0.02 to R$0.10)'
        WHEN s.payment_difference > 0           THEN '5 Paid more than items and freight'
        ELSE                                         '6 Paid less than items and freight'
    END AS gap_type
FROM orders AS o
JOIN order_summary     AS s ON s.order_id = o.order_id
LEFT JOIN installments AS n ON n.order_id = o.order_id;

-- Grain: one row per gap type.
CREATE VIEW vw_payment_gap_summary AS
SELECT
    gap_type,
    COUNT(*)                  AS orders,
    ROUND(SUM(difference), 2) AS total_difference,
    ROUND(MIN(difference), 2) AS smallest_difference,
    ROUND(MAX(difference), 2) AS largest_difference,
    SUM(CASE WHEN max_installments >= 2 THEN 1 ELSE 0 END) AS orders_with_installments
FROM vw_payment_reconciliation
GROUP BY gap_type;
