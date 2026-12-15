"""Extra results and one chart for docs/case_study.md.

Runs sql/07_case_study.sql, repeats the results in pandas from the cleaned
CSV files to check them, and draws chart 15.

Run from the project root, after src/build_database.py:
    python src/case_study.py
"""
import re
import sqlite3
import sys

import numpy as np
import pandas as pd

from eda import CSV_DIR, DB, GRAY, INK, ORANGE, ROOT, TABLES, new_chart, save

PEAK = ["2017-11", "2018-02", "2018-03"]
NORTHEAST = ["AL", "BA", "CE", "MA", "PB", "PE", "PI", "RN", "SE"]


def run_queries():
    text = (ROOT / "sql" / "07_case_study.sql").read_text(encoding="utf-8")
    parts = re.split(r"^-- name: (\w+)\n", text, flags=re.M)
    con = sqlite3.connect(f"{DB.as_uri()}?mode=ro", uri=True)
    results = {}
    for name, query in zip(parts[1::2], parts[2::2]):
        results[name] = pd.read_sql(query, con)
        results[name].to_csv(TABLES / f"{name}.csv", index=False, encoding="utf-8-sig")
        print(f"\n{name}\n{results[name].to_string(index=False)}")
    con.close()
    return results


def check(t):
    """Repeat the results without the database. Returns the number of failures."""
    orders = pd.read_csv(CSV_DIR / "orders.csv")
    customers = pd.read_csv(CSV_DIR / "customers.csv", usecols=["customer_id", "customer_state"])
    items = pd.read_csv(CSV_DIR / "order_items.csv")
    o = orders[(orders.order_status == "delivered") & orders.order_delivered_customer_date.notna()].merge(
        customers, on="customer_id")
    o["late"] = o.order_delivered_customer_date.str[:10] > o.order_estimated_delivery_date.str[:10]
    o["month"] = o.order_purchase_timestamp.str[:7]

    trend = o[o.month.between("2017-01", "2018-08")].copy()
    trend["area"] = np.select(
        [trend.customer_state == "RJ", trend.customer_state.isin(NORTHEAST), trend.customer_state == "SP"],
        ["Rio de Janeiro", "Northeast", "São Paulo"], "All other states")
    area = trend.groupby(["area", trend.month.isin(PEAK)]).late.agg(["size", "sum"]).unstack()
    sql = t["7_1_peak_months_by_area"].set_index("area")
    monthly = trend.groupby("month").late.mean()

    one_seller = items.groupby("order_id").agg(
        seller=("seller_id", "first"), sellers=("seller_id", "nunique"), limit=("shipping_limit_date", "max"))
    h = o.merge(one_seller[one_seller.sellers == 1], left_on="order_id", right_index=True)
    h = h[h.order_delivered_carrier_date.notna() & (h.limit < "2019")
          & (h.order_delivered_carrier_date >= h.order_purchase_timestamp)]
    h["missed"] = h.order_delivered_carrier_date > h.limit
    s = h.groupby("seller").missed.agg(["size", "sum", "mean"])
    big = s[s["size"] >= 50]

    checks = {
        "Orders and late orders by area": all(
            list(area.loc[a]) == list(sql.loc[a, ["other_orders", "peak_orders", "other_late_orders", "peak_late_orders"]])
            for a in sql.index),
        "Months at 7% or lower": (monthly <= 0.07).sum() == t["7_2_months_at_target"].iloc[0, 1],
        "Sellers and the shipping limit": [
            len(big), (big["mean"] <= 0.05).sum(), (big["mean"] >= 0.20).sum(),
            round(100 * big[big["mean"] >= 0.20]["sum"].sum() / s["sum"].sum(), 1),
        ] == list(t["7_3_seller_shipping_limit"].iloc[0]),
    }
    print()
    for name, ok in checks.items():
        print("PASS" if ok else "FAIL", name)
    return sum(not ok for ok in checks.values())


def draw(table):
    d = table.iloc[::-1]
    fig, ax = new_chart("In the peak months, almost one in three orders to Rio de Janeiro was late",
                        "Late rate by customer area, January 2017 to August 2018", size=(10, 5), left=0.16)
    y = np.arange(len(d))
    for offset, column, color, label in [(0.2, "peak_late_rate_percent", ORANGE, "Nov 2017, Feb 2018 and Mar 2018"),
                                         (-0.2, "other_late_rate_percent", GRAY, "All other months")]:
        ax.barh(y + offset, d[column], height=0.36, color=color, label=label)
        for position, value in zip(y + offset, d[column]):
            ax.text(value + 0.4, position, f"{value:.1f}%", va="center", color=INK)
    ax.set_yticks(y, d["area"])
    ax.set_xlim(0, 36)
    ax.xaxis.set_visible(False)
    ax.grid(False)
    ax.spines[:].set_visible(False)
    ax.tick_params(length=0)
    ax.legend(loc="lower right", frameon=False)
    save(fig, "15_late_rate_peak_months_by_area")


if __name__ == "__main__":
    tables = run_queries()
    failures = check(tables)
    draw(tables["7_1_peak_months_by_area"])
    sys.exit(failures)
