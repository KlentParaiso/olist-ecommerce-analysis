-- =====================================================================
-- 05_powerbi_export.sql
-- The tables for Power BI. src/export_powerbi.py runs each query that
-- starts with "-- name:" and saves it as data/powerbi/<name>.csv.
--
-- They are the star schema views from 02_create_views.sql, with helper
-- columns for labels, sorting and groups. Doing this work here keeps the
-- DAX measures short. The rfm_scores view comes from the SETUP part of
-- 04_exploratory_analysis.sql.
-- =====================================================================

-- name: dim_date
-- month_label has a * for months that are not complete.
WITH labelled AS (
    SELECT *,
        CASE WHEN is_trend_period = 0                           THEN 'Outside trend period'
             WHEN month_start IN ('2017-01-01', '2018-08-01')   THEN 'Incomplete'
             ELSE                                                    'Complete' END AS month_status
    FROM dim_date
)
SELECT
    date_key, year, quarter, month_number, month_name,
    substr(month_name, 1, 3) || ' ' || substr(year_month, 3, 2)
        || CASE WHEN month_status = 'Incomplete' THEN '*' ELSE '' END AS month_label,
    year * 100 + month_number AS month_sort,
    month_status,
    CASE WHEN month_status = 'Complete' THEN 1 ELSE 0 END AS is_complete_month,
    is_trend_period
FROM labelled
ORDER BY date_key;

-- name: dim_customer
-- RFM segments use the same rules as query 2_5. They are fixed: they use
-- all delivered orders and do not change with the report filters.
SELECT
    c.customer_unique_id,
    c.delivered_orders,
    c.is_repeat_customer,
    c.is_repeat_on_different_days,
    r.recency_days,
    CASE
        WHEN r.customer_unique_id IS NULL        THEN 'No delivered order'
        WHEN r.frequency >= 2 AND r.r_score >= 4 THEN 'Repeat, recent'
        WHEN r.frequency >= 2                    THEN 'Repeat, not recent'
        WHEN r.r_score >= 4 AND r.m_score >= 4   THEN 'One order, recent, high value'
        WHEN r.r_score >= 4                      THEN 'One order, recent, lower value'
        WHEN r.m_score >= 4                      THEN 'One order, not recent, high value'
        ELSE                                          'One order, not recent, lower value'
    END AS rfm_segment,
    CASE
        WHEN r.customer_unique_id IS NULL        THEN 7
        WHEN r.frequency >= 2 AND r.r_score >= 4 THEN 1
        WHEN r.frequency >= 2                    THEN 2
        WHEN r.r_score >= 4 AND r.m_score >= 4   THEN 3
        WHEN r.r_score >= 4                      THEN 4
        WHEN r.m_score >= 4                      THEN 5
        ELSE                                          6
    END AS rfm_segment_sort
FROM dim_customer    AS c
LEFT JOIN rfm_scores AS r ON r.customer_unique_id = c.customer_unique_id;

-- name: dim_location
SELECT location_key, region, state_code, state_name, city
FROM dim_location;

-- name: dim_product
-- Readable category names: "bed_bath_table" becomes "Bed, bath and table".
SELECT
    product_id,
    CASE category
        WHEN 'health_beauty'             THEN 'Health and beauty'
        WHEN 'watches_gifts'             THEN 'Watches and gifts'
        WHEN 'bed_bath_table'            THEN 'Bed, bath and table'
        WHEN 'sports_leisure'            THEN 'Sports and leisure'
        WHEN 'computers_accessories'     THEN 'Computer accessories'
        WHEN 'furniture_decor'           THEN 'Furniture and decor'
        WHEN 'fashion_bags_accessories'  THEN 'Bags and accessories'
        WHEN 'fashion_male_clothing'     THEN 'Men''s clothing'
        WHEN 'fashion_female_clothing'   THEN 'Women''s clothing'
        WHEN 'fashion_underwear_beach'   THEN 'Underwear and beachwear'
        WHEN 'construction_tools_safety' THEN 'Construction safety tools'
        WHEN 'cds_dvds_musicals'         THEN 'CDs, DVDs and musicals'
        WHEN 'dvds_blu_ray'              THEN 'DVDs and Blu-ray'
        WHEN 'pc_gamer'                  THEN 'PC gaming'
        WHEN 'consoles_games'            THEN 'Consoles and games'
        WHEN 'unknown'                   THEN 'Unknown category'
        ELSE upper(substr(category, 1, 1)) || replace(substr(category, 2), '_', ' ')
    END AS category
FROM dim_product;

-- name: dim_seller
-- Seller groups are fixed: they rank sellers by all delivered sales.
-- "Seller " is added to the short ID so Power BI never reads it as a number.
WITH ranked AS (
    SELECT seller_id,
           ROW_NUMBER() OVER (ORDER BY merchandise_sales DESC, seller_id) AS position,
           COUNT(*) OVER () AS sellers
    FROM vw_seller_performance
)
SELECT
    s.seller_id,
    'Seller ' || substr(s.seller_id, 1, 8) AS seller_label,
    s.seller_city,
    s.seller_state_code,
    CASE WHEN r.position IS NULL               THEN 'No delivered order'
         WHEN r.position <= r.sellers * 0.01   THEN 'Top 1%'
         WHEN r.position <= r.sellers * 0.10   THEN 'Next 9%'
         WHEN r.position <= r.sellers * 0.50   THEN 'Next 40%'
         ELSE                                       'Bottom 50%' END AS seller_group,
    CASE WHEN r.position IS NULL               THEN 5
         WHEN r.position <= r.sellers * 0.01   THEN 1
         WHEN r.position <= r.sellers * 0.10   THEN 2
         WHEN r.position <= r.sellers * 0.50   THEN 3
         ELSE                                       4 END AS seller_group_sort,
    CASE WHEN r.position <= r.sellers * 0.10 THEN 1 ELSE 0 END AS is_top_10_percent
FROM dim_seller  AS s
LEFT JOIN ranked AS r ON r.seller_id = s.seller_id;

-- name: fact_orders
SELECT
    order_id, purchase_date, customer_unique_id, location_key, order_status,
    is_delivered, is_delivery_measurable, is_late, delivery_days, days_after_promise,
    CASE
        WHEN is_delivery_measurable = 0 THEN NULL
        WHEN days_after_promise <= -15  THEN '15+ early'
        WHEN days_after_promise <= -8   THEN '8-14 early'
        WHEN days_after_promise <= -1   THEN '1-7 early'
        WHEN days_after_promise = 0     THEN 'On the day'
        WHEN days_after_promise <= 3    THEN '1-3 late'
        WHEN days_after_promise <= 7    THEN '4-7 late'
        WHEN days_after_promise <= 14   THEN '8-14 late'
        ELSE                                 '15+ late'
    END AS delivery_timing,
    CASE
        WHEN is_delivery_measurable = 0 THEN NULL
        WHEN days_after_promise <= -15  THEN 1
        WHEN days_after_promise <= -8   THEN 2
        WHEN days_after_promise <= -1   THEN 3
        WHEN days_after_promise = 0     THEN 4
        WHEN days_after_promise <= 3    THEN 5
        WHEN days_after_promise <= 7    THEN 6
        WHEN days_after_promise <= 14   THEN 7
        ELSE                                 8
    END AS delivery_timing_sort,
    merchandise_value, freight_value, review_score
FROM fact_orders;

-- name: fact_order_items
SELECT
    order_id, order_item_id, purchase_date, customer_unique_id, location_key,
    product_id, seller_id, is_delivered, price, freight_value
FROM fact_order_items;

-- name: fact_seller_orders
-- missed_shipping_limit follows query 6_6. It is blank when the order has
-- several sellers, is not measurable, or has a missing or wrong date.
WITH shipping AS (
    SELECT order_id, MAX(shipping_limit_date) AS shipping_limit
    FROM order_items
    GROUP BY order_id
    HAVING MAX(flag_shipping_limit_error) = 0 AND COUNT(DISTINCT seller_id) = 1
)
SELECT
    f.order_id, f.seller_id, f.purchase_date, f.customer_unique_id, f.location_key,
    f.is_delivered, f.is_delivery_measurable, f.is_late, f.delivery_days, f.review_score,
    CASE WHEN f.is_delivery_measurable = 1
          AND s.shipping_limit IS NOT NULL
          AND o.order_delivered_carrier_date IS NOT NULL
          AND o.flag_carrier_before_purchase = 0
         THEN o.order_delivered_carrier_date > s.shipping_limit END AS missed_shipping_limit,
    ROUND(f.merchandise_value, 2) AS merchandise_value
FROM fact_seller_orders AS f
JOIN orders             AS o ON o.order_id = f.order_id
LEFT JOIN shipping      AS s ON s.order_id = f.order_id;

-- name: fact_payments
-- Not used by the three dashboard pages. Exported for extra analysis.
SELECT
    order_id, payment_sequential, purchase_date, customer_unique_id, location_key,
    is_delivered, payment_type, payment_installments, payment_value
FROM fact_payments;
