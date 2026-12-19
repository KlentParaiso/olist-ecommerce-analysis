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
| `powerbi/measures.dax` | All 45 measures: 36 for metrics and labels, 9 for takeaway sentences |
| `powerbi/theme.json` | Colours, fonts and table style |
| `docs/images/` | Previews of the three pages, to compare with your work |
| `src/export_powerbi.py` | Creates the CSV files again and checks them |
| `sql/06_dashboard_kpi_check.sql` | The correct KPI values, calculated with SQL |

---

## Use the finished project

### Open it

1. Double-click `powerbi/olist_dashboard.pbip`. It was tested with Power BI Desktop 2.160. An older version may not open it.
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
3. Check that Total merchandise sales is **R$13,221,498**.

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
| **Repeat customers (all-time status)** | A customer is "repeat" if they have two or more orders in all years. The Year filter changes which customers are counted, but not their status. |
| **Top 10% seller share (all-time)** | The top 10% group is set from sales in all years. The Year filter changes which sales are counted, but not the group. |
| **Customer segments** (fixed groups) | The same: segments are set once from all orders. |
| **Share of sales by seller group** (fixed groups) | The same: groups are set once from all sales. |
| **"May-Jul 2018 was ..." and "Nov 2017, Feb 2018 and Mar 2018 had ..."** | These two sentences always use the same months. Region and State still change them. |

---

## 1. What you will build

| Page | Questions it answers |
|---|---|
| 1. Executive Overview | How much was sold? Is it growing? Which regions and categories sell the most? |
| 2. Customer & Product Analytics | Do customers come back? Are they satisfied? How much do sales depend on a few sellers? |
| 3. Delivery & Operational Performance | Are orders on time? When and where are they late? Do late orders have lower scores? |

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
4. Click **Update model with changes**. This adds the 45 measures to `_Measures`.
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
| No format | Data Period, Month Colour and the 9 Takeaway measures |

Type "R$" yourself. The automatic currency option may use your own country's currency.

---

## 3. Build the pages

### Step 9. Theme and canvas

1. Open **Report view**.
2. Go to **View > Themes > Browse for themes** and choose `powerbi/theme.json`.
3. Click an empty area. In the **Format** pane, under **Canvas settings**, set **Type** to **16:9**. The size is 1280 × 720.
4. Rename the page to `Executive Overview`.

The theme sets the white page, the Segoe UI font, the title and table styles, and turns off borders, shadows and round corners. You do not need to set these again.

| Colour | Code | Used for |
|---|---|---|
| Charcoal | `#182230` | Titles and numbers |
| Slate | `#526070` | Labels, takeaways and notes |
| Teal | `#087F8C` | Main bars |
| Red | `#B42318` | Weak results only: late deliveries, low scores and missed limits |
| Gray | `#AAB7C4` | Second bar and 3-star reviews |
| Pale gray | `#CBD5E1` | Incomplete months |
| Light gray | `#F1F5F9` | Filter boxes and table headers |
| Line gray | `#D8DFE7` | Thin lines between sections |

**How to set an exact position:** select a visual, then open **Format > General > Properties**. Type **Width** and **Height** under Size, and **Horizontal** and **Vertical** under Position. In this guide, X = Horizontal and Y = Vertical.

**Cannot find a setting?** Use the search box at the top of the Format pane. Names can change a little between Power BI versions.

### Step 10. Header, filters and notes (same on every page)

Build these once on page 1. Every page uses the same left and right margins: X = 32 and X = 1248.

| # | Visual | X | Y | Width | Height | Content |
|---|---|---:|---:|---:|---:|---|
| A | Text box | 32 | 11 | 560 | 36 | Page title |
| B | Card | 20 | 42 | 560 | 28 | `Data Period` |
| C | Slicer | 704 | 13 | 110 | 52 | `dim_date[year]` |
| D | Slicer | 826 | 13 | 134 | 52 | `dim_location[region]` |
| E | Slicer | 972 | 13 | 172 | 52 | `dim_location[state_name]` |
| F | Button | 1160 | 35 | 88 | 26 | Clear filters |
| G | Rectangle | 32 | 76 | 1216 | 1 | Line under the header |
| H | Card | 20 | 84 | 1240 | 68 | 5 KPIs of the page |
| I | 4 rectangles | 268, 516, 764, 1012 | 94 | 1 | 48 | Lines between the KPIs |
| J | Rectangle | 32 | 160 | 1216 | 1 | Line under the KPIs |
| K | Text box | 32 | 690 | 1216 | 18 | Notes of the page |

Settings:

- **A:** Segoe UI Semibold, 17 pt, `#182230`.
- **B:** value font Segoe UI, 9 pt, `#526070`, left. Display units: None. Label, card background and card border: off.
- **C, D, E:**
  - Slicer settings > Style: **Dropdown**.
  - Slicer header: on, `#526070`, 8 pt. Rename the fields to `Year`, `Region` and `State`.
  - Values: 9 pt, `#182230`, background `#F1F5F9`.
- **F:**
  - **Insert > Buttons > Clear all slicers**.
  - Button text: `Clear filters`, Segoe UI Semibold, 9 pt, `#087F8C`, right. Icon, border and fill: off.
  - Hold **Ctrl** when you click the button in Power BI Desktop.
- **G, I, J:** **Insert > Shapes > Rectangle**. Fill `#D8DFE7`, border off.
- **H:**
  - Use the **Card** visual that can hold several fields. Some versions call it **Card (new)**.
  - Layout: 5 columns, space between cards 0.
  - Values: Segoe UI Semibold, 20 pt, `#182230`, left. **Display units: None**, so you see 96,478 and not 96K.
  - Label: above the value, 9 pt, `#526070`, left.
  - Card background and border: off.
- **K:** Segoe UI, 8 pt, `#526070`.

To rename a field only in a visual, double-click its name in the **Build visual** pane.

**Takeaways:** most charts have one sentence under the title. It comes from a measure:

1. Select the chart and open **Format > General > Title > Subtitle**.
2. Click **fx** next to the text. Choose **Field value** and the measure named in the steps below.

The sentences change with the three filters. They do not change when you click a bar. If there are too few orders to compare, the sentence says so.

**Colour rules:** for a bar chart, open **Bars** (or **Columns**) **> Color > fx** and choose **Rules**. For a table, open **Cell elements**, choose the column, and turn on **Font color** or **Data bars**.

### Step 11. Page 1: Executive Overview

**KPI card (H):** add the measures in this order.

| Measure | Rename to | Expected value |
|---|---|---:|
| Total Sales | Merchandise sales | R$13,221,498 |
| Total Orders | Delivered orders | 96,478 |
| Unique Customers | Unique customers | 93,358 |
| Average Order Value | Average order value | R$137.04 |
| Sales Growth Feb-Jul | Sales growth, Feb-Jul 2018 vs 2017 | +134.4% |

**Charts and lines:**

| Visual | Type | X | Y | Width | Height |
|---|---|---:|---:|---:|---:|
| Monthly sales | Stacked column chart | 32 | 174 | 846 | 276 |
| Line | Rectangle | 32 | 464 | 846 | 1 |
| Sales by region | Stacked bar chart | 32 | 478 | 846 | 200 |
| Line | Rectangle | 893 | 174 | 1 | 502 |
| Top categories | Stacked bar chart | 908 | 174 | 340 | 504 |

**Monthly sales**
- X-axis: `dim_date[month_label]`, 7.8 pt. Y-axis: `Total Sales`, 8 pt, 1 decimal. Tooltips: `Total Orders`, `Average Order Value`.
- Title: `Monthly merchandise sales (BRL)`. Subtitle: `Takeaway Recent Sales`.
- Filter on this visual: `is_trend_period` is 1.
- Sort: … menu > Sort axis > `month_label`, ascending. Data labels: off.
- Column colour: **fx > Field value > Month Colour**.

**Sales by region**
- Y-axis: `dim_location[region]`. X-axis: `Total Sales`. Tooltips: `Region Share of Sales`, `Total Orders`.
- Title: `Sales by customer region (BRL)`. Subtitle: `Takeaway Top Region`.
- Data labels: on, outside end, display units Auto, 2 decimals. X-axis: off. Sort by `Total Sales`, descending.

**Top categories**
- Y-axis: `dim_product[category]`. X-axis: `Total Sales`. Tooltips: `Category Share of Sales`, `Total Orders`.
- Title: `Top 10 product categories (BRL)`. Subtitle: `Takeaway Top Categories`.
- Filter on `category`: **Top N**, Top 10, by value `Total Sales`.
- Data labels and sort: the same as Sales by region.

**Notes (K):**
> Sales are product prices of delivered orders, without freight. They are not profit. Sales growth and the May-Jul comparison use fixed months and ignore the Year filter. January 2017 starts on the 5th. August 2018 has very few orders after the 21st.

**Create the other pages:** when page 1 is ready, right-click its tab and choose **Duplicate page** twice. On the copies, delete the charts and the two lines between them. Change the title and notes, and replace the KPI fields. If Power BI asks to sync the slicers, choose **Sync**.

### Step 12. Page 2: Customer & Product Analytics

**KPI card (H):**

| Measure | Rename to | Expected value |
|---|---|---:|
| Repeat Customer Rate | Repeat customers (all-time status) | 3.0% |
| Average Review Score | Average review score (1 to 5) | 4.16 |
| Low Score Share | Low scores (1 or 2 stars) | 12.8% |
| Active Sellers | Sellers with a delivered order | 2,970 |
| Top 10% Seller Share | Top 10% seller share (all-time) | 67.1% |

**Charts and lines:**

| Visual | Type | X | Y | Width | Height |
|---|---|---:|---:|---:|---:|
| Customer segments | Clustered bar chart | 32 | 174 | 496 | 284 |
| Line | Rectangle | 32 | 470 | 496 | 1 |
| Review scores | Stacked column chart | 32 | 484 | 232 | 194 |
| Line | Rectangle | 280 | 484 | 1 | 192 |
| Seller groups | Stacked bar chart | 296 | 484 | 232 | 194 |
| Line | Rectangle | 548 | 174 | 1 | 502 |
| Categories | Table | 568 | 174 | 680 | 492 |

**Customer segments**
- Y-axis: `dim_customer[rfm_segment]`. X-axis: `Segment Share of Customers` (rename to `Share of customers`) and `Segment Share of Sales` (rename to `Share of sales`).
- Title: `Customer segments: share of customers and sales`. Subtitle: `Takeaway Segments`.
- Colours: customers `#AAB7C4`, sales `#087F8C`. Data labels: on, 1 decimal. X-axis: off. Legend: top.
- Y-axis: maximum width 48%. Sort by `rfm_segment`, ascending.

**Review scores**
- X-axis: `fact_orders[review_score]`. Y-axis: `Score Share of Reviews`. Tooltips: `Reviewed Orders`.
- Title: `Orders by review score`. Subtitle: `Takeaway Scores`.
- X-axis: type **Categorical**, title on (`Stars`). Y-axis: off. Data labels: on, 1 decimal.
- Colour rule on `Average Review Score`: below 2.5 red, below 3.5 gray, 3.5 or more teal.
- Filter on this visual: `Reviewed Orders` is greater than or equal to 1. Sort by `review_score`, ascending.

**Seller groups**
- Y-axis: `dim_seller[seller_group]`, maximum width 45%. X-axis: `Seller Group Share of Sales`. Tooltips: `Active Sellers`, `Total Sales`.
- Title: `Share of sales by seller group`. Subtitle: `Takeaway Seller Groups`.
- Data labels: on, 1 decimal. X-axis: off. Sort by `seller_group`, ascending.

**Categories**
- Columns: `category` (Category), `Total Sales` (Sales), `Category Share of Sales` (Share of sales), `Total Orders` (Orders), `Category Review Score` (Review score).
- Title: `Product category performance`. Subtitle: `Red = review score below 4.00. Scores need at least 100 reviewed orders.`
- Filter on this visual: `Total Orders` is greater than or equal to 1.
- Sales: data bars on, `#B9DADE`. Review score: font colour rule, red below 3.995. This is the same as below 4.00 after rounding.
- Totals: off. An order with two categories is in two rows, so the rows do not add up to the order total.
- Column widths: Category 210, Sales 170, Share of sales 100, Orders 75, Review score 95. Drag the column borders.
- Specific column: align the four number columns to the right, and apply it to the header too.
- Sort by Sales, descending.

**Notes (K):**
> Repeat status, customer segments and seller groups are fixed. They use all orders in the data. The Year filter changes which orders are counted, but not these groups.

**How to read the customer segments**

| Part | Meaning |
|---|---|
| Repeat / One order | Two or more delivered orders / only one |
| Recent | Last order is in the newest 40% of customers |
| High value | Total spending is in the highest 40% of customers |

These are our own RFM rules (recency, frequency and monetary value) for this project. They are not an Olist standard. 97% of customers have only one order, so the usual frequency score is not useful here.

### Step 13. Page 3: Delivery & Operational Performance

**KPI card (H):**

| Measure | Rename to | Expected value |
|---|---|---:|
| On-Time Delivery Rate | On-time delivery rate | 93.2% |
| Average Delivery Days | Average delivery time (days) | 12.6 |
| Late Orders | Late orders | 6,534 |
| Average Days Early | Average days early | 11.9 |
| Missed Shipping Limit Rate | Shipped after the seller's limit | 9.1% |

**Charts and lines:**

| Visual | Type | X | Y | Width | Height |
|---|---|---:|---:|---:|---:|
| Late rate by month | Line and clustered column chart | 32 | 174 | 846 | 238 |
| Late rate by region | Stacked bar chart | 908 | 174 | 340 | 238 |
| Line | Rectangle | 893 | 174 | 1 | 502 |
| 2 lines | Rectangle | 32 and 908 | 424 | 846 and 340 | 1 |
| Seller table | Table | 32 | 438 | 846 | 239 |
| Score by delivery timing | Stacked bar chart | 908 | 438 | 340 | 244 |

**Late rate by month**
- X-axis: `dim_date[month_label]`, 7.8 pt. Column y-axis: `Late Delivery Rate` (rename to `Late rate`). Line y-axis: `Late Rate, All Months Shown` (rename to `All months shown`). Tooltips: `Late Orders`, `Measured Deliveries`.
- Title: `Late delivery rate by purchase month`. Subtitle: `Takeaway Peak Months`.
- Filter on this visual: `is_trend_period` is 1. Sort by `month_label`, ascending.
- Column colour rule on `Late Delivery Rate`: 0.1 or more red, below 0.1 teal.
- Line: `#182230`, dashed, width 1, no markers.
- Y-axis: on, minimum 0. Secondary y-axis, legend and data labels: off.

**Late rate by region**
- Y-axis: `dim_location[region]`. X-axis: `Late Delivery Rate`. Tooltips: `Measured Deliveries`, `Average Delivery Days`.
- Title: `Late delivery rate by customer region`. Subtitle: `Takeaway Late Region`.
- Colour rule: the same as the monthly chart. Data labels: on, 1 decimal. X-axis: off. Sort by late rate, descending.

**Seller table**
- Columns: `seller_label` (Seller), `seller_state_code` (State), `Seller Measured Orders` (Orders), `Seller Late Rate` (Late rate), `Missed Shipping Limit Rate` (Shipped after limit), `Seller Review Score` (Review score).
- Title: `Seller shipping performance`. Subtitle: `Sellers with 50 or more orders. Red = 20% or more shipped after the limit, or a review score below 3.50.`
- Filter on this visual: `Seller Measured Orders` is greater than or equal to 50. Small sellers can have extreme rates by chance.
- Late rate: data bars on, `#F0CFCB`. Shipped after limit: font colour rule, red at 0.2 or more. Review score: font colour rule, red below 3.495.
- Column widths: Seller 200, State 90, Orders 90, Late rate 180, Shipped after limit 140, Review score 110. Align the number columns to the right.
- Totals: off. Sort by Late rate, descending.

**Score by delivery timing**
- Y-axis: `fact_orders[delivery_timing]`. X-axis: `Average Review Score`. Tooltips: `Reviewed Orders`.
- Title: `Review score by days early or late`. Subtitle: `Takeaway Timing`.
- Colour rule on `Late Delivery Rate`: 0.5 or more red, below 0.5 teal. Every group is either all late or all on time.
- Filter on this visual: `Measured Deliveries` is greater than or equal to 1.
- X-axis: set the minimum to 0, then turn the axis off. Data labels: on, 2 decimals. Sort by `delivery_timing`, ascending.

**Notes (K):**
> Late = delivered after the promised date. 8 delivered orders have no delivery date and are not included. \* = incomplete month. The sentence about the three months ignores the Year filter.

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
| Total merchandise sales | R$706,771 |
| Delivered orders | 4,346 |
| Unique customers | 4,233 |
| Average review score | 3.99 |
| On-time delivery rate | 89.0% |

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

The finished project was opened and tested in Power BI Desktop 2.160.

| Test | Result |
|---|---|
| Open the project | Opens without errors |
| Refresh with the **Refresh now** button | All 9 tables load |
| Save, close and open again | Opens with the data. No refresh needed. |
| Data model | 15 active relationships, all in a single direction. 45 measures, no errors. |
| All KPIs and chart values against SQL | 1,667 values compared, all match |
| Takeaway sentences against SQL | 63 sentences compared with different filters, all match |
| Year, Region and State filters | Cards checked on screen with 2018, Northeast, 2018 + Northeast, and the small state of Acre. The 2018 + Northeast cards match the data model. |
| Filters on all pages | A filter chosen on one page also works on the others |
| Clear filters button (Ctrl + click) | All filters go back to "All" |
| Click a region on page 1, a category on page 2 and a month on page 3 | The cards and charts change. The cards on pages 2 and 3 match the data model. |
| Fixed-period growth card | It does not change with the Year filter |
| Layout | No overlapping charts and no cut text on the three pages with no filters |
| Project in another folder | Works after changing only DataFolder in the project file |

The first test found one mistake, which is now fixed. "Late Rate, Limit Met" first counted blank values as zero, because `= 0` in DAX also matches blanks. The measure now uses `== 0`.

**Not tested:**
- Saving the project as a PBIX file and opening it again
- Changing **DataFolder** in the Edit parameters window. The test changed it in the project file.
- Every chart and every small state. One chart or table was clicked on each page. With a very small state, the seller table can be empty, because no seller has 50 orders there.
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
