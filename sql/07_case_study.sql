-- =====================================================================
-- 07_case_study.sql
-- Extra results for docs/case_study.md. src/case_study.py runs each query
-- that starts with "-- name:" and saves it in outputs/tables/.
-- Peak months = November 2017, February 2018 and March 2018: the three
-- months with the highest late rates (query 6_5).
-- =====================================================================

-- name: 7_1_peak_months_by_area
-- Late rate of each customer area in the peak months and in other months.
WITH delivery AS (
    SELECT
        CASE WHEN l.state_code = 'RJ'      THEN 'Rio de Janeiro'
             WHEN l.region = 'Northeast'   THEN 'Northeast'
             WHEN l.state_code = 'SP'      THEN 'São Paulo'
             ELSE                               'All other states' END AS area,
        CASE WHEN d.month_start IN ('2017-11-01', '2018-02-01', '2018-03-01')
             THEN 1 ELSE 0 END AS is_peak,
        f.is_late
    FROM fact_orders  AS f
    JOIN dim_location AS l ON l.location_key = f.location_key
    JOIN dim_date     AS d ON d.date_key = f.purchase_date
    WHERE f.is_delivery_measurable = 1 AND d.is_trend_period = 1
)
SELECT
    area,
    SUM(is_peak)                                                  AS peak_orders,
    SUM(is_peak * is_late)                                        AS peak_late_orders,
    ROUND(100.0 * SUM(is_peak * is_late) / SUM(is_peak), 1)       AS peak_late_rate_percent,
    SUM(1 - is_peak)                                              AS other_orders,
    SUM((1 - is_peak) * is_late)                                  AS other_late_orders,
    ROUND(100.0 * SUM((1 - is_peak) * is_late) / SUM(1 - is_peak), 1) AS other_late_rate_percent
FROM delivery
GROUP BY area
ORDER BY peak_late_rate_percent DESC;

-- name: 7_2_months_at_target
-- How often was the monthly late rate already at 7% or lower?
SELECT
    COUNT(*) AS months,
    SUM(1.0 * late_orders / measurable_orders <= 0.07) AS months_at_7_percent_or_lower
FROM vw_delivery_by_month
WHERE is_trend_period = 1;

-- name: 7_3_seller_shipping_limit
-- How often do sellers with 50 or more checked orders miss the shipping
-- limit? Same rules as query 6_6.
WITH shipping AS (
    SELECT order_id, MIN(seller_id) AS seller_id, MAX(shipping_limit_date) AS shipping_limit
    FROM order_items
    GROUP BY order_id
    HAVING MAX(flag_shipping_limit_error) = 0 AND COUNT(DISTINCT seller_id) = 1
),
sellers AS (
    SELECT s.seller_id,
           COUNT(*) AS orders,
           SUM(o.order_delivered_carrier_date > s.shipping_limit) AS missed
    FROM orders   AS o
    JOIN shipping AS s ON s.order_id = o.order_id
    WHERE o.is_delivery_measurable = 1
      AND o.order_delivered_carrier_date IS NOT NULL
      AND o.flag_carrier_before_purchase = 0
    GROUP BY s.seller_id
)
SELECT
    SUM(orders >= 50)                                               AS sellers_with_50_orders,
    SUM(orders >= 50 AND missed <= 0.05 * orders)                   AS sellers_missing_5_percent_or_less,
    SUM(orders >= 50 AND missed >= 0.20 * orders)                   AS sellers_missing_20_percent_or_more,
    ROUND(100.0 * SUM(CASE WHEN orders >= 50 AND missed >= 0.20 * orders THEN missed END)
          / SUM(missed), 1)                                         AS their_share_of_missed_orders_percent
FROM sellers;
