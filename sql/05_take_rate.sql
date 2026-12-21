-- 05_take_rate.sql  (Module 3: how much does the platform keep, and where does it subsidise?)
-- Take rate = SUM(fare - driver_pay) / SUM(fare): always a ratio of sums.
-- Subsidised trip = driver_pay > fare (the platform pays the driver more than the rider paid).

CREATE OR REPLACE TABLE take_by_bucket AS
SELECT
    company,
    year(trip_month) AS yr,
    CASE WHEN trip_miles < 2 THEN '1. 0-2 mi'
         WHEN trip_miles < 5 THEN '2. 2-5 mi'
         WHEN trip_miles < 10 THEN '3. 5-10 mi'
         ELSE '4. 10+ mi' END AS miles_bucket,
    COUNT(*)                                                  AS trips,
    ROUND(AVG(fare), 2)                                       AS avg_fare,
    ROUND(AVG(driver_pay), 2)                                 AS avg_driver_pay,
    ROUND(100 * SUM(fare - driver_pay) / SUM(fare), 1)        AS take_rate_pct,
    ROUND(100 * AVG(CASE WHEN driver_pay > fare THEN 1 ELSE 0 END), 1) AS pct_subsidised
FROM trips_clean
GROUP BY ALL
ORDER BY company, yr, miles_bucket;

CREATE OR REPLACE TABLE take_by_hour AS
SELECT
    company,
    year(trip_month) AS yr,
    req_hour,
    COUNT(*)                                                  AS trips,
    ROUND(100 * SUM(fare - driver_pay) / SUM(fare), 1)        AS take_rate_pct,
    ROUND(100 * AVG(CASE WHEN driver_pay > fare THEN 1 ELSE 0 END), 1) AS pct_subsidised
FROM trips_clean
GROUP BY ALL
ORDER BY company, yr, req_hour;

-- Where do subsidised trips start? Top 25 pickup zones by number of subsidised trips (latest year)
CREATE OR REPLACE TABLE subsidy_zones AS
WITH latest AS (SELECT MAX(year(trip_month)) AS y FROM trips_clean)
SELECT
    zn.borough,
    zn.zone,
    t.pu_zone,
    COUNT(*)                                                      AS trips,
    COUNT(*) FILTER (WHERE t.driver_pay > t.fare)                 AS subsidised_trips,
    ROUND(100.0 * COUNT(*) FILTER (WHERE t.driver_pay > t.fare) / COUNT(*), 1) AS pct_subsidised,
    ROUND(AVG(t.driver_pay - t.fare) FILTER (WHERE t.driver_pay > t.fare), 2)  AS avg_subsidy_usd
FROM trips_clean t
JOIN zones zn ON zn.location_id = t.pu_zone
WHERE year(t.trip_month) = (SELECT y FROM latest)
  AND t.pu_zone NOT IN (264, 265)
GROUP BY ALL
ORDER BY subsidised_trips DESC
LIMIT 25;
