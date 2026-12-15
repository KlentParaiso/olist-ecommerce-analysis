"""Clean the Olist CSV files and validate the result.

Reads   data/raw/*.csv        (never changed)
Writes  data/processed/*.csv  (replaced on every run)

Run from the project root:  python src/clean_data.py
The script ends with an error if any validation check fails.
Every decision is explained in docs/data_cleaning.md.
"""
import hashlib
import sys
import unicodedata
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
OUT = ROOT / "data" / "processed"

RAW_FILES = {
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
DATE_COLUMNS = {
    "order_purchase_timestamp", "order_approved_at", "order_delivered_carrier_date",
    "order_delivered_customer_date", "order_estimated_delivery_date", "shipping_limit_date",
    "review_creation_date", "review_answer_timestamp",
}
PRIMARY_KEYS = {
    "orders": ["order_id"],
    "order_items": ["order_id", "order_item_id"],
    "customers": ["customer_id"],
    "products": ["product_id"],
    "sellers": ["seller_id"],
    "order_payments": ["order_id", "payment_sequential"],
    "order_reviews": ["order_id"],
    "geolocation": ["zip_code_prefix"],
    "category_translation": ["product_category_name"],
    "order_summary": ["order_id"],
    "customer_summary": ["customer_unique_id"],
}

# Monthly trend period: 1 January 2017 up to and including 31 August 2018
TREND_START, TREND_END = pd.Timestamp("2017-01-01"), pd.Timestamp("2018-09-01")
DATA_END = pd.Timestamp("2018-12-31")

# Translations that are missing from the source file
NEW_TRANSLATIONS = {
    "pc_gamer": "pc_gamer",
    "portateis_cozinha_e_preparadores_de_alimentos": "portable_kitchen_and_food_preparers",
    "unknown": "unknown",
}
# Spelling mistakes in the source English names
ENGLISH_SPELLING = {
    "costruction_tools_garden": "construction_tools_garden",
    "costruction_tools_tools": "construction_tools_tools",
    "home_confort": "home_comfort",
    "fashio_female_clothing": "fashion_female_clothing",
    "arts_and_craftmanship": "arts_and_craftsmanship",
}
# Seller "cities" that are not a city (a state or a number). Email addresses are found by their "@".
# These take the main city of the seller's own ZIP prefix.
NOT_A_CITY = {"sp", "sp / sp", "bahia", "parana", "santa catarina", "minas gerais", "centro",
              "04482255"}
# Seller city names with a spelling mistake or extra text
SELLER_CITY_FIXES = {
    "andira-pr": "andira",
    "angra dos reis rj": "angra dos reis",
    "ao bernardo do campo": "sao bernardo do campo",
    "aguas claras df": "aguas claras",
    "arraial d'ajuda (porto seguro)": "arraial d'ajuda",
    "auriflama/sp": "auriflama",
    "balenario camboriu": "balneario camboriu",
    "barbacena/ minas gerais": "barbacena",
    "belo horizont": "belo horizonte",
    "brasilia df": "brasilia",
    "carapicuiba / sao paulo": "carapicuiba",
    "cariacica / es": "cariacica",
    "cascavael": "cascavel",
    "floranopolis": "florianopolis",
    "garulhos": "guarulhos",
    "jacarei / sao paulo": "jacarei",
    "ji parana": "ji-parana",
    "juzeiro do norte": "juazeiro do norte",
    "lages - sc": "lages",
    "maua/sao paulo": "maua",
    "mogi das cruses": "mogi das cruzes",
    "mogi das cruzes / sp": "mogi das cruzes",
    "novo hamburgo, rio grande do sul, brasil": "novo hamburgo",
    "paincandu": "paicandu",
    "pinhais/pr": "pinhais",
    "portoferreira": "porto ferreira",
    "ribeirao preto / sao paulo": "ribeirao preto",
    "ribeirao pretp": "ribeirao preto",
    "riberao preto": "ribeirao preto",
    "rio de janeiro / rio de janeiro": "rio de janeiro",
    "rio de janeiro \\rio de janeiro": "rio de janeiro",
    "rio de janeiro, rio de janeiro, brasil": "rio de janeiro",
    "robeirao preto": "ribeirao preto",
    "s jose do rio preto": "sao jose do rio preto",
    "sando andre": "santo andre",
    "santa barbara d oeste": "santa barbara d'oeste",
    "santo andre/sao paulo": "santo andre",
    "sao bernardo do capo": "sao bernardo do campo",
    "sao jose do rio pret": "sao jose do rio preto",
    "sao jose dos pinhas": "sao jose dos pinhais",
    "sao miguel d'oeste": "sao miguel do oeste",
    "sao paluo": "sao paulo",
    "sao paulo - sp": "sao paulo",
    "sao paulo / sao paulo": "sao paulo",
    "sao paulo sp": "sao paulo",
    "sao paulop": "sao paulo",
    "sao pauo": "sao paulo",
    "sao sebastiao da grama/sp": "sao sebastiao da grama",
    "sbc": "sao bernardo do campo",
    "sbc/sp": "sao bernardo do campo",
    "scao jose do rio pardo": "sao jose do rio pardo",
    "tabao da serra": "taboao da serra",
}


# ---------------------------------------------------------------- helpers

def read_table(path):
    """Read a CSV. Only empty cells count as missing; IDs and ZIP codes stay text."""
    header = pd.read_csv(path, nrows=0, encoding="utf-8-sig").columns
    as_text = {c: "string" for c in header
               if c.endswith("_id") and c != "order_item_id" or "zip_code" in c}
    dates = [c for c in header if c in DATE_COLUMNS or c in ("first_order_date", "last_order_date")]
    df = pd.read_csv(path, encoding="utf-8-sig", dtype=as_text, keep_default_na=False, na_values=[""])
    for c in dates:
        df[c] = pd.to_datetime(df[c], format="%Y-%m-%d %H:%M:%S")  # fails on an invalid date
    return df


def plain_text(s):
    """Lower case, no accents, single spaces: 'São  Paulo' -> 'sao paulo'."""
    def fix(x):
        x = unicodedata.normalize("NFKD", x.replace("´", "'"))
        return " ".join(x.encode("ascii", "ignore").decode().lower().split())
    return s.map(fix)


def most_common(df, group, value):
    """Most frequent value per group. Ties go to the first name in A-Z order."""
    counts = df.groupby([group, value]).size().reset_index(name="n")
    counts = counts.sort_values([group, "n", value], ascending=[True, False, True])
    return counts.drop_duplicates(group).set_index(group)[value]


def flag(condition):
    """Store True/False as 1/0, which SQLite and Power BI both read easily."""
    return condition.astype("Int64")


def cents(s):
    """Money as whole cents, so totals compare exactly."""
    return int((s * 100).round().sum())


def brl(c):
    return f"R${c / 100:,.2f}"


def checksums():
    return {f: hashlib.sha256((RAW / f).read_bytes()).hexdigest() for f in RAW_FILES.values()}


# ---------------------------------------------------------------- cleaning

def clean_orders(raw):
    df = raw.copy()
    purchase, approved = df.order_purchase_timestamp, df.order_approved_at
    carrier, received = df.order_delivered_carrier_date, df.order_delivered_customer_date
    promised = df.order_estimated_delivery_date

    df["purchase_month"] = purchase.dt.strftime("%Y-%m-01")
    df["is_trend_period"] = flag((purchase >= TREND_START) & (purchase < TREND_END))
    df["is_delivered"] = flag(df.order_status == "delivered")
    valid = (df.order_status == "delivered") & received.notna()
    df["is_delivery_measurable"] = flag(valid)
    # Delivery measures stay empty when the order cannot be measured
    df["delivery_days"] = ((received - purchase).dt.total_seconds() / 86400).round(2).where(valid)
    gap = (received.dt.normalize() - promised.dt.normalize()).dt.days.where(valid)
    df["days_after_promise"] = gap.astype("Int64")
    df["is_late"] = flag(gap > 0).where(valid)

    df["flag_carrier_before_purchase"] = flag(carrier < purchase)
    df["flag_carrier_before_approval"] = flag(carrier < approved)
    df["flag_received_before_carrier"] = flag(received < carrier)
    return df


def clean_order_items(raw):
    df = raw.copy()
    df["flag_shipping_limit_error"] = flag(df.shipping_limit_date > DATA_END)
    return df


def clean_reviews(raw):
    df = raw.sort_values("review_answer_timestamp", kind="stable").drop_duplicates("order_id", keep="last")
    df = df.sort_index()
    for c in ("review_comment_title", "review_comment_message"):
        text = df[c].str.replace(r"\s*[\r\n]+\s*", " ", regex=True).str.strip()
        df[c] = text.mask(text == "")
    return df


def clean_translation(raw):
    df = raw.copy()
    df["product_category_name_english"] = df.product_category_name_english.replace(ENGLISH_SPELLING)
    extra = pd.DataFrame(NEW_TRANSLATIONS.items(), columns=df.columns)
    return pd.concat([df, extra], ignore_index=True)


def clean_products(raw, translation):
    df = raw.rename(columns={"product_name_lenght": "product_name_length",
                             "product_description_lenght": "product_description_length"})
    df["product_category_name"] = df.product_category_name.fillna("unknown")
    numbers = [c for c in df.columns if c not in ("product_id", "product_category_name")]
    df[numbers] = df[numbers].astype("Int64")
    df["product_weight_g"] = df.product_weight_g.mask(df.product_weight_g == 0)
    names = translation.set_index("product_category_name").product_category_name_english
    df.insert(2, "product_category_name_english", df.product_category_name.map(names))
    return df


def clean_geolocation(raw):
    """One row per ZIP prefix: middle (median) point plus most common city and state."""
    df = raw.drop_duplicates()
    df = df.set_axis(["zip_code_prefix", "latitude", "longitude", "city", "state"], axis=1)
    df["city"] = plain_text(df.city)
    # Rough box around Brazil, including the islands of Fernando de Noronha
    in_brazil = df.latitude.between(-34, 5.5) & df.longitude.between(-74, -32)
    good = df[in_brazil].groupby("zip_code_prefix")
    out = pd.DataFrame({
        "latitude": good.latitude.median().round(6),
        "longitude": good.longitude.median().round(6),
        "city": most_common(df, "zip_code_prefix", "city"),
        "state": most_common(df, "zip_code_prefix", "state"),
        "point_count": good.size(),
    })
    out["point_count"] = out.point_count.fillna(0).astype("Int64")
    out.index.name = "zip_code_prefix"
    return out.sort_index().reset_index()


def is_not_a_city(city):
    return city.isin(NOT_A_CITY) | city.str.contains("@", regex=False)


def clean_sellers(raw, geo, raw_geo):
    df = raw.copy()
    df["seller_city_original"], df["seller_state_original"] = df.seller_city, df.seller_state
    by_zip = geo.set_index("zip_code_prefix")
    zip_city, zip_state = (df.seller_zip_code_prefix.map(by_zip[c]) for c in ("city", "state"))

    city = plain_text(df.seller_city)
    city = city.replace(SELLER_CITY_FIXES)
    df["seller_city"] = city.mask(is_not_a_city(city), zip_city)

    # Change a state only when the ZIP code AND the city both point to the same other state
    places = pd.DataFrame({"city": plain_text(raw_geo.geolocation_city), "state": raw_geo.geolocation_state})
    city_state = df.seller_city.map(most_common(places, "city", "state"))
    # ("aguas claras df" names its state, DF, in the original city text)
    city_state = city_state.mask(plain_text(df.seller_city_original) == "aguas claras df", "DF")
    wrong = zip_state.notna() & (zip_state != df.seller_state) & (city_state == zip_state)
    df["seller_state"] = df.seller_state.mask(wrong, zip_state)
    return df


def build_order_summary(orders, items, payments, reviews, customers):
    """One row per order. Each table is added up per order BEFORE joining, so nothing is double counted."""
    i = items.groupby("order_id").agg(
        item_count=("order_item_id", "size"), seller_count=("seller_id", "nunique"),
        merchandise_value=("price", "sum"), freight_value=("freight_value", "sum"))
    p = payments.groupby("order_id").agg(
        payment_line_count=("payment_value", "size"), payment_value=("payment_value", "sum"))
    df = orders[["order_id", "customer_id"]].merge(
        customers[["customer_id", "customer_unique_id"]], on="customer_id", how="left", validate="one_to_one")
    for part in (i, p, reviews.set_index("order_id")[["review_score"]]):
        df = df.merge(part, left_on="order_id", right_index=True, how="left", validate="one_to_one")
    for c in ("item_count", "seller_count", "payment_line_count"):
        df[c] = df[c].fillna(0).astype("Int64")
    df["review_score"] = df.review_score.astype("Int64")
    for c in ("merchandise_value", "freight_value", "payment_value"):
        df[c] = df[c].round(2)
    df["payment_difference"] = (df.payment_value - df.merchandise_value - df.freight_value).round(2)
    return df


def build_customer_summary(orders, customers):
    """One row per real person. Location comes from the person's latest order."""
    df = orders.merge(customers, on="customer_id", validate="one_to_one")
    df = df.sort_values(["order_purchase_timestamp", "order_id"])
    df["delivered_date"] = df.order_purchase_timestamp.dt.date.where(df.is_delivered == 1)
    out = df.groupby("customer_unique_id").agg(
        latest_zip_code_prefix=("customer_zip_code_prefix", "last"),
        latest_city=("customer_city", "last"), latest_state=("customer_state", "last"),
        first_order_date=("order_purchase_timestamp", "min"),
        last_order_date=("order_purchase_timestamp", "max"),
        total_orders=("order_id", "size"), delivered_orders=("is_delivered", "sum"),
        delivered_purchase_days=("delivered_date", "nunique")).reset_index()
    out["is_repeat_customer"] = flag(out.delivered_orders >= 2)
    return out


# ---------------------------------------------------------------- validation

def validate(raw, new, before, after):
    """Compare the raw files with the cleaned files as saved on disk."""
    results = []

    def check(name, expected, actual, show=str):
        results.append(expected == actual)
        print(f"{'PASS' if expected == actual else 'FAIL'}  {name}: expected {show(expected)}, got {show(actual)}")

    def same(a, b):
        return a.reset_index(drop=True).equals(b.reset_index(drop=True))

    n = "{:,}".format
    ro, ri, rp, rr = raw["orders"], raw["order_items"], raw["order_payments"], raw["order_reviews"]
    o, i, p, r = new["orders"], new["order_items"], new["order_payments"], new["order_reviews"]
    os_, cs = new["order_summary"], new["customer_summary"]

    print("\n--- Raw files ---")
    check("raw files unchanged by this run", before, after, lambda x: f"{len(x)} matching checksums" if x == before else "DIFFERENT")

    print("\n--- Row counts ---")
    for t in ("orders", "order_items", "customers", "products", "sellers", "order_payments"):
        check(f"{t} keeps every row", len(raw[t]), len(new[t]), n)
    check("order_reviews has one row per reviewed order", rr.order_id.nunique(), len(r), n)
    check("geolocation has one row per ZIP prefix", raw["geolocation"].geolocation_zip_code_prefix.nunique(), len(new["geolocation"]), n)
    check("category_translation adds 3 rows", len(raw["category_translation"]) + 3, len(new["category_translation"]), n)
    check("order_summary has one row per order", len(ro), len(os_), n)
    check("customer_summary has one row per person", raw["customers"].customer_unique_id.nunique(), len(cs), n)

    print("\n--- Primary keys ---")
    for t, key in PRIMARY_KEYS.items():
        bad = int(new[t].duplicated(key).sum() + new[t][key].isna().any(axis=1).sum())
        check(f"{t} key {' + '.join(key)} repeated or missing", 0, bad)

    print("\n--- Original values kept ---")
    for t in ("orders", "order_items", "customers", "order_payments"):
        check(f"{t}: original columns identical", True, same(raw[t], new[t][raw[t].columns]))
    keep = ["review_id", "order_id", "review_score", "review_creation_date", "review_answer_timestamp"]
    kept = rr.merge(r[["review_id", "order_id"]], on=["review_id", "order_id"])
    check("order_reviews: kept rows match raw", True, same(kept[keep], r[keep]))
    latest = rr.groupby("order_id").review_answer_timestamp.max()
    check("order_reviews: kept review is the latest", 0, int((r.review_answer_timestamp != r.order_id.map(latest)).sum()))

    print("\n--- Relationships (rows with no parent) ---")
    for child, cc, parent, pc in [
        ("orders", "customer_id", "customers", "customer_id"),
        ("order_items", "order_id", "orders", "order_id"),
        ("order_items", "product_id", "products", "product_id"),
        ("order_items", "seller_id", "sellers", "seller_id"),
        ("order_payments", "order_id", "orders", "order_id"),
        ("order_reviews", "order_id", "orders", "order_id"),
        ("products", "product_category_name", "category_translation", "product_category_name"),
        ("order_summary", "order_id", "orders", "order_id"),
        ("customers", "customer_unique_id", "customer_summary", "customer_unique_id"),
    ]:
        check(f"{child}.{cc} -> {parent}", 0, int((~new[child][cc].isin(new[parent][pc])).sum()))

    print("\n--- Financial totals ---")
    for label, rs, s, summary in [("item price", ri.price, i.price, "merchandise_value"),
                                  ("freight", ri.freight_value, i.freight_value, "freight_value"),
                                  ("payments", rp.payment_value, p.payment_value, "payment_value")]:
        check(f"{label}: raw vs clean", cents(rs), cents(s), brl)
        check(f"{label}: raw vs order_summary", cents(rs), cents(os_[summary].dropna()), brl)
    delivered = ro.loc[ro.order_status == "delivered", "order_id"]
    joined = o.merge(os_, on="order_id", validate="one_to_one")
    check("delivered item price: raw vs orders joined to order_summary",
          cents(ri[ri.order_id.isin(delivered)].price), cents(joined[joined.is_delivered == 1].merchandise_value.dropna()), brl)
    full = i.merge(o, on="order_id", validate="many_to_one").merge(new["products"], on="product_id", validate="many_to_one")\
            .merge(new["sellers"], on="seller_id", validate="many_to_one").merge(new["customers"], on="customer_id", validate="many_to_one")
    check("item price after joining orders, products, sellers, customers", cents(ri.price), cents(full.price), brl)

    print("\n--- Business rules, recalculated from raw ---")
    d = ro[(ro.order_status == "delivered") & ro.order_delivered_customer_date.notna()]
    late = int((d.order_delivered_customer_date.dt.date > d.order_estimated_delivery_date.dt.date).sum())
    check("measurable deliveries", len(d), int(o.is_delivery_measurable.sum()), n)
    check("late orders", late, int(o.is_late.sum()), n)
    check("on-time orders", len(d) - late, int((o.is_late == 0).sum()), n)
    month = ro.order_purchase_timestamp.dt.strftime("%Y-%m")
    check("orders in trend period", int(month.between("2017-01", "2018-08").sum()), int(o.is_trend_period.sum()), n)
    people = ro[ro.order_status == "delivered"].merge(raw["customers"], on="customer_id").customer_unique_id.value_counts()
    check("people with a delivered order", len(people), int((cs.delivered_orders > 0).sum()), n)
    check("repeat customers", int((people > 1).sum()), int(cs.is_repeat_customer.sum()), n)
    check("orders counted in customer_summary", len(ro), int(cs.total_orders.sum()), n)

    print(f"\n{sum(results)} of {len(results)} checks passed")
    return all(results)


def report_impact(raw, new):
    """Numbers quoted in docs/data_cleaning.md."""
    o, r, s, g, pr = (new[k] for k in ("orders", "order_reviews", "sellers", "geolocation", "products"))
    rr, rg = raw["order_reviews"], raw["geolocation"]
    cs, os_ = new["customer_summary"], new["order_summary"]
    print("\n--- Impact of cleaning ---")
    print(f"reviews removed: {len(rr) - len(r):,}; average score {rr.review_score.mean():.4f} -> {r.review_score.mean():.4f}")
    by_created = rr.sort_values(["review_creation_date", "review_answer_timestamp"]).drop_duplicates("order_id", keep="last")
    other = r.merge(by_created, on="order_id")
    print(f"orders where 'latest created' is another review: {(other.review_id_x != other.review_id_y).sum()}, with another score: {(other.review_score_x != other.review_score_y).sum()}")
    k = rr.merge(r[["review_id", "order_id"]], on=["review_id", "order_id"])
    print(f"kept messages with line breaks replaced: {k.review_comment_message.str.contains(r'[\r\n]', na=False).sum():,}; "
          f"blank titles / messages set to missing: {k.review_comment_title.str.strip().eq('').sum()} / {k.review_comment_message.str.strip().eq('').sum()}")
    print(f"geolocation rows: {len(rg):,} -> {len(rg.drop_duplicates()):,} after exact duplicates -> {len(g):,} ZIP prefixes; without coordinates: {g.latitude.isna().sum()} {g[g.latitude.isna()].zip_code_prefix.tolist()}")
    for t, c in (("customers", "customer_zip_code_prefix"), ("sellers", "seller_zip_code_prefix")):
        print(f"{t} with no usable coordinates: {(~new[t][c].isin(g[g.latitude.notna()].zip_code_prefix)).sum():,}")
    print(f"products: unknown category {(pr.product_category_name == 'unknown').sum()}, no translation left {pr.product_category_name_english.isna().sum()}, weight missing {pr.product_weight_g.isna().sum()}")
    print(f"products with corrected English name: {pr.product_category_name_english.isin(ENGLISH_SPELLING.values()).sum():,}")
    sc, ss = s.seller_city != s.seller_city_original, s.seller_state != s.seller_state_original
    sold = new["order_items"]
    changed = sold[sold.seller_id.isin(s[ss].seller_id)]
    print(f"sellers: city changed {sc.sum()} (from ZIP: {is_not_a_city(plain_text(s.seller_city_original)).sum()}), state changed {ss.sum()} affecting {len(changed):,} items worth {brl(cents(changed.price))}")
    print("state changes:", s[ss].groupby(["seller_state_original", "seller_state"]).size().to_dict())
    print(f"unused city fixes: {sorted(set(SELLER_CITY_FIXES) - set(plain_text(s.seller_city_original)))}; missing cities: {s.seller_city.isna().sum()}")
    zs = s.seller_zip_code_prefix.map(g.set_index("zip_code_prefix").state)
    print("state still differs from ZIP:", s[zs.notna() & (zs != s.seller_state)][["seller_zip_code_prefix", "seller_city", "seller_state"]].values.tolist())
    print("order flags:", {c: int(o[c].sum()) for c in o if c.startswith("flag_")}, "| shipping limit:", int(sold.flag_shipping_limit_error.sum()))
    print(f"orders outside trend period (kept): {(o.is_trend_period == 0).sum()}; delivered but not measurable: {((o.is_delivered == 1) & (o.is_delivery_measurable == 0)).sum()}")
    print(f"late rate: {o.is_late.mean():.4%}")
    both = os_.payment_difference.dropna().abs()
    print(f"orders with payment difference over R$0.01: {(both > 0.01).sum()} of {len(both):,}")
    buyers = cs[cs.delivered_orders > 0]
    print(f"repeat rate: {buyers.is_repeat_customer.mean():.4%}; repeat on different days: {(buyers.delivered_purchase_days > 1).sum():,} = {(buyers.delivered_purchase_days > 1).mean():.4%}")
    print("missing values:", {t: {c: int(v) for c, v in df.isna().sum().items() if v} for t, df in new.items()})


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    missing = [f for f in RAW_FILES.values() if not (RAW / f).exists()]
    if missing:
        sys.exit(f"Missing files in {RAW}: {missing}")

    before = checksums()
    raw = {t: read_table(RAW / f) for t, f in RAW_FILES.items()}

    new = {"orders": clean_orders(raw["orders"]), "order_items": clean_order_items(raw["order_items"]),
           "customers": raw["customers"].copy(), "order_payments": raw["order_payments"].copy(),
           "order_reviews": clean_reviews(raw["order_reviews"]),
           "category_translation": clean_translation(raw["category_translation"]),
           "geolocation": clean_geolocation(raw["geolocation"])}
    new["products"] = clean_products(raw["products"], new["category_translation"])
    new["sellers"] = clean_sellers(raw["sellers"], new["geolocation"], raw["geolocation"])
    new["order_summary"] = build_order_summary(*(new[t] for t in ("orders", "order_items", "order_payments", "order_reviews", "customers")))
    new["customer_summary"] = build_customer_summary(new["orders"], new["customers"])

    OUT.mkdir(parents=True, exist_ok=True)
    for t, df in new.items():
        df.to_csv(OUT / f"{t}.csv", index=False, encoding="utf-8", date_format="%Y-%m-%d %H:%M:%S", lineterminator="\n")
        print(f"saved data/processed/{t}.csv  {len(df):,} rows x {df.shape[1]} columns")

    # Validate the saved files, not the tables in memory
    saved = {t: read_table(OUT / f"{t}.csv") for t in new}
    passed = validate(raw, saved, before, checksums())
    report_impact(raw, saved)
    sys.exit(0 if passed else 1)


if __name__ == "__main__":
    main()
