-- 03_wait_hotspots.sql  (Module 1: where and when do riders wait too long?)
-- Grain: year x pickup zone x weekday/weekend x request hour.
-- Unknown pickup zones (264, 265) are excluded: they cannot be mapped or acted on.

-- Days in each year x weekday/weekend slice, so trips_per_day is comparable
CREATE OR REPLACE TABLE zone_hour AS
WITH days AS (
    SELECT year(trip_month) AS yr, is_weekend,
           COUNT(DISTINCT CAST(pickup_datetime AS DATE)) AS n_days
    FROM trips_clean
    GROUP BY ALL
)
SELECT
    year(t.trip_month)                    AS yr,
    t.pu_zone,
    t.is_weekend,
    t.req_hour,
    COUNT(*)                              AS trips,
    COUNT(*) / ANY_VALUE(d.n_days)        AS trips_per_day,
    quantile_cont(t.wait_min, 0.5)        AS p50_wait,
    quantile_cont(t.wait_min, 0.9)        AS p90_wait,
    AVG(t.fare)                           AS avg_fare
FROM trips_clean t
JOIN days d ON d.yr = year(t.trip_month) AND d.is_weekend = t.is_weekend
WHERE t.pu_zone NOT IN (264, 265)
GROUP BY ALL;

-- City benchmark for each year x day type x hour: the median zone's p50 and p90 wait
CREATE OR REPLACE TABLE city_hour AS
SELECT yr, is_weekend, req_hour,
       quantile_cont(p50_wait, 0.5) AS city_p50,
       quantile_cont(p90_wait, 0.5) AS city_p90
FROM zone_hour
GROUP BY ALL;

-- Hotspots: top-quartile demand for that hour AND p90 wait over 1.5x the city's.
-- excess_rider_min_per_day = riders per day x how much longer the typical rider waits
-- than in the median zone at the same hour.
CREATE OR REPLACE TABLE hotspots AS
WITH ranked AS (
    SELECT z.*, c.city_p50, c.city_p90,
           NTILE(4) OVER (PARTITION BY z.yr, z.is_weekend, z.req_hour ORDER BY z.trips_per_day) AS demand_q
    FROM zone_hour z
    JOIN city_hour c USING (yr, is_weekend, req_hour)
)
SELECT
    r.yr,
    zn.borough,
    zn.zone,
    r.pu_zone,
    CASE WHEN r.is_weekend THEN 'Weekend' ELSE 'Weekday' END AS day_type,
    r.req_hour,
    ROUND(r.trips_per_day, 0)                              AS trips_per_day,
    ROUND(r.p50_wait, 1)                                   AS p50_wait,
    ROUND(r.p90_wait, 1)                                   AS p90_wait,
    ROUND(r.city_p90, 1)                                   AS city_p90,
    ROUND(r.p90_wait / r.city_p90, 2)                      AS p90_vs_city,
    ROUND(r.trips_per_day * GREATEST(r.p50_wait - r.city_p50, 0), 0) AS excess_rider_min_per_day
FROM ranked r
JOIN zones zn ON zn.location_id = r.pu_zone
WHERE r.demand_q = 4
  AND r.p90_wait > 1.5 * r.city_p90
ORDER BY r.yr, excess_rider_min_per_day DESC;

-- Headline: how concentrated is the problem?
CREATE OR REPLACE TABLE hotspot_summary AS
WITH all_excess AS (
    SELECT z.yr,
           SUM(z.trips_per_day * GREATEST(z.p50_wait - c.city_p50, 0)) AS total_excess
    FROM zone_hour z
    JOIN city_hour c USING (yr, is_weekend, req_hour)
    GROUP BY ALL
)
SELECT
    h.yr,
    COUNT(*)                                       AS hotspot_slots,
    COUNT(DISTINCT h.pu_zone)                      AS hotspot_zones,
    (SELECT COUNT(*) FROM zone_hour z WHERE z.yr = h.yr) AS all_slots,
    ROUND(SUM(h.excess_rider_min_per_day), 0)      AS hotspot_excess_min_per_day,
    ROUND(ANY_VALUE(a.total_excess), 0)            AS total_excess_min_per_day,
    ROUND(100 * SUM(h.excess_rider_min_per_day) / ANY_VALUE(a.total_excess), 1) AS pct_of_excess_wait
FROM hotspots h
JOIN all_excess a USING (yr)
GROUP BY h.yr
ORDER BY h.yr;
