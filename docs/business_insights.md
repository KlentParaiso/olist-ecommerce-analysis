# Business Insights: Olist E-Commerce

**For:** Olist management
**Data:** 96,478 delivered orders, September 2016 to August 2018
**Question:** Where can Olist improve sales, delivery reliability and customer satisfaction?

## 1. Executive summary

- **Delivery is the clearest opportunity.** Late orders are only 6.8% of deliveries but 32.5% of low review scores. Almost half of them were bought in three months.
- **Sales growth has levelled off.** From February to July, sales were 134% higher in 2018 than in 2017. But sales from May to July 2018 were 1.9% lower than in the three months before.
- **Few customers return.** Only 3.0% have two or more delivered orders, so sales depend mostly on first-time customers.

| Priority | Insight | Scale | Evidence |
|---|---|---|---|
| 1. High | Late orders are strongly linked to low review scores | 6,534 late orders | Strong |
| 2. High | Sales growth has levelled off | All sales | Strong |
| 3. High | Late orders peak in a few months | 48% of late orders | Strong; cause unknown |
| 4. Medium | Few customers buy again | 97% bought once | Strong; reasons unknown |
| 5. Medium | Delays are concentrated in the Northeast and Rio de Janeiro | 40% of late orders | Strong |
| 6. Medium | Most late orders left the seller on time | 72% of late orders | Moderate |
| 7. Lower | Low office furniture scores are mainly from one seller | 1,244 reviewed orders | Moderate |

Priority is based on how many orders or customers are affected, how strong the evidence is, and how much Olist can act on it.

## 2. How to read this report

- **Sales** means the item price of delivered orders, without freight. It is not profit, because the data has no costs.
- **Late** means delivered after the promised calendar date. The late rate uses the 96,470 delivered orders with a delivery date.
- **Low score** means a review of 1 or 2 out of 5.
- **Confirmed** findings are measured in the data. **Possible explanations** are ideas to test.
- **SQL references** such as `4_5` are query names in [`sql/04_exploratory_analysis.sql`](../sql/04_exploratory_analysis.sql). Results are saved under the same names in [`outputs/tables/`](../outputs/tables/).

### Growth with complete months

Two months are incomplete. January 2017 starts on the 5th. August 2018 fades out after the 21st and has no delivered orders after the 29th. The fair comparison is therefore **February to July**.

| Comparison, 2018 with 2017 | Orders | Sales | Average order value |
|---|---:|---:|---:|
| **February to July (complete months)** | **+130.8%** | **+134.4%** | **+1.6%** |
| January to August (used in the earlier report) | +139.9% | +141.1% | +0.5% |
| August 1 to 21 only | +95.4% | +107.0% | +6.0% |

Leaving out August 2018 hardly changes the other main results. For example, the late rate moves from 6.77% to 6.81%.

*SQL: `6_1`, `6_2`, `6_9`*

## 3. Insights

### Insight 1: Late orders are strongly linked to low review scores

**Priority: High**

**Key finding:** Customers who receive an order late give much lower scores.

**Supporting evidence** (*SQL: `4_4`, `4_5`, `4_6`, `5_5`*)

| | On time | Late |
|---|---:|---:|
| Average review score | 4.29 | 2.27 |
| Low score rate | 9.3% | 62.4% |

- The score falls from 4.03 on the promised day to 3.29 at 1 to 3 days late, and 2.10 at 4 to 7 days late.
- The gap appears in all five regions and for all 149 sellers with enough orders to compare.

![Review scores by delivery timing](../outputs/charts/11_reviews_by_delivery_timing.png)

**Business impact:** Late orders are a small group with a large effect on measured satisfaction. Even so, 67.5% of low scores come from on-time orders, so better delivery alone would not remove most of them.

**Possible explanations:** 74.5% of reviewed late orders were surveyed before the parcel arrived. Many customers may have been rating the wait or a lack of information.

**Recommended action**
- Contact customers before the promised date is missed, and give a new date. Test this with one group of orders first and compare scores.
- Send the review survey after delivery is confirmed. Keep a separate question for customers who are still waiting.

**KPI to monitor:** late rate (baseline 6.8%) and low score rate for late orders (baseline 62.4%). If the survey timing changes, scores before and after the change will not be directly comparable.

**Limitations:** This is a strong link, not proof of cause. The data does not show complaints, damaged items or messages sent to customers.

### Insight 2: Sales growth has levelled off

**Priority: High**

**Key finding:** Sales more than doubled in a year, but growth slowed to almost zero during 2018.

**Supporting evidence** (*SQL: `6_2`, `6_3`*)

| Three complete months | Sales | Change from previous block |
|---|---:|---:|
| August to October 2017 | R$1,810,347 | +30.0% |
| November 2017 to January 2018 | R$2,638,444 | +45.7% |
| February to April 2018 | R$2,753,327 | +4.4% |
| May to July 2018 | R$2,701,576 | -1.9% |

- Orders fell 6.6% in the last block.
- Average order value rose only 1.6% in a year, so almost all growth came from more orders.

![Monthly sales](../outputs/charts/01_monthly_sales.png)

**Business impact:** Yearly growth of 134% hides the recent slowdown. Plans based on the yearly figure could be too optimistic.

**Possible explanations:** a normal mid-year slowdown, less marketing, fewer new sellers, or stronger competition. The data cannot show which.

**Recommended action**
- Report growth against the previous three months as well as the previous year.
- Compare marketing and seller recruitment records with the period from February 2018.
- Test ways to raise order value, such as bundles. 90% of orders contain only one item (*SQL: `2_7`*).

**KPI to monitor:** delivered orders and sales over the last three complete months, and average order value (baseline R$137).

**Limitations:** Eighteen complete months are not enough to separate a seasonal slowdown from a lasting one. August 2018 is not used in this comparison.

### Insight 3: Late orders peak in a few months

**Priority: High**

**Key finding:** Three months produced almost half of all late orders.

**Supporting evidence** (*SQL: `4_2`, `4_3`, `6_5`*)

| Purchase months | Share of orders | Share of late orders | Late rate |
|---|---:|---:|---:|
| November 2017, February 2018 and March 2018 | 21.7% | 48.4% | 15.15% |
| All other months, January 2017 to August 2018 | 78.3% | 51.6% | 4.48% |

- March 2018 was the worst month, at 19.0%.
- Across all months, parcels spend 27.9 days with the carrier on late orders, compared with 8.0 days on orders that arrive on time.

![Late rate by month](../outputs/charts/09_late_rate_by_month.png)

**Business impact:** Delivery is normally more reliable than the overall rate suggests, but it weakens sharply at certain times. Average review scores were also below 4.0 in these three months.

**Possible explanations:** Black Friday demand may explain November 2017. High volume alone does not explain February and March, because January 2018 had more orders and a late rate of only 5.7%. Carrier disruption is possible but is not recorded in the data.

**Recommended action**
- Review carrier and operations records for February and March 2018 to find the cause.
- Before known peaks, agree capacity with carriers and adjust promised dates.
- Set an alert when the share of undelivered orders past their promised date starts to rise.

**KPI to monitor:** monthly late rate (baseline 4.5% outside the peak months) and average carrier-to-customer days (8.0 days for on-time orders).

**Limitations:** Only one November is available, so a yearly pattern cannot be confirmed. The three months were chosen because they had the highest rates.

### Insight 4: Few customers buy again

**Priority: Medium**

**Key finding:** Olist depends mostly on first-time customers.

**Supporting evidence** (*SQL: `2_1`, `2_3`, `2_5`, `6_7`*)

| Measure | Rate |
|---|---:|
| Two or more delivered orders | 3.00% (2,801 of 93,358) |
| Orders on two or more different days | 2.16% (2,015 of 93,358) |
| Returned within 180 days, with full follow-up | 1.98% (1,107 of 55,772) |

- High-value customers with one order are 37.5% of customers and 71.0% of sales. High value means the top 40% by sales, about R$110 or more.
- The return rate stayed between 1.7% and 2.4% for each quarter of first orders, with no clear improvement.

**Business impact:** With few returning customers, sales depend on finding new ones. Any slowdown in new customers quickly affects sales, which may be relevant to Insight 2.

**Possible explanations:** Customers may buy products they rarely need, or return through another marketplace. Late delivery is a possible reason, but this data does not confirm it: 1.59% returned after a late first order and 2.01% after an on-time one. The gap could be chance (z = 1.83, just under the usual 1.96 limit).

**Recommended action**
- Run a small test of follow-up offers for recent high-value customers (14,403 people), with a comparison group that gets no offer.
- Time the first message within 90 days. More than half of observed second purchases happened by then (*SQL: `2_4`*).

**KPI to monitor:** 180-day repeat rate by month of first order (baseline 1.98%).

**Limitations:** The data covers about two years, so later returns are not visible and the simple rates may be too low. The 180-day measure reduces this problem. Ending the follow-up on 21 August 2018 gives almost the same result (1.99%).

### Insight 5: Delays are concentrated in the Northeast and Rio de Janeiro

**Priority: Medium**

**Key finding:** Two areas have 22% of orders but 40% of late orders.

**Supporting evidence** (*SQL: `4_7`, `4_8`*)

| Customer area | Share of orders | Share of late orders | Late rate |
|---|---:|---:|---:|
| Northeast (9 states) | 9.4% | 17.6% | 12.7% |
| Rio de Janeiro | 12.8% | 22.9% | 12.1% |
| São Paulo, for comparison | 42.0% | 27.9% | 4.5% |

- Orders between states take 15.2 days on average, compared with 7.9 days within one state.

**Business impact:** Customers in these areas have a weaker experience. Rio de Janeiro matters most by volume: it is the second-largest state by sales (13.3%).

**Possible explanations:** Distance may explain part of the Northeast result. It is less convincing for Rio de Janeiro, which is close to São Paulo, where many sellers are based. Local carrier performance and promised dates should be checked.

**Recommended action**
- Review carriers and promised dates for Rio de Janeiro first, then for the larger Northeastern states: Bahia, Pernambuco and Ceará.
- Consider recruiting sellers or placing stock closer to Northeastern customers, after checking costs.

**KPI to monitor:** late rate by customer state (baselines 12.1% for Rio de Janeiro and 12.7% for the Northeast).

**Limitations:** The data does not name carriers or routes. Four small states have fewer than 200 orders, so their rates are unreliable.

### Insight 6: Most late orders left the seller on time

**Priority: Medium**

**Key finding:** Sellers who miss the shipping deadline have a much higher late rate, but most late orders were handed over on time.

**Supporting evidence** (*SQL: `5_2`, `6_6`, `6_8`*)

| Seller handover to carrier | Share of orders | Share of late orders | Late rate |
|---|---:|---:|---:|
| Met the shipping limit | 90.9% | 72.2% | 5.45% |
| Missed the shipping limit | 9.1% | 27.8% | 20.93% |

- The 30 sellers with a high late rate account for only 8.5% of late orders. High means at least twice the overall rate, with 50 or more orders.
- The top 10% of sellers (297) bring in 67.1% of sales. Their late rate is 6.9%, close to the rate for all sellers.

**Business impact:** Action against a few poor sellers would not solve most delays. However, sales depend heavily on 297 sellers, so their reliability is important.

**Possible explanations:** For orders handed over on time, the delay may come from the carrier or from a promised date that was too short.

**Recommended action**
- Work on carrier performance and promised dates first, because they relate to the larger share of late orders.
- Warn sellers before the shipping limit, and review sellers who often miss it.
- Give the largest sellers regular reports on their delivery and review results.

**KPI to monitor:** share of orders that miss the shipping limit (baseline 9.1%) and late rate for orders handed over on time (baseline 5.5%).

**Limitations:** The shipping results use 95,032 orders with one seller and valid dates. Seller groups count an order once for each seller in it.

### Insight 7: Low office furniture scores are mainly from one seller

**Priority: Lower**

**Key finding:** Office furniture has the lowest review score of 52 categories, and one seller handles most of its orders.

**Supporting evidence** (*SQL: `3_4`, `3_5`*)

| Office furniture orders | Reviewed orders | Average score |
|---|---:|---:|
| All | 1,244 | 3.64 |
| Seller `7c67e1` | 877 (70.4%) | 3.52 |
| Other 29 sellers | 369 | 3.93 |

- On-time orders in this category average only 3.76, compared with 4.29 overall. Lateness does not explain most of the low score.

**Business impact:** This category is only 2.0% of sales, but the seller is the fifth largest on the platform. Improving this one relationship could improve the category score.

**Possible explanations:** product quality, missing parts, difficult assembly or damage. Review comments may help to show which.

**Recommended action**
- Read a sample of low-score comments for this seller, then agree an improvement plan.
- Check bed, bath and table as well. Its score is 4.00, and it is the third-largest category, with 9,177 reviewed orders.

**KPI to monitor:** average review score for seller `7c67e1` in office furniture (baseline 3.52) and for the whole category (3.64).

**Limitations:** A review covers the whole order, not one product. Two reviewed orders include both seller groups, so the two rows add up to 1,246. The comments are in Portuguese and were not analyzed.

## 4. Suggested order of work

| Step | Action | Insight |
|---|---|---|
| First | Investigate February and March 2018 with carrier records | 3 |
| First | Review Rio de Janeiro carriers and promised dates | 5, 6 |
| First | Send the survey after delivery | 1 |
| Next | Test early messages about delays | 1 |
| Next | Review the main office furniture seller | 7 |
| Next | Prepare carrier capacity before the next peak | 3 |
| Then | Test follow-up offers and bundles | 2, 4 |

Test changes on a small group before a full launch. This is the best way to learn whether an action causes an improvement.

## 5. Limitations that apply to all insights

- **No proof of cause.** The data is historical. It shows links between things, not what would happen after a change.
- **No profit or financial estimate.** Costs, marketing spend and refunds are not in the data, so this report does not estimate savings or extra revenue.
- **Delivered orders only.** Canceled and unavailable orders are not covered.
- **Historical period.** The data ends in 2018 and does not describe today's market.

## 6. Verification

The SQL results were checked against separate calculations in pandas, and all 28 checks passed. Five of them were added for this report: complete-month growth, peak months, seller handover, repeat purchases after a late first order, and late orders of the largest sellers. See `outputs/tables/0_cross_validation.csv`.

To reproduce the numbers, run `python src/eda.py` after building the database. More detail is in the [exploratory analysis](exploratory_analysis.md) and the [data model](data_model.md).
