# Data Model: Olist SQLite Database

This document explains how the database is organized, how to use it without double counting, and how it connects to Power BI. Columns that come from the cleaned CSV files are described in the [data dictionary](data_dictionary.md).

## 1. Summary

- `database/olist.db` holds 13 tables: the 11 cleaned datasets, a list of states and a calendar.
- It has 19 views: 8 for a Power BI star schema and 11 that answer business questions.
- **All 68 SQL checks passed.** The SQL totals match the Python totals from the data cleaning step to the cent.
- Payments are R$165,318.88 higher than item prices plus freight. **About 98% of that gap comes from 775 orders that have no recorded items**, mostly unavailable or canceled orders (section 6).
- The repeat customer rate is 3.00% or 2.16%, depending on the definition (section 5).

## 2. How to build it

Run these from the project root, after placing the Kaggle files in `data/raw/`:

```
python src/clean_data.py
python src/build_database.py
```

| File | What it does |
|---|---|
| `sql/01_create_tables.sql` | Creates tables, keys, rules and indexes |
| `sql/02_create_views.sql` | Creates the star schema and business views |
| `sql/03_validation.sql` | Compares SQL results with the Python results |
| `src/build_database.py` | Runs the three SQL files and loads the CSV files |

The build script uses only the Python standard library and takes about a minute. The old database is replaced only if every check passes.

The database is about 151 MB, which is above GitHub's 100 MB limit for a single file. Leave it out of the repository; anyone can rebuild it with the commands above.

## 3. Tables

### Grain

Grain means what one row represents. It is the most important thing to know before joining tables.

| Table | One row is | Rows | Primary key |
|---|---|---:|---|
| `orders` | One order | 99,441 | `order_id` |
| `order_summary` | One order, with items and payments already added up | 99,441 | `order_id` |
| `order_items` | One item in an order | 112,650 | `order_id` + `order_item_id` |
| `order_payments` | One payment line of an order | 103,886 | `order_id` + `payment_sequential` |
| `order_reviews` | One reviewed order (latest review) | 98,673 | `order_id` |
| `customers` | One customer record per order | 99,441 | `customer_id` |
| `customer_summary` | One real person | 96,096 | `customer_unique_id` |
| `products` | One product | 32,951 | `product_id` |
| `sellers` | One seller | 3,095 | `seller_id` |
| `category_translation` | One product category | 74 | `product_category_name` |
| `geolocation` | One ZIP code prefix | 19,015 | `zip_code_prefix` |
| `states` | One Brazilian state | 27 | `state_code` |
| `dim_date` | One calendar day, 2016 to 2018 | 1,096 | `date_key` |

`states` holds official state names and regions. They are public geography, not Olist data, and were added to make charts easier to read.

### Entity relationship diagram (ERD)

The diagram shows the keys and main values only. `||` means exactly one, `o|` means zero or one, `|{` means one or more, and `o{` means zero or more. GitHub displays the code below as a diagram.

```mermaid
erDiagram
    customer_summary ||--|{ customers : "is the person in"
    customers ||--|| orders : "places"
    orders ||--|| order_summary : "has totals in"
    orders ||--o{ order_items : "contains"
    orders ||--o{ order_payments : "is paid by"
    orders ||--o| order_reviews : "is rated in"
    products ||--o{ order_items : "is sold in"
    sellers ||--o{ order_items : "sells"
    category_translation ||--o{ products : "groups"
    states ||--o{ customers : "locates"
    states ||--o{ customer_summary : "locates"
    states ||--o{ sellers : "locates"
    states ||--o{ geolocation : "locates"

    customer_summary {
        text customer_unique_id PK
        text latest_state FK
        int delivered_orders
        int is_repeat_customer
    }
    customers {
        text customer_id PK
        text customer_unique_id FK
        text customer_state FK
        text customer_zip_code_prefix
    }
    orders {
        text order_id PK
        text customer_id FK
        text order_status
        text order_purchase_timestamp
        int is_late
    }
    order_summary {
        text order_id PK, FK
        real merchandise_value
        real freight_value
        real payment_value
        int review_score
    }
    order_items {
        text order_id PK, FK
        int order_item_id PK
        text product_id FK
        text seller_id FK
        real price
        real freight_value
    }
    order_payments {
        text order_id PK, FK
        int payment_sequential PK
        text payment_type
        real payment_value
    }
    order_reviews {
        text order_id PK, FK
        text review_id
        int review_score
    }
    products {
        text product_id PK
        text product_category_name FK
    }
    sellers {
        text seller_id PK
        text seller_state FK
        text seller_zip_code_prefix
    }
    category_translation {
        text product_category_name PK
        text product_category_name_english
    }
    geolocation {
        text zip_code_prefix PK
        text state FK
        real latitude
        real longitude
    }
    states {
        text state_code PK
        text state_name
        text region
    }
```

`dim_date` has no foreign key in the tables. It is used by the star schema in section 4.

### Rules and indexes

- **Foreign keys** are checked during loading, so an item cannot belong to an order that does not exist. SQLite needs `PRAGMA foreign_keys = ON` on each connection to keep enforcing them.
- **ZIP codes have no foreign key.** Some customer and seller ZIP codes are missing from `geolocation`. Use a `LEFT JOIN` to keep those rows.
- **CHECK rules** block impossible values, such as a review score of 6 or a price of zero.
- **Indexes** make joins and filters faster. Primary keys have one automatically. Eight more cover customer person and state, seller state, product category, order date and status, and the product and seller of each item.

### Geolocation: how the records were combined

The raw file had 1,000,163 rows, with up to 1,146 rows for one ZIP prefix. Joining orders to it would have repeated orders many times. The cleaning script reduced it to one row per prefix:

| Step | Rows left |
|---|---:|
| Raw file | 1,000,163 |
| Remove exact duplicate rows | 738,332 |
| Group by ZIP prefix | 19,015 |

For each prefix:
- **Coordinates** are the middle (median) latitude and longitude. The median is less affected by wrong points than the average.
- **Points outside Brazil** are ignored. There were 31 of these rows in the raw file.
- **City and state** are the most common values, with accents removed from the city. Ties go to the first name in alphabetical order.
- **`point_count`** shows how many different valid source rows were used.

Four prefixes (18243, 78131, 83252 and 95130) had only points outside Brazil, so their coordinates are blank. The result is an approximate centre for each area, not an exact address.

## 4. Star schema for Power BI

A star schema has **fact** tables (events with numbers to add up) surrounded by **dimension** tables (descriptions used to filter and group). Power BI works best with this layout.

```mermaid
flowchart LR
    dim_date["dim_date<br/>one row per day"]
    dim_customer["dim_customer<br/>one row per person"]
    dim_location["dim_location<br/>one row per ZIP prefix and city"]
    fact_orders(["fact_orders<br/>one row per order"])
    fact_payments(["fact_payments<br/>one row per payment line"])
    fact_order_items(["fact_order_items<br/>one row per item"])
    fact_seller_orders(["fact_seller_orders<br/>one row per seller in an order"])
    dim_product["dim_product<br/>one row per product"]
    dim_seller["dim_seller<br/>one row per seller"]

    dim_date --> fact_orders & fact_payments & fact_order_items & fact_seller_orders
    dim_customer --> fact_orders & fact_payments & fact_order_items & fact_seller_orders
    dim_location --> fact_orders & fact_payments & fact_order_items & fact_seller_orders
    fact_order_items --- dim_product
    fact_order_items --- dim_seller
    fact_seller_orders --- dim_seller

    classDef fact fill:#1f4e79,stroke:#1f4e79,color:#ffffff
    classDef dim fill:#eaf1f8,stroke:#1f4e79,color:#1a1a1a
    class fact_orders,fact_payments,fact_order_items,fact_seller_orders fact
    class dim_date,dim_customer,dim_location,dim_product,dim_seller dim
```

### Fact tables

| Fact | One row is | Rows | Use it for |
|---|---|---:|---|
| `fact_orders` | One order | 99,441 | Sales, orders, AOV, late rate, delivery days, review scores |
| `fact_order_items` | One item | 112,650 | Sales by product or category |
| `fact_seller_orders` | One seller in an order | 100,010 | Seller sales, late rate and review scores |
| `fact_payments` | One payment line | 103,886 | Payment methods and installments |

`fact_seller_orders` exists because a seller can have several items in one order. At item level, one late order with five items would count as five late deliveries.

### Dimension tables

| Dimension | One row is | Rows | Note |
|---|---|---:|---|
| `dim_date` | One day | 1,096 | Mark it as the date table in Power BI |
| `dim_customer` | One person | 96,096 | Holds both repeat customer definitions |
| `dim_location` | One customer ZIP prefix and city | 15,034 | Where the order was delivered. Use it for regions. |
| `dim_product` | One product | 32,951 | `category` is in English |
| `dim_seller` | One seller | 3,095 | Includes the seller's state and region |

Use `dim_location` for regional sales, not `latest_state` in `dim_customer`. A few people ordered from more than one state.

### Relationships to create

All relationships are **one-to-many**, **active**, with **single** cross-filter direction from the dimension to the fact.

| Dimension (one side) | Key | Fact tables (many side) | Fact column |
|---|---|---|---|
| `dim_date` | `date_key` | All four | `purchase_date` |
| `dim_customer` | `customer_unique_id` | All four | `customer_unique_id` |
| `dim_location` | `location_key` | All four | `location_key` |
| `dim_product` | `product_id` | `fact_order_items` | `product_id` |
| `dim_seller` | `seller_id` | `fact_order_items`, `fact_seller_orders` | `seller_id` |

That makes 15 relationships. Do not connect fact tables to each other.

### Notes for Power BI

- All dates use the **purchase date**. A late rate for March means orders *bought* in March.
- Change `date_key` and `purchase_date` to the Date type. Keep ZIP prefixes as text.
- Sort `month_name` by `month_number`, and `weekday_name` by `weekday_number`.
- Filter sales to `is_delivered = 1`, and delivery measures to `is_delivery_measurable = 1`.
- For monthly trends, filter `dim_date` to `is_trend_period = 1`.
- A product filter does not change `fact_orders` or `fact_seller_orders`, because they have no product. Use `fact_order_items` for product visuals.
- Power BI has no built-in SQLite connector. This project exports the star schema views to CSV with `src/export_powerbi.py`.

## 5. Business views

| View | One row is | Answers |
|---|---|---|
| `vw_monthly_sales` | Purchase month | Sales, orders and AOV over time |
| `vw_sales_by_state` | Customer state | Sales by region |
| `vw_customer_sales` | Person with a delivered order | Sales per customer |
| `vw_repeat_rate` | Repeat customer definition | How often customers return |
| `vw_product_performance` | Product sold | Sales per product |
| `vw_category_performance` | Category | Sales and share per category |
| `vw_seller_performance` | Seller with a delivered order | Sales, late rate and reviews per seller |
| `vw_delivery_by_month` | Purchase month | Late rate and delivery time over time |
| `vw_delivery_by_state` | Customer state | Late rate and delivery time by region |
| `vw_payment_reconciliation` | Order | Payment compared with items and freight |
| `vw_payment_gap_summary` | Type of payment gap | Where the payment gap comes from |

### Metric definitions

| Metric | Definition |
|---|---|
| Merchandise sales | Item price of delivered orders, without freight |
| Average order value (AOV) | Merchandise sales / delivered orders |
| Late order | Delivered after the promised calendar date |
| Late rate | Late orders / delivered orders with a delivery date |

### Two definitions of the repeat customer rate

Both use `customer_unique_id`, count only delivered orders, and divide by the 93,358 people with at least one delivered order.

| Definition | Repeat customers | Rate | Meaning |
|---|---:|---:|---|
| **A:** two or more delivered orders | 2,801 | 3.00% | Any second order |
| **B:** delivered orders bought on two or more different days | 2,015 | 2.16% | The customer came back on another day |

The difference is 786 people who placed all their delivered orders on one day. This may be one shopping trip split into several orders.

**Recommendation:** show A as the main rate, because it follows the project definition, and show B next to it. B is closer to what managers usually mean by a returning customer.

Both rates may be too low, because customers who returned after the data ends are not visible.

### How double counting is prevented

1. **Check the grain first.** Join tables only when you know how many rows can match.
2. **Add up before joining.** `order_summary` has one row per order, so joining it to `orders` never repeats a row.
3. **Never join `order_items` directly to `order_payments`.** This gives R$14,209,115.34 instead of R$13,591,643.70, which is 4.5% too high.
4. **Use `fact_seller_orders` for seller late rates and reviews.**
5. **Do not add up orders across categories or sellers.** An order with two categories counts once in each. Sales can be added up safely.

## 6. Why payments differ from item prices plus freight

| Amount | Value |
|---|---:|
| Total payments | R$16,008,872.12 |
| Minus item prices | R$13,591,643.70 |
| Minus freight | R$2,251,909.54 |
| **Difference** | **R$165,318.88** |

`vw_payment_gap_summary` places every order in one group:

| Group | Orders | Difference |
|---|---:|---:|
| Paid, but no items recorded | 775 | R$162,591.95 |
| Items, but no payment recorded | 1 | -R$143.46 |
| Match (within R$0.01) | 98,362 | -R$0.67 |
| Small rounding (R$0.02 to R$0.10) | 44 | -R$0.02 |
| Paid more than items and freight | 241 | R$3,069.65 |
| Paid less than items and freight | 18 | -R$198.57 |
| **Total** | **99,441** | **R$165,318.88** |

### What the data shows

- **No items recorded (about 98% of the gap).** Of these 775 orders, 603 are unavailable and 164 are canceled. The payment was recorded, but the items were not. None has the status `delivered`, so sales are not affected.
- **Paid more (241 orders).** All of them include a credit card payment, and 235 were paid in two or more installments. The extra amount tends to grow with the number of installments: on average about 4% for 2 installments, 10% for 6 and 14% for 10. This is **consistent with installment interest**.
- **Paid less (18 orders).** In 15 of them, the shortfall is 5% or 10% of the item price. This is **consistent with a discount**.

### What we cannot prove

The dataset has no column for interest, discounts or refunds, so these explanations are likely but not confirmed. Extra charges are also not the general rule: 50,840 orders with items were paid in installments, and only these 235 (0.46%) show a clear extra amount.

### What to do

- Use **item price** for merchandise sales. The payment gap does not affect it.
- Use **payment value** only to study payment methods.
- Do not present total payments as sales, because they include freight and orders that were never delivered.

## 7. Validation results

| Group | Checks | Result |
|---|---:|---|
| Row counts | 13 | Passed |
| Table relationships | 2 | Passed |
| Star schema grain | 8 | Passed |
| Star schema relationships | 7 | Passed |
| Financial totals | 10 | Passed |
| Business views | 12 | Passed |
| Business rules | 9 | Passed |
| Summary tables | 2 | Passed |
| Payment gap | 5 | Passed |
| **Total** | **68** | **All passed** |

### SQL compared with Python

| Measure | Python | SQL |
|---|---:|---:|
| Item price, all orders | R$13,591,643.70 | R$13,591,643.70 |
| Freight, all orders | R$2,251,909.54 | R$2,251,909.54 |
| Payments, all orders | R$16,008,872.12 | R$16,008,872.12 |
| Item price, delivered orders | R$13,221,498.11 | R$13,221,498.11 |
| On-time / late orders | 89,936 / 6,534 | 89,936 / 6,534 |
| Orders in the trend period | 99,092 | 99,092 |
| People with a delivered order | 93,358 | 93,358 |
| Repeat customers, A / B | 2,801 / 2,015 | 2,801 / 2,015 |

SQL also rebuilt `order_summary` and `customer_summary` from the basic tables. No row differed from the Python version.

## 8. Limits

- **Orders with several sellers** have one delivery date and one review. `vw_seller_performance` counts the result for every seller in the order, and `multi_seller_orders` shows how often this happens.
- **Small samples:** check `measurable_orders` before comparing late rates. One late order out of two is 50%, but it proves little.
- **SQLite stores dates as text.** Sorting and date functions work, but Power BI needs the type changed to Date.
