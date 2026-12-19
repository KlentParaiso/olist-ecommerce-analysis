# Olist E-Commerce Analysis

**Where should an online marketplace act first to improve sales, delivery and customer satisfaction?**

This project studies 96,478 delivered orders from Olist, a Brazilian online marketplace, between 2016 and 2018. It finds where deliveries go wrong, how that affects customer reviews, and whether sales growth and repeat buying are healthy. The result is a Power BI dashboard and six measurable recommendations.

**Author:** Klent Paraiso · [LinkedIn](https://www.linkedin.com/in/klentparaiso)

**[Read the full case study](docs/case_study.md)** · [Headline results](#headline-results) · [Key findings](#key-findings) · [Recommendations](#recommendations) · [Dashboard](#dashboard) · [Run the project](#documentation-and-reproduction)

## Business problem and objectives

Olist helps small businesses sell through online marketplaces. Olist, the seller and a carrier all affect each order, so it is hard to see where a problem starts. Fast growth can also hide problems: yearly figures can look strong after recent growth has slowed, and an average late rate can hide one region with poor service.

The project takes the view of an Olist manager with three questions: Is growth continuing? What is linked to unhappy customers? Which problem should we solve first?

**Objectives**

1. Measure sales growth fairly, using only complete months: February–July 2018 vs 2017 for yearly growth, and May–July vs February–April 2018 for the latest three months.
2. Find out when, where and at which stage orders are late.
3. Measure how late delivery is linked to review scores.
4. Find out how many customers return, and which ones bring in the most sales.
5. Recommend actions with measurable targets.

## Headline results

| Measure | Result |
|---|---:|
| Merchandise sales | **R$13.22M** |
| Delivered orders | **96,478** |
| On-time delivery | **93.2%** |
| Repeat customer rate (two or more delivered orders) | **3.0%** |
| Average review score, late vs on-time orders | **2.27 vs 4.29** (out of 5) |
| Sales growth, February–July 2018 vs 2017 | **+134.4%** |
| Sales change, May–July vs February–April 2018 | **-1.9%** |

Delivered orders bought from September 2016 to August 2018. Sales are product prices without freight, not profit.

> **Short answer:** Start with deliveries to Rio de Janeiro and the Northeast in busy or disrupted months. In the three worst months, 31% of Rio de Janeiro's orders arrived late, compared with 8% in São Paulo.

## Key findings

| # | Finding | Evidence | What it means for the business |
|---|---|---|---|
| 1 | Late orders have much lower review scores | Average score 2.27 when late, 4.29 when on time | Delivery is the clearest place to improve satisfaction, but not the only one: on-time orders still account for 67.5% of low scores |
| 2 | Late orders are concentrated in a few months | Three months had 22% of orders but 48% of late orders | Rio de Janeiro mainly needs protection in difficult months; the Northeast needs a permanent improvement as well |
| 3 | Late orders spend longer in the carrier stage | 27.9 days with the carrier for late orders, 8.0 days for on-time orders | Stricter rules for sellers would not solve most delays; carrier performance and promised dates should come first |
| 4 | Sales growth slowed in mid-2018 | Sales grew 134.4% in February–July 2018 vs 2017, but May–July 2018 was 1.9% below February–April 2018 | The yearly figure describes the past; a plan based on it would be too optimistic |
| 5 | Few customers return | 3.0% had two or more delivered orders | Sales depend almost completely on finding new customers, so they slow quickly when fewer arrive |
| 6 | Sales depend on few sellers | The top 10% of sellers brought in 67% of sales | Good relationships with about 300 sellers protect two-thirds of sales |

Sales are the product prices of delivered orders, without freight. They are not profit. These results show links, not causes. The [case study](docs/case_study.md#8-key-findings) gives the full evidence for each finding.

## Recommendations

| # | Action | How to measure it |
|---|---|---|
| 1 | Protect deliveries to Rio de Janeiro and the Northeast before busy periods | Late rate in peak months: from 31% to 7% or less, and from 25% to 10% or less |
| 2 | Send the review survey after delivery | Late orders surveyed before arrival: from 74.5% to close to 0% |
| 3 | Warn customers about delays | Low scores among late orders: from 62% to 55% or less, in a controlled test |
| 4 | Test a follow-up offer for high-value customers with one order | Return rate within 180 days: from 2.0% to 2.7% |
| 5 | Help sellers who often ship late | Missed shipping deadlines: from 9.1% to 5% or less |
| 6 | Report the latest three months next to yearly growth | Both figures in every monthly report. Latest: -1.9% (May–July vs February–April 2018) and +134.4% (February–July 2018 vs 2017) |

These are proposals based on historical data. None of them has been implemented. The [case study](docs/case_study.md#9-prioritized-business-recommendations) explains each action, its order and the test sizes.

## Dashboard

The Power BI dashboard has three pages with shared filters for year, region and state. The screenshots below show the dashboard with no filters applied.

**Executive Overview:** Is the business growing, and where do sales come from?

![Executive Overview page with sales, orders, customers and monthly sales](docs/images/preview_page_1.png)

**Customer & Product Analytics:** Do customers return, are they satisfied, and how much do sales depend on a few sellers?

![Customer and Product Analytics page with repeat rate, segments, reviews and sellers](docs/images/preview_page_2.png)

**Delivery & Operational Performance:** When and where are orders late, and how do late orders score?

![Delivery and Operational Performance page with late rates by month and state](docs/images/preview_page_3.png)

## Methodology and tools

1. **Cleaning (Python).** The nine original files were checked and cleaned. Unusual values were flagged, not deleted, and every decision is recorded.
2. **Database (SQL).** The data was loaded into a SQLite database built as a star schema: a simple layout where tables of events (orders, items, payments) link to shared lookup tables (date, customer, location, product, seller).
3. **Analysis (SQL and Python).** Growth was compared using complete months only. Customers were grouped with RFM segmentation, which scores customers by how recently, how often and how much they bought. Groups that were too small were not compared (for example, sellers need at least 50 orders).
4. **Dashboard (Power BI).** Three pages with 45 measures written in DAX, Power BI's formula language.
5. **Checks.** The main results were calculated twice, in SQL and in Python, and compared. 1,667 values from the dashboard's data model were compared with SQL, and all of them matched.

| Tool | Used for |
|---|---|
| **Python** (pandas, matplotlib) | Data cleaning, validation and charts |
| **SQL** (SQLite) | Star schema database, main analysis and checks |
| **Power BI** (DAX) | Three-page dashboard with 45 measures |
| **Claude Code** | AI assistance ([details](docs/ai_assistance.md)) |

## Documentation and reproduction

**To run the project yourself**, follow the [setup and run steps](data/README.md#2-install-and-run-the-scripts). You need Python and, for the dashboard, Power BI Desktop on Windows. The data is not included in this repository; the same page explains how to download it from Kaggle.

| Document | Content |
|---|---|
| **[Case study](docs/case_study.md)** | The full story, from problem to recommendations |
| [Business insights](docs/business_insights.md) | Seven insights with evidence and limitations |
| [Exploratory analysis](docs/exploratory_analysis.md) | All results and charts |
| [Dashboard guide](docs/dashboard_guide.md) | How to open, refresh or build the dashboard |
| [Data model](docs/data_model.md) | Database diagrams and design |
| [Data cleaning](docs/data_cleaning.md) | Every cleaning decision and its effect |
| [Data dictionary](docs/data_dictionary.md) | All columns explained |
| [Data profiling](docs/data_profiling.md) | Quality of the original files |
| [Data and setup](data/README.md) | Download, setup and run steps, and data license |
| [AI assistance](docs/ai_assistance.md) | What AI did and how results were checked |

<details>
<summary><b>Repository structure</b></summary>

```
├── data/        Download instructions (data files are not included)
├── docs/        Case study, reports and dashboard screenshots
├── outputs/     15 charts and 49 result tables
├── powerbi/     Power BI project, DAX measures and theme
├── sql/         Database, validation and analysis queries
├── src/         Python scripts
└── requirements.txt
```

</details>

## Limitations, licensing and AI assistance

### Limitations

- The data has no costs, so profit and financial impact cannot be calculated.
- The data covers about two years. There is only one complete November, so yearly patterns cannot be confirmed.
- Carrier names are not recorded, so the cause of the delays is unknown.
- The data ends in 2018. Check the results with current data before any decision.

### Data source and license

**Data:** [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), published by Olist on Kaggle under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). The data was cleaned and summarized for this project.

| Part of this repository | License |
|---|---|
| Original code: Python scripts (`src/`), SQL files (`sql/`), the Power BI project, DAX measures and theme (`powerbi/`), and `requirements.txt` | [MIT](LICENSE) |
| The Olist dataset and materials made from it: result tables and charts (`outputs/`), dashboard screenshots, and the reports in `docs/` | [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), non-commercial use only |

The MIT license does not apply to the data or to the results made from it.

This is an independent portfolio project. Olist did not request or review it.

### AI assistance

This project was built with Claude Code, an AI coding tool by Anthropic, which did a large part of the technical work. I set the goals, business rules and limits on what can be claimed. [How AI was used](docs/ai_assistance.md) explains who did what and how the results were checked.
