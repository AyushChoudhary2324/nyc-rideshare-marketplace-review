"""Week 1 pipeline: raw view -> quality checks -> trips_clean.

Run from the repo root after downloading data:
    python run_week1.py

Creates marketplace.duckdb and writes the quality results to outputs/*.csv
(paste them into the README's data quality section).
"""
import os
import sys
import time
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent
SQL_FILES = ["00_setup.sql", "01_quality_checks.sql", "02_trips_clean.sql"]
REPORTS = ["dq_row_checks", "dq_duplicates", "dq_on_scene_nulls", "dq_summary"]


def add_missing_columns(con):
    """cbd_congestion_fee only exists in 2025+ files. If every downloaded file is
    older, rebuild the trips view with that column as NULL so later SQL still runs."""
    cols = {row[0] for row in con.sql("DESCRIBE trips_raw").fetchall()}
    if "cbd_congestion_fee" in cols:
        con.execute("CREATE OR REPLACE VIEW trips AS SELECT * FROM trips_raw")
    else:
        print("  note: no 2025+ files yet, adding cbd_congestion_fee as NULL")
        con.execute(
            "CREATE OR REPLACE VIEW trips AS "
            "SELECT *, CAST(NULL AS DOUBLE) AS cbd_congestion_fee FROM trips_raw"
        )


def main():
    if not list((ROOT / "data" / "raw").glob("fhvhv_tripdata_*.parquet")):
        sys.exit("No trip files in data/raw/. Run: python scripts/download.py 2024-01 2024-03")

    os.chdir(ROOT)  # SQL files use paths relative to the repo root
    con = duckdb.connect(str(ROOT / "marketplace.duckdb"))

    for name in SQL_FILES:
        t = time.time()
        print(f"running {name} ...", flush=True)
        con.execute((ROOT / "sql" / name).read_text())
        print(f"  done in {time.time() - t:.1f}s")
        if name == "00_setup.sql":
            add_missing_columns(con)

    out = ROOT / "outputs"
    out.mkdir(exist_ok=True)
    for table in REPORTS:
        print(f"\n== {table} ==")
        print(con.sql(f"SELECT * FROM {table}"))
        con.execute(f"COPY {table} TO '{(out / (table + '.csv')).as_posix()}' (HEADER)")

    bad_days = con.sql("SELECT * FROM dq_daily_coverage WHERE suspicious").fetchall()
    print(f"\n== suspicious days (under 50% of weekday median): {len(bad_days)} ==")
    for row in bad_days[:20]:
        print("  ", row)
    con.execute(f"COPY dq_daily_coverage TO '{(out / 'dq_daily_coverage.csv').as_posix()}' (HEADER)")

    con.close()
    print("\nWeek 1 pipeline complete. Database: marketplace.duckdb")


if __name__ == "__main__":
    main()
