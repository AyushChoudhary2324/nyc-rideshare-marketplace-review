"""Week 2 analysis: wait hotspots, driver pay, take rate.

Run from the repo root AFTER run_week1.py:
    python run_week2.py

Adds analysis tables to marketplace.duckdb, prints the headline results and
writes every table to outputs/week2/*.csv (Power BI reads these in Week 4).
"""
import os
import sys
import time
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent
SQL_FILES = ["03_wait_hotspots.sql", "04_driver_pay.sql", "05_take_rate.sql"]
EXPORTS = [
    "zone_hour", "city_hour", "hotspots", "hotspot_summary",
    "company_monthly", "pay_by_bucket", "pay_yoy_mix",
    "take_by_bucket", "take_by_hour", "subsidy_zones",
]


def show(con, title, query):
    print(f"\n== {title} ==")
    print(con.sql(query))


def main():
    os.chdir(ROOT)
    db = ROOT / "marketplace.duckdb"
    if not db.exists():
        sys.exit("marketplace.duckdb not found. Run: python run_week1.py")
    con = duckdb.connect(str(db))
    if "trips_clean" not in {r[0] for r in con.sql("SHOW TABLES").fetchall()}:
        sys.exit("trips_clean not found. Run: python run_week1.py")

    for name in SQL_FILES:
        t = time.time()
        print(f"running {name} ...", flush=True)
        con.execute((ROOT / "sql" / name).read_text())
        print(f"  done in {time.time() - t:.1f}s")

    out = ROOT / "outputs" / "week2"
    out.mkdir(parents=True, exist_ok=True)
    for table in EXPORTS:
        con.execute(f"COPY {table} TO '{(out / (table + '.csv')).as_posix()}' (HEADER)")

    show(con, "1. Wait hotspots: how concentrated is the problem?",
         "SELECT * FROM hotspot_summary")
    show(con, "1. Top 15 hotspots, latest year (by excess rider-minutes per day)",
         """SELECT borough, zone, day_type, req_hour, trips_per_day, p50_wait, p90_wait,
                   city_p90, p90_vs_city, excess_rider_min_per_day
            FROM hotspots WHERE yr = (SELECT MAX(yr) FROM hotspots)
            ORDER BY excess_rider_min_per_day DESC LIMIT 15""")
    show(con, "2. Driver pay per trip-hour by month",
         """SELECT company, trip_month, trips,
                   ROUND(pay_per_trip_hour, 2) AS pay_per_trip_hour,
                   ROUND(pay_per_mile, 2) AS pay_per_mile,
                   ROUND(100 * tip_share, 1) AS tip_share_pct,
                   ROUND(avg_miles, 2) AS avg_miles,
                   ROUND(100 * take_rate, 1) AS take_rate_pct
            FROM company_monthly ORDER BY company, trip_month""")
    show(con, "2. Year-over-year pay change: real rate change vs trip-mix effect",
         "SELECT * FROM pay_yoy_mix")
    show(con, "3. Take rate and subsidised trips by trip length",
         "SELECT * FROM take_by_bucket")
    show(con, "3. Top 10 pickup zones for subsidised trips, latest year",
         "SELECT * FROM subsidy_zones LIMIT 10")

    con.close()
    print(f"\nWeek 2 analysis complete. CSVs in {out}")


if __name__ == "__main__":
    main()
