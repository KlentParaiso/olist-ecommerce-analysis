"""Build the SQLite database from the cleaned CSV files and validate it.

Reads   data/processed/*.csv and sql/*.sql
Writes  database/olist.db  (replaced only when every check passes)

Run from the project root:  python src/build_database.py
Only the Python standard library is needed.
"""
import csv
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CSV_DIR = ROOT / "data" / "processed"
SQL_DIR = ROOT / "sql"
DB = ROOT / "database" / "olist.db"
TEMP_DB = DB.with_name("olist_building.db")

# Parent tables come first, so every foreign key can find its parent row
LOAD_ORDER = ["category_translation", "geolocation", "customer_summary", "customers", "products",
              "sellers", "orders", "order_items", "order_payments", "order_reviews", "order_summary"]


def run_sql_file(con, name):
    print(f"Running sql/{name}")
    con.executescript((SQL_DIR / name).read_text(encoding="utf-8"))


def load_csv(con, table):
    """Copy one CSV into its table. Empty cells become NULL (missing)."""
    with open(CSV_DIR / f"{table}.csv", encoding="utf-8", newline="") as f:
        reader = csv.reader(f)
        header = next(reader)
        columns = [row[1] for row in con.execute(f"PRAGMA table_info({table})")]
        if header != columns:
            raise ValueError(f"{table}: CSV columns {header} do not match table columns {columns}")
        marks = ", ".join("?" * len(header))
        # SQLite turns the text into numbers where the column type is INTEGER or REAL
        con.executemany(f"INSERT INTO {table} VALUES ({marks})",
                        ([value if value != "" else None for value in row] for row in reader))
    rows = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
    print(f"  loaded {table}: {rows:,} rows")


def show_validation(con):
    """Print every check and return the number that failed."""
    rows = con.execute("SELECT check_group, check_name, expected, actual, result "
                       "FROM temp.validation_results ORDER BY check_id").fetchall()
    group = None
    for check_group, name, expected, actual, result in rows:
        if check_group != group:
            group = check_group
            print(f"\n--- {group} ---")
        show = (lambda x: f"{x:,.2f}" if isinstance(x, float) else f"{x:,}" if x is not None else "NULL")
        print(f"{result}  {name}: expected {show(expected)}, got {show(actual)}")
    failed = sum(1 for row in rows if row[4] != "PASS")
    print(f"\n{len(rows) - failed} of {len(rows)} checks passed")
    return failed


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    missing = [t for t in LOAD_ORDER if not (CSV_DIR / f"{t}.csv").exists()]
    if missing:
        sys.exit(f"Missing cleaned files: {missing}. Run python src/clean_data.py first.")

    DB.parent.mkdir(exist_ok=True)
    TEMP_DB.unlink(missing_ok=True)
    con = sqlite3.connect(TEMP_DB)
    try:
        con.execute("PRAGMA foreign_keys = ON")  # SQLite ignores foreign keys without this
        run_sql_file(con, "01_create_tables.sql")
        for table in LOAD_ORDER:
            load_csv(con, table)
        con.commit()
        run_sql_file(con, "02_create_views.sql")
        con.execute("ANALYZE")  # helps SQLite choose the best index
        con.commit()
        run_sql_file(con, "03_validation.sql")
        failed = show_validation(con)

        for view in ("vw_payment_gap_summary", "vw_repeat_rate"):
            cursor = con.execute(f"SELECT * FROM {view}")
            print(f"\n{view}\n  " + " | ".join(c[0] for c in cursor.description))
            for row in cursor:
                print("  " + " | ".join(str(v) for v in row))
    finally:
        con.close()

    if failed:
        sys.exit(f"{failed} checks failed. {DB.name} was not replaced; see {TEMP_DB}.")
    TEMP_DB.replace(DB)
    print(f"\nSaved database/{DB.name} ({DB.stat().st_size / 1024 ** 2:.0f} MB)")


if __name__ == "__main__":
    main()
