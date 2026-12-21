# NYC Rideshare Marketplace Health Review

**Business question:** Riders complain about wait times in some areas and drivers say pay is falling. Where is the marketplace out of balance, why, and what should we change?

**Data:** NYC TLC High Volume For-Hire Vehicle trip records: every completed Uber and Lyft trip in New York City. 120.6M trips across Jan–Mar 2024 and Jan–Mar 2025 (the same months before and after congestion pricing began on Jan 5, 2025).
**Stack:** DuckDB (SQL), Power BI, Python (download and orchestration only).

> Status: data pipeline and quality checks complete; core analysis (wait hotspots, driver pay, take rate) in progress. Dashboard and memo to follow.

## Key findings

_To be filled from the analysis. Each finding = one sentence with a number._

1. [Wait hotspots]
2. [Driver pay: real change or trip-mix shift]
3. [Take rate pattern]
4. [Congestion pricing impact]

**Recommendation:** see [memo.md](memo.md).

## Dashboard

_[Link + screenshots]_

## Data quality

The source data is submitted by the companies and not verified by TLC, so every row is checked before analysis. Results from `run_week1.py` on 120,585,872 raw rows (see `outputs/`):

| Check | Rows | % of rows | Action |
|---|---|---|---|
| Not Uber or Lyft | 0 | 0.000 | Dropped |
| Pickup in a different month from its file | 0 | 0.000 | Dropped |
| Pickup before request | 1,177,295 | 0.976 | Dropped (cause not documented by TLC; timestamps can't give a valid wait time) |
| Drop-off not after pickup | 19 | 0.000 | Dropped |
| Wait over 60 min | 8,470 | 0.007 | Dropped |
| Zero or negative miles | 16,582 | 0.014 | Dropped |
| Trip time under 1 min or over 4 h | 9,983 | 0.008 | Dropped |
| Fare zero or negative | 100,227 | 0.083 | Dropped |
| Driver pay negative | 929 | 0.001 | Dropped |
| Driver paid more than fare | 12,864,236 | 10.668 | Kept: a platform subsidy, not an error (analysed in module 3) |
| Unknown zone (264, 265) | 4,858,104 | 4.029 | Kept in totals, excluded from zone-level analysis |
| Exact duplicates | 1,620 | 0.001 | Kept (negligible) |
| Days under 50% of weekday median | 0 days | | No coverage gaps |
| **Rows kept** | **119,278,029** | **98.915** | 1.085% dropped (rows can fail more than one check) |

`on_scene_datetime` (driver arrival) is missing for 83.9% of Lyft trips and 0% of Uber trips, so wait time is measured as request → pickup for both companies.

**Limitations:** the data holds completed trips only. There are no cancellations, unfulfilled requests, driver IDs or online hours. Wait time is used as the proxy for driver shortage, and driver pay is measured per hour on trip, not per online hour.

## Metric definitions

See [metrics.md](metrics.md).

## How to reproduce

```bash
pip install -r requirements.txt
python scripts/download.py 2024-01 2025-06   # about 400-500 MB per month
python run_week1.py                          # builds marketplace.duckdb + outputs/
python run_week2.py                          # analysis tables + outputs/week2/
```

## Repo structure

```
scripts/download.py          download monthly Parquet files + zone lookup
sql/00_setup.sql             raw view over all months, zone table
sql/01_quality_checks.sql    data quality checks
sql/02_trips_clean.sql       cleaned trip table with derived columns
sql/03_wait_hotspots.sql     module 1: zone x hour wait times, hotspots
sql/04_driver_pay.sql        module 2: driver pay trends, rate vs trip-mix split
sql/05_take_rate.sql         module 3: take rate, subsidised trips
run_week1.py                 runs 00-02, exports quality results
run_week2.py                 runs 03-05, exports analysis tables
metrics.md                   metric definitions
outputs/                     quality check results (CSV)
dashboard/                   Power BI file + screenshots
```
