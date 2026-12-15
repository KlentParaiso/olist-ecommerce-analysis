"""Export the star schema to CSV files for Power BI.

Runs each query in sql/05_powerbi_export.sql and saves the result in
data/powerbi/. The database is opened read-only. Then it reads the CSV files
back and checks keys, relationships and KPI values against SQL.

Run from the project root:  python src/export_powerbi.py
"""
import csv
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "powerbi"

KEYS = {
    "dim_date": ["date_key"],
    "dim_customer": ["customer_unique_id"],
    "dim_location": ["location_key"],
    "dim_product": ["product_id"],
    "dim_seller": ["seller_id"],
    "fact_orders": ["order_id"],
    "fact_order_items": ["order_id", "order_item_id"],
    "fact_seller_orders": ["order_id", "seller_id"],
    "fact_payments": ["order_id", "payment_sequential"],
}
SHARED = [("purchase_date", "dim_date", "date_key"),
          ("customer_unique_id", "dim_customer", "customer_unique_id"),
          ("location_key", "dim_location", "location_key")]
RELATIONSHIPS = [(fact, *r) for fact in KEYS if fact.startswith("fact") for r in SHARED] + [
    ("fact_order_items", "product_id", "dim_product", "product_id"),
    ("fact_order_items", "seller_id", "dim_seller", "seller_id"),
    ("fact_seller_orders", "seller_id", "dim_seller", "seller_id")]

failed = 0


def check(name, actual, expected, tolerance=0.0):
    global failed
    ok = abs(actual - expected) <= tolerance
    failed += not ok
    print(f"{'PASS' if ok else 'FAIL'}  {name}: {actual:,.4f} (expected {expected:,.4f})")


def named_queries(path):
    """Return the text before the first query, and a dict of name -> query."""
    parts = re.split(r"^-- name: (\w+)\n", path.read_text(encoding="utf-8"), flags=re.M)
    return parts[0], dict(zip(parts[1::2], parts[2::2]))


def number(text):
    return float(text) if text else 0.0


def main():
    con = sqlite3.connect(f"{(ROOT / 'database' / 'olist.db').as_uri()}?mode=ro", uri=True)
    setup, _ = named_queries(ROOT / "sql" / "04_exploratory_analysis.sql")
    con.executescript(setup)  # creates the temporary rfm_scores view
    _, queries = named_queries(ROOT / "sql" / "05_powerbi_export.sql")

    OUT.mkdir(parents=True, exist_ok=True)
    data = {}
    for name, sql in queries.items():
        cursor = con.execute(sql)
        path = OUT / f"{name}.csv"
        # utf-8-sig helps Power BI and Excel to detect the encoding.
        with path.open("w", encoding="utf-8-sig", newline="") as f:
            writer = csv.writer(f)
            writer.writerow([c[0] for c in cursor.description])
            writer.writerows(cursor)
        with path.open(encoding="utf-8-sig", newline="") as f:
            data[name] = list(csv.DictReader(f))
        print(f"saved data/powerbi/{name}.csv  {len(data[name]):,} rows")

    print("\nRow counts and unique keys")
    for name, key in KEYS.items():
        expected = con.execute(f"SELECT COUNT(*) FROM main.{name}").fetchone()[0]
        check(f"{name} rows", len(data[name]), expected)
        check(f"{name} unique keys", len({tuple(r[k].lower() for k in key) for r in data[name]}), expected)

    print("\nRelationships: fact values with no match in the dimension")
    for fact, column, dim, key in RELATIONSHIPS:
        known = {r[key] for r in data[dim]}
        check(f"{fact}[{column}] -> {dim}", sum(r[column] not in known for r in data[fact]), 0)

    print("\nTotals from the CSV files against the SQL views")
    one = lambda sql: con.execute(sql).fetchone()[0]
    sales = one("SELECT SUM(merchandise_sales) FROM vw_seller_performance")
    for fact, column in [("fact_orders", "merchandise_value"), ("fact_order_items", "price"),
                         ("fact_seller_orders", "merchandise_value")]:
        check(f"{fact} delivered sales",
              sum(number(r[column]) for r in data[fact] if r["is_delivered"] == "1"), sales, 0.01)
    check("late orders", sum(r["is_late"] == "1" for r in data["fact_orders"]),
          one("SELECT SUM(is_late) FROM main.fact_orders WHERE is_delivery_measurable = 1"))
    check("customers in an RFM segment", sum(r["rfm_segment_sort"] != "7" for r in data["dim_customer"]),
          one("SELECT COUNT(*) FROM rfm_scores"))
    check("top 10% sellers", sum(int(r["is_top_10_percent"]) for r in data["dim_seller"]),
          one("SELECT COUNT(*) / 10 FROM vw_seller_performance"))

    print("\nAll checks passed." if not failed else f"\n{failed} checks FAILED.")
    sys.exit(bool(failed))


if __name__ == "__main__":
    main()
