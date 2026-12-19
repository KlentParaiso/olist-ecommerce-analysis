# Data

The data files are not in this repository because they are large. You can download the original files and create all the others.

## 1. Download

1. Go to [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) on Kaggle. A free Kaggle account may be needed.
2. Download and unzip the dataset (about 126 MB).
3. Put these nine files in `data/raw/`. Create the folder if it does not exist, and do not rename or open and save the files.

```
olist_customers_dataset.csv
olist_geolocation_dataset.csv
olist_order_items_dataset.csv
olist_order_payments_dataset.csv
olist_order_reviews_dataset.csv
olist_orders_dataset.csv
olist_products_dataset.csv
olist_sellers_dataset.csv
product_category_name_translation.csv
```

## 2. Install and run the scripts

You need [Python](https://www.python.org/downloads/) (tested with 3.12) and, for the dashboard, [Power BI Desktop](https://www.microsoft.com/en-us/power-platform/products/power-bi/desktop) on Windows (tested with version 2.160).

**1. Get the data.** Download this repository, then put the nine Kaggle files in `data/raw/`, as described in section 1.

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

**4. Open the dashboard.** Open `powerbi/olist_dashboard.pbip`, set **DataFolder** to the full path of your `data/powerbi` folder, and refresh. The [dashboard guide](../docs/dashboard_guide.md#use-the-finished-project) shows each step. Total merchandise sales should be R$13,221,498.

## 3. Folders

| Folder | Content | Created by |
|---|---|---|
| `raw/` | The nine original files, never changed | You (download) |
| `processed/` | 11 cleaned tables | `src/clean_data.py` |
| `powerbi/` | 9 tables for the dashboard | `src/export_powerbi.py` |

## 4. License and attribution

- **Dataset:** Brazilian E-Commerce Public Dataset by Olist, version 2
- **Source:** published by Olist on Kaggle
- **License:** [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)

The license allows sharing and changes if you credit the source, do not use the data commercially, and share your changed version under the same license.

**Changes made in this project:** the data was cleaned, summarized and turned into tables and charts. The [data cleaning report](../docs/data_cleaning.md) lists every change.

**Code license:** the project's code is under the [MIT license](../LICENSE). It does not change the license of the data or of the results made from it.

**Privacy:** Olist published this as real commercial data that has been anonymized. This project does not try to identify any person or company.
