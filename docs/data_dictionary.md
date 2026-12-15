# Data Dictionary: Cleaned Olist Data

This document describes the 11 files in `data/processed/`. The reasons behind each change are in the [data cleaning report](data_cleaning.md).

**How to read the files**
- A blank cell means the value is missing or does not apply.
- Yes/no columns use 1 for yes and 0 for no.
- Money is in Brazilian reais (BRL). Dates use the format `YYYY-MM-DD HH:MM:SS`.
- Load ZIP prefixes as text. Otherwise `01151` becomes `1151`.
- **New** marks a column created during cleaning.
- PK means primary key (identifies each row). FK means foreign key (points to another table).

## Which table to use

| Question | Table |
|---|---|
| Sales, order value, payments or review score per order | `orders` joined to `order_summary` |
| Sales by product, category or seller | `order_items` joined to `products` or `sellers` |
| Sales by customer region | `orders` joined to `order_summary` and `customers` |
| Delivery performance | `orders` |
| Repeat customers | `customer_summary` |
| Payment methods | `order_payments` |
| Map coordinates | `geolocation` |

## Relationships

```mermaid
erDiagram
    customer_summary ||--|{ customers : "customer_unique_id"
    customers ||--|| orders : "customer_id"
    orders ||--|| order_summary : "order_id"
    orders ||--o{ order_items : "order_id"
    orders ||--o{ order_payments : "order_id"
    orders ||--o| order_reviews : "order_id"
    products ||--o{ order_items : "product_id"
    sellers ||--o{ order_items : "seller_id"
    category_translation ||--o{ products : "product_category_name"
```

ZIP prefixes in `customers` and `sellers` can be looked up in `geolocation`, but a few have no match.

## orders

One row per order. 99,441 rows.

| Column | Type | Description |
|---|---|---|
| `order_id` | Text | PK |
| `customer_id` | Text | FK to `customers` |
| `order_status` | Text | delivered, shipped, canceled, unavailable, invoiced, processing, created or approved |
| `order_purchase_timestamp` | Date-time | When the customer placed the order |
| `order_approved_at` | Date-time | When the payment was approved |
| `order_delivered_carrier_date` | Date-time | When the carrier received the order |
| `order_delivered_customer_date` | Date-time | When the customer received the order |
| `order_estimated_delivery_date` | Date-time | Promised delivery date. The time is always 00:00. |
| `purchase_month` | Date | **New.** First day of the purchase month |
| `is_trend_period` | 1/0 | **New.** 1 if purchased from January 2017 to August 2018. Use for monthly trends. |
| `is_delivered` | 1/0 | **New.** 1 if the status is `delivered`. Use for sales. |
| `is_delivery_measurable` | 1/0 | **New.** 1 if delivered and the delivery date is known. Use for delivery measures. |
| `delivery_days` | Decimal | **New.** Days from purchase to delivery. Blank if not measurable. |
| `days_after_promise` | Whole number | **New.** Calendar days between promise and delivery. Negative is early, 0 is the promised day, positive is late. Blank if not measurable. |
| `is_late` | 1/0 | **New.** 1 if delivered after the promised calendar date. Blank if not measurable. |
| `flag_carrier_before_purchase` | 1/0 | **New.** 1 if the carrier date is before the purchase |
| `flag_carrier_before_approval` | 1/0 | **New.** 1 if the carrier date is before the approval |
| `flag_received_before_carrier` | 1/0 | **New.** 1 if the customer date is before the carrier date |

A date flag is also 0 when one of its two dates is missing.

## order_summary

One row per order. 99,441 rows. New table.

| Column | Type | Description |
|---|---|---|
| `order_id` | Text | PK, and FK to `orders` |
| `customer_id` | Text | FK to `customers` |
| `customer_unique_id` | Text | The person who placed the order |
| `item_count` | Whole number | Number of items. 0 if none are recorded. |
| `seller_count` | Whole number | Number of different sellers |
| `merchandise_value` | Decimal (BRL) | Total item price, without freight. Blank if no items are recorded. |
| `freight_value` | Decimal (BRL) | Total freight. Blank if no items are recorded. |
| `payment_line_count` | Whole number | Number of payment lines |
| `payment_value` | Decimal (BRL) | Total paid. Blank for the one order without payments. |
| `review_score` | Whole number | Latest review score, 1 to 5. Blank if there is no review. |
| `payment_difference` | Decimal (BRL) | `payment_value` minus item price and freight. Blank if either side is missing. |

## customer_summary

One row per person. 96,096 rows. New table. It uses all orders, not only the trend period.

| Column | Type | Description |
|---|---|---|
| `customer_unique_id` | Text | PK |
| `latest_zip_code_prefix` | Text | ZIP prefix on the latest order |
| `latest_city` | Text | City on the latest order |
| `latest_state` | Text | State on the latest order |
| `first_order_date` | Date-time | First purchase, any status |
| `last_order_date` | Date-time | Latest purchase, any status |
| `total_orders` | Whole number | Number of orders, any status |
| `delivered_orders` | Whole number | Number of delivered orders |
| `delivered_purchase_days` | Whole number | Number of different purchase days among delivered orders |
| `is_repeat_customer` | 1/0 | 1 if the person has two or more delivered orders |

**Repeat rate** = people with `is_repeat_customer` = 1, divided by people with `delivered_orders` above 0.

If a person's latest orders have the same time, the one with the last `order_id` in alphabetical order gives the location.

## order_items

One row per item in an order. 112,650 rows.

| Column | Type | Description |
|---|---|---|
| `order_id` | Text | PK (part), FK to `orders` |
| `order_item_id` | Whole number | PK (part). Position in the order (1, 2, 3...). Not a quantity. |
| `product_id` | Text | FK to `products` |
| `seller_id` | Text | FK to `sellers` |
| `shipping_limit_date` | Date-time | Deadline for the seller to hand the item to the carrier |
| `price` | Decimal (BRL) | Item price, without freight |
| `freight_value` | Decimal (BRL) | Freight charged for the item |
| `flag_shipping_limit_error` | 1/0 | **New.** 1 if the deadline is after 2018 |

## order_payments

One row per payment line. 103,886 rows.

| Column | Type | Description |
|---|---|---|
| `order_id` | Text | PK (part), FK to `orders` |
| `payment_sequential` | Whole number | PK (part). Payment number within the order |
| `payment_type` | Text | credit_card, boleto (bank slip), voucher, debit_card or not_defined |
| `payment_installments` | Whole number | Number of installments |
| `payment_value` | Decimal (BRL) | Amount paid |

## order_reviews

One row per reviewed order, keeping the latest review. 98,673 rows.

| Column | Type | Description |
|---|---|---|
| `review_id` | Text | Review identifier. Not unique, because one review can cover several orders. |
| `order_id` | Text | PK, and FK to `orders` |
| `review_score` | Whole number | 1 (worst) to 5 (best) |
| `review_comment_title` | Text | Comment title in Portuguese. Often blank. |
| `review_comment_message` | Text | Comment in Portuguese. Often blank. |
| `review_creation_date` | Date-time | When the survey was sent |
| `review_answer_timestamp` | Date-time | When the customer answered |

## customers

One row per order, not per person. 99,441 rows.

| Column | Type | Description |
|---|---|---|
| `customer_id` | Text | PK. New for every order. |
| `customer_unique_id` | Text | FK to `customer_summary`. Identifies the person. |
| `customer_zip_code_prefix` | Text | First 5 digits of the ZIP code |
| `customer_city` | Text | City for this order |
| `customer_state` | Text | Two-letter state code for this order |

## products

One row per product. 32,951 rows.

| Column | Type | Description |
|---|---|---|
| `product_id` | Text | PK |
| `product_category_name` | Text | FK to `category_translation`. `unknown` if missing in the source. |
| `product_category_name_english` | Text | **New.** English category name |
| `product_name_length` | Whole number | Characters in the product name. Renamed. |
| `product_description_length` | Whole number | Characters in the description. Renamed. |
| `product_photos_qty` | Whole number | Number of photos |
| `product_weight_g` | Whole number | Weight in grams. Blank if missing or 0 in the source. |
| `product_length_cm` | Whole number | Length in centimetres |
| `product_height_cm` | Whole number | Height in centimetres |
| `product_width_cm` | Whole number | Width in centimetres |

## sellers

One row per seller. 3,095 rows.

| Column | Type | Description |
|---|---|---|
| `seller_id` | Text | PK |
| `seller_zip_code_prefix` | Text | First 5 digits of the ZIP code |
| `seller_city` | Text | Corrected city |
| `seller_state` | Text | Corrected two-letter state code |
| `seller_city_original` | Text | **New.** City as written in the raw file |
| `seller_state_original` | Text | **New.** State as written in the raw file |

## geolocation

One row per ZIP prefix. 19,015 rows.

| Column | Type | Description |
|---|---|---|
| `zip_code_prefix` | Text | PK |
| `latitude` | Decimal | Middle latitude of the valid points. Blank for 4 prefixes. |
| `longitude` | Decimal | Middle longitude of the valid points. Blank for 4 prefixes. |
| `city` | Text | Most common city name, without accents |
| `state` | Text | Most common state code |
| `point_count` | Whole number | **New.** Number of different valid source rows used |

The other columns were renamed by removing `geolocation_`; latitude and longitude were `geolocation_lat` and `geolocation_lng`.

## category_translation

One row per category. 74 rows.

| Column | Type | Description |
|---|---|---|
| `product_category_name` | Text | PK. Portuguese name, or `unknown` |
| `product_category_name_english` | Text | English name, with 5 spelling corrections |
