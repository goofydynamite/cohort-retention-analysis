"""Turn the UCI download into data/raw/online_retail_ii.csv.gz.

The UCI file (https://archive.ics.uci.edu/dataset/502/online+retail+ii) is a zip holding
online_retail_II.xlsx, with one sheet per year:
    Year 2009-2010   525,461 rows
    Year 2010-2011   541,910 rows

This script stacks the two sheets into one table and saves it as a gzipped CSV, so the rest of
the project doesn't need to read a 45 MB Excel file every time. No rows are dropped and no values
are changed. The only type fix: Excel stores Customer ID as a decimal (12346.0) because some rows
are blank, so it is saved as a whole number instead.

    py src/prepare_raw.py path/to/online_retail_II.xlsx

Reading the Excel file takes a minute or two.
"""
import gzip
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "data" / "raw" / "online_retail_ii.csv.gz"


def main(xlsx):
    sheets = pd.read_excel(xlsx, sheet_name=None, dtype={"Invoice": str, "StockCode": str})
    for name, df in sheets.items():
        print(f"{name}: {len(df):,} rows")
    df = pd.concat(sheets.values(), ignore_index=True)
    df["Customer ID"] = df["Customer ID"].astype("Int64")
    DEST.parent.mkdir(parents=True, exist_ok=True)
    # mtime=0 keeps the file byte-for-byte the same each time it is rebuilt
    with gzip.GzipFile(DEST, "wb", mtime=0) as f:
        f.write(df.to_csv(index=False, lineterminator="\n",
                          date_format="%Y-%m-%d %H:%M:%S").encode("utf-8"))
    print(f"saved {len(df):,} rows to {DEST.relative_to(ROOT)}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: py src/prepare_raw.py path/to/online_retail_II.xlsx")
    main(sys.argv[1])
