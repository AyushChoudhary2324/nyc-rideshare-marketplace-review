-- 06_airports.sql  (Module 4: are airport trips worth it for drivers?)
-- The data has no airport queue time, so we turn it into a break-even:
-- how many minutes can a driver wait in the airport queue before an airport
-- trip pays less per hour than city trips?
--   break-even queue (min) = airport avg pay / city pay per trip-minute - airport avg trip minutes

CREATE OR REPLACE TABLE airport_economics AS
SELECT
    company,
    year(trip_month) AS yr,
    CASE pu_zone WHEN 132 THEN 'JFK' WHEN 138 THEN 'LaGuardia' WHEN 1 THEN 'Newark'
                 ELSE 'City (non-airport)' END                        AS pickup_type,
    COUNT(*)                                                          AS trips,
    ROUND(AVG(driver_pay), 2)                                         AS avg_pay,
    ROUND(AVG(trip_min), 1)                                           AS avg_trip_min,
    ROUND(SUM(driver_pay) / SUM(trip_min / 60), 2)                    AS pay_per_trip_hour,
    ROUND(quantile_cont(wait_min, 0.9), 1)                            AS p90_wait,
    ROUND(100 * AVG(CASE WHEN driver_pay > fare THEN 1 ELSE 0 END), 1) AS pct_subsidised
FROM trips_clean
WHERE pu_zone NOT IN (264, 265)
GROUP BY ALL
ORDER BY company, yr, pickup_type;

CREATE OR REPLACE TABLE airport_breakeven AS
SELECT
    a.company, a.yr, a.pickup_type AS airport,
    a.trips, a.avg_pay, a.avg_trip_min,
    c.pay_per_trip_hour                                              AS city_pay_per_trip_hour,
    ROUND(a.avg_pay / (c.pay_per_trip_hour / 60) - a.avg_trip_min, 1) AS breakeven_queue_min
FROM airport_economics a
JOIN airport_economics c
  ON c.company = a.company AND c.yr = a.yr AND c.pickup_type = 'City (non-airport)'
WHERE a.pickup_type IN ('JFK', 'LaGuardia') AND a.trips >= 1000
ORDER BY a.company, a.yr, airport;

-- Same break-even by hour of day: do evening airport trips stop being worth it?
CREATE OR REPLACE TABLE airport_breakeven_by_hour AS
WITH h AS (
    SELECT
        company, year(trip_month) AS yr, req_hour,
        CASE pu_zone WHEN 132 THEN 'JFK' WHEN 138 THEN 'LaGuardia' ELSE 'City' END AS pickup_type,
        COUNT(*)            AS trips,
        AVG(driver_pay)     AS avg_pay,
        AVG(trip_min)       AS avg_trip_min,
        SUM(driver_pay) / SUM(trip_min / 60) AS pay_per_trip_hour
    FROM trips_clean
    WHERE pu_zone NOT IN (1, 264, 265)
    GROUP BY ALL
)
SELECT
    a.company, a.yr, a.pickup_type AS airport, a.req_hour, a.trips,
    ROUND(a.avg_pay, 2)                                              AS avg_pay,
    ROUND(c.pay_per_trip_hour, 2)                                    AS city_pay_per_trip_hour,
    ROUND(a.avg_pay / (c.pay_per_trip_hour / 60) - a.avg_trip_min, 1) AS breakeven_queue_min
FROM h a
JOIN h c ON c.company = a.company AND c.yr = a.yr AND c.req_hour = a.req_hour AND c.pickup_type = 'City'
WHERE a.pickup_type IN ('JFK', 'LaGuardia') AND a.trips >= 500
ORDER BY a.company, a.yr, airport, a.req_hour;
