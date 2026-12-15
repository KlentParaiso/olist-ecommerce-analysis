"""Exploratory data analysis: run the SQL queries, check them, draw charts.

Reads   database/olist.db, sql/04_exploratory_analysis.sql, data/processed/*.csv
Writes  outputs/tables/*.csv and outputs/charts/*.png

Run from the project root:  python src/eda.py
Needs pandas and matplotlib. SQL does the analysis; pandas only repeats the
main numbers from the CSV files to check that SQL is right.
"""
import re
import sqlite3
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")  # save images without opening a window
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib.colors import LinearSegmentedColormap
from matplotlib.ticker import FuncFormatter

ROOT = Path(__file__).resolve().parents[1]
DB = ROOT / "database" / "olist.db"
SQL_FILE = ROOT / "sql" / "04_exploratory_analysis.sql"
CSV_DIR = ROOT / "data" / "processed"
TABLES = ROOT / "outputs" / "tables"
CHARTS = ROOT / "outputs" / "charts"

# Colors checked for color-blind readers
BLUE, ORANGE, GRAY = "#257de0", "#f47230", "#c4c4c4"
INK, MUTED, GRID = "#191919", "#666666", "#e7e7e7"
BLUES = LinearSegmentedColormap.from_list("blues", ["#eef5fe", "#9dc8f7", "#338ced", "#1757ac", "#0e3d7e"])
SOURCE = "Source: Olist public dataset (Kaggle). Delivered orders."


# ---------------------------------------------------------------- SQL

def run_queries():
    """Run every '-- name:' query and save each result as a CSV file."""
    parts = re.split(r"^-- name: (\w+)\n", SQL_FILE.read_text(encoding="utf-8"), flags=re.M)
    con = sqlite3.connect(f"{DB.as_uri()}?mode=ro", uri=True)  # read only
    results = {}
    try:
        con.executescript(parts[0])  # the SETUP part
        for name, query in zip(parts[1::2], parts[2::2]):
            results[name] = pd.read_sql(query, con)
            # utf-8-sig lets Excel show accents such as São Paulo
            results[name].to_csv(TABLES / f"{name}.csv", index=False, encoding="utf-8-sig")
            print(f"  {name}: {len(results[name]):,} rows")
    finally:
        con.close()
    return results


# ---------------------------------------------------------------- cross-validation

def cross_validate(t):
    """Repeat the main results in pandas, from the CSV files, and compare."""
    read = lambda name: pd.read_csv(CSV_DIR / f"{name}.csv", dtype={"customer_zip_code_prefix": str})
    o, items, customers, products, sellers, reviews = (
        read(n) for n in ("orders", "order_items", "customers", "products", "sellers", "order_reviews"))

    o["date"] = pd.to_datetime(o.order_purchase_timestamp).dt.normalize()
    per_order = items.groupby("order_id").agg(sales=("price", "sum"), n_sellers=("seller_id", "nunique"))
    d = o[o.order_status == "delivered"].merge(customers, on="customer_id").merge(
        per_order, left_on="order_id", right_index=True).merge(
        reviews[["order_id", "review_score", "review_creation_date"]], on="order_id", how="left")
    m = d[d.order_delivered_customer_date.notna()].copy()
    received = pd.to_datetime(m.order_delivered_customer_date)
    m["gap"] = (received.dt.normalize() - pd.to_datetime(m.order_estimated_delivery_date)).dt.days
    m["late"] = m.gap > 0
    m["days"] = (received - pd.to_datetime(m.order_purchase_timestamp)).dt.total_seconds() / 86400
    line = items.merge(d, on="order_id").merge(products, on="product_id")

    checks = []

    def check(name, sql, python, tolerance=0.0051):
        sql, python = np.atleast_1d(np.asarray(sql, float)), np.atleast_1d(np.asarray(python, float))
        ok = sql.shape == python.shape and np.allclose(sql, python, atol=tolerance, rtol=0, equal_nan=True)
        one = len(sql) == 1
        checks.append({"check": name, "sql": round(sql[0], 2) if one else f"{len(sql)} values",
                       "python": round(python[0], 2) if one else f"{len(python)} values",
                       "result": "PASS" if ok else "FAIL"})

    # 1. Sales
    trend = d[(d.date >= "2017-01-01") & (d.date <= "2018-08-31")]
    month = trend.groupby(trend.date.dt.to_period("M")).sales.agg(["size", "sum"])
    check("Monthly orders", t["1_2_monthly_sales"].delivered_orders, month["size"])
    check("Monthly sales", t["1_2_monthly_sales"].merchandise_sales, month["sum"])
    check("Monthly sales growth", t["1_2_monthly_sales"].sales_growth_percent, month["sum"].pct_change() * 100, 0.051)
    year = trend[trend.date.dt.month <= 8].groupby(trend.date.dt.year).sales
    check("January-August sales by year", t["1_3_year_comparison"].merchandise_sales, year.sum())
    check("January-August AOV by year", t["1_3_year_comparison"].average_order_value, year.mean())
    check("Sales by state", t["1_8_sales_by_state"].merchandise_sales,
          d.groupby("customer_state").sales.sum().sort_values(ascending=False))

    # 2. Customers
    people = d.groupby("customer_unique_id").agg(n=("order_id", "size"), money=("sales", "sum"),
                                                 last=("date", "max"), first=("date", "min"), days=("date", "nunique"))
    check("Repeat rates A and B", t["2_1_repeat_rate"].repeat_rate_percent,
          [(people.n > 1).mean() * 100, (people.days > 1).mean() * 100])
    seen = people[(people["first"] >= "2017-01-01") & (people["first"] <= pd.Timestamp("2018-08-29") - pd.Timedelta(days=180))]
    later = d.merge(seen[["first"]], left_on="customer_unique_id", right_index=True)
    later = later[(later.date > later["first"]) & (later.date <= later["first"] + pd.Timedelta(days=180))]
    check("Customers who came back within 180 days", t["2_3_repeat_within_180_days"].repeat_customers.iloc[-1],
          later.customer_unique_id.nunique())
    score = lambda s: np.minimum((((s.rank(method="min") - 1) / (len(s) - 1)) * 5).astype(int) + 1, 5)
    recent, high = score(people["last"]) >= 4, score(people.money.round(2)) >= 4
    segment = np.select([(people.n > 1) & recent, people.n > 1, recent & high, recent, high], [1, 2, 3, 4, 5], 6)
    by_segment = people.groupby(segment).money.agg(["size", "sum"])
    check("RFM customers per segment", t["2_5_rfm_segments"].customers, by_segment["size"])
    check("RFM sales per segment", t["2_5_rfm_segments"].merchandise_sales, by_segment["sum"])

    # 3. Products
    category = line.groupby("product_category_name_english").price.sum().sort_values(ascending=False)
    check("Sales by category", t["3_1_category_sales"].merchandise_sales, category)
    check("Categories needed for 80% of sales", t["3_2_category_concentration"].value.iloc[2],
          (category.cumsum() / category.sum() < 0.8).sum() + 1)
    once = line.drop_duplicates(["order_id", "product_category_name_english"]).groupby("product_category_name_english").review_score
    satisfaction = t["3_4_category_satisfaction"].set_index("category").average_review_score.sort_index()
    check("Category review scores", satisfaction, once.mean()[once.count() >= 100].sort_index())

    # 4. Delivery
    s = t["4_1_delivery_summary"].iloc[0]
    check("Late rate", s.late_rate_percent, m.late.mean() * 100)
    check("Average delivery days", s.average_delivery_days, m.days.mean())
    check("Median delivery days", s.median_delivery_days, m.days.median(), 0.011)
    bins = pd.cut(m.gap, [-9999, -15, -8, -1, 0, 3, 7, 14, 9999])
    check("Review score by delivery timing", t["4_4_reviews_by_delivery_timing"].average_review_score,
          m.groupby(bins, observed=True).review_score.mean())
    both = t["4_5_late_and_on_time_reviews"].iloc[0]
    check("Review score on time and late", [both.score_on_time, both.score_late], m.groupby("late").review_score.mean())
    late = m[m.late & m.review_score.notna()]
    before = pd.to_datetime(late.review_creation_date) < pd.to_datetime(late.order_delivered_customer_date).dt.normalize()
    r = t["4_6_review_timing"]
    check("Late orders surveyed before delivery (%)",
          r[(r.delivery_result == "Late") & (r.survey_created == "Before delivery")].share_percent, before.mean() * 100, 0.051)
    check("Late rate by state", t["4_7_delivery_by_state"].set_index("state_code").late_rate_percent.sort_index(),
          m.groupby("customer_state").late.mean().sort_index() * 100)

    # 5. Sellers
    pair = items.groupby(["order_id", "seller_id"]).price.sum().reset_index()
    seller = pair[pair.order_id.isin(d.order_id)].groupby("seller_id").price.sum().sort_values(ascending=False)
    check("Top 20 sellers by sales", t["5_1_top_sellers"].merchandise_sales, seller.head(20))
    check("Top 10% of sellers: sales share", t["5_2_seller_concentration"].sales_share_percent.iloc[1],
          seller.head(int(len(seller) * 0.1)).sum() / seller.sum() * 100, 0.051)
    rated = pair.merge(m, on="order_id").groupby("seller_id").agg(n=("late", "size"), late=("late", "mean"), score=("review_score", "mean"))
    rated = rated[rated.n >= 50].sort_index()
    sql = t["5_3_seller_reliability"].set_index("seller_id").sort_index()
    check("Seller late rates (50+ orders)", sql.late_rate_percent, rated.late * 100)

    # 6. Checks for the business insights report
    same = d[d.date.dt.month.between(2, 7) & d.date.dt.year.isin([2017, 2018])]
    by_year = same.groupby(same.date.dt.year).sales.agg(["size", "sum"])
    growth = (by_year.loc[2018] / by_year.loc[2017] - 1) * 100
    r = t["6_2_growth_by_period"].iloc[0]
    check("February-July order and sales growth", [r.order_growth_percent, r.sales_growth_percent], growth, 0.051)
    peak = m.date.dt.strftime("%Y-%m").isin(["2017-11", "2018-02", "2018-03"])
    in_trend = m.date.between("2017-01-01", "2018-08-31")
    check("Late orders in peak months and other months", t["6_5_peak_months"].late_orders,
          [(m.late & peak).sum(), (m.late & ~peak & in_trend).sum()])
    limit = items.groupby("order_id").agg(limit=("shipping_limit_date", "max"), wrong=("flag_shipping_limit_error", "max"))
    h = m[m.order_delivered_carrier_date.notna() & (m.n_sellers == 1)].merge(limit, left_on="order_id", right_index=True)
    h = h[(h.wrong == 0) & (h.order_delivered_carrier_date >= h.order_purchase_timestamp)]
    missed = h.order_delivered_carrier_date > h.limit
    check("Late rate: seller met and missed the shipping limit", t["6_6_seller_handover"].late_rate_percent,
          h.groupby(missed).late.mean() * 100)
    first = d.merge(seen[["first"]], left_on="customer_unique_id", right_index=True)
    first = first[first.date == first["first"]].merge(m[["order_id", "late"]], on="order_id")
    first_late = first.groupby("customer_unique_id").late.max()
    returned = pd.Series(first_late.index.isin(later.customer_unique_id), index=first_late.index)
    groups = returned.groupby(first_late).agg(["sum", "size"])
    check("Repeat customers by first delivery result", t["6_7_first_delivery_and_return"].repeat_customers, groups["sum"])
    late_pairs = pair.merge(m, on="order_id").groupby("seller_id").late.sum()
    check("Late seller orders of the top 10% of sellers", t["6_8_seller_groups"].late_seller_orders.iloc[0],
          late_pairs.reindex(seller.head(int(len(seller) * 0.1)).index).sum())

    table = pd.DataFrame(checks)
    table.to_csv(TABLES / "0_cross_validation.csv", index=False)
    print("\nSQL compared with pandas")
    for c in checks:
        print(f"{c['result']}  {c['check']}: SQL {c['sql']}, Python {c['python']}")
    passed = (table.result == "PASS").sum()
    print(f"{passed} of {len(table)} checks passed")

    # Correlation between sellers: -1 to 1, where 0 means no straight-line link
    correlation = sql.late_rate_percent.corr(sql.average_review_score)
    print(f"\nSeller late rate and review score: correlation r = {correlation:.2f} ({len(sql)} sellers)")

    # Could the gap in repeat rates (6_7) be chance? Two-proportion z-test:
    # |z| under 1.96 means the gap is not statistically clear at the 5% level.
    rate, pooled = groups["sum"] / groups["size"], groups["sum"].sum() / groups["size"].sum()
    z = (rate[False] - rate[True]) / np.sqrt(pooled * (1 - pooled) * (1 / groups["size"]).sum())
    print(f"Repeat rate after an on-time or late first order: {rate[False]:.2%} and {rate[True]:.2%}, z = {z:.2f}")
    return passed == len(table), correlation


# ---------------------------------------------------------------- charts

plt.rcParams.update({
    "font.family": ["Segoe UI", "DejaVu Sans"], "font.size": 10.5, "text.color": INK,
    "axes.edgecolor": GRID, "axes.labelcolor": MUTED, "xtick.color": MUTED, "ytick.color": MUTED,
    "axes.spines.top": False, "axes.spines.right": False, "axes.spines.left": False,
    "axes.grid": True, "axes.axisbelow": True, "grid.color": GRID, "grid.linewidth": 0.8,
    "xtick.major.size": 0, "ytick.major.size": 0, "lines.linewidth": 2, "lines.solid_capstyle": "round",
})


def new_chart(title, subtitle, size=(10, 5.6), rows=1, left=0.09, right=0.96, bottom=0.14, **kw):
    """A figure with the main message on top and the definition below it."""
    fig, ax = plt.subplots(rows, 1, figsize=size, **kw)
    h = size[1]
    fig.subplots_adjust(left=left, right=right, bottom=bottom, top=1 - 1.05 / h)
    fig.text(0.02, 1 - 0.36 / h, title, fontsize=14.5, fontweight="bold", ha="left")
    fig.text(0.02, 1 - 0.68 / h, subtitle, fontsize=10.5, color=MUTED, ha="left")
    return fig, ax


def save(fig, name, note=""):
    fig.text(0.02, 0.1 / fig.get_figheight(), f"{SOURCE} {note}".strip(), fontsize=8.5, color=MUTED)
    fig.savefig(CHARTS / f"{name}.png", dpi=160, facecolor="white")
    plt.close(fig)
    print(f"  {name}.png")


def bar_rows(ax, labels, values, fmt, colors=BLUE):
    """Horizontal bars, first row on top, with the value at the end."""
    y = np.arange(len(labels))
    ax.barh(y, values, height=0.62, color=colors)
    ax.set_yticks(y, labels, color=INK)
    ax.invert_yaxis()
    ax.grid(axis="y", visible=False)
    for yi, v in zip(y, values):
        ax.annotate(fmt(v), (v, yi), xytext=(5, 0), textcoords="offset points", va="center", fontsize=9.5,
                    bbox={"facecolor": "white", "edgecolor": "none", "pad": 1})


millions = FuncFormatter(lambda v, _: f"R${v / 1e6:.1f}M" if v else "0")
percent = FuncFormatter(lambda v, _: f"{v:.0f}%")
NAMES = {"health_beauty": "Health and beauty", "watches_gifts": "Watches and gifts", "bed_bath_table": "Bed, bath and table",
         "sports_leisure": "Sports and leisure", "computers_accessories": "Computer accessories",
         "furniture_decor": "Furniture and decor", "fashion_male_clothing": "Men's clothing",
         "construction_tools_safety": "Construction safety tools", "fashion_underwear_beach": "Underwear and beachwear",
         "unknown": "Unknown category"}
pretty = lambda c: NAMES.get(c, c.replace("_", " ").capitalize())
MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


def draw_charts(t, r_sellers):
    # ---- 1. Sales
    d = t["1_2_monthly_sales"]
    x = pd.to_datetime(d.month_start)
    fig, axes = new_chart("Sales grew through 2017, then levelled off in 2018", "Merchandise sales, delivered orders and average order value by purchase month",
                          size=(10, 8.2), rows=3, bottom=0.09, sharex=True)
    for ax, col, label, fmt in [
        (axes[0], "merchandise_sales", "Merchandise sales", lambda v: f"R${v / 1e3:,.0f}K"),
        (axes[1], "delivered_orders", "Delivered orders", lambda v: f"{v:,.0f}"),
        (axes[2], "average_order_value", "Average order value", lambda v: f"R${v:,.0f}")]:
        ax.plot(x, d[col], color=BLUE)
        ax.set_ylim(0, d[col].max() * 1.22)
        ax.yaxis.set_major_locator(plt.MaxNLocator(4))
        ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _, f=fmt: f(v) if v else "0"))
        ax.set_title(label, loc="left", fontsize=11, color=INK)
        for i in sorted({int(d[col].idxmax()), len(d) - 1}):
            ax.plot(x[i], d[col][i], "o", ms=7, color=BLUE, mec="white", mew=1.5)
            ax.annotate(fmt(d[col][i]), (x[i], d[col][i]), xytext=(0, 8), textcoords="offset points", ha="center", fontsize=9.5)
    axes[2].xaxis.set_major_locator(matplotlib.dates.MonthLocator(interval=2))
    axes[2].xaxis.set_major_formatter(matplotlib.dates.DateFormatter("%b %Y"))
    fig.subplots_adjust(hspace=0.32)
    save(fig, "01_monthly_sales", "August 2018 has no delivered orders after the 29th.")

    d = t["1_4_month_by_year"]
    fig, ax = new_chart("Every month in 2018 beat the same month in 2017, but the gap narrowed", "Merchandise sales by purchase month. September to December exist only for 2017.")
    ax.plot(range(12), d.sales_2017, color=GRAY, marker="o", ms=6, mec="white", label="2017")
    ax.plot(range(12), d.sales_2018, color=BLUE, marker="o", ms=6, mec="white", label="2018")
    ax.set_xticks(range(12), MONTHS)
    ax.set_ylim(0, 1.15e6)
    ax.yaxis.set_major_formatter(millions)
    ax.annotate("Black Friday month", (10, d.sales_2017[10]), xytext=(0, 10), textcoords="offset points", ha="center", fontsize=9.5)
    ax.legend(frameon=False, loc="upper left", ncols=2)
    save(fig, "02_sales_by_year")

    d = t["1_8_sales_by_state"]
    top, rest = d.head(10), d.iloc[10:]
    labels = list(top.state_name) + [f"Other {len(rest)} states"]
    values = list(top.sales_share_percent) + [100 * rest.merchandise_sales.sum() / d.merchandise_sales.sum()]
    fig, ax = new_chart(f"Three states bring in {d.cumulative_share_percent[2]:.0f}% of sales", "Share of merchandise sales by customer state", left=0.19)
    bar_rows(ax, labels, values, lambda v: f"{v:.1f}%", [BLUE] * 3 + ["#9dc8f7"] * 7 + [GRAY])
    ax.xaxis.set_major_formatter(percent)
    save(fig, "03_sales_by_state", "All periods.")

    # ---- 2. Customers
    d = t["2_5_rfm_segments"]
    fig, ax = new_chart("High-value customers who bought once bring in most of the sales", "Share of customers and of merchandise sales, by RFM segment", size=(10, 6.2), left=0.28)
    y = np.arange(len(d))
    people, sales = 100 * d.customers / d.customers.sum(), 100 * d.merchandise_sales / d.merchandise_sales.sum()
    ax.barh(y - 0.19, people, height=0.34, color=GRAY, label="Share of customers")
    ax.barh(y + 0.19, sales, height=0.34, color=BLUE, label="Share of sales")
    for yi, a, b in zip(y, people, sales):
        ax.annotate(f"{a:.1f}%", (a, yi - 0.19), xytext=(5, 0), textcoords="offset points", va="center", fontsize=9)
        ax.annotate(f"{b:.1f}%", (b, yi + 0.19), xytext=(5, 0), textcoords="offset points", va="center", fontsize=9)
    ax.set_yticks(y, d.segment.str[2:], color=INK)
    ax.invert_yaxis()
    ax.grid(axis="y", visible=False)
    ax.xaxis.set_major_formatter(percent)
    ax.legend(frameon=False, loc="upper right")
    save(fig, "04_rfm_segments", "Recent = top 40% by last order date. High value = top 40% by sales.")

    d = t["2_9_orders_by_weekday_hour"].pivot(index="weekday_number", columns="hour", values="delivered_orders").fillna(0)
    fig, ax = new_chart("Customers order mostly on weekdays, from late morning to evening", "Delivered orders by weekday and hour of purchase", size=(10, 4.8), bottom=0.17, right=0.92)
    image = ax.imshow(d, cmap=BLUES, aspect="auto", vmin=0)
    ax.set_xticks(range(0, 24, 2), [f"{h}:00" for h in range(0, 24, 2)])
    ax.set_yticks(range(7), ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
    ax.grid(False)
    ax.set_xticks(np.arange(-0.5, 24), minor=True)
    ax.set_yticks(np.arange(-0.5, 7), minor=True)
    ax.grid(which="minor", color="white", linewidth=1.5)
    ax.tick_params(which="minor", length=0)
    ax.spines[:].set_visible(False)
    bar = fig.colorbar(image, ax=ax, pad=0.02, fraction=0.035)
    bar.outline.set_visible(False)
    bar.set_label("Delivered orders")
    save(fig, "05_orders_by_weekday_hour", "All periods.")

    # ---- 3. Products
    d = t["3_1_category_sales"]
    top = d.head(15)
    fig, ax = new_chart("Health and beauty leads, closely followed by watches and gifts", "Merchandise sales of the 15 largest categories", size=(10, 6.4), left=0.22)
    bar_rows(ax, top.category.map(pretty), top.merchandise_sales, lambda v: f"R${v / 1e3:,.0f}K")
    ax.set_xlim(0, 1.36e6)
    ax.xaxis.set_major_formatter(millions)
    save(fig, "06_top_categories", f"All periods. {len(d)} categories in total.")

    needed = int(t["3_2_category_concentration"].value[2])
    fig, ax = new_chart(f"{needed} of {len(d)} categories make up 80% of sales", "Running share of merchandise sales, starting with the largest category")
    ax.axhline(80, color=MUTED, lw=1.5, ls=(0, (6, 4)))
    ax.text(len(d), 81.5, "80% of sales", color=MUTED, ha="right", fontsize=9.5)
    ax.plot([0, *d.sales_rank], [0, *d.cumulative_share_percent], color=BLUE)
    for n in (5, 10, needed):
        share = d.cumulative_share_percent[n - 1]
        ax.plot(n, share, "o", ms=8, color=BLUE, mec="white", mew=1.5)
        ax.annotate(f"{n} categories: {share:.0f}%", (n, share), xytext=(10, -12), textcoords="offset points", fontsize=9.5)
    ax.set(xlim=(0, len(d)), ylim=(0, 104), xlabel="Number of categories, largest first")
    ax.yaxis.set_major_formatter(percent)
    save(fig, "07_category_concentration", "All periods.")

    d = t["3_4_category_satisfaction"].head(10)
    overall = t["4_5_late_and_on_time_reviews"].iloc[0]
    fig, ax = new_chart("Office furniture has the lowest review score, even when it arrives on time", "Average review score (1 to 5) of the 10 lowest-rated categories", left=0.24)
    y = np.arange(len(d))
    ax.hlines(y, d.average_review_score, d.average_score_on_time_orders, color=GRAY, lw=2)
    ax.plot(d.average_review_score, y, "o", ms=9, color=ORANGE, mec="white", mew=1.5, label="All reviewed orders")
    ax.plot(d.average_score_on_time_orders, y, "o", ms=9, color=BLUE, mec="white", mew=1.5, label="On-time orders only")
    ax.axvline(overall.score_on_time, color=MUTED, lw=1.5, ls=(0, (6, 4)))
    ax.text(overall.score_on_time + 0.008, 9.35, f"All on-time\norders: {overall.score_on_time:.2f}", color=MUTED, fontsize=9, va="bottom")
    ax.set_yticks(y, [f"{pretty(c)} ({n:,})" for c, n in zip(d.category, d.reviewed_orders)], color=INK)
    ax.invert_yaxis()
    ax.set_xlim(3.55, 4.4)
    ax.legend(frameon=False, loc="upper center", bbox_to_anchor=(0.4, 1.08), ncols=2)
    save(fig, "08_lowest_rated_categories", "Reviewed orders in brackets; at least 100. The axis does not start at 1.")

    # ---- 4. Delivery
    d = t["4_2_monthly_delivery"]
    x = pd.to_datetime(d.month_start)
    average = t["4_1_delivery_summary"].late_rate_percent[0]
    fig, ax = new_chart("Late deliveries peaked in November 2017 and in February and March 2018", "Late rate: orders delivered after the promised date / delivered orders with a delivery date")
    ax.axhline(average, color=MUTED, lw=1.5, ls=(0, (6, 4)))
    ax.text(x[0], average + 0.4, f"Overall: {average:.1f}%", color=MUTED, fontsize=9.5)
    ax.plot(x, d.late_rate_percent, color=BLUE)
    for i in (10, 13, 14, len(d) - 1):
        ax.plot(x[i], d.late_rate_percent[i], "o", ms=8, color=BLUE, mec="white", mew=1.5)
        ax.annotate(f"{d.late_rate_percent[i]:.1f}%", (x[i], d.late_rate_percent[i]), xytext=(-8, 6) if i == 13 else (0, 9), textcoords="offset points", ha="right" if i == 13 else "center", fontsize=9.5)
    ax.set_ylim(0, 22)
    ax.yaxis.set_major_locator(plt.MultipleLocator(5))
    ax.yaxis.set_major_formatter(percent)
    ax.xaxis.set_major_locator(matplotlib.dates.MonthLocator(interval=2))
    ax.xaxis.set_major_formatter(matplotlib.dates.DateFormatter("%b %Y"))
    save(fig, "09_late_rate_by_month", "By purchase month.")

    d = t["4_3_delivery_stages"]
    fig, ax = new_chart("Most of the extra time on late orders is spent with the carrier", "Average days per delivery stage", size=(10, 3.9), bottom=0.2)
    start = np.zeros(len(d))
    for col, label, color in [("purchase_to_approval_days", "Purchase to approval", "#00b894"),
                              ("approval_to_carrier_days", "Approval to carrier (seller)", ORANGE),
                              ("carrier_to_customer_days", "Carrier to customer", BLUE)]:
        ax.barh(d.delivery_result, d[col], left=start, height=0.42, color=color, label=label, edgecolor="white", linewidth=1.5)
        for i, v in enumerate(d[col]):
            if v > 1.5:
                ax.text(start[i] + v / 2, i, f"{v:.1f}", ha="center", va="center", color="white", fontweight="bold")
        start += d[col].to_numpy()
    for i, v in enumerate(start):
        ax.annotate(f"{v:.1f} days", (v, i), xytext=(6, 0), textcoords="offset points", va="center")
    ax.invert_yaxis()
    ax.grid(axis="y", visible=False)
    ax.tick_params(axis="y", labelcolor=INK)
    ax.set(xlim=(0, 39), xlabel="Days", ylim=(1.5, -0.95))
    ax.legend(frameon=False, loc="upper left", ncols=3, bbox_to_anchor=(-0.01, 1.04))
    save(fig, "10_delivery_stages", "Orders with missing or inconsistent dates are left out.")

    d = t["4_4_reviews_by_delivery_timing"]
    fig, ax = new_chart("Review scores drop sharply once an order is late", "Average review score (1 to 5) by delivery timing compared with the promised date")
    colors = [BLUE] * 4 + [ORANGE] * 4
    ax.bar(range(8), d.average_review_score, width=0.58, color=colors)
    for i, v in enumerate(d.average_review_score):
        ax.annotate(f"{v:.2f}", (i, v), xytext=(0, 4), textcoords="offset points", ha="center")
    labels = [s[3:].replace(" early", "\nearly").replace(" late", "\nlate").replace("promised day", "\npromised day") for s in d.delivery_timing]
    ax.set_xticks(range(8), labels)
    ax.set_ylim(0, 5)
    ax.grid(axis="x", visible=False)
    ax.legend([plt.Rectangle((0, 0), 1, 1, color=c) for c in (BLUE, ORANGE)], ["On time", "Late"], frameon=False, loc="upper right", ncols=2)
    save(fig, "11_reviews_by_delivery_timing", "This shows an association, not proof of cause.")

    d = t["4_7_delivery_by_state"]
    hidden = d[d.small_sample == 1]
    d = d[d.small_sample == 0].reset_index(drop=True)
    fig, ax = new_chart("Northeastern states have the highest late rates", "Late rate by customer state", size=(10, 7.4), left=0.19, bottom=0.09)
    bar_rows(ax, d.state_name, d.late_rate_percent, lambda v: f"{v:.1f}%", [BLUE if v > average else GRAY for v in d.late_rate_percent])
    ax.axvline(average, color=MUTED, lw=1.5, ls=(0, (6, 4)), zorder=1.5)
    ax.text(average + 0.2, len(d) - 0.35, f"Overall: {average:.1f}%", color=MUTED, fontsize=9.5, va="center")
    ax.set_ylim(len(d) - 0.1, -0.7)
    ax.xaxis.set_major_locator(plt.MultipleLocator(5))
    ax.xaxis.set_major_formatter(percent)
    save(fig, "12_late_rate_by_state", f"Not shown, under 200 orders: {', '.join(sorted(hidden.state_name))}.")

    # ---- 5. Sellers
    d = t["5_1_top_sellers"].head(10)
    fig, ax = new_chart("The ten largest sellers differ widely in late rate and review score", "Merchandise sales. Late rate and average review score are in the labels.", left=0.36)
    labels = [f"{s[:6]} ({c.title().replace(" De ", " de ")}, {st})\nLate {l:.1f}%, score {r:.2f}" for s, c, st, l, r in
              zip(d.seller_id, d.seller_city, d.seller_state_code, d.late_rate_percent, d.average_review_score)]
    bar_rows(ax, labels, d.merchandise_sales, lambda v: f"R${v / 1e3:,.0f}K")
    ax.tick_params(axis="y", labelsize=8.8)
    ax.xaxis.set_major_formatter(FuncFormatter(lambda v, _: f"R${v / 1e3:,.0f}K" if v else "0"))
    save(fig, "13_top_sellers", "All periods. Sellers are anonymous; the first 6 characters of the ID are shown.")

    d = t["5_3_seller_reliability"]
    fig, ax = new_chart("Sellers with more late deliveries tend to have lower review scores", f"One dot per seller with at least 50 measurable orders ({len(d)} sellers). Correlation r = {r_sellers:.2f}", size=(10, 6.2), bottom=0.13)
    ax.scatter(d.late_rate_percent, d.average_review_score, s=14 + d.measurable_orders / 7, color=BLUE, alpha=0.55, edgecolor="white", linewidth=0.8)
    ax.axvline(average, color=MUTED, lw=1.5, ls=(0, (6, 4)), zorder=1.5)
    ax.text(average + 0.25, 4.97, f"Overall late rate: {average:.1f}%", color=MUTED, fontsize=9.5, va="top")
    ax.set(xlabel="Late rate", ylabel="Average review score (1 to 5)", xlim=(-0.8, 32), ylim=(2.2, 5))
    ax.xaxis.set_major_formatter(percent)
    save(fig, "14_seller_late_rate_and_score", "Larger dot = more orders. An association, not proof of cause.")


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    if not DB.exists():
        sys.exit("database/olist.db is missing. Run python src/build_database.py first.")
    TABLES.mkdir(parents=True, exist_ok=True)
    CHARTS.mkdir(parents=True, exist_ok=True)
    print("Running SQL queries")
    tables = run_queries()
    passed, r = cross_validate(tables)
    print("\nSaving charts")
    draw_charts(tables, r)
    sys.exit(0 if passed else "Some checks failed: do not use these results.")


if __name__ == "__main__":
    main()
