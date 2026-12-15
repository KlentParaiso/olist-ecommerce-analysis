-- =====================================================================
-- 04_exploratory_analysis.sql
-- Business questions answered with SQL, using the views from
-- 02_create_views.sql.
--
-- src/eda.py runs each query that starts with "-- name:" and saves the
-- result as outputs/tables/<name>.csv. You can also copy one query into
-- any SQLite tool (run the SETUP part first if it uses rfm_scores).
--
-- DEFINITIONS USED IN THE WHOLE FILE
--   Delivered order    order_status = 'delivered'
--   Merchandise sales  item price of delivered orders, without freight.
--                      This is NOT profit: the data has no costs.
--   AOV                merchandise sales / delivered orders
--   Measurable order   delivered order with a known delivery date
--   Late order         delivered after the promised calendar date
--   Late rate          late orders / measurable orders
--   Low score          review score of 1 or 2
--   Low score rate     low scores / orders with a review
--   Customer           customer_unique_id (a real person)
--
-- PERIOD
--   Monthly trends:    January 2017 to August 2018 (is_trend_period = 1)
--   All other queries: every delivered order, unless the query says so
-- =====================================================================

-- =====================================================================
-- SETUP: RFM scores, used by two queries in section 2
--   R (recency)   days from the customer's last delivered order to
--                 2018-08-30, the day after the last delivered order
--   F (frequency) number of delivered orders
--   M (monetary)  merchandise sales
-- R and M are scored 1 to 5. Each score holds about 20% of customers and
-- 5 is best. F is not scored this way because 97% of customers have one
-- order: it is used directly (1, or 2 and more).
-- PERCENT_RANK gives customers with equal values the same score.
-- =====================================================================
CREATE TEMP VIEW rfm_scores AS
WITH customer AS (
    SELECT
        customer_unique_id,
        CAST(julianday('2018-08-30') - julianday(MAX(purchase_date)) AS INTEGER) AS recency_days,
        COUNT(*)               AS frequency,
        SUM(merchandise_value) AS monetary
    FROM fact_orders
    WHERE is_delivered = 1
    GROUP BY customer_unique_id
),
ranked AS (
    SELECT *,
        PERCENT_RANK() OVER (ORDER BY recency_days DESC) AS r_rank,
        PERCENT_RANK() OVER (ORDER BY monetary)          AS m_rank
    FROM customer
)
SELECT
    customer_unique_id, recency_days, frequency, monetary,
    MIN(CAST(r_rank * 5 AS INTEGER) + 1, 5) AS r_score,
    MIN(CAST(m_rank * 5 AS INTEGER) + 1, 5) AS m_score
FROM ranked;

-- =====================================================================
-- 1. SALES PERFORMANCE
-- =====================================================================

-- name: 1_1_kpi_overview
-- Headline numbers for all delivered orders and for the trend period.
WITH scoped AS (
    SELECT 'All delivered orders' AS scope, f.* FROM fact_orders AS f WHERE f.is_delivered = 1
    UNION ALL
    SELECT 'Trend period (Jan 2017 - Aug 2018)', f.*
    FROM fact_orders AS f
    JOIN dim_date AS d ON d.date_key = f.purchase_date
    WHERE f.is_delivered = 1 AND d.is_trend_period = 1
)
SELECT
    scope,
    COUNT(*)                                    AS delivered_orders,
    COUNT(DISTINCT customer_unique_id)          AS customers,
    SUM(item_count)                             AS items_sold,
    ROUND(SUM(merchandise_value), 2)            AS merchandise_sales,
    ROUND(SUM(freight_value), 2)                AS freight,
    ROUND(SUM(merchandise_value) / COUNT(*), 2) AS average_order_value
FROM scoped
GROUP BY scope;

-- name: 1_2_monthly_sales
-- Monthly sales with growth compared with the month before.
-- LAG reads a value from the previous row.
SELECT
    month_start,
    delivered_orders,
    merchandise_sales,
    average_order_value,
    ROUND(100.0 * merchandise_sales / LAG(merchandise_sales) OVER (ORDER BY month_start) - 100, 1) AS sales_growth_percent,
    ROUND(100.0 * delivered_orders / LAG(delivered_orders) OVER (ORDER BY month_start) - 100, 1)   AS order_growth_percent
FROM vw_monthly_sales
WHERE is_trend_period = 1
ORDER BY month_start;

-- name: 1_3_year_comparison
-- January to August only, the months available in both years.
SELECT
    d.year,
    COUNT(*)                                        AS delivered_orders,
    ROUND(SUM(f.merchandise_value), 2)              AS merchandise_sales,
    ROUND(SUM(f.merchandise_value) / COUNT(*), 2)   AS average_order_value
FROM fact_orders AS f
JOIN dim_date    AS d ON d.date_key = f.purchase_date
WHERE f.is_delivered = 1 AND d.year IN (2017, 2018) AND d.month_number <= 8
GROUP BY d.year
ORDER BY d.year;

-- name: 1_4_month_by_year
-- The same calendar month in both years. September to December exist
-- only in 2017, so yearly seasonality cannot be confirmed.
SELECT
    d.month_number,
    d.month_name,
    ROUND(SUM(CASE WHEN d.year = 2017 THEN f.merchandise_value END), 2) AS sales_2017,
    ROUND(SUM(CASE WHEN d.year = 2018 THEN f.merchandise_value END), 2) AS sales_2018,
    ROUND(100.0 * SUM(CASE WHEN d.year = 2018 THEN f.merchandise_value END)
                / SUM(CASE WHEN d.year = 2017 THEN f.merchandise_value END) - 100, 1) AS growth_percent
FROM fact_orders AS f
JOIN dim_date    AS d ON d.date_key = f.purchase_date
WHERE f.is_delivered = 1 AND d.is_trend_period = 1
GROUP BY d.month_number, d.month_name
ORDER BY d.month_number;

-- name: 1_5_busiest_days
-- The ten days with the most delivered orders.
SELECT
    f.purchase_date,
    d.weekday_name,
    COUNT(*)                           AS delivered_orders,
    ROUND(SUM(f.merchandise_value), 2) AS merchandise_sales
FROM fact_orders AS f
JOIN dim_date    AS d ON d.date_key = f.purchase_date
WHERE f.is_delivered = 1
GROUP BY f.purchase_date, d.weekday_name
ORDER BY delivered_orders DESC
LIMIT 10;

-- name: 1_6_last_month_by_day
-- Checks whether August 2018, the last month, is complete.
SELECT
    d.date_key,
    COUNT(f.order_id) AS delivered_orders
FROM dim_date AS d
LEFT JOIN fact_orders AS f ON f.purchase_date = d.date_key AND f.is_delivered = 1
WHERE d.year_month = '2018-08'
GROUP BY d.date_key
ORDER BY d.date_key;

-- name: 1_7_sales_by_region
-- Share of all delivered sales, and January-August growth.
SELECT
    l.region,
    COUNT(*)                                      AS delivered_orders,
    ROUND(SUM(f.merchandise_value), 2)            AS merchandise_sales,
    ROUND(100.0 * SUM(f.merchandise_value) / SUM(SUM(f.merchandise_value)) OVER (), 2) AS sales_share_percent,
    ROUND(SUM(f.merchandise_value) / COUNT(*), 2) AS average_order_value,
    ROUND(100.0 * SUM(CASE WHEN d.year = 2018 AND d.month_number <= 8 THEN f.merchandise_value END)
                / SUM(CASE WHEN d.year = 2017 AND d.month_number <= 8 THEN f.merchandise_value END) - 100, 1) AS jan_aug_growth_percent
FROM fact_orders  AS f
JOIN dim_location AS l ON l.location_key = f.location_key
JOIN dim_date     AS d ON d.date_key = f.purchase_date
WHERE f.is_delivered = 1
GROUP BY l.region
ORDER BY merchandise_sales DESC;

-- name: 1_8_sales_by_state
SELECT
    state_code, state_name, region, delivered_orders, merchandise_sales,
    ROUND(100.0 * merchandise_sales / SUM(merchandise_sales) OVER (), 2) AS sales_share_percent,
    ROUND(100.0 * SUM(merchandise_sales) OVER (ORDER BY merchandise_sales DESC)
                / SUM(merchandise_sales) OVER (), 2) AS cumulative_share_percent,
    average_order_value
FROM vw_sales_by_state
ORDER BY merchandise_sales DESC;

-- =====================================================================
-- 2. CUSTOMER BEHAVIOR
-- =====================================================================

-- name: 2_1_repeat_rate
-- Denominator: people with at least one delivered order.
SELECT * FROM vw_repeat_rate;

-- name: 2_2_orders_per_customer
SELECT
    CASE WHEN delivered_orders >= 4 THEN '4 or more' ELSE CAST(delivered_orders AS TEXT) END AS delivered_orders,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS customer_share_percent
FROM dim_customer
WHERE has_delivered_order = 1
GROUP BY 1
ORDER BY 1;

-- name: 2_3_repeat_within_180_days
-- A fairer repeat rate: every customer here could be observed for a full
-- 180 days after the first delivered order (first order by 2018-03-02).
-- Repeat = another delivered order on a later day, within 180 days.
WITH first_order AS (
    SELECT customer_unique_id, MIN(purchase_date) AS first_date
    FROM fact_orders WHERE is_delivered = 1
    GROUP BY customer_unique_id
),
customer AS (
    SELECT
        a.customer_unique_id,
        a.first_date,
        MAX(CASE WHEN f.purchase_date > a.first_date
                  AND f.purchase_date <= date(a.first_date, '+180 days') THEN 1 ELSE 0 END) AS came_back
    FROM first_order AS a
    JOIN fact_orders AS f ON f.customer_unique_id = a.customer_unique_id AND f.is_delivered = 1
    WHERE a.first_date BETWEEN '2017-01-01' AND date('2018-08-29', '-180 days')
    GROUP BY a.customer_unique_id, a.first_date
)
SELECT
    d.year || ' ' || d.quarter  AS first_order_quarter,
    COUNT(*)                    AS customers,
    SUM(c.came_back)            AS repeat_customers,
    ROUND(100.0 * SUM(c.came_back) / COUNT(*), 2) AS repeat_rate_percent
FROM customer AS c
JOIN dim_date AS d ON d.date_key = c.first_date
GROUP BY d.year, d.quarter
UNION ALL
SELECT 'All', COUNT(*), SUM(came_back), ROUND(100.0 * SUM(came_back) / COUNT(*), 2)
FROM customer;

-- name: 2_4_days_to_second_purchase
-- Customers with delivered orders on two or more days (definition B).
WITH purchase_days AS (
    SELECT DISTINCT customer_unique_id, purchase_date
    FROM fact_orders WHERE is_delivered = 1
),
numbered AS (
    SELECT
        customer_unique_id,
        purchase_date,
        ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY purchase_date) AS day_number,
        LAG(purchase_date) OVER (PARTITION BY customer_unique_id ORDER BY purchase_date) AS previous_date
    FROM purchase_days
),
gaps AS (
    SELECT julianday(purchase_date) - julianday(previous_date) AS days
    FROM numbered WHERE day_number = 2
)
SELECT
    CASE WHEN days <= 30  THEN '1: 1-30 days'
         WHEN days <= 90  THEN '2: 31-90 days'
         WHEN days <= 180 THEN '3: 91-180 days'
         ELSE                  '4: more than 180 days' END AS time_to_second_purchase,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS share_percent
FROM gaps
GROUP BY 1
ORDER BY 1;

-- name: 2_5_rfm_segments
-- Six groups that do not overlap. "Recent" = R score 4 or 5 (the most
-- recent 40% of customers). "High value" = M score 4 or 5 (the top 40%).
WITH segmented AS (
    SELECT *,
        CASE
            WHEN frequency >= 2 AND r_score >= 4 THEN '1 Repeat, recent'
            WHEN frequency >= 2                  THEN '2 Repeat, not recent'
            WHEN r_score >= 4 AND m_score >= 4   THEN '3 One order, recent, high value'
            WHEN r_score >= 4                    THEN '4 One order, recent, lower value'
            WHEN m_score >= 4                    THEN '5 One order, not recent, high value'
            ELSE                                      '6 One order, not recent, lower value'
        END AS segment
    FROM rfm_scores
)
SELECT
    segment,
    COUNT(*)                                            AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS customer_share_percent,
    ROUND(SUM(monetary), 2)                             AS merchandise_sales,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 2) AS sales_share_percent,
    ROUND(AVG(monetary), 2)                             AS sales_per_customer,
    ROUND(SUM(monetary) / SUM(frequency), 2)            AS average_order_value,
    ROUND(AVG(recency_days), 0)                         AS average_recency_days
FROM segmented
GROUP BY segment
ORDER BY segment;

-- name: 2_6_rfm_score_limits
-- The real values behind each score.
SELECT 'R (days since last order)' AS measure, r_score AS score, COUNT(*) AS customers,
       MIN(recency_days) AS lowest, MAX(recency_days) AS highest
FROM rfm_scores GROUP BY r_score
UNION ALL
SELECT 'M (merchandise sales, BRL)', m_score, COUNT(*), ROUND(MIN(monetary), 2), ROUND(MAX(monetary), 2)
FROM rfm_scores GROUP BY m_score;

-- name: 2_7_items_per_order
SELECT
    CASE WHEN item_count >= 4 THEN '4 or more' ELSE CAST(item_count AS TEXT) END AS items_in_order,
    COUNT(*)                                           AS delivered_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS order_share_percent,
    ROUND(SUM(merchandise_value) / COUNT(*), 2)        AS average_order_value
FROM fact_orders
WHERE is_delivered = 1
GROUP BY 1
ORDER BY 1;

-- name: 2_8_order_value_bands
SELECT
    CASE WHEN merchandise_value < 50  THEN '1: under R$50'
         WHEN merchandise_value < 100 THEN '2: R$50 to under R$100'
         WHEN merchandise_value < 200 THEN '3: R$100 to under R$200'
         WHEN merchandise_value < 500 THEN '4: R$200 to under R$500'
         ELSE                              '5: R$500 or more' END AS order_value,
    COUNT(*)                                           AS delivered_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS order_share_percent,
    ROUND(SUM(merchandise_value), 2)                   AS merchandise_sales,
    ROUND(100.0 * SUM(merchandise_value) / SUM(SUM(merchandise_value)) OVER (), 2) AS sales_share_percent
FROM fact_orders
WHERE is_delivered = 1
GROUP BY 1
ORDER BY 1;

-- name: 2_9_orders_by_weekday_hour
-- Purchase time as stored in the data.
SELECT
    d.weekday_number,
    d.weekday_name,
    CAST(strftime('%H', o.order_purchase_timestamp) AS INTEGER) AS hour,
    COUNT(*) AS delivered_orders
FROM orders   AS o
JOIN dim_date AS d ON d.date_key = date(o.order_purchase_timestamp)
WHERE o.is_delivered = 1
GROUP BY d.weekday_number, d.weekday_name, hour
ORDER BY d.weekday_number, hour;

-- name: 2_10_orders_by_weekday
-- Average per calendar day, trend period only.
SELECT
    d.weekday_number,
    d.weekday_name,
    COUNT(DISTINCT d.date_key)                               AS calendar_days,
    COUNT(f.order_id)                                        AS delivered_orders,
    ROUND(1.0 * COUNT(f.order_id) / COUNT(DISTINCT d.date_key), 1) AS average_orders_per_day,
    ROUND(100.0 * COUNT(f.order_id) / SUM(COUNT(f.order_id)) OVER (), 1) AS order_share_percent
FROM dim_date         AS d
LEFT JOIN fact_orders AS f ON f.purchase_date = d.date_key AND f.is_delivered = 1
WHERE d.is_trend_period = 1
GROUP BY d.weekday_number, d.weekday_name
ORDER BY d.weekday_number;

-- =====================================================================
-- 3. PRODUCT PERFORMANCE
-- =====================================================================

-- name: 3_1_category_sales
-- All categories from highest to lowest sales, with the running share.
SELECT
    RANK() OVER (ORDER BY merchandise_sales DESC) AS sales_rank,
    category, products_sold, items_sold, delivered_orders, merchandise_sales,
    average_item_price, sales_share_percent,
    ROUND(100.0 * SUM(merchandise_sales) OVER (ORDER BY merchandise_sales DESC)
                / SUM(merchandise_sales) OVER (), 2) AS cumulative_share_percent
FROM vw_category_performance
ORDER BY sales_rank;

-- name: 3_2_category_concentration
WITH ranked AS (
    SELECT
        RANK() OVER (ORDER BY merchandise_sales DESC) AS sales_rank,
        100.0 * SUM(merchandise_sales) OVER (ORDER BY merchandise_sales DESC)
              / SUM(merchandise_sales) OVER () AS running_share
    FROM vw_category_performance
)
SELECT 'Sales share of the top 5 categories (%)' AS measure, ROUND(MAX(running_share), 1) AS value FROM ranked WHERE sales_rank <= 5
UNION ALL
SELECT 'Sales share of the top 10 categories (%)', ROUND(MAX(running_share), 1) FROM ranked WHERE sales_rank <= 10
UNION ALL
SELECT 'Categories needed to reach 80% of sales', MIN(sales_rank) FROM ranked WHERE running_share >= 80
UNION ALL
SELECT 'Categories in total', COUNT(*) FROM ranked;

-- name: 3_3_category_growth
-- January-August 2018 compared with January-August 2017.
-- Only categories with at least 100 delivered orders in the 2017 months.
WITH sales AS (
    SELECT
        p.category,
        COUNT(DISTINCT CASE WHEN d.year = 2017 THEN i.order_id END) AS orders_2017,
        COUNT(DISTINCT CASE WHEN d.year = 2018 THEN i.order_id END) AS orders_2018,
        ROUND(SUM(CASE WHEN d.year = 2017 THEN i.price ELSE 0 END), 2) AS sales_2017,
        ROUND(SUM(CASE WHEN d.year = 2018 THEN i.price ELSE 0 END), 2) AS sales_2018
    FROM fact_order_items AS i
    JOIN dim_product      AS p ON p.product_id = i.product_id
    JOIN dim_date         AS d ON d.date_key = i.purchase_date
    WHERE i.is_delivered = 1 AND d.year IN (2017, 2018) AND d.month_number <= 8
    GROUP BY p.category
)
SELECT *, ROUND(100.0 * sales_2018 / sales_2017 - 100, 1) AS growth_percent
FROM sales
WHERE orders_2017 >= 100
ORDER BY growth_percent DESC;

-- name: 3_4_category_satisfaction
-- One row per order and category first, so an order with five items of one
-- category counts once. A review rates the whole order, not one product.
-- Only categories with at least 100 reviewed orders.
WITH order_category AS (
    SELECT DISTINCT i.order_id, p.category
    FROM fact_order_items AS i
    JOIN dim_product      AS p ON p.product_id = i.product_id
    WHERE i.is_delivered = 1
)
SELECT
    c.category,
    COUNT(f.review_score)                 AS reviewed_orders,
    ROUND(AVG(f.review_score), 2)         AS average_review_score,
    ROUND(100.0 * SUM(f.review_score <= 2) / COUNT(f.review_score), 1) AS low_score_rate_percent,
    ROUND(100.0 * SUM(f.is_late) / SUM(f.is_delivery_measurable), 1)   AS late_rate_percent,
    ROUND(AVG(CASE WHEN f.is_late = 0 THEN f.review_score END), 2)     AS average_score_on_time_orders
FROM order_category AS c
JOIN fact_orders    AS f ON f.order_id = c.order_id
GROUP BY c.category
HAVING COUNT(f.review_score) >= 100
ORDER BY average_review_score, c.category;

-- name: 3_5_office_furniture_by_seller
-- Is the lowest-rated category a general problem or one seller?
-- Same counting rule as 3_4. Orders with several sellers count for each.
WITH office AS (
    SELECT DISTINCT i.order_id, i.seller_id
    FROM fact_order_items AS i
    JOIN dim_product      AS p ON p.product_id = i.product_id
    WHERE i.is_delivered = 1 AND p.category = 'office_furniture'
),
largest AS (
    SELECT seller_id FROM office GROUP BY seller_id ORDER BY COUNT(*) DESC LIMIT 1
)
SELECT
    CASE WHEN o.seller_id = (SELECT seller_id FROM largest)
         THEN 'Largest seller (' || substr(o.seller_id, 1, 6) || ')' ELSE 'All other sellers' END AS seller_group,
    COUNT(DISTINCT o.seller_id)           AS sellers,
    COUNT(f.review_score)                 AS reviewed_orders,
    ROUND(100.0 * COUNT(f.review_score) / SUM(COUNT(f.review_score)) OVER (), 1) AS share_percent,
    ROUND(AVG(f.review_score), 2)         AS average_review_score,
    ROUND(AVG(CASE WHEN f.is_late = 0 THEN f.review_score END), 2) AS average_score_on_time_orders,
    ROUND(AVG(f.delivery_days), 2)        AS average_delivery_days
FROM office      AS o
JOIN fact_orders AS f ON f.order_id = o.order_id
GROUP BY 1
ORDER BY reviewed_orders DESC;

-- =====================================================================
-- 4. DELIVERY AND LOGISTICS
-- =====================================================================

-- name: 4_1_delivery_summary
-- The median is the middle order; 90% of orders arrive within the P90.
WITH ordered AS (
    SELECT delivery_days,
           ROW_NUMBER() OVER (ORDER BY delivery_days) AS position,
           COUNT(*) OVER () AS total
    FROM fact_orders WHERE is_delivery_measurable = 1
)
SELECT
    COUNT(*)                                           AS measurable_orders,
    SUM(f.is_late)                                     AS late_orders,
    ROUND(100.0 * SUM(f.is_late) / COUNT(*), 2)        AS late_rate_percent,
    ROUND(AVG(f.delivery_days), 2)                     AS average_delivery_days,
    (SELECT delivery_days FROM ordered WHERE position = (total + 1) / 2)       AS median_delivery_days,
    (SELECT delivery_days FROM ordered WHERE position = (total * 9 + 9) / 10)  AS p90_delivery_days,
    (SELECT ROUND(AVG(julianday(order_estimated_delivery_date) - julianday(date(order_purchase_timestamp))), 2)
     FROM orders WHERE is_delivery_measurable = 1)     AS average_promised_days,
    ROUND(AVG(-f.days_after_promise), 2)               AS average_days_before_promise,
    ROUND(AVG(CASE WHEN f.is_late = 1 THEN f.days_after_promise END), 2) AS average_days_late_when_late
FROM fact_orders AS f
WHERE f.is_delivery_measurable = 1;

-- name: 4_2_monthly_delivery
SELECT month_start, measurable_orders, late_orders, late_rate_percent, average_delivery_days, average_review_score
FROM vw_delivery_by_month
WHERE is_trend_period = 1
ORDER BY month_start;

-- name: 4_3_delivery_stages
-- Where the time goes. Orders with a missing date or with dates in the
-- wrong order are left out, because their stage times are not reliable.
SELECT
    CASE is_late WHEN 1 THEN 'Late' ELSE 'On time' END AS delivery_result,
    COUNT(*) AS orders,
    ROUND(AVG(julianday(order_approved_at) - julianday(order_purchase_timestamp)), 2)              AS purchase_to_approval_days,
    ROUND(AVG(julianday(order_delivered_carrier_date) - julianday(order_approved_at)), 2)          AS approval_to_carrier_days,
    ROUND(AVG(julianday(order_delivered_customer_date) - julianday(order_delivered_carrier_date)), 2) AS carrier_to_customer_days,
    ROUND(AVG(julianday(order_estimated_delivery_date) - julianday(date(order_purchase_timestamp))), 2) AS promised_days
FROM orders
WHERE is_delivery_measurable = 1
  AND order_approved_at IS NOT NULL
  AND order_delivered_carrier_date IS NOT NULL
  AND flag_carrier_before_purchase = 0
  AND flag_carrier_before_approval = 0
  AND flag_received_before_carrier = 0
GROUP BY is_late
ORDER BY is_late;

-- name: 4_4_reviews_by_delivery_timing
SELECT
    CASE
        WHEN days_after_promise <= -15 THEN '1: 15+ days early'
        WHEN days_after_promise <= -8  THEN '2: 8-14 days early'
        WHEN days_after_promise <= -1  THEN '3: 1-7 days early'
        WHEN days_after_promise = 0    THEN '4: On the promised day'
        WHEN days_after_promise <= 3   THEN '5: 1-3 days late'
        WHEN days_after_promise <= 7   THEN '6: 4-7 days late'
        WHEN days_after_promise <= 14  THEN '7: 8-14 days late'
        ELSE                                '8: 15+ days late'
    END AS delivery_timing,
    COUNT(*)                      AS measurable_orders,
    COUNT(review_score)           AS reviewed_orders,
    ROUND(AVG(review_score), 2)   AS average_review_score,
    ROUND(100.0 * SUM(review_score <= 2) / COUNT(review_score), 1) AS low_score_rate_percent
FROM fact_orders
WHERE is_delivery_measurable = 1
GROUP BY 1
ORDER BY 1;

-- name: 4_5_late_and_on_time_reviews
-- The overall gap, and the same comparison inside each region. If the gap
-- appears in every region, region alone cannot explain it.
WITH scoped AS (
    SELECT 'All regions' AS scope, is_late, review_score FROM fact_orders WHERE is_delivery_measurable = 1
    UNION ALL
    SELECT l.region, f.is_late, f.review_score
    FROM fact_orders AS f JOIN dim_location AS l ON l.location_key = f.location_key
    WHERE f.is_delivery_measurable = 1
)
SELECT
    scope,
    COUNT(CASE WHEN is_late = 0 THEN review_score END)          AS reviewed_on_time,
    COUNT(CASE WHEN is_late = 1 THEN review_score END)          AS reviewed_late,
    ROUND(AVG(CASE WHEN is_late = 0 THEN review_score END), 2)  AS score_on_time,
    ROUND(AVG(CASE WHEN is_late = 1 THEN review_score END), 2)  AS score_late,
    ROUND(100.0 * AVG(CASE WHEN is_late = 0 THEN review_score <= 2 END), 1) AS low_score_rate_on_time,
    ROUND(100.0 * AVG(CASE WHEN is_late = 1 THEN review_score <= 2 END), 1) AS low_score_rate_late,
    ROUND(100.0 * SUM(is_late = 1 AND review_score <= 2) / SUM(review_score <= 2), 1) AS late_share_of_low_scores
FROM scoped
GROUP BY scope
ORDER BY scope;

-- name: 4_6_review_timing
-- Was the review survey created before the order arrived? If so, the
-- customer may have been rating the wait, not the product.
SELECT
    CASE o.is_late WHEN 1 THEN 'Late' ELSE 'On time' END AS delivery_result,
    CASE WHEN date(r.review_creation_date) < date(o.order_delivered_customer_date)
         THEN 'Before delivery' ELSE 'On or after delivery day' END AS survey_created,
    COUNT(*)                        AS reviewed_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY o.is_late), 1) AS share_percent,
    ROUND(AVG(r.review_score), 2)   AS average_review_score,
    ROUND(AVG(o.days_after_promise), 1) AS average_days_after_promise
FROM orders        AS o
JOIN order_reviews AS r ON r.order_id = o.order_id
WHERE o.is_delivery_measurable = 1
GROUP BY o.is_late, survey_created
ORDER BY o.is_late, survey_created;

-- name: 4_7_delivery_by_state
-- States with fewer than 200 measurable orders are marked: their rates
-- can change a lot because of a few orders. Promised days = days from
-- the purchase date to the promised delivery date.
WITH promised AS (
    SELECT c.customer_state AS state_code,
           ROUND(AVG(julianday(o.order_estimated_delivery_date) - julianday(date(o.order_purchase_timestamp))), 2) AS average_promised_days
    FROM orders    AS o
    JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.is_delivery_measurable = 1
    GROUP BY c.customer_state
)
SELECT
    state_code, state_name, region, measurable_orders, late_orders, late_rate_percent,
    ROUND(100.0 * measurable_orders / SUM(measurable_orders) OVER (), 1) AS order_share_percent,
    ROUND(100.0 * late_orders / SUM(late_orders) OVER (), 1)             AS late_order_share_percent,
    average_delivery_days, average_promised_days, average_review_score,
    CASE WHEN measurable_orders < 200 THEN 1 ELSE 0 END AS small_sample
FROM vw_delivery_by_state
JOIN promised USING (state_code)
ORDER BY late_rate_percent DESC;

-- name: 4_8_same_state_delivery
-- Orders with one seller only, so each order has one clear route.
SELECT
    CASE WHEN s.seller_state_code = l.state_code THEN 'Seller and customer in the same state'
         ELSE 'Seller and customer in different states' END AS route,
    COUNT(*)                                      AS measurable_orders,
    ROUND(AVG(f.delivery_days), 2)                AS average_delivery_days,
    ROUND(100.0 * SUM(f.is_late) / COUNT(*), 2)   AS late_rate_percent,
    ROUND(AVG(f.review_score), 2)                 AS average_review_score
FROM fact_seller_orders AS f
JOIN dim_seller         AS s ON s.seller_id = f.seller_id
JOIN dim_location       AS l ON l.location_key = f.location_key
WHERE f.is_delivery_measurable = 1 AND f.is_multi_seller_order = 0
GROUP BY 1
ORDER BY 1 DESC;

-- =====================================================================
-- 5. SELLER PERFORMANCE
-- An order with several sellers counts for each of them. Seller rates are
-- compared only for sellers with at least 50 measurable orders.
-- =====================================================================

-- name: 5_1_top_sellers
SELECT
    RANK() OVER (ORDER BY merchandise_sales DESC) AS sales_rank,
    seller_id, seller_city, seller_state_code, delivered_orders, merchandise_sales,
    ROUND(merchandise_sales / delivered_orders, 2) AS sales_per_order,
    late_rate_percent, average_review_score
FROM vw_seller_performance
ORDER BY sales_rank
LIMIT 20;

-- name: 5_2_seller_concentration
WITH ranked AS (
    SELECT merchandise_sales,
           ROW_NUMBER() OVER (ORDER BY merchandise_sales DESC, seller_id) AS position,
           COUNT(*) OVER ()               AS sellers,
           SUM(merchandise_sales) OVER () AS total_sales
    FROM vw_seller_performance
)
SELECT 'Top 1% of sellers' AS seller_group, COUNT(*) AS sellers,
       ROUND(100.0 * SUM(merchandise_sales) / MAX(total_sales), 1) AS sales_share_percent
FROM ranked WHERE position <= sellers * 0.01
UNION ALL
SELECT 'Top 10% of sellers', COUNT(*), ROUND(100.0 * SUM(merchandise_sales) / MAX(total_sales), 1)
FROM ranked WHERE position <= sellers * 0.10
UNION ALL
SELECT 'Bottom 50% of sellers', COUNT(*), ROUND(100.0 * SUM(merchandise_sales) / MAX(total_sales), 1)
FROM ranked WHERE position > sellers * 0.50;

-- name: 5_3_seller_reliability
-- High late rate = at least twice the overall late rate.
-- Low score      = average review score under 3.5.
SELECT
    seller_id, seller_city, seller_state_code, delivered_orders, measurable_orders, late_orders,
    late_rate_percent, average_delivery_days, reviewed_orders, average_review_score, merchandise_sales,
    CASE WHEN 1.0 * late_orders / measurable_orders >= 2.0 *
        (SELECT AVG(is_late) FROM orders) THEN 1 ELSE 0 END AS has_high_late_rate,
    CASE WHEN average_review_score < 3.5 THEN 1 ELSE 0 END  AS has_low_score
FROM vw_seller_performance
WHERE measurable_orders >= 50
ORDER BY late_rate_percent DESC, seller_id;

-- name: 5_4_seller_late_rate_bands
WITH orders_of_seller AS (
    SELECT f.seller_id, f.is_late, f.review_score, f.merchandise_value,
           100.0 * SUM(f.is_late) OVER (PARTITION BY f.seller_id)
                 / COUNT(*)       OVER (PARTITION BY f.seller_id) AS late_rate,
           COUNT(*) OVER (PARTITION BY f.seller_id) AS seller_orders
    FROM fact_seller_orders AS f
    WHERE f.is_delivery_measurable = 1
)
SELECT
    CASE WHEN late_rate < 5  THEN '1: under 5%'
         WHEN late_rate < 10 THEN '2: 5% to under 10%'
         WHEN late_rate < 15 THEN '3: 10% to under 15%'
         ELSE                     '4: 15% or more' END AS seller_late_rate,
    COUNT(DISTINCT seller_id)         AS sellers,
    COUNT(*)                          AS seller_orders,
    ROUND(SUM(merchandise_value), 2)  AS merchandise_sales,
    ROUND(AVG(review_score), 2)       AS average_review_score,
    ROUND(AVG(CASE WHEN is_late = 0 THEN review_score END), 2) AS average_score_on_time_orders
FROM orders_of_seller
WHERE seller_orders >= 50
GROUP BY 1
ORDER BY 1;

-- name: 5_5_late_effect_within_sellers
-- Compares late and on-time orders of the SAME seller, so differences
-- between sellers cannot explain the gap. Sellers need at least 10
-- reviewed orders of each kind.
WITH seller AS (
    SELECT
        seller_id,
        AVG(CASE WHEN is_late = 0 THEN review_score END) AS score_on_time,
        AVG(CASE WHEN is_late = 1 THEN review_score END) AS score_late
    FROM fact_seller_orders
    WHERE is_delivery_measurable = 1
    GROUP BY seller_id
    HAVING COUNT(CASE WHEN is_late = 0 THEN review_score END) >= 10
       AND COUNT(CASE WHEN is_late = 1 THEN review_score END) >= 10
)
SELECT
    COUNT(*)                                 AS sellers_compared,
    SUM(score_late < score_on_time)          AS sellers_with_lower_late_score,
    ROUND(AVG(score_on_time), 2)             AS average_score_on_time,
    ROUND(AVG(score_late), 2)                AS average_score_late,
    ROUND(AVG(score_on_time - score_late), 2) AS average_gap
FROM seller;

-- =====================================================================
-- 6. CHECKS FOR THE BUSINESS INSIGHTS REPORT
-- Two months of the trend period are not complete:
--   January 2017 has no orders before the 5th
--   August 2018 fades out after the 21st and stops on the 29th
-- The fair yearly comparison therefore uses February to July.
-- =====================================================================

-- name: 6_1_month_completeness
-- Calendar days with and without a delivered order, per month.
SELECT
    d.month_start,
    COUNT(DISTINCT d.date_key)                                    AS calendar_days,
    COUNT(DISTINCT f.purchase_date)                               AS days_with_orders,
    COUNT(DISTINCT d.date_key) - COUNT(DISTINCT f.purchase_date)  AS days_without_orders,
    MIN(f.purchase_date)                                          AS first_order_day,
    MAX(f.purchase_date)                                          AS last_order_day
FROM dim_date AS d
LEFT JOIN fact_orders AS f ON f.purchase_date = d.date_key AND f.is_delivered = 1
WHERE d.is_trend_period = 1
GROUP BY d.month_start
ORDER BY d.month_start;

-- name: 6_2_growth_by_period
-- The same yearly comparison with different months, to show how much the
-- incomplete months change the result.
WITH periods AS (
    SELECT '1 February-July (complete months)' AS period, '02-01' AS first_day, '07-31' AS last_day
    UNION ALL SELECT '2 January-July (January 2017 incomplete)', '01-01', '07-31'
    UNION ALL SELECT '3 January-August (both ends incomplete)',  '01-01', '08-31'
    UNION ALL SELECT '4 August 1-21 only',                        '08-01', '08-21'
),
totals AS (
    SELECT
        p.period,
        SUM(f.purchase_date LIKE '2017%') AS orders_2017,
        SUM(f.purchase_date LIKE '2018%') AS orders_2018,
        SUM(CASE WHEN f.purchase_date LIKE '2017%' THEN f.merchandise_value END) AS sales_2017,
        SUM(CASE WHEN f.purchase_date LIKE '2018%' THEN f.merchandise_value END) AS sales_2018
    FROM periods     AS p
    JOIN fact_orders AS f ON f.is_delivered = 1
                         AND f.purchase_date >= '2017-01-01'
                         AND substr(f.purchase_date, 6) BETWEEN p.first_day AND p.last_day
    GROUP BY p.period
)
SELECT
    period, orders_2017, orders_2018,
    ROUND(100.0 * orders_2018 / orders_2017 - 100, 1) AS order_growth_percent,
    ROUND(sales_2017, 2) AS sales_2017, ROUND(sales_2018, 2) AS sales_2018,
    ROUND(100.0 * sales_2018 / sales_2017 - 100, 1)   AS sales_growth_percent,
    ROUND(sales_2017 / orders_2017, 2) AS aov_2017, ROUND(sales_2018 / orders_2018, 2) AS aov_2018,
    ROUND(100.0 * (sales_2018 / orders_2018) / (sales_2017 / orders_2017) - 100, 1) AS aov_growth_percent
FROM totals
ORDER BY period;

-- name: 6_3_three_month_blocks
-- Complete months only, in blocks of three, to show the recent direction.
WITH blocks AS (
    SELECT
        CASE WHEN month_start <= '2017-04-01' THEN '1 Feb-Apr 2017'
             WHEN month_start <= '2017-07-01' THEN '2 May-Jul 2017'
             WHEN month_start <= '2017-10-01' THEN '3 Aug-Oct 2017'
             WHEN month_start <= '2018-01-01' THEN '4 Nov 2017-Jan 2018'
             WHEN month_start <= '2018-04-01' THEN '5 Feb-Apr 2018'
             ELSE                                  '6 May-Jul 2018' END AS block,
        SUM(delivered_orders) AS delivered_orders,
        SUM(merchandise_sales) AS merchandise_sales
    FROM vw_monthly_sales
    WHERE month_start BETWEEN '2017-02-01' AND '2018-07-01'
    GROUP BY 1
)
SELECT
    block, delivered_orders,
    ROUND(merchandise_sales, 2) AS merchandise_sales,
    ROUND(100.0 * delivered_orders / LAG(delivered_orders) OVER (ORDER BY block) - 100, 1)   AS order_growth_percent,
    ROUND(100.0 * merchandise_sales / LAG(merchandise_sales) OVER (ORDER BY block) - 100, 1) AS sales_growth_percent
FROM blocks
ORDER BY block;

-- name: 6_4_region_growth_complete_months
-- February-July 2018 compared with February-July 2017.
SELECT
    l.region,
    ROUND(SUM(CASE WHEN d.year = 2017 THEN f.merchandise_value END), 2) AS sales_2017,
    ROUND(SUM(CASE WHEN d.year = 2018 THEN f.merchandise_value END), 2) AS sales_2018,
    ROUND(100.0 * SUM(CASE WHEN d.year = 2018 THEN f.merchandise_value END)
                / SUM(CASE WHEN d.year = 2017 THEN f.merchandise_value END) - 100, 1) AS sales_growth_percent
FROM fact_orders  AS f
JOIN dim_location AS l ON l.location_key = f.location_key
JOIN dim_date     AS d ON d.date_key = f.purchase_date
WHERE f.is_delivered = 1 AND d.year IN (2017, 2018) AND d.month_number BETWEEN 2 AND 7
GROUP BY l.region
ORDER BY sales_2018 DESC;

-- name: 6_5_peak_months
-- The three months with the highest late rates compared with all others.
SELECT
    CASE WHEN month_start IN ('2017-11-01', '2018-02-01', '2018-03-01')
         THEN 'Nov 2017, Feb 2018, Mar 2018' ELSE 'All other trend months' END AS months,
    SUM(measurable_orders) AS measurable_orders,
    SUM(late_orders)       AS late_orders,
    ROUND(100.0 * SUM(late_orders) / SUM(measurable_orders), 2)                     AS late_rate_percent,
    ROUND(100.0 * SUM(measurable_orders) / SUM(SUM(measurable_orders)) OVER (), 1)  AS order_share_percent,
    ROUND(100.0 * SUM(late_orders) / SUM(SUM(late_orders)) OVER (), 1)              AS late_order_share_percent
FROM vw_delivery_by_month
WHERE is_trend_period = 1
GROUP BY 1
ORDER BY late_rate_percent DESC;

-- name: 6_6_seller_handover
-- Did the seller hand the parcel to the carrier after the shipping limit?
-- One-seller orders only, so each order has one responsible seller. If an
-- order has several limits, the latest one is used. Orders with no carrier
-- date, a carrier date before purchase or a wrong limit are left out.
WITH shipping AS (
    SELECT order_id, MAX(shipping_limit_date) AS shipping_limit
    FROM order_items
    GROUP BY order_id
    HAVING MAX(flag_shipping_limit_error) = 0 AND COUNT(DISTINCT seller_id) = 1
)
SELECT
    CASE WHEN o.order_delivered_carrier_date > s.shipping_limit
         THEN 'Seller missed the shipping limit' ELSE 'Seller met the shipping limit' END AS handover,
    COUNT(*)        AS measurable_orders,
    SUM(o.is_late)  AS late_orders,
    ROUND(100.0 * SUM(o.is_late) / COUNT(*), 2)                        AS late_rate_percent,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)                 AS order_share_percent,
    ROUND(100.0 * SUM(o.is_late) / SUM(SUM(o.is_late)) OVER (), 1)     AS late_order_share_percent
FROM orders   AS o
JOIN shipping AS s ON s.order_id = o.order_id
WHERE o.is_delivery_measurable = 1
  AND o.order_delivered_carrier_date IS NOT NULL
  AND o.flag_carrier_before_purchase = 0
GROUP BY 1
ORDER BY 1;

-- name: 6_7_first_delivery_and_return
-- Same customers and 180-day rule as 2_3, split by the first order's
-- delivery result. If a customer's first day had several orders, the first
-- day counts as late when any of them was late.
WITH first_day AS (
    SELECT customer_unique_id, MIN(purchase_date) AS first_date
    FROM fact_orders WHERE is_delivered = 1
    GROUP BY customer_unique_id
),
customer AS (
    SELECT
        a.customer_unique_id,
        MAX(CASE WHEN f.purchase_date = a.first_date THEN f.is_late END) AS first_was_late,
        MAX(CASE WHEN f.purchase_date > a.first_date
                  AND f.purchase_date <= date(a.first_date, '+180 days') THEN 1 ELSE 0 END) AS came_back
    FROM first_day   AS a
    JOIN fact_orders AS f ON f.customer_unique_id = a.customer_unique_id AND f.is_delivered = 1
    WHERE a.first_date BETWEEN '2017-01-01' AND date('2018-08-29', '-180 days')
    GROUP BY a.customer_unique_id
)
SELECT
    CASE first_was_late WHEN 1 THEN 'Late' ELSE 'On time' END AS first_delivery,
    COUNT(*)       AS customers,
    SUM(came_back) AS repeat_customers,
    ROUND(100.0 * SUM(came_back) / COUNT(*), 2) AS repeat_rate_percent
FROM customer
WHERE first_was_late IS NOT NULL
GROUP BY first_was_late
ORDER BY first_was_late;

-- name: 6_8_seller_groups
-- How much each seller group matters for sales and for late orders.
-- "High late rate" uses the rule from 5_3: at least 50 measurable orders
-- and at least twice the overall late rate. The groups overlap.
WITH ranked AS (
    SELECT *,
        ROW_NUMBER() OVER (ORDER BY merchandise_sales DESC, seller_id) AS position,
        COUNT(*) OVER () AS sellers
    FROM vw_seller_performance
),
grouped AS (
    SELECT '1 Top 10% by sales' AS seller_group, * FROM ranked WHERE position <= sellers * 0.10
    UNION ALL
    SELECT '2 High late rate', * FROM ranked
    WHERE measurable_orders >= 50
      AND 1.0 * late_orders / measurable_orders >= 2.0 * (SELECT AVG(is_late) FROM orders)
    UNION ALL
    SELECT '3 All sellers', * FROM ranked
)
SELECT
    seller_group,
    COUNT(*) AS sellers,
    ROUND(SUM(merchandise_sales), 2) AS merchandise_sales,
    ROUND(100.0 * SUM(merchandise_sales) / (SELECT SUM(merchandise_sales) FROM ranked), 1) AS sales_share_percent,
    SUM(late_orders) AS late_seller_orders,
    ROUND(100.0 * SUM(late_orders) / (SELECT SUM(late_orders) FROM ranked), 1) AS late_order_share_percent,
    ROUND(100.0 * SUM(late_orders) / SUM(measurable_orders), 2) AS late_rate_percent
FROM grouped
GROUP BY seller_group
ORDER BY seller_group;

-- name: 6_9_effect_of_august_2018
-- Do the main results change when the incomplete month is left out?
-- For the 180-day repeat rate, the second version only uses customers whose
-- 180 days ended by 2018-08-21, before the orders fade out.
WITH first_day AS (
    SELECT customer_unique_id, MIN(purchase_date) AS first_date
    FROM fact_orders WHERE is_delivered = 1
    GROUP BY customer_unique_id
),
customer AS (
    SELECT a.customer_unique_id, a.first_date,
           MAX(CASE WHEN f.purchase_date > a.first_date
                     AND f.purchase_date <= date(a.first_date, '+180 days') THEN 1 ELSE 0 END) AS came_back
    FROM first_day   AS a
    JOIN fact_orders AS f ON f.customer_unique_id = a.customer_unique_id AND f.is_delivered = 1
    WHERE a.first_date BETWEEN '2017-01-01' AND date('2018-08-29', '-180 days')
    GROUP BY a.customer_unique_id, a.first_date
)
SELECT 'Late rate (%)' AS measure,
       ROUND(100.0 * AVG(is_late), 2) AS with_august_2018,
       ROUND(100.0 * AVG(CASE WHEN purchase_date < '2018-08-01' THEN is_late END), 2) AS without_august_2018
FROM fact_orders WHERE is_delivery_measurable = 1
UNION ALL
SELECT 'Average review score, on-time orders',
       ROUND(AVG(review_score), 2),
       ROUND(AVG(CASE WHEN purchase_date < '2018-08-01' THEN review_score END), 2)
FROM fact_orders WHERE is_late = 0
UNION ALL
SELECT 'Average review score, late orders',
       ROUND(AVG(review_score), 2),
       ROUND(AVG(CASE WHEN purchase_date < '2018-08-01' THEN review_score END), 2)
FROM fact_orders WHERE is_late = 1
UNION ALL
SELECT 'Average order value (BRL)',
       ROUND(AVG(merchandise_value), 2),
       ROUND(AVG(CASE WHEN purchase_date < '2018-08-01' THEN merchandise_value END), 2)
FROM fact_orders WHERE is_delivered = 1
UNION ALL
SELECT 'Repeat rate within 180 days (%)',
       ROUND(100.0 * AVG(came_back), 2),
       ROUND(100.0 * AVG(CASE WHEN first_date <= date('2018-08-21', '-180 days') THEN came_back END), 2)
FROM customer;
