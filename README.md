# Olist E-Commerce Analysis

**Where should an online marketplace act first to improve sales, delivery and customer satisfaction?**

An end-to-end data analysis of 96,478 delivered orders from Olist, a Brazilian e-commerce company (2016 to 2018). It covers data cleaning, a SQL database, analysis, a Power BI dashboard and business recommendations.

**Author:** Klent Paraiso · [LinkedIn](https://www.linkedin.com/in/klentparaiso)

**[Read the full case study](docs/case_study.md)** · [Dashboard](#dashboard) · [Key findings](#key-findings) · [Recommendations](#recommendations) · [Run the project](#run-the-project)

| Merchandise sales | Delivered orders | On-time delivery | Repeat customer rate |
|:---:|:---:|:---:|:---:|
| **R$13.22M** | **96,478** | **93.2%** | **3.0%** |

Delivered orders bought from September 2016 to August 2018. Sales are product prices without freight, not profit.

> **Short answer:** Start with deliveries to Rio de Janeiro and the Northeast in busy or disrupted months. In the three worst months, 31% of Rio de Janeiro's orders arrived late, compared with 8% in São Paulo.

## Business objectives

1. Measure sales growth fairly, using only complete months: February–July 2018 vs 2017 for yearly growth, and May–July vs February–April 2018 for the latest three months.
2. Find out when, where and at which stage orders are late.
3. Measure how late delivery is linked to review scores.
4. Find out how many customers return, and which ones bring in the most sales.
5. Recommend actions with measurable targets.

## Tools

| Tool | Used for |
|---|---|
| **Python** (pandas, matplotlib) | Data cleaning, validation and charts |
| **SQL** (SQLite) | Star schema database, main analysis and checks |
| **Power BI** (DAX) | Three-page dashboard with 45 measures |
| **Claude Code** | AI assistance ([details](docs/ai_assistance.md)) |

## Dashboard

**Executive Overview**

![Executive Overview page with sales, orders, customers and monthly sales](docs/images/preview_page_1.png)

**Customer & Product Analytics**

![Customer and Product Analytics page with repeat rate, segments, reviews and sellers](docs/images/preview_page_2.png)

**Delivery & Operational Performance**

![Delivery and Operational Performance page with late rates by month and state](docs/images/preview_page_3.png)

## Key findings

| # | Finding | Evidence |
|---|---|---|
| 1 | Late orders have much lower review scores | Average score 2.27 when late, 4.29 when on time |
| 2 | Late orders are concentrated in a few months | Three months had 22% of orders but 48% of late orders |
| 3 | Late orders spend longer in the carrier stage | 27.9 days with the carrier for late orders, 8.0 days for on-time orders |
| 4 | Sales growth slowed in mid-2018 | Sales grew 134.4% in February–July 2018 vs 2017, but May–July 2018 was 1.9% below February–April 2018 |
| 5 | Few customers return | 3.0% had two or more delivered orders |
| 6 | Sales depend on few sellers | The top 10% of sellers brought in 67% of sales |

Sales are the product prices of delivered orders, without freight. They are not profit. These results show links, not causes.

## Recommendations

| # | Action | How to measure it |
|---|---|---|
| 1 | Protect deliveries to Rio de Janeiro and the Northeast before busy periods | Late rate in peak months: from 31% to 7% or less, and from 25% to 10% or less |
| 2 | Send the review survey after delivery | Late orders surveyed before arrival: from 74.5% to close to 0% |
| 3 | Warn customers about delays | Low scores among late orders: from 62% to 55% or less, in a controlled test |
| 4 | Test a follow-up offer for high-value customers with one order | Return rate within 180 days: from 2.0% to 2.7% |
| 5 | Help sellers who often ship late | Missed shipping deadlines: from 9.1% to 5% or less |
| 6 | Report the latest three months next to yearly growth | Both figures in every monthly report. Latest: -1.9% (May–July vs February–April 2018) and +134.4% (February–July 2018 vs 2017) |

These are proposals based on historical data. None of them has been implemented.

## Run the project

You need [Python](https://www.python.org/downloads/) (tested with 3.12) and, for the dashboard, [Power BI Desktop](https://www.microsoft.com/en-us/power-platform/products/power-bi/desktop) on Windows (tested with version 2.160).

**1. Get the data.** Download this repository, then put the nine Kaggle files in `data/raw/`. See [data/README.md](data/README.md).

**2. Install the packages.** Run these commands in the project folder:

```
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
```

If PowerShell blocks the second line, use Command Prompt instead. On Mac or Linux, use `source .venv/bin/activate`.

**3. Run the scripts in this order:**

```
python src/clean_data.py
python src/build_database.py
python src/eda.py
python src/case_study.py
python src/export_powerbi.py
```

Each script checks its results and stops if something is wrong.

**4. Open the dashboard.** Open `powerbi/olist_dashboard.pbip`, set **DataFolder** to the full path of your `data/powerbi` folder, and refresh. The [dashboard guide](docs/dashboard_guide.md#use-the-finished-project) shows each step. Total merchandise sales should be R$13,221,498.

## Documentation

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

## Limitations

- The data has no costs, so profit and financial impact cannot be calculated.
- The data covers about two years. There is only one complete November, so yearly patterns cannot be confirmed.
- Carrier names are not recorded, so the cause of the delays is unknown.
- The data ends in 2018. Check the results with current data before any decision.

## Data source and license

**Data:** [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), published by Olist on Kaggle under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). The data was cleaned and summarized for this project.

| Part of this repository | License |
|---|---|
| Original code: Python scripts (`src/`), SQL files (`sql/`), the Power BI project, DAX measures and theme (`powerbi/`), and `requirements.txt` | [MIT](LICENSE) |
| The Olist dataset and materials made from it: result tables and charts (`outputs/`), dashboard screenshots, and the reports in `docs/` | [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), non-commercial use only |

The MIT license does not apply to the data or to the results made from it.

This is an independent portfolio project. Olist did not request or review it.
