-- 04_driver_pay.sql  (Module 2: is driver pay really falling?)

-- Monthly KPIs by company
CREATE OR REPLACE TABLE company_monthly AS
SELECT
    company,
    trip_month,
    COUNT(*)                                          AS trips,
    SUM(driver_pay) / SUM(trip_min / 60)              AS pay_per_trip_hour,
    SUM(driver_pay + tips) / SUM(trip_min / 60)       AS pay_incl_tips_per_trip_hour,
    SUM(driver_pay) / SUM(trip_miles)                 AS pay_per_mile,
    SUM(tips) / SUM(driver_pay + tips)                AS tip_share,
    AVG(trip_miles)                                   AS avg_miles,
    quantile_cont(wait_min, 0.9)                      AS p90_wait,
    SUM(fare - driver_pay) / SUM(fare)                AS take_rate
FROM trips_clean
GROUP BY ALL
ORDER BY company, trip_month;

-- Pay by trip-length bucket: the raw material for the mix check
CREATE OR REPLACE TABLE pay_by_bucket AS
SELECT
    company,
    year(trip_month)  AS yr,
    month(trip_month) AS mo,
    CASE WHEN trip_miles < 2 THEN '1. 0-2 mi'
         WHEN trip_miles < 5 THEN '2. 2-5 mi'
         WHEN trip_miles < 10 THEN '3. 5-10 mi'
         ELSE '4. 10+ mi' END AS miles_bucket,
    COUNT(*)              AS trips,
    SUM(driver_pay)       AS pay,
    SUM(trip_min / 60)    AS hours
FROM trips_clean
GROUP BY ALL;

-- Year-over-year change in pay per trip-hour, split into:
--   rate change: pay per hour within each trip-length bucket (real pay change)
--   mix effect:  the share of short vs long trips shifting (not a pay change)
-- Compares the latest year with the earliest year, same calendar month.
CREATE OR REPLACE TABLE pay_yoy_mix AS
WITH yrs AS (SELECT MIN(yr) AS y0, MAX(yr) AS y1 FROM pay_by_bucket),
base AS (
    SELECT company, mo, miles_bucket, pay / hours AS rate0, hours AS hours0
    FROM pay_by_bucket, yrs WHERE yr = y0
),
cur AS (
    SELECT company, mo, miles_bucket, pay / hours AS rate1, hours AS hours1
    FROM pay_by_bucket, yrs WHERE yr = y1
),
agg AS (
    SELECT
        company, mo,
        SUM(rate0 * hours0) / SUM(hours0) AS pay_hr_base,
        SUM(rate1 * hours1) / SUM(hours1) AS pay_hr_latest,
        SUM(rate1 * hours0) / SUM(hours0) AS pay_hr_latest_at_base_mix
    FROM base JOIN cur USING (company, mo, miles_bucket)
    GROUP BY ALL
)
SELECT
    (SELECT y0 FROM yrs) AS base_year,
    (SELECT y1 FROM yrs) AS latest_year,
    company, mo,
    ROUND(pay_hr_base, 2)                                        AS pay_hr_base,
    ROUND(pay_hr_latest, 2)                                      AS pay_hr_latest,
    ROUND(100 * (pay_hr_latest / pay_hr_base - 1), 1)            AS pct_change_total,
    ROUND(100 * (pay_hr_latest_at_base_mix / pay_hr_base - 1), 1) AS pct_change_rate,
    ROUND(100 * (pay_hr_latest / pay_hr_base - 1)
        - 100 * (pay_hr_latest_at_base_mix / pay_hr_base - 1), 1) AS pct_points_mix_effect
FROM agg
ORDER BY company, mo;
