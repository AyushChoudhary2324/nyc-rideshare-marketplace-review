-- 00_setup.sql
-- Raw layer: a view over every monthly Parquet file + the zone lookup table.
-- (DROP first: older versions of this project created `trips` directly.)
DROP VIEW IF EXISTS trips;
-- union_by_name lets 2024 files (no cbd_congestion_fee column) and 2025+ files
-- (with it) be read together; the missing column comes back as NULL.

-- file_month = the month in the file name; a few rows in each file have pickups
-- in another month, so we keep it to check and filter those rows.
-- run_week1.py then builds the `trips` view on top of this, adding
-- cbd_congestion_fee as NULL when no 2025+ file has been downloaded yet.
CREATE OR REPLACE VIEW trips_raw AS
SELECT
    * EXCLUDE (filename),
    CAST(strptime(regexp_extract(filename, '(\d{4}-\d{2})\.parquet$', 1), '%Y-%m') AS DATE) AS file_month
FROM read_parquet('data/raw/fhvhv_tripdata_*.parquet', union_by_name = true, filename = true);

CREATE OR REPLACE TABLE zones AS
SELECT
    LocationID::INTEGER AS location_id,
    Borough             AS borough,
    Zone                AS zone,
    service_zone
FROM read_csv_auto('data/raw/taxi_zone_lookup.csv');
