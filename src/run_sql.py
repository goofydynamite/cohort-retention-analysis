"""Load the Online Retail II data into SQLite and run every query in sql/ in file order.

Each query in a .sql file starts with a "-- name: something" line.
Queries that return rows are saved to outputs/<something>.csv.
Statements that only create views return nothing and are just executed.
"""
import re
import sqlite3
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
DB = ROOT / "data" / "retail.db"
SQL_DIR = ROOT / "sql"
OUT = ROOT / "outputs"

RAW_FILE = RAW / "online_retail_ii.csv.gz"
COLUMNS = {
    "Invoice": "invoice", "StockCode": "stock_code", "Description": "description",
    "Quantity": "quantity", "InvoiceDate": "invoice_date", "Price": "price",
    "Customer ID": "customer_id", "Country": "country",
}


def load(con):
    df = pd.read_csv(RAW_FILE, dtype={"Invoice": str, "StockCode": str, "Customer ID": "Int64"})
    df = df.rename(columns=COLUMNS)
    df.to_sql("raw_transactions", con, if_exists="replace", index=False, chunksize=50_000)
    print(f"loaded raw_transactions {len(df):,} rows")


def split_queries(text):
    """Return (name, sql) pairs. A block runs from one '-- name:' line to the next."""
    parts = re.split(r"^-- name:\s*(\S+)\s*$", text, flags=re.M)
    return [(parts[i], parts[i + 1]) for i in range(1, len(parts), 2)]


def run(con):
    OUT.mkdir(exist_ok=True)
    for path in sorted(SQL_DIR.glob("*.sql")):
        print(f"\n{path.name}")
        for name, sql in split_queries(path.read_text(encoding="utf-8")):
            if re.search(r"\bCREATE\s+(VIEW|TABLE)\b", sql, flags=re.I):
                con.executescript(sql)
                print(f"  built  {name}")
            else:
                df = pd.read_sql(sql, con)
                df.to_csv(OUT / f"{name}.csv", index=False, lineterminator="\n")
                print(f"  query  {name:32s} {len(df):>4} rows")


if __name__ == "__main__":
    DB.unlink(missing_ok=True)
    with sqlite3.connect(DB) as con:
        load(con)
        run(con)
