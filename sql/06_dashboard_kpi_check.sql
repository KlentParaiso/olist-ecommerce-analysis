-- =====================================================================
-- 06_dashboard_kpi_check.sql
-- The KPI values that the Power BI dashboard must show with no filters.
-- Written from the order-level tables, not from the Power BI files, so it
-- is a separate check of the DAX measures in powerbi/measures.dax.
-- =====================================================================
WITH
delivered AS (
    SELECT f.*, date(purchase_date) AS day
    FROM fact_orders AS f
    WHERE is_delivered = 1
),
measured AS (
    SELECT * FROM delivered WHERE is_delivery_measurable = 1
),
ranked_days AS (
    SELECT delivery_days,
           ROW_NUMBER() OVER (ORDER BY delivery_days) AS position,
           COUNT(*) OVER () AS orders
    FROM measured
),
customers AS (
    SELECT customer_unique_id, COUNT(*) AS orders, COUNT(DISTINCT day) AS days
    FROM delivered
    GROUP BY customer_unique_id
),
sellers AS (
    SELECT i.seller_id, SUM(i.price) AS sales,
           ROW_NUMBER() OVER (ORDER BY SUM(i.price) DESC) AS position,
           COUNT(*) OVER () AS sellers
    FROM order_items AS i
    JOIN delivered   AS d ON d.order_id = i.order_id
    GROUP BY i.seller_id
),
handover AS (
    SELECT m.is_late,
           o.order_delivered_carrier_date > MAX(i.shipping_limit_date) AS missed_limit
    FROM measured    AS m
    JOIN orders      AS o ON o.order_id = m.order_id
    JOIN order_items AS i ON i.order_id = m.order_id
    WHERE o.order_delivered_carrier_date IS NOT NULL
      AND o.flag_carrier_before_purchase = 0
    GROUP BY m.order_id
    HAVING COUNT(DISTINCT i.seller_id) = 1 AND MAX(i.flag_shipping_limit_error) = 0
),
growth AS (
    SELECT SUM(CASE WHEN day BETWEEN '2017-02-01' AND '2017-07-31' THEN merchandise_value END) AS sales_2017,
           SUM(CASE WHEN day BETWEEN '2018-02-01' AND '2018-07-31' THEN merchandise_value END) AS sales_2018
    FROM delivered
)
          SELECT 'Total Sales' AS kpi, SUM(merchandise_value) AS value FROM delivered
UNION ALL SELECT 'Total Orders', COUNT(*) FROM delivered
UNION ALL SELECT 'Unique Customers', COUNT(*) FROM customers
UNION ALL SELECT 'Average Order Value', SUM(merchandise_value) / COUNT(*) FROM delivered
UNION ALL SELECT 'Sales Growth Feb-Jul', sales_2018 / sales_2017 - 1 FROM growth
UNION ALL SELECT 'Repeat Customers', SUM(orders >= 2) FROM customers
UNION ALL SELECT 'Repeat Customer Rate', AVG(orders >= 2) FROM customers
UNION ALL SELECT 'Repeat Rate Different Days', AVG(days >= 2) FROM customers
UNION ALL SELECT 'Reviewed Orders', COUNT(review_score) FROM delivered
UNION ALL SELECT 'Average Review Score', AVG(review_score) FROM delivered
UNION ALL SELECT 'Low Score Share', AVG(review_score <= 2) FROM delivered
UNION ALL SELECT 'Active Sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'Top 10% Seller Share', SUM(CASE WHEN position <= sellers * 0.10 THEN sales END) / SUM(sales) FROM sellers
UNION ALL SELECT 'Measured Deliveries', COUNT(*) FROM measured
UNION ALL SELECT 'Late Orders', SUM(is_late) FROM measured
UNION ALL SELECT 'Late Delivery Rate', AVG(is_late) FROM measured
UNION ALL SELECT 'On-Time Delivery Rate', 1 - AVG(is_late) FROM measured
UNION ALL SELECT 'Average Delivery Days', AVG(delivery_days) FROM measured
UNION ALL SELECT 'Median Delivery Days', AVG(delivery_days) FROM ranked_days
                 WHERE position IN ((orders + 1) / 2, (orders + 2) / 2)
UNION ALL SELECT 'Average Days Early', -AVG(days_after_promise) FROM measured
UNION ALL SELECT 'Missed Shipping Limit Rate', AVG(missed_limit) FROM handover
UNION ALL SELECT 'Late Rate, Limit Missed', AVG(is_late) FROM handover WHERE missed_limit = 1
UNION ALL SELECT 'Late Rate, Limit Met', AVG(is_late) FROM handover WHERE missed_limit = 0;
