# Data Cleaning Report: Olist E-Commerce Dataset

This report explains every cleaning decision, the reason for it, and its effect on the data. All work is done by [`src/clean_data.py`](../src/clean_data.py). Columns are described in the [data dictionary](data_dictionary.md), and the raw data in the [profiling report](data_profiling.md).

## 1. Summary

- **No order, item, customer, product, seller or payment was removed.** Only two tables lost rows: reviews (551 older reviews) and geolocation (reduced to one row per ZIP prefix).
- **Financial totals did not change.** Item price, freight and payments match the raw files to the cent.
- **All 53 validation checks passed.**
- **Two extra tables prevent double counting:** `order_summary` (one row per order) and `customer_summary` (one row per person).
- **Unusual values are flagged, not deleted.** You can decide later whether to exclude them.

## 2. Files and row counts

The nine original files were moved to `data/raw/`. Checksums (digital fingerprints of each file) confirm that their contents did not change.

| Cleaned file in `data/processed/` | Raw rows | Clean rows | Change |
|---|---:|---:|---|
| `orders.csv` | 99,441 | 99,441 | Columns added |
| `order_items.csv` | 112,650 | 112,650 | One flag added |
| `customers.csv` | 99,441 | 99,441 | None needed |
| `products.csv` | 32,951 | 32,951 | Blanks handled, English category added |
| `sellers.csv` | 3,095 | 3,095 | Cities and states corrected |
| `order_payments.csv` | 103,886 | 103,886 | None needed |
| `order_reviews.csv` | 99,224 | 98,673 | 551 older reviews removed |
| `geolocation.csv` | 1,000,163 | 19,015 | One row per ZIP prefix |
| `category_translation.csv` | 71 | 74 | 3 names added |
| `order_summary.csv` | New | 99,441 | One row per order |
| `customer_summary.csv` | New | 96,096 | One row per person |

## 3. Cleaning decisions

### Orders

| Decision | Reason | Impact |
|---|---|---|
| Keep missing dates blank | A blank means the step did not happen or was not recorded. Filling it would invent data. | 160 approval, 1,783 carrier and 2,965 customer delivery dates stay blank |
| Measure delivery only for `delivered` orders with a delivery date | Other orders have no completed delivery to measure | 96,470 orders measured. 8 delivered orders without a date are excluded from delivery measures but kept in sales. |
| Compare calendar dates to decide if an order is late | The promised date has no time of day, so arriving on that day is on time | 89,936 on time and 6,534 late (6.77%). Comparing exact times would give 7,826 late. |
| Mark January 2017 to August 2018 as the trend period | Earlier and later months are incomplete | 99,092 orders inside the period. The other 349 are kept and marked 0. |
| Flag dates in an unlikely order | We cannot tell which date is wrong | 166 reached the carrier before purchase, 1,359 reached the carrier before approval, and 23 were received before reaching the carrier. No dates changed. |

### Order items

| Decision | Reason | Impact |
|---|---|---|
| Flag shipping limits after 2018 | Dates in 2020 are not realistic for these orders | 4 items flagged, none removed |
| Keep zero freight, and freight above the price | Both can be real, such as free shipping or a cheap heavy item | 383 and 4,124 items unchanged |

### Payments

| Decision | Reason | Impact |
|---|---|---|
| Keep zero-value, "not defined" and zero-installment payments | They do not change totals, and the correct values are unknown | 9 zero-value payments (3 of them "not defined") and 2 zero-installment payments unchanged |
| Show the gap between payments and items, but do not correct it | The cause is unknown | 303 of 98,665 orders differ by more than R$0.01. See `payment_difference` in `order_summary`. |

### Reviews

| Decision | Reason | Impact |
|---|---|---|
| Keep one review per order: the one with the latest answer time | One score per order avoids double counting, and the latest answer is the customer's most recent opinion | 551 rows removed from 547 orders. The average score stays at 4.09. |
| Keep missing comments blank | Comments are optional | Scores are complete for every review |
| Replace line breaks in comments with a space | Line breaks can split a row when a file is imported | 3,818 comments changed; the words are the same |
| Treat comments and titles that contain only spaces as missing | They hold no information | 27 comments and 2 titles |

"Latest" could also mean the latest creation date. That would pick a different review for 46 orders, and a different score for 14.

### Products and categories

| Decision | Reason | Impact |
|---|---|---|
| Label missing categories as `unknown` | Removing these products would understate sales | 610 products and 1,603 sold items worth R$179,535.28 are kept |
| Keep other missing product details blank | The real values are unknown | 610 products have no name length, description length or photo count; 2 have no size or weight |
| Change a weight of 0 g to blank | A physical product cannot weigh nothing | 4 products. With the 2 already blank, 6 have no weight. |
| Add missing translations | Two categories had no English name, and `unknown` needs a row too | 3 rows added. 13 products now have an English category. |
| Correct 5 English spelling mistakes | These names will appear in charts | 284 products show a corrected name |
| Rename `lenght` to `length` | Spelling mistake in the source | 2 column names changed |

Two translations were added for this project because the source file does not have them: `pc_gamer` and `portable_kitchen_and_food_preparers`.

The corrected names are `construction_tools_garden`, `construction_tools_tools`, `home_comfort`, `fashion_female_clothing` and `arts_and_craftsmanship`. The Portuguese names are unchanged, except for the new `unknown` label.

### Sellers

| Decision | Reason | Impact |
|---|---|---|
| Correct misspelled or badly formatted cities | `sao paulop` and `sao paulo / sao paulo` should count as `sao paulo` | 60 sellers, using a fixed list in the script |
| Replace values that are not a city with the main city of the ZIP code | Values such as `sp`, `04482255` and an email address are not cities | 12 sellers |
| Correct the state when the ZIP code and city both point to the same other state | For example, a seller in Curitiba with a Curitiba ZIP code was listed in SP instead of PR | 34 sellers, 643 sold items worth R$55,162.55. 32 of them were wrongly listed in SP. |
| Keep the original city and state | Every change can be checked | 2 columns added |

One seller was not corrected. Its city and state say São Paulo, but its ZIP code (37540) is in Minas Gerais, so the evidence is mixed.

### Customers

The customer table needed no changes. `customer_id` is new for every order, so `customer_unique_id` is used to identify a person.

### Geolocation

| Decision | Reason | Impact |
|---|---|---|
| Remove exact duplicate rows | They add no information | 261,831 rows removed (1,000,163 to 738,332) |
| Ignore points outside Brazil | They are wrong for Brazilian ZIP codes | 31 raw rows ignored |
| Keep one row per ZIP prefix, using the middle (median) point | A join to repeated ZIP codes would multiply orders. The median is less affected by bad points than the average. | 19,015 rows, one per prefix |
| Use the most common city and state, without accents | City spelling varies, such as `são paulo` and `sao paulo` | One city and state per prefix |

Four prefixes (18243, 78131, 83252 and 95130) only had points outside Brazil. They are kept, with blank coordinates. In total, 279 customer records and 7 sellers have no usable coordinates. They still have a state, so regional analysis is not affected.

## 4. How double counting is prevented

One order can have several items and several payments. If we join those tables directly, each item is repeated for every payment:

| Method | Total item price |
|---|---:|
| Correct total | R$13,591,643.70 |
| Joining items directly to payments | R$14,209,115.34 (4.5% too high) |
| Using `order_summary` | R$13,591,643.70 |

`order_summary` adds up items and payments for each order first, and only then joins them.

**Rule for analysis:** use `order_summary` for order-level questions, and `order_items` for product or seller questions. Never join `order_items` directly to `order_payments`.

## 5. Validation results

The script reads the saved files again and compares them with the raw files. It stops with an error if any check fails.

| Group | Checks | Result |
|---|---:|---|
| Raw files unchanged | 1 | Passed |
| Row counts | 11 | Passed |
| Primary keys unique and not missing | 11 | Passed |
| Original values kept | 6 | Passed |
| Relationships (no row without a parent) | 9 | Passed |
| Financial totals | 8 | Passed |
| Business rules recalculated from raw data | 7 | Passed |
| **Total** | **53** | **All passed** |

### Financial totals

| Measure | Raw files | Clean files | `order_summary` |
|---|---:|---:|---:|
| Item price, all orders | R$13,591,643.70 | R$13,591,643.70 | R$13,591,643.70 |
| Freight, all orders | R$2,251,909.54 | R$2,251,909.54 | R$2,251,909.54 |
| Payments, all orders | R$16,008,872.12 | R$16,008,872.12 | R$16,008,872.12 |
| Item price, delivered orders only | R$13,221,498.11 | Not checked separately | R$13,221,498.11 |

### Business rules

| Measure | Result |
|---|---:|
| Measurable deliveries | 96,470 |
| On time / late | 89,936 / 6,534 |
| Orders in the trend period | 99,092 |
| People with a delivered order | 93,358 |
| People with two or more delivered orders | 2,801 (3.00%) |

## 6. Points to remember in the analysis

- **Repeat purchases may be overstated.** Of the 2,801 repeat customers, 786 placed all their delivered orders on the same day. Counting only people who bought on different days gives 2,015 (2.16%). Report both, using `delivered_purchase_days`.
- **Repeat purchases may also be understated**, because the data covers only about two years.
- **Location in `customer_summary` is the latest one.** Use `customers.csv` for the location of each order.
- **Orders with several sellers:** 1,278 orders have more than one, but only one delivery date and one review score per order. A problem cannot be linked to one seller with certainty.

## 7. How to reproduce

Download the dataset from [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), place the nine CSV files in `data/raw/`, and run this from the project root:

```
pip install -r requirements.txt
python src/clean_data.py
```

Tested with Python 3.12 and pandas 3.1.1. Running the script twice gave identical files.
