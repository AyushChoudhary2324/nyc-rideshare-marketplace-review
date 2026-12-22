"""Week 3 analysis: airports, congestion pricing, opportunity sizing.

Run from the repo root AFTER run_week1.py and run_week2.py:
    python run_week3.py

Writes every table to outputs/week3/*.csv.
"""
import os
import sys
import time
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent
SQL_FILES = ["06_airports.sql", "07_congestion_pricing.sql", "08_opportunity_sizing.sql"]
EXPORTS = [
    "airport_economics", "airport_breakeven", "airport_breakeven_by_hour",
    "crz_zones", "cp_summary", "cp_did", "cp_late_night", "cp_weekly",
    "opportunity_sizing", "opportunity_total",
]


def main():
    os.chdir(ROOT)
    db = ROOT / "marketplace.duckdb"
    if not db.exists():
        sys.exit("marketplace.duckdb not found. Run: python run_week1.py")
    con = duckdb.connect(str(db))
    tables = {r[0] for r in con.sql("SHOW TABLES").fetchall()}
    for needed, script in [("trips_clean", "run_week1.py"), ("hotspots", "run_week2.py")]:
        if needed not in tables:
            sys.exit(f"{needed} not found. Run: python {script}")

    for name in SQL_FILES:
        t = time.time()
        print(f"running {name} ...", flush=True)
        con.execute((ROOT / "sql" / name).read_text())
        print(f"  done in {time.time() - t:.1f}s")

    out = ROOT / "outputs" / "week3"
    out.mkdir(parents=True, exist_ok=True)
    for table in EXPORTS:
        con.execute(f"COPY {table} TO '{(out / (table + '.csv')).as_posix()}' (HEADER)")

    n = con.sql("SELECT COUNT(*) FROM crz_zones").fetchall()[0][0]
    print(f"\nCongestion zone: {n} taxi zones classified as inside (see crz_zones.csv)")
    print(con.sql("SELECT * FROM opportunity_total"))
    con.close()
    print(f"\nWeek 3 analysis complete. CSVs in {out}")


if __name__ == "__main__":
    main()
