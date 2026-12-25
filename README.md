# NYC Rideshare Marketplace Health Review

**Business question:** Riders complain about wait times in some areas and drivers say pay is falling. Where is the marketplace out of balance, why, and what should we change?

**Data:** NYC TLC High Volume For-Hire Vehicle trip records: every completed Uber and Lyft trip in New York City. 120.6M trips across Jan–Mar 2024 and Jan–Mar 2025 (the same months before and after congestion pricing began on Jan 5, 2025).
**Stack:** DuckDB (SQL), Power BI, Python (download and orchestration only).

> Status: data pipeline, quality checks and all six analysis modules complete. Next: Power BI dashboard and decision memo.

## Key findings

Comparing Jan–Mar 2025 with Jan–Mar 2024 (59.6M trips each period; Uber 74% of trips):

### Wait times, driver pay and take rate

1. **Long waits are concentrated at the airports in the evening.** In 2025, 49 of 12,360 zone-hour slots (0.4%) account for 22% of all excess rider wait time citywide. JFK and LaGuardia make up 88% of that hotspot wait (up from 67% in 2024), 77% of it between 7 PM and 1 AM, when their 90th-percentile wait reaches 13–18 minutes, about 1.8x the city's.
2. **Uber riders are waiting longer.** Uber's 90th-percentile wait rose from 7.4 to 8.3 minutes (+13%), while Lyft's stayed flat at 8.2 minutes.
3. **Driver pay is not falling.** Pay per hour on trip rose 4.6% at Uber ($59.87 → $62.63) and 3.2% at Lyft ($57.93 → $59.76). A trip-length mix check shows this is a real rate increase: shifts in short vs long trips explain under 1 percentage point of the change.
4. **Uber is keeping a bigger share of each fare.** Uber's take rate rose from 23.1% to 25.3% because average fares rose 5.4% ($24.76 → $26.10) while average driver pay per trip rose only 2.5%. The rise is sharpest on trips under 2 miles, where Uber's take went from 30.4% to 36.2%. Lyft's take rate dipped from 22.6% to 22.1%.
5. **Short trips subsidise long ones.** About 1 in 10 trips pays the driver more than the rider's fare. At Uber, 22.6% of 10+ mile trips are subsidised against 5.0% of trips under 2 miles; Lyft subsidises half as often (6.0% of trips vs Uber's 12.0%). JFK pickups are the biggest single source: 16.8% subsidised, at $7.10 per subsidised trip.

### Airports

6. **Airport trips pay drivers more, unless the queue is long.** In 2025, an Uber JFK trip pays $78 per hour on trip against $62 for city trips. That edge disappears if the driver waits more than about 12 minutes in the JFK queue (7 minutes at LaGuardia), so the airports only pay off for drivers when queues are short. Platforms are spending more to get drivers there: subsidised JFK trips rose from 13.0% to 16.6% at Uber and from 9.9% to 17.5% at Lyft.
7. **Pay does not explain the evening airport waits.** The break-even queue time is slightly *longer* in the evening (JFK 12–14 min at 7–9 PM vs 11–12 min at midday), so evening airport trips are, if anything, more worth it for drivers. The long evening waits point to a demand surge (evening arrivals) rather than drivers avoiding the airports. The data cannot show queue lengths directly, so this is the next thing to check with operations data.

### Congestion pricing (Feb–Mar 2025 vs Feb–Mar 2024, trips touching the zone vs trips outside it)

The zone was identified from the data: 37 Manhattan taxi zones where 92–97% of 2025 midday pickups carry the congestion fee ([crz_zones.csv](outputs/week3/crz_zones.csv)).

8. **Fewer, faster, pricier trips in the zone.** Relative to trips outside it, trips touching the zone fell 7.5 percentage points (about 13,000 fewer a day; −5.8% vs +1.8% outside), median speed rose 4.9 points (10.6 → 11.0 mph), and base fares rose 5.4 points more. Including the new $1.49 average fee, a trip touching the zone costs the rider 14.7% more than a year earlier ($28.63 → $32.84).
9. **Drivers gained and riders inside the zone kept their service levels.** Driver pay per hour on trip rose 4.8 points more inside the zone than outside (+7.0% vs +2.2%), mostly because trips moved faster. Long waits (90th percentile) rose only 2.4% inside the zone but 10.7% outside it.
10. **The 2024 late-night hotspots in Lower Manhattan disappeared because demand fell, not because service improved.** On weekend nights (10 PM–2 AM), trips touching the zone fell 18% while trips outside fell 6%. Wait times inside barely moved (+2%), but waits outside rose 20%, so those zones no longer stand out against the rest of the city.

*Caveat:* difference-in-differences assumes trips inside and outside the zone would have changed the same way without the policy. Other changes between the two years (platform price changes, weather, events) could also play a part.

### What the wait hotspots cost

11. **The 10 hotspot zones are worth roughly $1.9M–$5.8M a month in gross bookings ($0.5M–$1.4M in platform revenue).** This assumes 5–15% of riders in those 49 zone-hour slots give up because of the long wait; the assumption is stated, not measured, because abandoned requests are not in the data. JFK alone is 67% of it and the two airports together 87%, so the airports are where a fix pays back.

Definitions for every metric are in [metrics.md](metrics.md). Pay is per hour *on trip*: idle and en-route time are not in the data.

**Recommendation:** see [memo.md](memo.md) (in progress).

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
python run_week3.py                          # airports, congestion pricing, sizing + outputs/week3/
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
sql/06_airports.sql          module 4: airport pay and break-even queue time
sql/07_congestion_pricing.sql module 5: congestion pricing difference-in-differences
sql/08_opportunity_sizing.sql module 6: value of fixing the wait hotspots
run_week1.py                 runs 00-02, exports quality results
run_week2.py                 runs 03-05, exports analysis tables
run_week3.py                 runs 06-08, exports analysis tables
metrics.md                   metric definitions
outputs/                     quality check results (CSV)
dashboard/                   Power BI file + screenshots
```
