"""Read-only profiling of the Olist CSV files.

Prints the facts used in docs/data_profiling.md. It never writes to the CSVs.
Run from the project root:  python src/profile_data.py
"""
import sys
from pathlib import Path

import pandas as pd

sys.stdout.reconfigure(encoding="utf-8")
pd.set_option("display.width", 200, "display.max_columns", 30, "display.max_rows", 200)

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
if not (RAW / "olist_orders_dataset.csv").exists():
    RAW = ROOT  # the files currently sit in the project root

FILES = {
    "orders": "olist_orders_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "customers": "olist_customers_dataset.csv",
    "products": "olist_products_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "geolocation": "olist_geolocation_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
}
DATES = {
    "orders": ["order_purchase_timestamp", "order_approved_at", "order_delivered_carrier_date",
               "order_delivered_customer_date", "order_estimated_delivery_date"],
    "order_items": ["shipping_limit_date"],
    "order_reviews": ["review_creation_date", "review_answer_timestamp"],
}
# Candidate primary keys to test
KEYS = {
    "orders": [["order_id"], ["customer_id"]],
    "order_items": [["order_id"], ["order_id", "order_item_id"]],
    "customers": [["customer_id"], ["customer_unique_id"]],
    "products": [["product_id"]],
    "sellers": [["seller_id"]],
    "order_payments": [["order_id"], ["order_id", "payment_sequential"]],
    "order_reviews": [["review_id"], ["order_id"], ["review_id", "order_id"]],
    "geolocation": [["geolocation_zip_code_prefix"]],
    "category_translation": [["product_category_name"], ["product_category_name_english"]],
}
# child table, child column, parent table, parent column
LINKS = [
    ("orders", "customer_id", "customers", "customer_id"),
    ("order_items", "order_id", "orders", "order_id"),
    ("order_items", "product_id", "products", "product_id"),
    ("order_items", "seller_id", "sellers", "seller_id"),
    ("order_payments", "order_id", "orders", "order_id"),
    ("order_reviews", "order_id", "orders", "order_id"),
    ("products", "product_category_name", "category_translation", "product_category_name"),
    ("customers", "customer_zip_code_prefix", "geolocation", "geolocation_zip_code_prefix"),
    ("sellers", "seller_zip_code_prefix", "geolocation", "geolocation_zip_code_prefix"),
]


def h(text):
    print(f"\n{'=' * 8} {text} {'=' * 8}")


def load():
    tables = {}
    for name, file in FILES.items():
        # ZIP prefixes stay as text, otherwise leading zeros are lost
        header = pd.read_csv(RAW / file, nrows=0, encoding="utf-8-sig").columns
        text = {c: "string" for c in header if "zip_code" in c}
        df = pd.read_csv(RAW / file, encoding="utf-8-sig", dtype=text)
        for c in DATES.get(name, []):
            before = df[c].isna().sum()
            df[c] = pd.to_datetime(df[c], format="%Y-%m-%d %H:%M:%S", errors="coerce")
            if df[c].isna().sum() != before:
                print(f"WARNING: unreadable dates in {name}.{c}")
        tables[name] = df
    return tables


def main():
    t = load()
    o, i, c, p, s = (t[k] for k in ("orders", "order_items", "customers", "products", "sellers"))
    pay, r, g, tr = (t[k] for k in ("order_payments", "order_reviews", "geolocation", "category_translation"))

    for name, df in t.items():
        h(f"{name}: {len(df):,} rows x {df.shape[1]} columns")
        print(pd.DataFrame({"dtype": df.dtypes.astype(str), "missing": df.isna().sum(),
                            "missing_%": (df.isna().mean() * 100).round(2), "distinct": df.nunique()}))
        print("full duplicate rows:", f"{df.duplicated().sum():,}")
        for k in KEYS[name]:
            print(f"key {k}: rows repeating an earlier key = {df.duplicated(k).sum():,}, nulls = {df[k].isna().any(axis=1).sum()}")
        num = df.select_dtypes("number")
        if len(num.columns):
            print(num.describe(percentiles=[.5, .99]).T.round(2))

    h("foreign keys")
    for child, cc, parent, pc in LINKS:
        col = t[child][cc].dropna()
        bad = ~col.isin(t[parent][pc])
        unused = (~t[parent][pc].drop_duplicates().isin(col)).sum()
        print(f"{child}.{cc} -> {parent}.{pc}: {bad.sum():,} unmatched rows ({col[bad].nunique():,} distinct values); "
              f"parent values never used: {unused:,}")

    h("orders: dates and status")
    print(o.order_status.value_counts())
    for col in DATES["orders"]:
        print(col, o[col].min(), "->", o[col].max())
    print(o.order_purchase_timestamp.dt.to_period("M").value_counts().sort_index())
    print("missing dates by status:\n", o.groupby("order_status")[DATES["orders"]].agg(lambda x: x.isna().sum()))
    print("first/last day in edge months:\n", o.groupby(o.order_purchase_timestamp.dt.to_period("M")).order_purchase_timestamp.agg(["min", "max"]))
    d = o[o.order_status == "delivered"]
    print("delivered orders by month:\n", d.order_purchase_timestamp.dt.to_period("M").value_counts().sort_index())
    print("delivered, carrier before purchase:", (d.order_delivered_carrier_date < d.order_purchase_timestamp).sum())
    print("all, carrier before purchase:", (o.order_delivered_carrier_date < o.order_purchase_timestamp).sum())
    print("all, carrier before approval:", (o.order_delivered_carrier_date < o.order_approved_at).sum())
    print("all, customer before carrier:", (o.order_delivered_customer_date < o.order_delivered_carrier_date).sum())
    print("all, customer before purchase:", (o.order_delivered_customer_date < o.order_purchase_timestamp).sum())
    print("all, approved before purchase:", (o.order_approved_at < o.order_purchase_timestamp).sum())
    print("estimated date always midnight:", (o.order_estimated_delivery_date.dt.normalize() == o.order_estimated_delivery_date).all())
    v = d.dropna(subset=["order_delivered_customer_date"])
    ts = v.order_delivered_customer_date > v.order_estimated_delivery_date
    dy = v.order_delivered_customer_date.dt.normalize() > v.order_estimated_delivery_date
    print(f"delivered with valid dates: {len(v):,}; late by timestamp {ts.sum():,}; late by calendar day {dy.sum():,}; same-day gap {(ts & ~dy).sum():,}")
    days = (v.order_delivered_customer_date - v.order_purchase_timestamp).dt.total_seconds() / 86400
    print("delivery days:\n", days.describe(percentiles=[.5, .95, .99]).round(1), "\nover 60 days:", (days > 60).sum())

    h("order coverage in child tables")
    for nm, df in (("items", i), ("payments", pay), ("reviews", r)):
        miss = o[~o.order_id.isin(df.order_id)]
        print(f"orders without {nm}: {len(miss):,}", miss.order_status.value_counts().to_dict())
        n = df.groupby("order_id").size()
        print(f"  rows per order: max {n.max()}, orders with more than one {(n > 1).sum():,}")
    print("orders with >1 seller:", (i.groupby("order_id").seller_id.nunique() > 1).sum())
    print("order_item_id runs 1..n:", (i.groupby("order_id").order_item_id.max() == i.groupby("order_id").size()).all())

    h("payments")
    print(pay.payment_type.value_counts())
    print("zero-value:", (pay.payment_value == 0).sum(), pay[pay.payment_value == 0].payment_type.value_counts().to_dict())
    print("zero installments:", (pay.payment_installments == 0).sum())
    first = pay.groupby("order_id").payment_sequential.min()
    print("orders whose payment_sequential does not start at 1:", (first != 1).sum())
    both = pd.concat([i.groupby("order_id")[["price", "freight_value"]].sum().sum(axis=1).rename("items"),
                      pay.groupby("order_id").payment_value.sum().rename("paid")], axis=1).dropna()
    gap = (both.paid - both["items"]).round(2)
    print(f"orders compared {len(both):,}; differ by >0.01: {(gap.abs() > .01).sum():,}; by >1.00: {(gap.abs() > 1).sum():,}; range {gap.min()} to {gap.max()}")

    h("items")
    print("zero/negative price:", (i.price <= 0).sum(), "| zero freight:", (i.freight_value == 0).sum(), "| freight > price:", (i.freight_value > i.price).sum())
    print("shipping_limit_date", i.shipping_limit_date.min(), "->", i.shipping_limit_date.max())
    print("shipping limit after 2018-12-31:", (i.shipping_limit_date > "2018-12-31").sum())
    print("total price all items:", round(i.price.sum(), 2), "| delivered only:", round(i[i.order_id.isin(d.order_id)].price.sum(), 2))
    x = i.merge(pay, on="order_id")
    print("price total after a naive items x payments join:", round(x.price.sum(), 2))

    h("reviews")
    print(r.review_score.value_counts().sort_index())
    n = r.groupby("order_id").agg(n=("review_score", "size"), k=("review_score", "nunique"))
    print("orders with >1 review:", (n.n > 1).sum(), "| of which scores differ:", ((n.n > 1) & (n.k > 1)).sum())
    rr = r.groupby("review_id").order_id.nunique()
    print("review_ids on >1 order:", (rr > 1).sum())
    print("tied on latest answer timestamp:", (r[r.review_answer_timestamp == r.groupby("order_id").review_answer_timestamp.transform("max")].groupby("order_id").size() > 1).sum())
    for col in DATES["order_reviews"]:
        print(col, r[col].min(), "->", r[col].max())
    print("answered before created:", (r.review_answer_timestamp < r.review_creation_date).sum())
    m = r.merge(o, on="order_id")
    print("review created before delivery:", (m.review_creation_date < m.order_delivered_customer_date.dt.normalize()).sum())
    print("blank-only comments:", r.review_comment_message.dropna().str.strip().eq("").sum())

    h("customers")
    n = c.groupby("customer_unique_id").size()
    print(f"people {len(n):,}; with >1 customer_id {(n > 1).sum():,}; max {n.max()}")
    dn = d.merge(c, on="customer_id").groupby("customer_unique_id").size()
    print(f"people with a delivered order {len(dn):,}; with 2+ {(dn > 1).sum():,} ({(dn > 1).mean():.2%})")
    print("people with >1 state:", (c.groupby("customer_unique_id").customer_state.nunique() > 1).sum(),
          "| >1 zip:", (c.groupby("customer_unique_id").customer_zip_code_prefix.nunique() > 1).sum())

    h("products")
    print("no category:", p.product_category_name.isna().sum(), "| items sold of these:", i.product_id.isin(p[p.product_category_name.isna()].product_id).sum())
    untr = p.product_category_name.dropna()
    untr = untr[~untr.isin(tr.product_category_name)]
    print("untranslated categories:", untr.value_counts().to_dict())
    print("items sold in untranslated categories:", i.product_id.isin(p.loc[untr.index].product_id).sum())
    dims = ["product_weight_g", "product_length_cm", "product_height_cm", "product_width_cm"]
    print("missing dims on same rows:", p[dims].isna().all(axis=1).sum(), "| zero weight:", (p.product_weight_g == 0).sum())
    print("never sold:", (~p.product_id.isin(i.product_id)).sum())

    h("locations")
    print("zip length != 5:", {n: int((x.str.len() != 5).sum()) for n, x in
          (("customers", c.customer_zip_code_prefix), ("sellers", s.seller_zip_code_prefix), ("geolocation", g.geolocation_zip_code_prefix))})
    print("states:", c.customer_state.nunique(), s.seller_state.nunique(), g.geolocation_state.nunique())
    box = g.geolocation_lat.between(-34, 5.5) & g.geolocation_lng.between(-74, -32)  # -32 includes Fernando de Noronha
    print("points outside rough Brazil box:", (~box).sum())
    z = g.groupby("geolocation_zip_code_prefix")
    print("zip prefixes:", z.ngroups, "| in >1 state:", (z.geolocation_state.nunique() > 1).sum(), "| >1 city spelling:", (z.geolocation_city.nunique() > 1).sum(), "| max rows per zip:", z.size().max())
    print("geo city names with non-ASCII:", g[~g.geolocation_city.str.isascii()].geolocation_city.nunique(), "distinct")
    print("customer / seller / geo cities:", c.customer_city.nunique(), s.seller_city.nunique(), g.geolocation_city.nunique())
    zip_state = z.geolocation_state.agg(lambda x: x.mode()[0])
    for n, col, st in (("customers", c.customer_zip_code_prefix, c.customer_state), ("sellers", s.seller_zip_code_prefix, s.seller_state)):
        m = col.map(zip_state)
        print(f"{n} whose state differs from their ZIP prefix:", (m.notna() & (m != st)).sum())
    print("odd seller cities:", s[s.seller_city.str.contains(r"[^a-z '\-]", regex=True)].seller_city.tolist())
    for nm, df in t.items():
        for col in df.select_dtypes(["object", "string"]).columns:
            if col.startswith("review_comment"):
                continue
            x = df[col].dropna().astype(str)
            if (x != x.str.strip()).any():
                print("leading/trailing spaces:", nm, col, int((x != x.str.strip()).sum()))


if __name__ == "__main__":
    main()
