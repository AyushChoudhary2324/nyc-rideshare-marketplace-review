-- 08_opportunity_sizing.sql  (Module 6: what are the wait hotspots worth?)
-- Completed trips are all we see; riders who gave up are invisible. So we size
-- the loss with a stated assumption, shown as a low-high range, never one number:
--   lost trips = hotspot trips x share of riders who give up when waits run long
-- Change the assumptions in `params` and re-run.

CREATE OR REPLACE TABLE opportunity_sizing AS
WITH params AS (
    SELECT 0.05 AS giveup_low,     -- 5% of riders in a hotspot slot give up
           0.15 AS giveup_high,    -- 15%
           30   AS days_per_month
),
latest AS (SELECT MAX(yr) AS y FROM hotspots),
take AS (
    SELECT SUM(fare - driver_pay) / SUM(fare) AS take_rate
    FROM trips_clean
    WHERE year(trip_month) = (SELECT y FROM latest)
),
hs AS (
    SELECT h.zone, h.pu_zone, h.day_type, h.req_hour, h.trips_per_day, z.avg_fare
    FROM hotspots h
    JOIN zone_hour z
      ON z.yr = h.yr AND z.pu_zone = h.pu_zone AND z.req_hour = h.req_hour
     AND z.is_weekend = (h.day_type = 'Weekend')
    WHERE h.yr = (SELECT y FROM latest)
)
SELECT
    hs.zone,
    COUNT(*)                                     AS hotspot_slots,
    ROUND(SUM(hs.trips_per_day), 0)              AS hotspot_trips_per_day,
    ROUND(SUM(hs.trips_per_day * hs.avg_fare) / SUM(hs.trips_per_day), 2) AS avg_fare,
    ROUND(SUM(hs.trips_per_day * hs.avg_fare) * p.giveup_low  * p.days_per_month, 0) AS gross_bookings_lost_low_usd_month,
    ROUND(SUM(hs.trips_per_day * hs.avg_fare) * p.giveup_high * p.days_per_month, 0) AS gross_bookings_lost_high_usd_month,
    ROUND(SUM(hs.trips_per_day * hs.avg_fare) * p.giveup_low  * p.days_per_month * ANY_VALUE(t.take_rate), 0) AS platform_revenue_lost_low_usd_month,
    ROUND(SUM(hs.trips_per_day * hs.avg_fare) * p.giveup_high * p.days_per_month * ANY_VALUE(t.take_rate), 0) AS platform_revenue_lost_high_usd_month
FROM hs, params p, take t
GROUP BY hs.zone, p.giveup_low, p.giveup_high, p.days_per_month
ORDER BY gross_bookings_lost_high_usd_month DESC;

-- Note on day types: trips_per_day is per weekday for weekday slots and per weekend
-- day for weekend slots; multiplying both by 30 days slightly overstates weekend slots.
-- The range is a rough sizing for the memo, not a forecast.
CREATE OR REPLACE TABLE opportunity_total AS
SELECT
    COUNT(*)                                           AS zones,
    SUM(hotspot_slots)                                 AS hotspot_slots,
    SUM(hotspot_trips_per_day)                         AS hotspot_trips_per_day,
    SUM(gross_bookings_lost_low_usd_month)             AS gross_bookings_lost_low_usd_month,
    SUM(gross_bookings_lost_high_usd_month)            AS gross_bookings_lost_high_usd_month,
    SUM(platform_revenue_lost_low_usd_month)           AS platform_revenue_lost_low_usd_month,
    SUM(platform_revenue_lost_high_usd_month)          AS platform_revenue_lost_high_usd_month
FROM opportunity_sizing;
