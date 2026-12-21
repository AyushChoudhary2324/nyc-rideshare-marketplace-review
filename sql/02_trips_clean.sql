-- 02_trips_clean.sql
-- Clean layer: Uber + Lyft trips that pass every sanity rule, with derived columns.
-- Rules match the checks in 01_quality_checks.sql. Rows in unknown zones (264, 265)
-- are KEPT here (they count in totals) and excluded later in zone-level analysis.

CREATE OR REPLACE TABLE trips_clean AS
SELECT
    CASE hvfhs_license_num WHEN 'HV0003' THEN 'Uber' WHEN 'HV0005' THEN 'Lyft' END AS company,

    request_datetime,
    pickup_datetime,
    dropoff_datetime,
    PULocationID::INTEGER AS pu_zone,
    DOLocationID::INTEGER AS do_zone,

    -- time
    date_diff('second', request_datetime, pickup_datetime) / 60.0 AS wait_min,
    trip_time / 60.0                                              AS trip_min,
    hour(request_datetime)                                        AS req_hour,
    dayofweek(request_datetime)                                   AS req_dow,      -- 0 = Sunday
    dayofweek(request_datetime) IN (0, 6)                         AS is_weekend,
    CAST(date_trunc('month', pickup_datetime) AS DATE)            AS trip_month,

    -- distance and money
    trip_miles,
    base_passenger_fare                                           AS fare,
    driver_pay,
    tips,
    tolls,
    base_passenger_fare - driver_pay                              AS take_amount,
    (base_passenger_fare - driver_pay) / base_passenger_fare      AS take_rate,
    cbd_congestion_fee,                                           -- NULL before 2025

    -- flags
    PULocationID IN (1, 132, 138)                                 AS is_airport_pu, -- Newark, JFK, LaGuardia
    DOLocationID IN (1, 132, 138)                                 AS is_airport_do,
    PULocationID IN (264, 265) OR DOLocationID IN (264, 265)      AS has_unknown_zone,
    shared_request_flag = 'Y'                                     AS shared_requested,
    shared_match_flag = 'Y'                                       AS shared_matched,
    wav_request_flag = 'Y'                                        AS wav_requested,
    wav_match_flag = 'Y'                                          AS wav_matched
FROM trips
WHERE hvfhs_license_num IN ('HV0003', 'HV0005')
  AND date_trunc('month', pickup_datetime) = file_month
  AND pickup_datetime >= request_datetime
  AND dropoff_datetime > pickup_datetime
  AND date_diff('second', request_datetime, pickup_datetime) BETWEEN 0 AND 3600
  AND trip_miles > 0
  AND trip_time BETWEEN 60 AND 14400
  AND base_passenger_fare > 0
  AND driver_pay >= 0;

-- Rows in vs rows kept, for the README
CREATE OR REPLACE TABLE dq_summary AS
SELECT
    (SELECT COUNT(*) FROM trips)       AS raw_rows,
    (SELECT COUNT(*) FROM trips_clean) AS clean_rows,
    ROUND(100.0 * (1 - (SELECT COUNT(*) FROM trips_clean) / (SELECT COUNT(*) FROM trips)), 3) AS pct_dropped;
