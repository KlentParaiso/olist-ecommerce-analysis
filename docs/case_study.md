# Case Study: Late Deliveries, Slowing Growth and One-Time Customers

**A data analysis of 96,478 delivered orders from Olist, a Brazilian e-commerce company**

| | |
|---|---|
| **Type** | Independent portfolio project using public data. Olist did not request or review it. |
| **Period** | September 2016 to August 2018 |
| **Tools** | SQL (SQLite), Python (pandas), Power BI |
| **Scope** | Data cleaning, database design, analysis, dashboard and recommendations |
| **AI assistance** | Built with Claude Code, an AI coding tool. See [how AI was used](ai_assistance.md). |

## 1. Executive summary

**Question:** Where should Olist act first to improve sales, delivery and customer satisfaction?

**Answer:** Start with deliveries to Rio de Janeiro and the Northeast in busy or disrupted months. In the three worst months, 31% of Rio de Janeiro's orders and 25% of the Northeast's arrived late. In São Paulo, it was 8%.

This matters because late orders have an average review score of 2.27 out of 5, compared with 4.29 for on-time orders. Only 6.8% of orders were late, but they account for 32.5% of all low scores.

Two other findings affect future sales:

- **Growth stalled in 2018.** Sales from February to July were 134% higher than a year before, but the last three complete months were 1.9% lower than the three months before them.
- **Only 3.0% of customers had a second delivered order.** Sales depend almost completely on finding new customers.

I recommend six actions, each with a baseline and a way to measure the result (section 9). None of them has been implemented or tested.

## 2. Business context and problem

Olist helps small businesses sell through online marketplaces. Olist, the seller and a carrier all affect the customer's experience, so it is hard to see where a problem starts.

From 2017 to 2018, Olist's sales grew quickly. Fast growth can hide problems: yearly figures still look strong when recent growth has slowed, and an average late rate can hide one region with poor service.

This project takes the view of an Olist manager with three questions: Is growth continuing? What is linked to unhappy customers? Which problem should we solve first?

## 3. Project objectives

1. Measure sales growth fairly, using only complete months.
2. Find out when, where and at which stage deliveries are late.
3. Measure how late delivery is linked to review scores.
4. Find out how many customers return, and which customers bring in the most sales.
5. Turn the results into a short list of actions, with a measure for each one.

## 4. Dataset description

The [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) contains real, anonymized orders in nine linked files.

| Included | Not included |
|---|---|
| 99,441 orders, of which 96,478 were delivered | Costs, profit and marketing spend |
| 96,096 customers and 3,095 sellers | Carrier names and delivery routes |
| 32,951 products in more than 70 categories | Reasons for delays |
| Order, shipping and delivery dates | Website visits |
| Review scores from 1 to 5 | Returns and refunds |

## 5. Data cleaning and methodology

The main cleaning decisions protected the results from common mistakes:

| Risk | Decision | Why it matters |
|---|---|---|
| Counting the same sale twice | Added up items and payments for each order before joining them | A direct join raises total item value by 4.5% |
| Marking on-time orders as late | Compared calendar dates, because the promised date has no time | Comparing exact times would mark 1,292 more orders as late |
| Missing repeat customers | Used the ID of the person, not the ID created for each order | The order-level ID shows no repeat customers at all |
| Unfair growth figures | Compared February to July, the only months that are complete in both years | January 2017 and August 2018 are incomplete |
| Hiding data problems | Flagged unusual values instead of deleting them | No order, item or payment was removed |

**Definitions used in this case study**

- **Sales:** product prices of delivered orders, in Brazilian reais (R$), without freight. Sales are not profit.
- **Late:** delivered after the promised date.
- **Low score:** 1 or 2 stars.

**Quality control:** The main results were calculated in SQL and again in Python, and then compared. All checks passed. The full rules are in the [data cleaning report](data_cleaning.md).

## 6. Data modeling and analytical approach

The project uses a SQLite database and a star schema: a simple structure in which tables of orders, items, sellers and payments connect to shared tables for date, customer, location, product and seller. Every report and dashboard page uses the same rules. Details are in the [data model](data_model.md).

| Business question | Method |
|---|---|
| Is growth continuing? | Year-on-year comparison and three-month blocks, with complete months only |
| When and where are orders late? | Late rate by month, state and delivery stage |
| Are late orders linked to low scores? | Score by days early or late, then the same check inside each region and for each seller |
| Who brings in the sales? | RFM segments: how recently, how often and how much customers bought |
| Do customers return? | Purchases within 180 days, only for customers with a full 180 days of data |

To avoid conclusions from small groups, sellers need at least 50 orders, categories at least 100 reviews, and states at least 200 orders before I compare them.

## 7. Dashboard overview

The Power BI dashboard has three pages with shared filters for year, region and state. The images below are screenshots from Power BI Desktop with no filters applied. 1,667 values from the dashboard's data model were compared with SQL, and all of them matched.

**Page 1. Executive Overview:** Is the business growing, and where do sales come from?

![Screenshot of the Executive Overview dashboard page](images/preview_page_1.png)

**Page 2. Customer & Product Analytics:** Do customers return, are they satisfied, and how much do sales depend on a few sellers?

![Screenshot of the Customer and Product Analytics dashboard page](images/preview_page_2.png)

**Page 3. Delivery & Operational Performance:** When and where are orders late, and how do late orders score?

![Screenshot of the Delivery and Operational Performance dashboard page](images/preview_page_3.png)

The project file is [`powerbi/olist_dashboard.pbip`](../powerbi/olist_dashboard.pbip). The [dashboard guide](dashboard_guide.md) explains how to open it.

## 8. Key findings

### Finding 1. Review scores fall sharply when an order is late

![Average review score by delivery timing](../outputs/charts/11_reviews_by_delivery_timing.png)

| | On time | Late |
|---|---:|---:|
| Average review score | 4.29 | 2.27 |
| Orders with a low score | 9.3% | 62.4% |

The difference is about two points in all five regions. It also appears for each of the 149 sellers with enough late and on-time orders to compare. So differences between regions or sellers do not explain it on their own.

There is a second issue. For 74.5% of reviewed late orders, Olist sent the survey before the parcel arrived. Many of these customers may have been rating the wait, not the product.

**Business meaning:** Delivery is the clearest place to improve satisfaction, but not the only one. On-time orders still account for 67.5% of low scores.

### Finding 2. The problem is concentrated in three months and two areas

![Late rate by area in peak months and other months](../outputs/charts/15_late_rate_peak_months_by_area.png)

November 2017, February 2018 and March 2018 had 22% of orders but 48% of late orders. Outside these months, the late rate was 4.5%.

Rio de Janeiro is the best example. Its late rate was 6.6% in normal months, close to the company average, but 31.2% in the peak months. The Northeast was above average in both periods.

High order volume is not a full explanation. January 2018 had more orders than February or March, but a late rate of only 5.7%.

**Business meaning:** Rio de Janeiro mainly needs protection in difficult months. The Northeast needs a permanent improvement as well.

### Finding 3. Most of the delay happens after the seller ships the order

![Average days in each delivery stage](../outputs/charts/10_delivery_stages.png)

Late orders spent 27.9 days with the carrier, compared with 8.0 days for on-time orders. For orders with one seller, 72% of late orders reached the carrier before the shipping deadline.

Sellers still matter. When they missed the deadline, 20.9% of orders were late, compared with 5.4% when they met it. These missed deadlines are concentrated: 63 sellers, each with 50 or more orders, account for 30% of them.

**Business meaning:** Stricter rules for sellers would not solve most delays. Carrier performance and the promised dates should come first.

### Finding 4. Growth stalled in 2018

![Monthly sales, orders and average order value](../outputs/charts/01_monthly_sales.png)

| Three complete months | Sales | Change from the three months before |
|---|---:|---:|
| August to October 2017 | R$1.81 million | +30.0% |
| November 2017 to January 2018 | R$2.64 million | +45.7% |
| February to April 2018 | R$2.75 million | +4.4% |
| May to July 2018 | R$2.70 million | -1.9% |

Almost all earlier growth came from more orders. Average order value rose only 1.6% in a year.

**Business meaning:** The yearly growth of 134% is correct, but it describes the past. A plan based on it would be too optimistic.

### Finding 5. Customers rarely return, and one-time buyers bring in most sales

![Share of customers and sales by segment](../outputs/charts/04_rfm_segments.png)

Only 2,801 of 93,358 customers (3.0%) had two or more delivered orders. Among customers with a full 180 days of data, 2.0% returned in that time.

High-value customers with a single order are 37.5% of customers, but 71.0% of sales. "High value" means the top 40% by spending, about R$110 or more.

I also tested whether a late first order reduced returns. The return rate was 1.6% after a late order and 2.0% after an on-time order. This difference is too small to rule out chance, so I do not claim a link.

**Business meaning:** When fewer new customers arrive, sales slow down quickly. There is no base of regular buyers to protect them.

### Finding 6. Sales depend on a small group of sellers

The top 10% of sellers (297) brought in 67.1% of sales. The bottom half brought in 3.3%. The late rate of the top group is 6.9%, about the same as for all sellers.

One seller shows why this matters. Office furniture has the lowest score of the 52 categories compared (3.64), and one seller handled 70% of its reviewed orders. That seller averages 3.52 in this category, while the other 29 average 3.93.

**Business meaning:** Good relationships with about 300 sellers protect two-thirds of sales.

## 9. Prioritized business recommendations

These are proposals based on historical data. The targets are my suggestions. Where possible, they use a level that Olist already reached in part of the data.

| Priority | Action | Measure and baseline | Proposed target |
|---|---|---|---|
| **1** | Protect Rio de Janeiro and the Northeast before peak periods | Late rate in peak months: 31.2% and 25.3% | 7% or lower in Rio de Janeiro; 10% or lower in the Northeast |
| **2** | Send the review survey after delivery | Late orders surveyed before arrival: 74.5% | Close to 0% |
| **3** | Warn customers about delays before the promised date | Low scores on late orders: 62.4% | 55% or lower in a controlled test |
| **4** | Test a follow-up offer for high-value one-time customers | 180-day return rate: 2.0% | 2.7% or higher in a controlled test |
| **5** | Help the sellers who most often miss the shipping deadline | Orders shipped after the deadline: 9.1% | 5% or lower |
| **6** | Report three-month growth next to yearly growth | Latest three-month change: -1.9% | Included in every monthly report |

**1. Protect the two weakest areas before peak periods.** First, use carrier records to find out what happened in February and March 2018. Then agree extra capacity before known peaks such as Black Friday, and set longer promised dates when capacity is limited. The targets are close to the normal-month rates of 6.6% and 9.4%. Track average promised days too, because longer promises can lower the late rate without faster delivery.

**2. Send the survey after delivery.** Ask customers who are still waiting a separate question about delivery. This change will affect the scores, so do it before action 3 and record a new baseline.

**3. Warn customers about delays.** When an order is likely to be late, send a message with a new date. Give the message to a random half of these orders and compare the scores. About 700 reviewed late orders in each group are enough to detect a fall from 62% to 55%. Adjust the target if the new baseline from action 2 is different.

**4. Test a follow-up offer.** The data had 14,403 recent high-value customers with one order. Two random groups of 7,200, one with an offer and one without, could detect a rise from 2.0% to 2.7%. The group without an offer shows the true baseline. Send the offer within 90 days, when 55% of observed returns happened. Check the cost of the offer before launching it widely.

**5. Help sellers ship on time.** Start with the 63 sellers who missed the deadline on at least 20% of their orders. The target is realistic: about half of the sellers with 50 or more orders already miss 5% or fewer. Review the main office furniture seller separately, starting with its low-score comments.

**6. Report recent growth.** Olist already has the data for this. It shows a slowdown that the yearly figure hides.

*Test sizes assume a 95% confidence level and an 80% chance of detecting the change.*

## 10. Limitations

- **The data shows links, not causes.** Late orders have lower scores, but only a controlled test can show how much scores improve when service improves.
- **There is no financial estimate.** The data has no costs or marketing spend, so I do not estimate profit, savings or extra sales.
- **The reason for the peaks is unknown.** Carrier names and events are not recorded.
- **The period is short.** There is only one complete November, so a yearly pattern cannot be confirmed. The 2018 slowdown may be partly seasonal.
- **Some customers may return later, or through another channel.** The real return rate could be higher.
- **Only delivered orders are analyzed.** Canceled orders could show other problems.
- **The data is from 2016 to 2018.** The results should be checked with current data before any decision.

## 11. Conclusion

Olist's averages looked healthy: 93% of orders arrived on time, and yearly sales more than doubled. The detail shows a different picture. Service failed at certain times in certain places, growth had already stalled, and few customers came back.

The first step is to find out what went wrong with deliveries in February and March 2018, especially in Rio de Janeiro. It affects a clearly defined group of customers, it has a measurable baseline, and normal months show that better performance is possible.

---

**Project files:** [Business insights](business_insights.md) · [Exploratory analysis](exploratory_analysis.md) · [SQL analysis](../sql/04_exploratory_analysis.sql) · [Case study SQL](../sql/07_case_study.sql) · [Case study checks](../src/case_study.py) · [Dashboard guide](dashboard_guide.md)
