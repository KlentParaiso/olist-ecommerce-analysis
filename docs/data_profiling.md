# Data Profiling Report: Olist E-Commerce Dataset

This report describes the nine raw CSV files before any cleaning. No raw file was changed. Every number comes from [`src/profile_data.py`](../src/profile_data.py), which only reads the files.

## 1. Summary

- **The tables connect well.** Every order, item, payment and review links to a valid parent record. Only product category names and ZIP codes have a few values with no match.
- **Order data runs from 4 Sep 2016 to 17 Oct 2018, but the edges are incomplete.** January 2017 to August 2018 is the usable period for monthly trends.
- **Most missing values have a reason.** For example, an order that was never delivered has no delivery date.
- **The main risk is double counting.** One order can have several items, payments and reviews. Joining these tables directly inflates the totals.
- **The definition of "late" matters.** The late rate is 6.77% or 8.11%, depending on whether we compare days or exact times (see section 5).

### Key terms

| Term | Meaning |
|---|---|
| Primary key (PK) | Column, or group of columns, that identifies each row uniquely |
| Foreign key (FK) | Column that points to a row in another table |
| Grain | What one row represents |

## 2. Overview

| Table | One row is | Rows | Columns | Primary key | Fully duplicated rows |
|---|---|---:|---:|---|---:|
| orders | One order | 99,441 | 8 | `order_id` | 0 |
| order_items | One item in an order | 112,650 | 7 | `order_id` + `order_item_id` | 0 |
| customers | One customer record per order | 99,441 | 5 | `customer_id` | 0 |
| products | One product | 32,951 | 9 | `product_id` | 0 |
| sellers | One seller | 3,095 | 4 | `seller_id` | 0 |
| order_payments | One payment line for an order | 103,886 | 5 | `order_id` + `payment_sequential` | 0 |
| order_reviews | One review linked to one order | 99,224 | 7 | `review_id` + `order_id` | 0 |
| geolocation | One map point for a ZIP prefix | 1,000,163 | 5 | None | 261,831 |
| category_translation | One category name | 71 | 2 | `product_category_name` | 0 |

The primary keys were tested on the data: they have no repeats and no missing values.

## 3. Relationships

```mermaid
erDiagram
    customers ||--|| orders : "customer_id"
    orders ||--o{ order_items : "order_id"
    orders ||--o{ order_payments : "order_id"
    orders ||--o{ order_reviews : "order_id"
    products ||--o{ order_items : "product_id"
    sellers ||--o{ order_items : "seller_id"
    category_translation |o--o{ products : "product_category_name"
```

| Foreign key | Points to | Rows with no match |
|---|---|---:|
| `orders.customer_id` | customers | 0 |
| `order_items.order_id` | orders | 0 |
| `order_items.product_id` | products | 0 |
| `order_items.seller_id` | sellers | 0 |
| `order_payments.order_id` | orders | 0 |
| `order_reviews.order_id` | orders | 0 |
| `products.product_category_name` | category_translation | 13 (plus 610 blank) |
| `customers.customer_zip_code_prefix` | geolocation | 278 |
| `sellers.seller_zip_code_prefix` | geolocation | 7 |

The geolocation links are lookups, not true foreign keys, because a ZIP prefix appears many times in that table. It is left out of the diagram for this reason.

Some orders have no related rows:

| Orders without | Count | Main reason |
|---|---:|---|
| Items | 775 | 767 are `unavailable` or `canceled` |
| Reviews | 768 | 646 are `delivered`, with no review in the data |
| Payments | 1 | A single `delivered` order |

## 4. Table details

"Text" columns hold letters or codes. "Date-time" columns are stored as text in the CSV, but all of them convert to dates without errors.

### 4.1 orders

**Purpose:** the central table. It tracks each order from purchase to delivery.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `order_id` | Text | 0 | PK |
| `customer_id` | Text | 0 | FK |
| `order_status` | Text | 0 | |
| `order_purchase_timestamp` | Date-time | 0 | |
| `order_approved_at` | Date-time | 160 (0.16%) | |
| `order_delivered_carrier_date` | Date-time | 1,783 (1.79%) | |
| `order_delivered_customer_date` | Date-time | 2,965 (2.98%) | |
| `order_estimated_delivery_date` | Date-time | 0 | |

**Status counts:** delivered 96,478 (97.0%), shipped 1,107, canceled 625, unavailable 609, invoiced 314, processing 301, created 5, approved 2.

**Possible issues**
- 8 `delivered` orders have no customer delivery date. They cannot be used in delivery-time calculations.
- 6 `canceled` orders do have a customer delivery date.
- Some dates are in an impossible or unlikely order: 166 orders reached the carrier before purchase, 1,359 reached the carrier before approval, and 23 reached the customer before the carrier.
- 306 delivered orders took more than 60 days. The longest took about 210 days; the median is 10.2 days.

### 4.2 order_items

**Purpose:** shows what was sold, by which seller, and at what price. Used for merchandise sales.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `order_id` | Text | 0 | PK (part), FK |
| `order_item_id` | Whole number | 0 | PK (part) |
| `product_id` | Text | 0 | FK |
| `seller_id` | Text | 0 | FK |
| `shipping_limit_date` | Date-time | 0 | |
| `price` | Decimal (BRL) | 0 | |
| `freight_value` | Decimal (BRL) | 0 | |

**Possible issues**
- There is no quantity column. `order_item_id` is a position number (1, 2, 3...), so it should not be summed.
- 9,803 orders have more than one item, and 1,278 have more than one seller. A late delivery or bad review cannot always be blamed on one seller.
- Prices run from R$0.85 to R$6,735.00, with a median of R$74.99. A few expensive items pull the average up to R$120.65.
- 383 items have zero freight, which may be free shipping. 4,124 items have freight higher than their price.
- 4 items have a shipping limit after 2018, the latest in April 2020. These look like errors.

### 4.3 customers

**Purpose:** links each order to a person and a location.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `customer_id` | Text | 0 | PK |
| `customer_unique_id` | Text | 0 | Identifies the person |
| `customer_zip_code_prefix` | Text (5 digits) | 0 | Lookup |
| `customer_city` | Text | 0 | |
| `customer_state` | Text | 0 | |

**Possible issues**
- `customer_id` is new for every order, so it would show zero repeat customers. Use `customer_unique_id`: the 99,441 records belong to 96,096 people, and 2,997 of them appear more than once.
- 39 people have orders in more than one state. A rule is needed for which state to use.

### 4.4 products

**Purpose:** describes each product's category, listing and size.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `product_id` | Text | 0 | PK |
| `product_category_name` | Text (Portuguese) | 610 (1.85%) | FK |
| `product_name_lenght` | Whole number | 610 (1.85%) | |
| `product_description_lenght` | Whole number | 610 (1.85%) | |
| `product_photos_qty` | Whole number | 610 (1.85%) | |
| `product_weight_g` | Whole number | 2 (0.01%) | |
| `product_length_cm` | Whole number | 2 (0.01%) | |
| `product_height_cm` | Whole number | 2 (0.01%) | |
| `product_width_cm` | Whole number | 2 (0.01%) | |

Pandas reads the number columns as decimals because they contain blanks.

**Possible issues**
- The 610 products without a category account for 1,603 sold items. Label them "Unknown" instead of removing them, or sales will be understated.
- Two categories have no English translation: `portateis_cozinha_e_preparadores_de_alimentos` (10 products) and `pc_gamer` (3 products). Together they cover 24 sold items.
- 4 products have a weight of zero.
- `lenght` is a spelling mistake in the original column names.

### 4.5 sellers

**Purpose:** identifies each seller and their location.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `seller_id` | Text | 0 | PK |
| `seller_zip_code_prefix` | Text (5 digits) | 0 | Lookup |
| `seller_city` | Text | 0 | |
| `seller_state` | Text | 0 | |

**Possible issues**
- About 20 city names are messy, such as `sp / sp`, `04482255` and even an email address. `seller_state` is cleaner.
- 35 sellers have a state that does not match their ZIP code. In most cases the state says `SP` but the city and ZIP code are elsewhere. This affects seller comparisons by state.

### 4.6 order_payments

**Purpose:** shows how customers paid.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `order_id` | Text | 0 | PK (part), FK |
| `payment_sequential` | Whole number | 0 | PK (part) |
| `payment_type` | Text | 0 | |
| `payment_installments` | Whole number | 0 | |
| `payment_value` | Decimal (BRL) | 0 | |

**Payment lines by type:** credit card 76,795, boleto (Brazilian bank slip) 19,784, voucher 5,775, debit card 1,529, not defined 3.

**Possible issues**
- 2,961 orders have more than one payment line. One order has 29.
- Payments nearly always equal item price plus freight. Of 98,665 orders compared, 303 differ by more than R$0.01, and 249 by more than R$1.00.
- 9 payments are zero (6 vouchers, 3 "not defined"), and 2 have zero installments.
- In 80 orders, the payment numbering does not start at 1, so a payment line may be missing.

### 4.7 order_reviews

**Purpose:** holds customer satisfaction scores (1 to 5) and comments.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `review_id` | Text | 0 | PK (part) |
| `order_id` | Text | 0 | PK (part), FK |
| `review_score` | Whole number | 0 | |
| `review_comment_title` | Text (Portuguese) | 87,656 (88.34%) | |
| `review_comment_message` | Text (Portuguese) | 58,247 (58.70%) | |
| `review_creation_date` | Date-time | 0 | |
| `review_answer_timestamp` | Date-time | 0 | |

**Score counts:** 5 stars 57,328 · 4 stars 19,142 · 3 stars 8,179 · 2 stars 3,151 · 1 star 11,424. The average is 4.09.

**Possible issues**
- `review_id` alone is not unique: 789 review IDs are linked to more than one order.
- 547 orders have more than one review, and in 202 of them the scores differ. One rule is needed to choose a score.
- 5,127 reviews were created before the delivery day. Those customers may have been rating the wait, not the product.
- Missing comments are normal because comments are optional. Scores are complete.

### 4.8 geolocation

**Purpose:** gives map coordinates for ZIP code prefixes.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `geolocation_zip_code_prefix` | Text (5 digits) | 0 | Lookup, not unique |
| `geolocation_lat` | Decimal | 0 | |
| `geolocation_lng` | Decimal | 0 | |
| `geolocation_city` | Text | 0 | |
| `geolocation_state` | Text | 0 | |

**Possible issues**
- 261,831 rows (26.2%) are exact copies of another row.
- There are only 19,015 different ZIP prefixes, and one appears 1,146 times. Reduce the table to one row per prefix before any join.
- City spelling varies, for example `sao paulo` and `são paulo`. 8,556 prefixes have more than one city name.
- 31 rows have points outside a rough box drawn around Brazil (the box includes the island of Fernando de Noronha), and 8 prefixes appear in more than one state.

### 4.9 category_translation

**Purpose:** translates category names from Portuguese to English.

| Column | Type | Missing | Key |
|---|---|---:|---|
| `product_category_name` | Text | 0 | PK |
| `product_category_name_english` | Text | 0 | |

**Possible issues**
- Two product categories are missing from this table (see 4.4).
- The file starts with a hidden character called a BOM. Read it with `utf-8-sig` encoding, or the first column name may be wrong.

## 5. Issues that could change the results

| Priority | Issue | Evidence | Suggested handling |
|---|---|---|---|
| High | Double counting after joins | Joining items directly to payments raises total item price from R$13,591,643.70 to R$14,209,115.34 (+4.5%) | Summarise each table to one row per order before joining |
| High | "Late" has two possible meanings | The estimated date has no time (always 00:00). Comparing exact times marks 7,826 orders late (8.11%). Comparing days marks 6,534 (6.77%). The 1,292 extra orders arrived on the promised day. | Compare calendar days |
| High | Incomplete months | Sep 2016 has 4 orders, Nov 2016 none, Dec 2016 one, Sep 2018 16 and Oct 2018 4 | Use Jan 2017 to Aug 2018 for monthly trends. January 2017 starts on the 5th. |
| High | Wrong customer ID for repeat purchases | `customer_id` changes with every order | Use `customer_unique_id` |
| Medium | Several reviews per order | 547 orders, 202 with different scores | Keep the review with the latest answer time. There are no ties. |
| Medium | Missing or untranslated categories | 1,603 and 24 sold items | Label as "Unknown"; add the two translations by hand |
| Medium | Orders with several sellers | 1,278 orders | State how these orders are counted in seller rankings |
| Medium | Dates in the wrong order | 166, 1,359 and 23 orders | Flag them, and exclude them only from the durations they affect |
| Low | ZIP codes lose leading zeros if read as numbers | `01151` becomes `1151` | Always read ZIP codes as text |
| Low | Messy cities and map points | See 4.5 and 4.8 | Use state for regional analysis, after fixing the 35 seller states |

The late-rate figures use the 96,470 `delivered` orders that have a delivery date. The 8 without one are excluded.

## 6. Limits of the data

- The data covers about two years. A customer who bought once may have returned later, so repeat purchases will be undercounted.
- There is no cost data, so profit cannot be calculated.
- The data is historical (2016 to 2018) and does not describe today's market.

## 7. How to reproduce

```
pip install -r requirements.txt
python src/profile_data.py
```

Run this from the project root. It was tested with Python 3.12 and pandas 3.1.1. The script looks for the CSV files in `data/raw/` first, then in the project root.

**Source:** [Brazilian E-Commerce Public Dataset by Olist, Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
