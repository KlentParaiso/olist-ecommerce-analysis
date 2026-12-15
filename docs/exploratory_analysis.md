# Exploratory Data Analysis: Olist E-Commerce

This report describes what the data shows about sales, customers, products, delivery and sellers. The recommendations are in the [case study](case_study.md).

Every number comes from [`sql/04_exploratory_analysis.sql`](../sql/04_exploratory_analysis.sql). Each query result is saved in [`outputs/tables/`](../outputs/tables/), and the table name is given in each section.

## 1. Main findings

1. **Sales more than doubled, because of more orders.** January to August sales rose from R$2.99 million in 2017 to R$7.22 million in 2018 (+141%). Orders rose 140%, while average order value barely changed (+0.5%).
2. **Growth had slowed by 2018.** From January to August 2018, monthly sales stayed between R$826K and R$978K.
3. **Few customers return.** Only 3.00% have two or more delivered orders, or 2.16% if we count purchases on different days.
4. **Late orders have much lower review scores: 2.27, compared with 4.29 for on-time orders.** Only 6.8% of orders are late, but they account for 32.5% of all low scores.
5. **Late deliveries were concentrated in three months.** November 2017, February 2018 and March 2018 had 22% of orders but 48% of late orders.
6. **Late rates differ by region.** The Northeast has a late rate of 12.7%, compared with 6.8% overall. Rio de Janeiro has 12.8% of orders but 22.9% of late orders.
7. **Sales depend on a small share of sellers.** The top 10% of sellers bring in 67.1% of sales.
8. **Office furniture has the lowest review score (3.64), but one seller handles 70% of those orders.** The low score is partly a seller result, not only a category result.

## 2. Definitions

| KPI | Definition | Filter | Denominator |
|---|---|---|---|
| Merchandise sales | Sum of item prices, without freight | Delivered orders | None |
| Average order value (AOV) | Merchandise sales / orders | Delivered orders | Delivered orders |
| Monthly growth | Change from the month before | Trend period | Month before |
| Repeat rate A | People with two or more delivered orders | Delivered orders | People with a delivered order (93,358) |
| Repeat rate B | People with delivered orders on two or more days | Delivered orders | People with a delivered order (93,358) |
| Late rate | Orders delivered after the promised calendar date | Delivered, with a delivery date | Measurable orders (96,470) |
| Average review score | Average of the latest review per order (1 to 5) | Delivered orders | Orders with a review |
| Low score rate | Orders with a score of 1 or 2 | Delivered orders | Orders with a review |

**Rules**
- **Sales are not profit.** The data has no costs, so profit is unknown.
- **Monthly trends use January 2017 to August 2018.** Other results use all delivered orders, unless stated. This adds only 267 orders from 2016.
- **Dates are purchase dates.** A late rate for March means orders bought in March.
- **No double counting.** Order results use one row per order, seller results one row per seller in an order, and category reviews one row per category in an order.
- **Small groups are limited.** Category scores need at least 100 reviewed orders, and seller comparisons need at least 50 measurable orders. States with fewer than 200 are marked.

## 3. Sales performance

| Scope | Delivered orders | Merchandise sales | AOV |
|---|---:|---:|---:|
| All delivered orders | 96,478 | R$13,221,498.11 | R$137.04 |
| Trend period | 96,211 | R$13,181,027.13 | R$137.00 |

### Monthly sales and order growth

![Monthly sales](../outputs/charts/01_monthly_sales.png)

| January to August | Delivered orders | Merchandise sales | AOV |
|---|---:|---:|---:|
| 2017 | 21,998 | R$2,993,456.13 | R$136.08 |
| 2018 | 52,783 | R$7,218,125.12 | R$136.75 |
| **Change** | **+139.9%** | **+141.1%** | **+0.5%** |

- The highest month was November 2017, with R$987,765 and 7,289 orders. Sales were 52.4% above October.
- Monthly AOV stayed between R$124 and R$149, so changes in sales mostly follow changes in orders.
- Growth percentages for early 2017 look very large because the starting numbers were small.

**For complete months only, use February to July.** January 2017 starts on the 5th and August 2018 is incomplete. With complete months, sales grew 134.4% and orders 130.8% (table `6_2`). The [business insights report](business_insights.md) uses this comparison.

**August 2018 is probably understated.** Orders averaged 270 a day until 21 August, then fell from 185 to 11 a day by the 29th. There are none on the 30th and 31st. This looks like the end of the data, not a real fall in demand.

Tables: `1_1`, `1_2`, `1_3`, `1_6`

### Seasonality

![Sales by year](../outputs/charts/02_sales_by_year.png)

- **Black Friday stands out.** On 24 November 2017 there were 1,147 delivered orders, 15.7% of that month's total. The next busiest day had 487.
- **Yearly seasonality cannot be confirmed.** September to December appear only once in the trend period, so we cannot tell if November is always the peak.
- Every month in 2018 was above the same month in 2017, but the gap narrowed, from +727% in January to +51% in August.

Tables: `1_4`, `1_5`

### Regional performance

![Sales by state](../outputs/charts/03_sales_by_state.png)

| Region | Sales share | AOV | January to August growth |
|---|---:|---:|---:|
| Southeast | 65.4% | R$130.64 | +152.3% |
| South | 14.4% | R$137.68 | +129.7% |
| Northeast | 11.3% | R$165.53 | +121.0% |
| Central-West | 6.4% | R$150.60 | +127.7% |
| North | 2.5% | R$182.11 | +74.1% |

- São Paulo alone has 38.3% of sales. With Rio de Janeiro and Minas Gerais, the share is 63.4%.
- Regions with lower sales tend to have a higher AOV. The data does not explain why.

Tables: `1_7`, `1_8`

## 4. Customer behavior

### Repeat purchases

| Measure | Repeat customers | Customers | Rate |
|---|---:|---:|---:|
| A: two or more delivered orders | 2,801 | 93,358 | 3.00% |
| B: delivered orders on two or more days | 2,015 | 93,358 | 2.16% |
| Returned on a later day within 180 days | 1,107 | 55,772 | 1.98% |

The third measure is fairer because every customer in it could be observed for a full 180 days. It includes people whose first delivered order was between 1 January 2017 and 2 March 2018. By quarter of first order, it stays between 1.73% and 2.36%, with no clear upward trend.

Of the customers who returned on another day, 54.9% did so within 90 days. Long gaps are harder to see in a two-year dataset, so this share may be too high.

Tables: `2_1` to `2_4`

### Customer segments (RFM)

RFM groups customers by **recency** (how recently they bought), **frequency** (how often) and **monetary value** (how much they spent).

Because 97% of customers have only one delivered order, a 1 to 5 frequency score would not be useful. Frequency is split into one order, and two or more. "Recent" means among the most recent 40% of customers, about the last 177 days. "High value" means the top 40% by sales, about R$110 or more.

![RFM segments](../outputs/charts/04_rfm_segments.png)

| Segment | Customers | Customer share | Sales share | Sales per customer |
|---|---:|---:|---:|---:|
| Repeat, recent | 1,201 | 1.3% | 2.5% | R$270.74 |
| Repeat, not recent | 1,600 | 1.7% | 3.0% | R$252.03 |
| One order, recent, high value | 14,403 | 15.4% | 29.2% | R$267.84 |
| One order, recent, lower value | 21,715 | 23.3% | 9.1% | R$55.69 |
| One order, not recent, high value | 20,595 | 22.1% | 41.9% | R$268.75 |
| One order, not recent, lower value | 33,844 | 36.3% | 14.3% | R$55.88 |

- High-value customers with one order are 37.5% of customers and 71.0% of sales.
- Repeat customers bring in 5.5% of sales. They spend more per person than one-order customers (R$260 compared with R$138), but less per order.

Tables: `2_5`, `2_6`

### Purchasing patterns

![Orders by weekday and hour](../outputs/charts/05_orders_by_weekday_hour.png)

- **Small orders are normal:** 90.0% of orders contain one item.
- **A few large orders matter:** orders of R$500 or more are 3.6% of orders but 24.6% of sales.
- **Weekdays are busier:** Monday averages 180 delivered orders a day, and Saturday 122.
- **Time of day:** 81.5% of orders are placed between 10:00 and 22:59.

Tables: `2_7` to `2_10`

## 5. Product performance

### Best and worst-performing categories

![Top categories](../outputs/charts/06_top_categories.png)

| Highest sales | Sales | Share |
|---|---:|---:|
| Health and beauty | R$1,233,131.72 | 9.3% |
| Watches and gifts | R$1,166,176.98 | 8.8% |
| Bed, bath and table | R$1,023,434.76 | 7.7% |
| Sports and leisure | R$954,852.55 | 7.2% |
| Computer accessories | R$888,724.61 | 6.7% |

| Lowest sales | Sales | Items sold |
|---|---:|---:|
| Security and services | R$283.29 | 2 |
| Children's fashion | R$519.95 | 7 |
| CDs and DVDs (musicals) | R$730.00 | 14 |
| Home comfort 2 | R$760.27 | 30 |
| Flowers | R$1,110.04 | 33 |

The ten smallest categories together bring in only R$12,174.81, or 0.1% of sales. These categories have very few products listed, so low sales do not prove low demand.

**Growth, January to August 2018 compared with 2017** (categories with at least 100 orders in the 2017 months):
- Fastest: home appliances (+311%), baby (+269%) and stationery (+260%).
- Slowest among larger categories: cool stuff (+10%), compared with +141% for all sales.
- Falling: marketplace (-50%), fashion shoes (-7%) and home comfort (-3%). All three are small.

Tables: `3_1`, `3_3`

### Sales concentration by category

![Category concentration](../outputs/charts/07_category_concentration.png)

The top 5 categories bring in 39.8% of sales, and the top 10 bring in 62.4%. It takes 18 of 74 categories to reach 80%. No single category has more than 10%.

Table: `3_2`

### Categories with low customer satisfaction

![Lowest-rated categories](../outputs/charts/08_lowest_rated_categories.png)

| Category | Reviewed orders | Average score | Low score rate | Score for on-time orders |
|---|---:|---:|---:|---:|
| Office furniture | 1,244 | 3.64 | 21.9% | 3.76 |
| Men's clothing | 105 | 3.82 | 22.9% | 3.89 |
| Audio | 345 | 3.84 | 21.7% | 4.12 |
| Home comfort | 390 | 3.88 | 18.7% | 4.06 |
| Bed, bath and table | 9,177 | 4.00 | 16.0% | 4.14 |

- On-time orders average 4.29 overall. Office furniture scores only 3.76 when on time, so lateness does not explain most of its low score.
- **One seller (`7c67e1`) has 70.4% of reviewed office furniture orders**, with an average score of 3.52. The other 29 sellers average 3.93, which is still below most categories.
- Bed, bath and table matters because of its size: it is the third-largest category by sales.
- Men's clothing has only 105 reviewed orders, so its score is less certain.
- A review rates the whole order, not one product.

Tables: `3_4`, `3_5`

## 6. Delivery and logistics

### Delivery time and late rate

| Measure | Result |
|---|---:|
| Late rate | 6.77% (6,534 of 96,470) |
| Average delivery time | 12.56 days |
| Median delivery time | 10.22 days |
| 90% of orders arrive within | 23.1 days |
| Average time promised, from purchase | 24.4 days |
| Average arrival before the promised date | 11.9 days |
| Average delay when late | 10.6 days |

Promised dates are cautious: on average, orders arrive almost 12 days early. The late rate therefore depends on how the date is set, not only on delivery speed.

![Late rate by month](../outputs/charts/09_late_rate_by_month.png)

- The late rate was 12.4% in November 2017, 14.1% in February 2018 and 19.0% in March 2018.
- Order volume alone does not explain this. January 2018 had more orders than February or March, but a late rate of only 5.7%.
- The data does not say what caused these peaks.

![Delivery stages](../outputs/charts/10_delivery_stages.png)

| Average days | On time | Late | Difference |
|---|---:|---:|---:|
| Purchase to approval | 0.39 | 0.50 | +0.11 |
| Approval to carrier (seller) | 2.65 | 5.57 | +2.92 |
| Carrier to customer | 8.00 | 27.88 | +19.88 |

Most of the extra time on late orders comes after the carrier receives the parcel, although sellers also take about twice as long. This table uses 95,082 orders with complete and consistent dates.

Tables: `4_1`, `4_2`, `4_3`

### Delivery delays and review scores

![Review score by delivery timing](../outputs/charts/11_reviews_by_delivery_timing.png)

| | On time | Late |
|---|---:|---:|
| Average review score | 4.29 | 2.27 |
| Low score rate | 9.3% | 62.4% |

Scores fall as the delay grows: 3.29 for 1 to 3 days late, 2.10 for 4 to 7 days, and 1.67 for 8 to 14 days.

**Is lateness the cause?** The data shows a strong link, but cannot prove cause. These checks help:

| Check | Result | Meaning |
|---|---|---|
| Within each region | The gap is about 2 points in all five regions | Region does not explain the gap |
| Within the same seller | All 149 sellers compared have a lower score on late orders; the average gap is 1.92 points | Differences between sellers do not explain the gap |
| When the survey was created | 74.5% of late orders were surveyed before the parcel arrived | Many customers rated the wait, not the product |

Late orders surveyed before arrival score 1.84, and those surveyed on or after arrival score 3.53. This is not a fair comparison, because the first group was 13.5 days late on average and the second only 1.9 days. Other factors, such as damaged items or poor communication, are not in the data.

Tables: `4_4`, `4_5`, `4_6`

### Regional delivery performance

![Late rate by state](../outputs/charts/12_late_rate_by_state.png)

| Customer region | Measurable orders | Late orders | Late rate |
|---|---:|---:|---:|
| Northeast | 9,044 | 1,150 | 12.7% |
| North | 1,796 | 154 | 8.6% |
| Central-West | 5,624 | 367 | 6.5% |
| Southeast | 66,193 | 4,048 | 6.1% |
| South | 13,813 | 815 | 5.9% |

- **Highest rates:** Alagoas (21.4%), Maranhão (17.4%) and Sergipe (15.2%). Each has fewer than 1,000 orders.
- **Largest effect by volume:** Rio de Janeiro has a late rate of 12.1% and 1,495 late orders. São Paulo has more late orders (1,820), but a rate of only 4.5%.
- **Slow does not always mean late.** Amazonas averages 26.4 days but has a late rate of 2.8%, because promised dates are longer there: 45.9 days after purchase, compared with 24.4 overall. It has only 145 orders, so this is a weak signal.
- **Distance matters:** orders within one state take 7.9 days on average, compared with 15.2 days between states. Late rates are 4.6% and 8.1%. This uses orders with one seller.

Tables: `4_7`, `4_8`. Regional totals are added up from `4_7`.

## 7. Seller performance

### Top-performing sellers

![Top sellers](../outputs/charts/13_top_sellers.png)

| Seller | State | Sales | Orders | Late rate | Review score |
|---|---|---:|---:|---:|---:|
| `4869f7` | SP | R$226,987.93 | 1,124 | 10.5% | 4.15 |
| `532435` | BA | R$217,940.44 | 348 | 3.5% | 4.19 |
| `4a3ca9` | SP | R$196,882.12 | 1,772 | 9.7% | 3.85 |
| `fa1c13` | SP | R$190,917.14 | 578 | 9.2% | 4.37 |
| `7c67e1` | SP | R$186,570.05 | 973 | 9.2% | 3.50 |

- High sales do not mean high reliability. Four of the five largest sellers have a late rate above the overall 6.8%.
- The top 1% of sellers (29) bring in 25.5% of sales, and the top 10% (297) bring in 67.1%. The bottom half bring in 3.3%.

Tables: `5_1`, `5_2`

### Reliability and customer satisfaction

Of 2,970 sellers with a delivered order, 425 have at least 50 measurable orders. They bring in 68.1% of sales.

![Seller late rate and review score](../outputs/charts/14_seller_late_rate_and_score.png)

| Seller late rate | Sellers | Average review score | Score for on-time orders |
|---|---:|---:|---:|
| Under 5% | 180 | 4.24 | 4.30 |
| 5% to under 10% | 163 | 4.10 | 4.24 |
| 10% to under 15% | 62 | 3.98 | 4.21 |
| 15% or more | 20 | 3.69 | 4.05 |

- Sellers with more late orders tend to have lower scores (correlation r = -0.52, where -1 is the strongest negative link and 0 is none).
- Less reliable sellers also score lower on their **on-time** orders, 4.05 compared with 4.30. Lateness is therefore not the whole story.
- 30 sellers have a late rate at least twice the overall rate, and 15 have an average score under 3.5. Seven are in both groups.
- The carrier stage is outside the seller's direct control, so a high late rate is not always the seller's fault.

Tables: `5_3`, `5_4`, `5_5`

## 8. Validation

`src/eda.py` recalculates the main results with pandas from the cleaned CSV files, without using the database. **All 28 checks passed.** They cover monthly, yearly and state sales, repeat rates, RFM segments, category results, delivery and review measures, seller results, and the extra checks in section 6 of the SQL file.

Results are in `outputs/tables/0_cross_validation.csv`.

## 9. Limits

- **Cause is not proven.** This is historical data, not an experiment.
- **Short period.** Twenty months are not enough to confirm yearly seasonality or long-term customer loyalty.
- **Only delivered orders are analyzed.** Canceled and unavailable orders are left out, so problems that stopped a delivery are not visible here.
- **Orders with several sellers** (1,275 delivered orders) have one delivery date and one review. The result counts for every seller in the order.
- **Not today's market.** The data covers 2016 to 2018.

## 10. How to reproduce

```
pip install -r requirements.txt
python src/clean_data.py
python src/build_database.py
python src/eda.py
```

This creates 14 charts in `outputs/charts/` and 46 tables in `outputs/tables/`. Tested with Python 3.12.
