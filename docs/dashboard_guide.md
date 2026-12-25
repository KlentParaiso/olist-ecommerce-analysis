# Power BI Dashboard Guide

This guide has two parts:

- **Use the finished project:** open `powerbi/olist_dashboard.pbip`. See the next section.
- **Build it yourself:** follow steps 1 to 16 to learn how every part works.

**There is no PBIX file in this project.** The finished dashboard is a Power BI project (PBIP). You can save it as a PBIX file yourself. Section 5 says what was tested and what was not.

| File | What it is |
|---|---|
| `data/powerbi/` | 9 CSV files: 5 dimension tables and 4 fact tables |
| `powerbi/olist_dashboard.pbip` | **The finished dashboard. Open this file.** |
| `powerbi/olist_dashboard.Report/` | The three pages. Do not move or rename it. |
| `powerbi/olist_dashboard.SemanticModel/` | The tables, relationships and measures. Do not move or rename it. |
| `powerbi/measures.dax` | All 62 measures: 36 for metrics and labels, 11 for chart titles, 15 for the line under each KPI |
| `powerbi/theme.json` | Colours, fonts and table style |
| `docs/images/` | Previews of the three pages, to compare with your work |
| `src/export_powerbi.py` | Creates the CSV files again and checks them |
| `sql/06_dashboard_kpi_check.sql` | The correct KPI values, calculated with SQL |

---

## Use the finished project

### Open it

1. Double-click `powerbi/olist_dashboard.pbip`. It was tested with Power BI Desktop 2.161. An older version may not open it.
2. After a download from GitHub, the cards show `--`, because the data is not included. Create the CSV files first (see the [setup steps](../data/README.md#2-install-and-run-the-scripts)).
3. Set the data folder and refresh, as shown below. After you save, the numbers appear immediately the next time.

### Set the data folder

Power BI needs the full path of the CSV files. It does not support relative paths. The path is stored in **one** setting, so you change it only once.

1. Go to **Home > Transform data** (click the small arrow) **> Edit parameters**.
2. Change **DataFolder** to the full path of `data/powerbi` on your computer. For example: `D:\Projects\olist\data\powerbi`
3. Click **OK**, then **Apply changes** if Power BI asks.

You only need this when the project folder moves.

### Refresh it

1. If the CSV files changed, run `python src/export_powerbi.py` first.
2. Click **Home > Refresh**. If you see a yellow or gray bar with **Refresh now**, you can click that too.
3. Check that Merchandise sales is **R$13,221,498**.

### Save it as a PBIX file

A PBIX file is one single file with the report and the data. It is easier to send to other people.

1. Clear the filters and open page 1.
2. Go to **File > Save as** and choose a folder.
3. In **Save as type**, choose **Power BI file (*.pbix)**.
4. Name it `olist_dashboard.pbix` and click **Save**.

After this, Power BI works in the PBIX file. Later changes do not go into the PBIP project. Keep the PBIP project as your main version.

### Before you put changes on GitHub

PBIP files are text, so GitHub can show your changes. The `.gitignore` file keeps the saved data and your personal settings out of GitHub. The path in **DataFolder** will be visible, so check that it does not contain private information.

### Labels for metrics that use a fixed period

| On the page | What it means |
|---|---|
| **Sales growth, Feb-Jul 2018 vs 2017** | Always February to July 2018 against February to July 2017. It ignores the Year filter and clicks on a month. Region and State still change it. |
| **Repeat customers** | A customer is "repeat" if they have two or more orders in all years. The Year filter changes which customers are counted, but not their status. |
| **Sales from the top 10% of sellers** | The top 10% group is set from sales in all years. The Year filter changes which sales are counted, but not the group. |
| **Customer segments** (fixed groups) | The same: segments are set once from all orders. |
| **Seller groups** (fixed groups) | The same: groups are set once from all sales. |
| **"Sales in May-Jul 2018 were ..." and "Nov 2017, Feb 2018 and Mar 2018: ..."** | These two chart titles always use the same months. The line under the growth card does too. Region and State still change them. |

---

## 1. What you will build

| Page | Questions it answers |
|---|---|
| 1. Overview | How much was sold? Is it still growing? Which regions and categories sell the most? Where is service weak? |
| 2. Customers and products | Do customers come back? Are they satisfied? How much do sales depend on a few sellers? |
| 3. Delivery | Are orders on time? When and where are they late? Do late orders have lower scores? |

**Page 1**

![Preview of page 1](images/preview_page_1.png)

**Page 2**

![Preview of page 2](images/preview_page_2.png)

**Page 3**

![Preview of page 3](images/preview_page_3.png)

### Metric rules

| Metric | Rule |
|---|---|
| Sales | Product prices of delivered orders, in Brazilian reais (BRL). Freight is not included. Sales are not profit. |
| Average order value | Sales ÷ delivered orders |
| Unique customers | People (`customer_unique_id`) with at least one delivered order |
| Repeat customer | A person with two or more delivered orders |
| Late order | Delivered after the promised date. The promised day itself is on time. |
| Low score | 1 or 2 stars |
| Review score | One review per order. If an order has several reviews, the latest is used. |

### Incomplete periods

- **January 2017** starts on the 5th.
- **August 2018** has very few orders after the 21st, and no delivered orders after the 29th.
- These two months have a `*` in every monthly chart. They are gray in the sales chart.
- September to December 2016 has very few orders. The KPI cards include them. The monthly charts do not.
- Do not compare the full years 2017 and 2018. The growth card compares February to July, the only months that are complete in both years.

---

## 2. Build the data model

### Step 1. Create the file

1. Open Power BI Desktop and choose **Blank report**.
2. Go to **File > Options and settings > Options**.
3. Under **Current file > Data load**, turn off:
   - **Auto date/time** (we have our own date table)
   - **Autodetect new relationships after data is loaded** (we create them ourselves)
4. Save the file as `powerbi/my_dashboard.pbix`. Use a different name from the finished project. Save often.

### Step 2. Import the CSV files

1. Go to **Home > Get data > Text/CSV**.
2. Choose `data/powerbi/dim_date.csv`.
3. Check **File origin** = `65001: Unicode (UTF-8)` and **Delimiter** = `Comma`.
4. Click **Transform Data**. The Power Query window opens.
5. In Power Query, use **New Source > Text/CSV** to add these files in the same way: `dim_customer`, `dim_location`, `dim_product`, `dim_seller`, `fact_orders`, `fact_order_items`, `fact_seller_orders`.

The table names must be the same as the file names. The measures use these names.

`fact_payments` is optional. The three pages do not use it.

### Step 3. Check the data types

Power BI guesses the types, and some guesses can be wrong. Click the icon next to each column name to change a type. If Power BI asks, choose **Replace current**.

| Type | Columns |
|---|---|
| **Date** | `date_key`, `purchase_date` |
| **Decimal number** | `price`, `freight_value`, `merchandise_value`, `delivery_days` |
| **Whole number** | `year`, `month_number`, `month_sort`, `delivered_orders`, `recency_days`, `days_after_promise`, `review_score`, `order_item_id`, `missed_shipping_limit`, all columns that start with `is_`, all columns that end with `_sort` |
| **Text** | Everything else, such as IDs, `location_key` and `month_label` |

**Check `month_label` carefully.** Power BI may read "Jan 17" as 17 January. It must be **Text**.

If numbers look wrong (for example, 5890 and not 58.90), your computer uses a comma for decimals. Right-click the column, choose **Change Type > Using Locale**, and select **English (United States)**.

Click **Close & Apply**. Check the row counts in **Table view**:

| Table | Rows | Table | Rows |
|---|---:|---|---:|
| dim_date | 1,096 | fact_orders | 99,441 |
| dim_customer | 96,096 | fact_order_items | 112,650 |
| dim_location | 15,034 | fact_seller_orders | 100,010 |
| dim_product | 32,951 | fact_payments (optional) | 103,886 |
| dim_seller | 3,095 | | |

### Step 4. Create a table for the measures

1. Go to **Home > Enter data**.
2. Name the table `_Measures` (with the underscore). Leave the column as it is.
3. Click **Load**.

### Step 5. Create the relationships

Open **Model view**. Go to **Home > Manage relationships > New relationship**. Create these 12 relationships:

| # | From (one side) | To (many side) |
|---|---|---|
| 1 | dim_date[date_key] | fact_orders[purchase_date] |
| 2 | dim_date[date_key] | fact_order_items[purchase_date] |
| 3 | dim_date[date_key] | fact_seller_orders[purchase_date] |
| 4 | dim_customer[customer_unique_id] | fact_orders[customer_unique_id] |
| 5 | dim_customer[customer_unique_id] | fact_order_items[customer_unique_id] |
| 6 | dim_customer[customer_unique_id] | fact_seller_orders[customer_unique_id] |
| 7 | dim_location[location_key] | fact_orders[location_key] |
| 8 | dim_location[location_key] | fact_order_items[location_key] |
| 9 | dim_location[location_key] | fact_seller_orders[location_key] |
| 10 | dim_product[product_id] | fact_order_items[product_id] |
| 11 | dim_seller[seller_id] | fact_order_items[seller_id] |
| 12 | dim_seller[seller_id] | fact_seller_orders[seller_id] |

Use the same settings for all of them:

- **Cardinality:** One to many (1:*)
- **Cross-filter direction:** Single
- **Make this relationship active:** on

If you imported `fact_payments`, connect it to `dim_date`, `dim_customer` and `dim_location` in the same way. The finished project includes it, so it has 15 relationships.

**How filters move.** A filter goes from a dimension table to the fact tables, never back. For example, if you choose a region, it filters orders, order items and seller orders.

**Do not connect fact tables to each other, and do not use "Both" directions.** This can count the same sale more than once.

`dim_product` has no link to `fact_orders`, because one order can have several products. The review measures solve this with the DAX function `TREATAS`.

### Step 6. Date table, sorting and hidden columns

**Date table:** select `dim_date`, go to **Table tools > Mark as date table**, and choose `date_key`.

**Sorting:** select the column in the Data pane, then go to **Column tools > Sort by column**.

| Table | Column | Sort by |
|---|---|---|
| dim_date | month_name | month_number |
| dim_date | month_label | month_sort |
| dim_customer | rfm_segment | rfm_segment_sort |
| dim_seller | seller_group | seller_group_sort |
| fact_orders | delivery_timing | delivery_timing_sort |

Without this, months appear in alphabetical order.

**No automatic sums:** for `year` and `review_score`, set **Column tools > Summarization** to **Don't summarize**.

**Hide columns (optional):** in Model view, hide the ID, key and `_sort` columns. They still work, but the field list is shorter.

### Step 7. Add the measures

1. Open **DAX query view** (left side of the window).
2. Open `powerbi/measures.dax` in a text editor. Copy everything and paste it into the query window.
3. Click **Run**. A table with 23 KPIs appears. Compare it with step 15.
4. Click **Update model with changes**. This adds the 62 measures to `_Measures`.
5. In the Data pane, delete or hide the empty column in `_Measures`.

If this option is not available, add the measures one by one with **New measure**. Copy only the name in the square brackets and the formula after it. For example: `Total Orders = CALCULATE ( ... )`.

### Step 8. Set the number formats

Select a measure and use **Measure tools**. For a custom format, type it in the **Format** box.

| Format | Measures |
|---|---|
| `"R$"#,##0` | Total Sales |
| `"R$"#,##0.00` | Average Order Value |
| `+0.0%;-0.0%` | Sales Growth Feb-Jul |
| `0.0%` | All other measures with "Rate" or "Share" in the name |
| `#,##0` | Total Orders, Unique Customers, Repeat Customers, Reviewed Orders, Active Sellers, Measured Deliveries, Late Orders, Seller Measured Orders |
| `0.00` | Average Review Score, Category Review Score, Seller Review Score |
| `0.0` | Average Delivery Days, Median Delivery Days, Average Days Early |
| No format | Data Period, Month Colour, the 11 Takeaway measures and the 15 Context measures |

Type "R$" yourself. The automatic currency option may use your own country's currency.

---

## 3. Build the pages

### Step 9. Theme and canvas

1. Open **Report view**.
2. Go to **View > Themes > Browse for themes** and choose `powerbi/theme.json`.
3. Click an empty area. In the **Format** pane, under **Canvas settings**, set **Type** to **16:9**. The size is 1280 × 720.
4. Rename the page to `Overview`.

The theme sets the white page, the Segoe UI font, the title and table styles, and turns off borders, shadows and round corners. You do not need to set these again.

| Colour | Code | Used for |
|---|---|---|
| Near-black | `#24211E` | Titles and numbers |
| Warm gray | `#625C55` | Labels, subtitles and notes |
| Deep green | `#1D523C` | Main bars, the active page and the Clear filters link |
| Light green | `#8FAE9C` | Months that are not part of the comparison |
| Orange | `#C1560B` | Weak results only: late deliveries, low scores and missed limits |
| Gray | `#CFCAC3` | Second bar, 3-star reviews and incomplete months |
| Light gray | `#F5F3F0` | Filter boxes |
| Line gray | `#DEDAD4` | Thin lines between sections |

**The orange rules are the same on every page:** 10% or more of orders late, a review score below 4.00, or 20% or more of orders shipped after the limit.

**How to set an exact position:** select a visual, then open **Format > General > Properties**. Type **Width** and **Height** under Size, and **Horizontal** and **Vertical** under Position. In this guide, X = Horizontal and Y = Vertical.

**Cannot find a setting?** Use the search box at the top of the Format pane. Names can change a little between Power BI versions.

### Step 10. Header, filters and notes (same on every page)

Build these once on page 1. Every page uses the same left and right margins: X = 32 and X = 1248.

| # | Visual | X | Y | Width | Height | Content |
|---|---|---:|---:|---:|---:|---|
| A | Text box | 32 | 11 | 420 | 20 | `Olist marketplace report` |
| B | 3 buttons | 910, 1000, 1170 | 6 | 90, 170, 78 | 28 | Page tabs: `Overview`, `Customers and products`, `Delivery` |
| C | Rectangle | 8 to the right of the active tab | 35 | 16 less than the tab | 3 | Line under the active tab |
| D | Rectangle | 32 | 38 | 1216 | 1 | Line under the tabs |
| E | Text box | 32 | 50 | 660 | 32 | The question of the page |
| F | Card | 20 | 78 | 660 | 26 | `Data Period` |
| G | Slicer | 712 | 50 | 110 | 50 | `dim_date[year]` |
| H | Slicer | 834 | 50 | 134 | 50 | `dim_location[region]` |
| I | Slicer | 980 | 50 | 172 | 50 | `dim_location[state_name]` |
| J | Button | 1172 | 74 | 76 | 24 | Clear filters |
| K | 2 rectangles | 32 | 107 and 199 | 1216 | 1 | Lines above and below the KPIs |
| L | Card | 20 | 116 | 1240 | 62 | 5 KPIs of the page |
| M | Card | 20 | 168 | 1240 | 26 | The 5 Context measures, one under each KPI |
| N | Rectangle | 32 | 680 | 1216 | 1 | Line above the notes |
| O | Text box | 32 | 685 | 1216 | 32 | Notes of the page, in two lines |

Settings:

- **A:** Segoe UI Semibold, 9.5 pt, `#24211E`. **E:** the same font, 15 pt.
- **B:**
  - **Insert > Buttons > Blank**. Text 9.5 pt, `#625C55`. The active page: Segoe UI Semibold, `#1D523C`.
  - Turn on **Action**. Type: **Page navigation**. Destination: the page with the same name.
- **C:** fill `#1D523C`.
- **F and M:** value font Segoe UI, 9 pt, `#625C55`, left. Label, background and border: off.
- **G, H, I:**
  - Slicer settings > Style: **Dropdown**.
  - Slicer header: on, `#625C55`, 8 pt. Rename the fields to `Year`, `Region` and `State`.
  - Values: 9 pt, `#24211E`, background `#F5F3F0`.
- **J:**
  - **Insert > Buttons > Clear all slicers**.
  - Button text: `Clear filters`, Segoe UI Semibold, 9.5 pt, `#1D523C`, right. Icon, border and fill: off.
- **D, K, N:** **Insert > Shapes > Rectangle**. Fill `#DEDAD4`, border off. The line above the KPIs is `#24211E`.
- **L:**
  - Use the **Card** visual that can hold several fields. Some versions call it **Card (new)**.
  - Layout: 5 columns, space between cards 0.
  - Values: Segoe UI Semibold, 20 pt, `#24211E`, left. **Display units: None**, so you see 96,478 and not 96K.
  - Label: above the value, 9 pt, `#625C55`, left.
  - Card background and border: off.
  - L must be in front of M, or M covers the bottom of the numbers: **Format > Bring forward**.
- **O:** Segoe UI, 8 pt, `#625C55`.

In Power BI Desktop, hold **Ctrl** when you click a page tab or Clear filters.

To rename a field only in a visual, double-click its name in the **Build visual** pane.

**Chart titles:** every chart title is a result, not a description. It comes from a Takeaway measure:

1. Select the chart and open **Format > General > Title**.
2. Click **fx** next to the text. Choose **Field value** and the measure named in the steps below.
3. Turn on **Subtitle** and type the text from the steps below. It says what is measured and in which unit.

The titles change with the three filters. If there are too few orders to compare, the title says so.

**Colour rules:** for a bar chart, open **Bars** (or **Columns**) **> Color > fx** and choose **Rules**. For a table, open **Cell elements**, choose the column, and turn on **Font color**.

### Step 11. Page 1: Overview

**Question (E):** `Are sales still growing, and where is service weak?`

**KPI cards (L and M):** add the measures in this order.

| Measure | Rename to | Expected value | Context measure (M) |
|---|---|---:|---|
| Total Sales | Merchandise sales | R$13,221,498 | Context Sales |
| Total Orders | Delivered orders | 96,478 | Context Orders |
| Sales Growth Feb-Jul | Sales growth, Feb-Jul 2018 vs 2017 | +134.4% | Context Growth |
| On-Time Delivery Rate | Delivered on time | 93.2% | Context On Time |
| Average Review Score | Average review score (1 to 5) | 4.16 | Context Review |

**Charts and lines:**

| Visual | Type | X | Y | Width | Height |
|---|---|---:|---:|---:|---:|
| Monthly sales | Stacked column chart | 32 | 206 | 836 | 250 |
| Line | Rectangle | 32 | 463 | 836 | 1 |
| Regions | Table | 32 | 472 | 836 | 206 |
| Line | Rectangle | 884 | 206 | 1 | 464 |
| Top categories | Clustered bar chart | 900 | 206 | 348 | 468 |

**Monthly sales**
- X-axis: `dim_date[month_label]`, 7.3 pt. Y-axis: `Total Sales`. Tooltips: `Total Orders`, `Average Order Value`.
- Title: `Takeaway Recent Sales`. Subtitle: `Merchandise sales per month, R$ thousand. Dark bars are the six months compared. Gray bars with * are incomplete months.`
- Filter on this visual: `is_trend_period` is 1.
- Sort: … menu > Sort axis > `month_label`, ascending.
- Data labels: on, 8 pt, outside end, display units Thousands, 0 decimals. Y-axis: off.
- Column colour: **fx > Field value > Month Colour**.

**Regions**
- Columns: `region` (Customer region), `Total Sales` (Sales), `Region Share of Sales` (Share of sales), `Total Orders` (Orders), `Average Order Value` (Average order), `Late Delivery Rate` (Late rate), `Average Review Score` (Review score).
- Title: `Takeaway Top Region`. Subtitle: `Sales and service by customer region. Orange = 10% or more of orders late, or a review score below 4.00.`
- Late rate: font colour rule, orange at 0.1 or more. Review score: font colour rule, orange below 3.995. This is the same as below 4.00 after rounding.
- Totals: on, label `All regions`. Sort by Sales, descending.
- Column widths: 180, 125, 110, 95, 115, 90, 100. Align the number columns to the right, and apply it to the header too.

**Top categories**
- Y-axis: `dim_product[category]`. X-axis: `Total Sales`. Tooltips: `Category Share of Sales`, `Total Orders`.
- Title: `Takeaway Top Categories`. Subtitle: `Merchandise sales by product category, in R$`.
- Filter on `category`: **Top N**, Top 10, by value `Total Sales`.
- Data labels: on, outside end, display units Auto, 2 decimals. X-axis: off. Sort by `Total Sales`, descending.

**Notes (O):**
> Sales are product prices of delivered orders, without freight. They are not profit. Late = delivered after the promised date. Growth and the May-Jul comparison use fixed months and ignore the Year filter.
>
> \* January 2017 starts on the 5th; August 2018 has very few orders after the 21st. Source: Brazilian E-Commerce Public Dataset by Olist, Kaggle (CC BY-NC-SA 4.0).

**Create the other pages:** when page 1 is ready, right-click its tab and choose **Duplicate page** twice. On the copies, delete the charts and the two lines between them. Change the question, the active tab and the notes, and replace the KPI fields. If Power BI asks to sync the slicers, choose **Sync**.

### Step 12. Page 2: Customers and products

**Question (E):** `Do customers come back, and are they satisfied?`

**KPI cards (L and M):**

| Measure | Rename to | Expected value | Context measure (M) |
|---|---|---:|---|
| Repeat Customer Rate | Repeat customers | 3.0% | Context Repeat |
| Average Review Score | Average review score (1 to 5) | 4.16 | Context Reviews |
| Low Score Share | Low scores (1 or 2 stars) | 12.8% | Context Low Scores |
| Active Sellers | Sellers with a delivered order | 2,970 | Context Sellers |
| Top 10% Seller Share | Sales from the top 10% of sellers | 67.1% | Context Top Sellers |

**Charts and lines:**

| Visual | Type | X | Y | Width | Height |
|---|---|---:|---:|---:|---:|
| Customer segments | Clustered bar chart | 32 | 206 | 496 | 272 |
| Line | Rectangle | 32 | 484 | 496 | 1 |
| Review scores | Stacked column chart | 32 | 493 | 236 | 185 |
| Line | Rectangle | 282 | 493 | 1 | 177 |
| Seller groups | Clustered bar chart | 298 | 493 | 230 | 185 |
| Line | Rectangle | 544 | 206 | 1 | 464 |
| Categories | Table | 560 | 206 | 688 | 470 |

**Customer segments**
- Y-axis: `dim_customer[rfm_segment]`, maximum width 48%. X-axis: `Segment Share of Customers` (rename to `Share of customers`) and `Segment Share of Sales` (rename to `Share of sales`).
- Title: `Takeaway Segments`. Subtitle: `% of customers and % of sales by customer segment`.
- Colours: customers `#CFCAC3`, sales `#1D523C`. Data labels: on, 8 pt, 1 decimal. X-axis: off. Legend: top. Sort by `rfm_segment`, ascending.

**Review scores**
- X-axis: `fact_orders[review_score]`, type **Categorical**. Y-axis: `Score Share of Reviews`, axis off. Tooltips: `Reviewed Orders`.
- Title: `Takeaway Scores`. Subtitle: `% of reviewed orders, by stars`. Data labels: on, 1 decimal.
- Colour rule on `Average Review Score`: below 2.5 orange, below 3.5 gray, 3.5 or more deep green.
- Filter on this visual: `Reviewed Orders` is greater than or equal to 1. Sort by `review_score`, ascending.

**Seller groups**
- Y-axis: `dim_seller[seller_group]`, maximum width 45%. X-axis: `Seller Group Share of Sales`, axis off. Tooltips: `Active Sellers`, `Total Sales`.
- Title: `Takeaway Seller Groups`. Subtitle: `% of sales, by rank of the seller`. Data labels: on, 1 decimal. Sort by `seller_group`, ascending.

**Categories**
- Columns: `category` (Product category), `Total Sales` (Sales), `Category Share of Sales` (Share of sales), `Total Orders` (Orders), `Category Review Score` (Review score).
- Title: `Takeaway Low Categories`. Subtitle: `Orange = review score below 4.00. Scores need at least 100 reviewed orders.`
- Filter on this visual: `Total Orders` is greater than or equal to 1.
- Review score: font colour rule, orange below 3.995.
- Totals: off. An order with two categories is in two rows, so the rows do not add up to the order total.
- Column widths: 238, 120, 115, 85, 105. Align the number columns to the right. Sort by Sales, descending.

**Notes (O):**
> Repeat status, customer segments and seller groups are fixed: they use all orders in the data. The Year filter changes which orders are counted, but not these groups. High value = the 40% of customers who spent most.
>
> An order with two categories is in two rows of the table. Source: Brazilian E-Commerce Public Dataset by Olist, Kaggle (CC BY-NC-SA 4.0).

**How to read the customer segments**

| Part | Meaning |
|---|---|
| Repeat / One order | Two or more delivered orders / only one |
| Recent | Last order is in the newest 40% of customers |
| High value | Total spending is in the highest 40% of customers |

These are our own RFM rules (recency, frequency and monetary value) for this project. They are not an Olist standard. 97% of customers have only one order, so the usual frequency score is not useful here.

### Step 13. Page 3: Delivery

**Question (E):** `When and where are deliveries late?`

**KPI cards (L and M):**

| Measure | Rename to | Expected value | Context measure (M) |
|---|---|---:|---|
| On-Time Delivery Rate | Delivered on time | 93.2% | Context Deliveries |
| Late Orders | Late orders | 6,534 | Context Late Rate |
| Average Delivery Days | Average delivery time (days) | 12.6 | Context Median Days |
| Average Days Early | Average days early | 11.9 | Context Days Early |
| Missed Shipping Limit Rate | Shipped after the seller's limit | 9.1% | Context Shipping Limit |

**Charts and lines:**

| Visual | Type | X | Y | Width | Height |
|---|---|---:|---:|---:|---:|
| Late rate by month | Line and clustered column chart | 32 | 206 | 836 | 206 |
| Late rate by region | Clustered bar chart | 900 | 206 | 348 | 206 |
| Line | Rectangle | 884 | 206 | 1 | 464 |
| 2 lines | Rectangle | 32 and 900 | 419 | 836 and 348 | 1 |
| Seller table | Table | 32 | 428 | 836 | 248 |
| Score by delivery timing | Clustered bar chart | 900 | 428 | 348 | 248 |

**Late rate by month**
- X-axis: `dim_date[month_label]`, 7.3 pt. Column y-axis: `Late Delivery Rate` (rename to `Late rate`). Line y-axis: `Late Rate, All Months Shown` (rename to `All months shown`). Tooltips: `Late Orders`, `Measured Deliveries`.
- Title: `Takeaway Peak Months`. Subtitle: `% of orders late, by month of purchase. Orange = 10% or more. Dashed line = overall rate. * = incomplete month.`
- Filter on this visual: `is_trend_period` is 1. Sort by `month_label`, ascending.
- Column colour rule on `Late Delivery Rate`: 0.1 or more orange, below 0.1 deep green.
- Line: `#625C55`, dashed, width 1, no markers.
- Data labels: on for the columns, 8 pt, 1 decimal. Off for the line. Y-axis: minimum 0, then off. Secondary y-axis and legend: off.

**Late rate by region**
- Y-axis: `dim_location[region]`. X-axis: `Late Delivery Rate`, axis off. Tooltips: `Measured Deliveries`, `Average Delivery Days`.
- Title: `Takeaway Late Region`. Subtitle: `% of orders late, by customer region. Orange = 10% or more.`
- Colour rule: the same as the monthly chart. Data labels: on, 1 decimal. Sort by late rate, descending.

**Seller table**
- Columns: `seller_label` (Seller), `seller_state_code` (State), `Seller Measured Orders` (Orders), `Seller Late Rate` (Late rate), `Missed Shipping Limit Rate` (Shipped after limit), `Seller Review Score` (Review score).
- Title: `Takeaway Late Sellers`. Subtitle: `Sellers with 50 or more orders. Orange = 20% or more shipped after the limit, or a review score below 4.00.`
- Filter on this visual: `Seller Measured Orders` is greater than or equal to 50. Small sellers can have extreme rates by chance.
- Shipped after limit: font colour rule, orange at 0.2 or more. Review score: font colour rule, orange below 3.995.
- Column widths: 230, 80, 110, 110, 150, 125. Align the number columns to the right.
- Totals: off. Sort by Late rate, descending.

**Score by delivery timing**
- Y-axis: `fact_orders[delivery_timing]`. X-axis: `Average Review Score`. Tooltips: `Reviewed Orders`.
- Title: `Takeaway Timing`. Subtitle: `Average review score by days early or late. Orange = late.`
- Colour rule on `Late Delivery Rate`: 0.5 or more orange, below 0.5 deep green. Every group is either all late or all on time.
- Filter on this visual: `Measured Deliveries` is greater than or equal to 1.
- X-axis: set the minimum to 0, then turn the axis off. Data labels: on, 2 decimals. Sort by `delivery_timing`, ascending.

**Notes (O):**
> Late = delivered after the promised date. 8 delivered orders have no delivery date and are not included. The peak months in the first title are fixed and ignore the Year filter.
>
> Late orders have lower scores, but this does not prove that lateness is the cause. Source: Brazilian E-Commerce Public Dataset by Olist, Kaggle (CC BY-NC-SA 4.0).

---

## 4. Finish and check

### Step 14. Sync the filters

1. Go to **View > Sync slicers**.
2. Select the Year slicer. Tick **Sync** and **Visible** for all three pages.
3. Do the same for Region and State.

Test it: choose 2018 on page 1, then open page 3. The Year filter must also show 2018.

**What happens when you click a chart:**

| You click | It changes | It does not change |
|---|---|---|
| A month or a region | Everything on the page | Sales growth ignores the month and the year |
| A category | Sales, orders, customers, reviews | Delivery results |
| An RFM segment | Everything on the page | |
| A seller group | Sales and review results | |
| A review score | Review results | Sales, RFM and seller charts |
| A delivery timing bar | Order delivery KPIs, month and region charts | Seller table and shipping-limit KPI |
| A seller in the table | Shipping-limit KPI | Other delivery results |

### Step 15. Check the KPIs against SQL

Clear all filters. Your values must match this table. The SQL is in `sql/06_dashboard_kpi_check.sql`.

| KPI | SQL value | Dashboard shows |
|---|---:|---:|
| Total Sales | 13,221,498.11 | R$13,221,498 |
| Total Orders | 96,478 | 96,478 |
| Unique Customers | 93,358 | 93,358 |
| Average Order Value | 137.0416 | R$137.04 |
| Sales Growth Feb-Jul | 1.34422 | +134.4% |
| Repeat Customers | 2,801 | 2,801 |
| Repeat Customer Rate | 0.03000 | 3.0% |
| Repeat Rate Different Days | 0.02158 | 2.2% |
| Reviewed Orders | 95,832 | 95,832 |
| Average Review Score | 4.1559 | 4.16 |
| Low Score Share | 0.12807 | 12.8% |
| Active Sellers | 2,970 | 2,970 |
| Top 10% Seller Share | 0.67111 | 67.1% |
| Measured Deliveries | 96,470 | 96,470 |
| Late Orders | 6,534 | 6,534 |
| Late Delivery Rate | 0.06773 | 6.8% |
| On-Time Delivery Rate | 0.93227 | 93.2% |
| Average Delivery Days | 12.5582 | 12.6 |
| Median Delivery Days | 10.22 | 10.2 |
| Average Days Early | 11.8759 | 11.9 |
| Missed Shipping Limit Rate | 0.09112 | 9.1% |
| Late Rate, Limit Missed | 0.20926 | 20.9% |
| Late Rate, Limit Met | 0.05448 | 5.4% |

Then check that the filters work. Choose **Year = 2017** and **Region = Northeast**:

| KPI | Expected value |
|---|---:|
| Merchandise sales | R$706,771 |
| Delivered orders | 4,346 |
| Unique customers (in the line under Delivered orders) | 4,233 |
| Average review score | 3.99 |
| Delivered on time | 89.0% |

### Step 16. Save and share

1. Clear the filters, open page 1 and save the PBIX file.
2. Take one screenshot of each page for your GitHub README.
3. Check the PBIX size before you upload it. GitHub does not accept files over 100 MB.

### If something looks wrong

| Problem | What to check |
|---|---|
| Months are in the wrong order | Step 6: sort `month_label` by `month_sort`. Then sort the chart by `month_label`. |
| `month_label` shows dates | Step 3: change the type to Text |
| Every bar has the same value | Step 5: a relationship is missing |
| A measure shows an error | Table names must be the same as the file names |
| Sales are too high | Check that the relationship direction is Single. Use the measures, not the raw columns. |
| KPI cards show 96K | Step 10: set Display units to None |
| Monthly chart is empty | Year = 2016 is selected. The monthly charts start in 2017. |
| Power BI cannot find the CSV files | The folder moved. In the finished project, change **DataFolder** (see "Set the data folder"). In your own file, go to **Transform data > Data source settings**. |
| The cards show `--` | The data is not loaded yet. Click **Refresh now**. |
| Clear filters does nothing | In Power BI Desktop, hold **Ctrl** when you click the button. |

---

## 5. What was tested

The data model was tested in Power BI Desktop 2.160. In December 2026 the pages were redesigned and tested again in version 2.161. The redesign did not change the formula of any metric.

**After the redesign (version 2.161)**

| Test | Result |
|---|---|
| Open the project and load the data | All three pages open without errors |
| 23 KPIs against SQL (step 15) | All match |
| Chart titles and the lines under the KPIs against Python | 324 sentences compared with 12 filter choices, all match. One choice had no orders at all. |
| Year, Region and State filters | Clicked on the page. The other pages use the same choice. With 2017 and Northeast, the cards on page 1 match step 15. |
| Page tabs and Clear filters (Ctrl + click) | All three tabs open the right page. Clear filters sets everything back to "All". |
| Click a region bar on page 3 | The cards change. A second click undoes it. |
| A choice with no orders (Acre, 2016) | No chart title is empty. Most titles say that there is nothing to compare, and two show 0.0% of sales. |
| Layout | No cut text on the three pages with no filter, with Central-West and with Acre |

**Before the redesign (version 2.160)**

| Test | Result |
|---|---|
| Save, close and open again | Opens with the data. No refresh needed. |
| Data model | 15 active relationships, all in a single direction |
| All KPIs and chart values against SQL | 1,667 values compared, all match |
| State filter | Checked with the small state of Acre |
| Clear filters button (Ctrl + click) | All filters go back to "All" |
| Click a category on page 2 and a month on page 3 | The cards and charts change |
| Fixed-period growth card | It does not change with the Year filter |
| Project in another folder | Works after changing only DataFolder in the project file |

The first test found one mistake, which is now fixed. "Late Rate, Limit Met" first counted blank values as zero, because `= 0` in DAX also matches blanks. The measure now uses `== 0`.

**Not tested:**
- Saving the project as a PBIX file and opening it again
- Changing **DataFolder** in the Edit parameters window. The test changed it in the project file.
- Every chart and every small state. With a very small state, the seller table can be empty, because no seller has 50 orders there.
- Other computers and screen sizes
- The Power BI Service. There is no phone layout.
- Steps 1 to 16 were not clicked by hand. Some menu names may be a little different on your screen.

## 6. Limits of the dashboard

- The data is from 2016 to 2018. It does not show the current business.
- RFM segments, repeat flags and seller groups are fixed. They always use the full data period.
- A repeat rate for one year is not a fair trend. Older customers had more time to buy again.
- "Late" uses the promised date that Olist gave the customer, not a fixed number of days.
- Late orders have lower scores, but this does not prove that lateness causes every low score.
- The seller shipping limit is checked only for orders with one seller and correct dates (95,032 orders).
- The data has no costs, so the dashboard cannot show profit.
