# Metric definitions

Every number in the dashboard and memo uses exactly one of these definitions. All metrics are computed on `trips_clean`.

## Rider experience

| Metric | Definition | Notes |
|---|---|---|
| Completed trips | `COUNT(*)` | Only completed trips exist in the data. No cancellations or unfulfilled requests. |
| Trips per day | Completed trips ÷ number of distinct request dates in the slice | Use for zone-hour comparisons across date ranges of different length |
| Wait time | `pickup_datetime − request_datetime`, in minutes | Request → pickup. `on_scene_datetime` is not used because it is often null for Lyft (check `dq_on_scene_nulls`). |
| p50 / p90 wait | `quantile_cont(wait_min, 0.5 / 0.9)` | p90 is the headline: averages hide the long waits that make riders leave |
| Rider price per mile | `SUM(fare) ÷ SUM(trip_miles)` | `fare` = base passenger fare, before tolls, taxes, fees, tips |

## Driver earnings

| Metric | Definition | Notes |
|---|---|---|
| Pay per trip-hour | `SUM(driver_pay) ÷ SUM(trip_min / 60)` | Time on trip only. Idle and en-route time is not in the data, so this overstates hourly earnings. |
| Pay incl. tips per trip-hour | `SUM(driver_pay + tips) ÷ SUM(trip_min / 60)` | |
| Pay per mile | `SUM(driver_pay) ÷ SUM(trip_miles)` | |
| Tip share | `SUM(tips) ÷ SUM(driver_pay + tips)` | |
| Airport break-even queue | (airport avg pay − city pay per trip-hour × airport avg trip hours) ÷ city pay per minute | Minutes a driver can wait in the airport queue before an airport trip pays less than city trips |

## Platform economics

| Metric | Definition | Notes |
|---|---|---|
| Take amount | `fare − driver_pay` | Excludes pass-through charges (tolls, taxes, surcharges) and tips |
| Take rate | `SUM(fare − driver_pay) ÷ SUM(fare)` | Always aggregate as a ratio of sums, never the average of per-trip rates |
| Gross bookings | `SUM(fare)` | |
| Subsidised trip share | Share of trips where `driver_pay > fare` | Platform pays the driver more than the rider paid |

## Dimensions

| Field | Definition |
|---|---|
| `company` | `HV0003` = Uber, `HV0005` = Lyft. Other license numbers are dropped. |
| `req_hour`, `req_dow`, `is_weekend` | From `request_datetime` (when demand happened). `req_dow`: 0 = Sunday. |
| `trip_month` | Month of `pickup_datetime`. Rows outside their file's month are dropped. |
| Airport zones | Pickup or drop-off zone 1 (Newark), 132 (JFK), 138 (LaGuardia) |
| Unknown zones | 264, 265. Kept in totals, excluded from zone-level analysis and maps. |
| Congestion zone trip (2025+) | `cbd_congestion_fee > 0` |
