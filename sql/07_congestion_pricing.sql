-- 07_congestion_pricing.sql  (Module 5: what did congestion pricing do?)
-- MTA congestion pricing began Jan 5, 2025. Design: difference-in-differences.
--   change inside the zone (2024 -> 2025)  minus  change outside the zone (2024 -> 2025)
-- Same calendar months both years (Feb-Mar), so seasonality cancels out.
-- January is left out of the comparison because Jan 1-4, 2025 were before pricing.

-- Step 1: which taxi zones are inside the Congestion Relief Zone?
-- Data-driven: a pickup zone is "inside" if at least 90% of its 2025 pickups
-- (weekdays 10 AM-4 PM, when pricing is certainly in force) carry the fee.
-- Check this list against the MTA map before quoting it.
CREATE OR REPLACE TABLE crz_zones AS
SELECT
    t.pu_zone AS location_id,
    zn.borough,
    zn.zone,
    COUNT(*)  AS pickups_2025,
    ROUND(100.0 * COUNT(*) FILTER (WHERE t.cbd_congestion_fee > 0) / COUNT(*), 1) AS pct_with_fee
FROM trips_clean t
JOIN zones zn ON zn.location_id = t.pu_zone
WHERE year(t.trip_month) = 2025
  AND NOT t.is_weekend
  AND t.req_hour BETWEEN 10 AND 15
  AND t.pu_zone NOT IN (264, 265)
GROUP BY ALL
HAVING COUNT(*) >= 500
   AND COUNT(*) FILTER (WHERE t.cbd_congestion_fee > 0) >= 0.9 * COUNT(*)
ORDER BY location_id;

-- Step 2: label every Feb-Mar trip as touching the zone (starts or ends inside) or not.
-- The same zone-based rule is used in both years, so 2024 and 2025 are comparable.
CREATE OR REPLACE TABLE cp_trips AS
SELECT
    year(trip_month)                                          AS yr,
    CASE WHEN pu_zone IN (SELECT location_id FROM crz_zones)
           OR do_zone IN (SELECT location_id FROM crz_zones)
         THEN 'Touches zone' ELSE 'Outside zone' END          AS grp,
    CAST(pickup_datetime AS DATE)                             AS day,
    is_weekend, req_hour,
    trip_miles, trip_min, wait_min, fare, driver_pay, cbd_congestion_fee
FROM trips_clean
WHERE month(trip_month) IN (2, 3)
  AND pu_zone NOT IN (264, 265) AND do_zone NOT IN (264, 265);

-- Step 3: one row per year x group
CREATE OR REPLACE TABLE cp_summary AS
SELECT
    yr, grp,
    COUNT(*) / COUNT(DISTINCT day)                    AS trips_per_day,
    quantile_cont(trip_miles / (trip_min / 60), 0.5)  AS median_mph,
    AVG(trip_min)                                     AS avg_trip_min,
    quantile_cont(wait_min, 0.9)                      AS p90_wait,
    AVG(fare)                                         AS avg_fare,
    SUM(driver_pay) / SUM(trip_min / 60)              AS pay_per_trip_hour,
    AVG(COALESCE(cbd_congestion_fee, 0))              AS avg_cbd_fee
FROM cp_trips
GROUP BY ALL;

-- Step 4: the difference-in-differences table
CREATE OR REPLACE TABLE cp_did AS
WITH long AS (
    UNPIVOT cp_summary
    ON trips_per_day, median_mph, avg_trip_min, p90_wait, avg_fare, pay_per_trip_hour, avg_cbd_fee
    INTO NAME metric VALUE val
), wide AS (
    SELECT
        metric,
        MAX(val) FILTER (WHERE grp = 'Touches zone' AND yr = 2024) AS in_2024,
        MAX(val) FILTER (WHERE grp = 'Touches zone' AND yr = 2025) AS in_2025,
        MAX(val) FILTER (WHERE grp = 'Outside zone' AND yr = 2024) AS out_2024,
        MAX(val) FILTER (WHERE grp = 'Outside zone' AND yr = 2025) AS out_2025
    FROM long
    GROUP BY metric
)
SELECT
    metric,
    ROUND(in_2024, 2) AS in_2024, ROUND(in_2025, 2) AS in_2025,
    ROUND(100 * (in_2025 / NULLIF(in_2024, 0) - 1), 1)   AS pct_change_inside,
    ROUND(out_2024, 2) AS out_2024, ROUND(out_2025, 2) AS out_2025,
    ROUND(100 * (out_2025 / NULLIF(out_2024, 0) - 1), 1) AS pct_change_outside,
    ROUND(100 * (in_2025 / NULLIF(in_2024, 0) - 1)
        - 100 * (out_2025 / NULLIF(out_2024, 0) - 1), 1) AS did_pct_points
FROM wide
ORDER BY metric;

-- Step 5: the late-night lead from module 1 (weekend 10 PM-2 AM)
CREATE OR REPLACE TABLE cp_late_night AS
SELECT
    yr, grp,
    COUNT(*) / COUNT(DISTINCT day)        AS trips_per_night,
    ROUND(quantile_cont(wait_min, 0.5), 2) AS p50_wait,
    ROUND(quantile_cont(wait_min, 0.9), 2) AS p90_wait
FROM cp_trips
WHERE is_weekend AND req_hour IN (22, 23, 0, 1)
GROUP BY ALL
ORDER BY grp, yr;

-- Step 6: weekly trend Jan-Mar for the dashboard (pricing starts in week 2 of 2025)
CREATE OR REPLACE TABLE cp_weekly AS
SELECT
    year(trip_month) AS yr,
    week(pickup_datetime) AS iso_week,
    CASE WHEN pu_zone IN (SELECT location_id FROM crz_zones)
           OR do_zone IN (SELECT location_id FROM crz_zones)
         THEN 'Touches zone' ELSE 'Outside zone' END AS grp,
    COUNT(*) AS trips,
    ROUND(quantile_cont(trip_miles / (trip_min / 60), 0.5), 2) AS median_mph
FROM trips_clean
WHERE pu_zone NOT IN (264, 265) AND do_zone NOT IN (264, 265)
GROUP BY ALL
ORDER BY yr, iso_week, grp;
