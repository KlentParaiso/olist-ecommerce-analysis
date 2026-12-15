-- =====================================================================
-- 01_create_tables.sql
-- Creates the tables, keys, rules and indexes of the Olist database.
-- Run by src/build_database.py, which then loads the cleaned CSV files.
--
-- Reading guide
--   PRIMARY KEY  identifies each row; it cannot repeat
--   REFERENCES   foreign key: the value must exist in the other table
--   CHECK        a rule that every row must follow
--   Dates are stored as TEXT in the format YYYY-MM-DD HH:MM:SS, because
--   SQLite has no date type. They still sort and compare correctly.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Reference tables
-- ---------------------------------------------------------------------

-- Grain: one row per Brazilian state (26 states and the Federal District).
-- Names and regions are official Brazilian geography, not Olist data.
CREATE TABLE states (
    state_code TEXT PRIMARY KEY NOT NULL,
    state_name TEXT NOT NULL,
    region     TEXT NOT NULL
);

INSERT INTO states (state_code, state_name, region) VALUES
    ('AC', 'Acre', 'North'),
    ('AL', 'Alagoas', 'Northeast'),
    ('AM', 'Amazonas', 'North'),
    ('AP', 'Amapá', 'North'),
    ('BA', 'Bahia', 'Northeast'),
    ('CE', 'Ceará', 'Northeast'),
    ('DF', 'Distrito Federal', 'Central-West'),
    ('ES', 'Espírito Santo', 'Southeast'),
    ('GO', 'Goiás', 'Central-West'),
    ('MA', 'Maranhão', 'Northeast'),
    ('MG', 'Minas Gerais', 'Southeast'),
    ('MS', 'Mato Grosso do Sul', 'Central-West'),
    ('MT', 'Mato Grosso', 'Central-West'),
    ('PA', 'Pará', 'North'),
    ('PB', 'Paraíba', 'Northeast'),
    ('PE', 'Pernambuco', 'Northeast'),
    ('PI', 'Piauí', 'Northeast'),
    ('PR', 'Paraná', 'South'),
    ('RJ', 'Rio de Janeiro', 'Southeast'),
    ('RN', 'Rio Grande do Norte', 'Northeast'),
    ('RO', 'Rondônia', 'North'),
    ('RR', 'Roraima', 'North'),
    ('RS', 'Rio Grande do Sul', 'South'),
    ('SC', 'Santa Catarina', 'South'),
    ('SE', 'Sergipe', 'Northeast'),
    ('SP', 'São Paulo', 'Southeast'),
    ('TO', 'Tocantins', 'North');

-- Grain: one row per calendar day, 2016-01-01 to 2018-12-31.
-- Power BI needs a date table with no missing days.
CREATE TABLE dim_date (
    date_key        TEXT PRIMARY KEY NOT NULL,  -- YYYY-MM-DD
    year            INTEGER NOT NULL,
    quarter         TEXT NOT NULL,              -- Q1 to Q4
    month_number    INTEGER NOT NULL,           -- sorts month_name
    month_name      TEXT NOT NULL,
    year_month      TEXT NOT NULL,              -- YYYY-MM
    month_start     TEXT NOT NULL,              -- first day of the month
    weekday_number  INTEGER NOT NULL,           -- 1 = Monday, sorts weekday_name
    weekday_name    TEXT NOT NULL,
    is_trend_period INTEGER NOT NULL CHECK (is_trend_period IN (0, 1))
);

-- A recursive CTE starts with one day and keeps adding the next day.
WITH RECURSIVE days(d) AS (
    SELECT '2016-01-01'
    UNION ALL
    SELECT date(d, '+1 day') FROM days WHERE d < '2018-12-31'
)
INSERT INTO dim_date
SELECT
    d,
    CAST(strftime('%Y', d) AS INTEGER),
    'Q' || ((CAST(strftime('%m', d) AS INTEGER) + 2) / 3),
    CAST(strftime('%m', d) AS INTEGER),
    CASE strftime('%m', d)
        WHEN '01' THEN 'January'   WHEN '02' THEN 'February' WHEN '03' THEN 'March'
        WHEN '04' THEN 'April'     WHEN '05' THEN 'May'      WHEN '06' THEN 'June'
        WHEN '07' THEN 'July'      WHEN '08' THEN 'August'   WHEN '09' THEN 'September'
        WHEN '10' THEN 'October'   WHEN '11' THEN 'November' ELSE 'December' END,
    strftime('%Y-%m', d),
    strftime('%Y-%m-01', d),
    (CAST(strftime('%w', d) AS INTEGER) + 6) % 7 + 1,
    CASE strftime('%w', d)
        WHEN '0' THEN 'Sunday'    WHEN '1' THEN 'Monday'   WHEN '2' THEN 'Tuesday'
        WHEN '3' THEN 'Wednesday' WHEN '4' THEN 'Thursday' WHEN '5' THEN 'Friday'
        ELSE 'Saturday' END,
    CASE WHEN d BETWEEN '2017-01-01' AND '2018-08-31' THEN 1 ELSE 0 END
FROM days;

-- Grain: one row per product category.
CREATE TABLE category_translation (
    product_category_name         TEXT PRIMARY KEY NOT NULL,
    product_category_name_english TEXT NOT NULL UNIQUE
);

-- Grain: one row per ZIP code prefix.
-- Customer and seller ZIP codes can be looked up here, but there is no
-- foreign key because some of their ZIP codes are not in this table.
CREATE TABLE geolocation (
    zip_code_prefix TEXT PRIMARY KEY NOT NULL,
    latitude        REAL,
    longitude       REAL,
    city            TEXT NOT NULL,
    state           TEXT NOT NULL REFERENCES states (state_code),
    point_count     INTEGER NOT NULL
);

-- ---------------------------------------------------------------------
-- Main tables
-- ---------------------------------------------------------------------

-- Grain: one row per real person.
CREATE TABLE customer_summary (
    customer_unique_id      TEXT PRIMARY KEY NOT NULL,
    latest_zip_code_prefix  TEXT NOT NULL,
    latest_city             TEXT NOT NULL,
    latest_state            TEXT NOT NULL REFERENCES states (state_code),
    first_order_date        TEXT NOT NULL,
    last_order_date         TEXT NOT NULL,
    total_orders            INTEGER NOT NULL CHECK (total_orders >= 1),
    delivered_orders        INTEGER NOT NULL CHECK (delivered_orders <= total_orders),
    delivered_purchase_days INTEGER NOT NULL CHECK (delivered_purchase_days <= delivered_orders),
    is_repeat_customer      INTEGER NOT NULL CHECK (is_repeat_customer IN (0, 1))
);

-- Grain: one row per order's customer record. The same person gets a new
-- customer_id for every order, so use customer_unique_id to count people.
CREATE TABLE customers (
    customer_id              TEXT PRIMARY KEY NOT NULL,
    customer_unique_id       TEXT NOT NULL REFERENCES customer_summary (customer_unique_id),
    customer_zip_code_prefix TEXT NOT NULL,
    customer_city            TEXT NOT NULL,
    customer_state           TEXT NOT NULL REFERENCES states (state_code)
);

-- Grain: one row per product.
CREATE TABLE products (
    product_id                    TEXT PRIMARY KEY NOT NULL,
    product_category_name         TEXT NOT NULL REFERENCES category_translation (product_category_name),
    product_category_name_english TEXT NOT NULL,
    product_name_length           INTEGER,
    product_description_length    INTEGER,
    product_photos_qty            INTEGER,
    product_weight_g              INTEGER CHECK (product_weight_g > 0),
    product_length_cm             INTEGER,
    product_height_cm             INTEGER,
    product_width_cm              INTEGER
);

-- Grain: one row per seller.
CREATE TABLE sellers (
    seller_id              TEXT PRIMARY KEY NOT NULL,
    seller_zip_code_prefix TEXT NOT NULL,
    seller_city            TEXT NOT NULL,
    seller_state           TEXT NOT NULL REFERENCES states (state_code),
    seller_city_original   TEXT NOT NULL,
    seller_state_original  TEXT NOT NULL
);

-- Grain: one row per order.
CREATE TABLE orders (
    order_id                      TEXT PRIMARY KEY NOT NULL,
    customer_id                   TEXT NOT NULL UNIQUE REFERENCES customers (customer_id),
    order_status                  TEXT NOT NULL CHECK (order_status IN
        ('created', 'approved', 'invoiced', 'processing', 'shipped', 'delivered', 'canceled', 'unavailable')),
    order_purchase_timestamp      TEXT NOT NULL,
    order_approved_at             TEXT,
    order_delivered_carrier_date  TEXT,
    order_delivered_customer_date TEXT,
    order_estimated_delivery_date TEXT NOT NULL,
    purchase_month                TEXT NOT NULL,
    is_trend_period               INTEGER NOT NULL CHECK (is_trend_period IN (0, 1)),
    is_delivered                  INTEGER NOT NULL CHECK (is_delivered IN (0, 1)),
    is_delivery_measurable        INTEGER NOT NULL CHECK (is_delivery_measurable IN (0, 1)),
    delivery_days                 REAL,
    days_after_promise            INTEGER,
    is_late                       INTEGER CHECK (is_late IN (0, 1)),
    flag_carrier_before_purchase  INTEGER NOT NULL CHECK (flag_carrier_before_purchase IN (0, 1)),
    flag_carrier_before_approval  INTEGER NOT NULL CHECK (flag_carrier_before_approval IN (0, 1)),
    flag_received_before_carrier  INTEGER NOT NULL CHECK (flag_received_before_carrier IN (0, 1))
);

-- Grain: one row per item in an order.
CREATE TABLE order_items (
    order_id                  TEXT NOT NULL REFERENCES orders (order_id),
    order_item_id             INTEGER NOT NULL,
    product_id                TEXT NOT NULL REFERENCES products (product_id),
    seller_id                 TEXT NOT NULL REFERENCES sellers (seller_id),
    shipping_limit_date       TEXT NOT NULL,
    price                     REAL NOT NULL CHECK (price > 0),
    freight_value             REAL NOT NULL CHECK (freight_value >= 0),
    flag_shipping_limit_error INTEGER NOT NULL CHECK (flag_shipping_limit_error IN (0, 1)),
    PRIMARY KEY (order_id, order_item_id)
);

-- Grain: one row per payment line of an order.
CREATE TABLE order_payments (
    order_id             TEXT NOT NULL REFERENCES orders (order_id),
    payment_sequential   INTEGER NOT NULL,
    payment_type         TEXT NOT NULL,
    payment_installments INTEGER NOT NULL,
    payment_value        REAL NOT NULL CHECK (payment_value >= 0),
    PRIMARY KEY (order_id, payment_sequential)
);

-- Grain: one row per reviewed order (the latest review only).
CREATE TABLE order_reviews (
    review_id               TEXT NOT NULL,
    order_id                TEXT PRIMARY KEY NOT NULL REFERENCES orders (order_id),
    review_score            INTEGER NOT NULL CHECK (review_score BETWEEN 1 AND 5),
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TEXT NOT NULL,
    review_answer_timestamp TEXT NOT NULL
);

-- Grain: one row per order. Items and payments are already added up per
-- order, so this table can be joined to orders without double counting.
CREATE TABLE order_summary (
    order_id           TEXT PRIMARY KEY NOT NULL REFERENCES orders (order_id),
    customer_id        TEXT NOT NULL,
    customer_unique_id TEXT NOT NULL,
    item_count         INTEGER NOT NULL,
    seller_count       INTEGER NOT NULL,
    merchandise_value  REAL,
    freight_value      REAL,
    payment_line_count INTEGER NOT NULL,
    payment_value      REAL,
    review_score       INTEGER,
    payment_difference REAL
);

-- ---------------------------------------------------------------------
-- Indexes: like a book index, they help SQLite find rows faster.
-- Primary keys and UNIQUE columns already have one, so only other
-- columns used for joins and filters are listed here.
-- ---------------------------------------------------------------------
CREATE INDEX idx_customers_person  ON customers (customer_unique_id);
CREATE INDEX idx_customers_state   ON customers (customer_state);
CREATE INDEX idx_sellers_state     ON sellers (seller_state);
CREATE INDEX idx_products_category ON products (product_category_name);
CREATE INDEX idx_orders_purchase   ON orders (order_purchase_timestamp);
CREATE INDEX idx_orders_status     ON orders (order_status);
CREATE INDEX idx_items_product     ON order_items (product_id);
CREATE INDEX idx_items_seller      ON order_items (seller_id);
