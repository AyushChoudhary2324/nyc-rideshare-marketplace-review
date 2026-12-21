-- 01_quality_checks.sql
-- Run BEFORE any analysis. Results go into the README's data quality table.

-- 1. Row-level problems: one row per check, with count and % of all rows
CREATE OR REPLACE TABLE dq_row_checks AS
WITH c AS (
    SELECT
        COUNT(*) AS total_rows,
        COUNT(*) FILTER (WHERE hvfhs_license_num NOT IN ('HV0003', 'HV0005'))                  AS not_uber_or_lyft,
        COUNT(*) FILTER (WHERE pickup_datetime < request_datetime)                             AS pickup_before_request,
        COUNT(*) FILTER (WHERE dropoff_datetime <= pickup_datetime)                            AS dropoff_not_after_pickup,
        COUNT(*) FILTER (WHERE date_diff('second', request_datetime, pickup_datetime) > 3600)  AS wait_over_60_min,
        COUNT(*) FILTER (WHERE trip_miles <= 0)                                                AS zero_or_negative_miles,
        COUNT(*) FILTER (WHERE trip_time < 60 OR trip_time > 14400)                            AS trip_time_out_of_range,
        COUNT(*) FILTER (WHERE base_passenger_fare <= 0)                                       AS fare_zero_or_negative,
        COUNT(*) FILTER (WHERE driver_pay < 0)                                                 AS driver_pay_negative,
        COUNT(*) FILTER (WHERE driver_pay > base_passenger_fare AND base_passenger_fare > 0)   AS driver_paid_more_than_fare,
        COUNT(*) FILTER (WHERE PULocationID IN (264, 265) OR DOLocationID IN (264, 265))       AS unknown_zone,
        COUNT(*) FILTER (WHERE date_trunc('month', pickup_datetime) <> file_month)             AS pickup_outside_file_month
    FROM trips
)
SELECT
    check_name,
    n_rows,
    ROUND(100.0 * n_rows / (SELECT total_rows FROM c), 3) AS pct_of_rows
FROM c
UNPIVOT (n_rows FOR check_name IN (
    total_rows, not_uber_or_lyft, pickup_before_request, dropoff_not_after_pickup,
    wait_over_60_min, zero_or_negative_miles, trip_time_out_of_range,
    fare_zero_or_negative, driver_pay_negative, driver_paid_more_than_fare, unknown_zone,
    pickup_outside_file_month
));

-- 2. Exact duplicates (same company, request time, zones, fare)
CREATE OR REPLACE TABLE dq_duplicates AS
SELECT COALESCE(SUM(n - 1), 0) AS duplicate_rows
FROM (
    SELECT COUNT(*) AS n
    FROM trips
    GROUP BY hvfhs_license_num, request_datetime, PULocationID, DOLocationID, base_passenger_fare
    HAVING COUNT(*) > 1
);

-- 3. on_scene_datetime null rate by company (decides how wait time is measured)
CREATE OR REPLACE TABLE dq_on_scene_nulls AS
SELECT
    hvfhs_license_num,
    COUNT(*) AS trips,
    ROUND(100.0 * COUNT(*) FILTER (WHERE on_scene_datetime IS NULL) / COUNT(*), 2) AS pct_on_scene_null
FROM trips
GROUP BY ALL
ORDER BY 1;

-- 4. Daily coverage: flags days with < 50% of the median trips for that weekday
--    (a sign of missing or partial data in a monthly file)
CREATE OR REPLACE TABLE dq_daily_coverage AS
WITH daily AS (
    SELECT CAST(pickup_datetime AS DATE) AS day, COUNT(*) AS trips
    FROM trips
    WHERE date_trunc('month', pickup_datetime) = file_month  -- stray rows are checked above
    GROUP BY ALL
), med AS (
    SELECT dayofweek(day) AS dow, MEDIAN(trips) AS median_trips
    FROM daily
    GROUP BY ALL
)
SELECT d.day, d.trips, m.median_trips,
       d.trips < 0.5 * m.median_trips AS suspicious
FROM daily d
JOIN med m ON dayofweek(d.day) = m.dow
ORDER BY d.day;
