-- ============================================================
-- Task C, Day 17 (recovery): Check current state of 
-- air_force_base_katunayake after accidental edit + re-import
-- ============================================================
SELECT id, name, ST_NPoints(geom) AS vertex_count, ST_IsValid(geom)
FROM air_force_base_katunayake;

-- ============================================================
-- Task C, Day 17 (recovery): Fully drop the corrupted table,
-- including its spatial index, to guarantee a clean slate
-- before re-importing from the original shapefile
-- ============================================================
DROP TABLE IF EXISTS air_force_base_katunayake CASCADE;

-- Confirm it's actually gone
SELECT * FROM information_schema.tables 
WHERE table_name = 'air_force_base_katunayake';
-- Should return 0 rows

-- ============================================================
-- Task C, Day 17 (recovery): Diagnose why air_force_base_katunayake
-- is reported as an invalid layer in QGIS despite existing in the
-- database connector list
-- ============================================================

-- Check 1: Does the table actually contain any rows?
SELECT COUNT(*) AS row_count FROM air_force_base_katunayake;

-- Check 2: If rows exist, is the geometry itself null or corrupt?
SELECT id, name, 
       geom IS NULL AS geom_is_null,
       ST_IsValid(geom) AS is_valid,
       ST_IsValidReason(geom) AS validity_reason
FROM air_force_base_katunayake;

-- ============================================================
-- Task C, Day 17 (recovery): Confirm which database and schema
-- this Query Tool session is actually connected to, since the
-- table appeared in QGIS's connector list but not here
-- ============================================================
SELECT current_database() AS connected_database,
       current_schema() AS connected_schema;

-- List every table actually visible in this connection right now
SELECT schemaname, tablename 
FROM pg_tables 
WHERE schemaname = 'public'
ORDER BY tablename;


-- ============================================================
-- Task C, Day 17 (recovery): Confirm the command-line re-import
-- succeeded and the table is back to its correct, original state
-- ============================================================
SELECT id, name, ST_IsValid(geom), ST_NPoints(geom), ST_SRID(geom)
FROM air_force_base_katunayake;



-- ============================================================
-- Task C, Day 17: Recovery of air_force_base_katunayake after
-- an accidental edit was mistakenly saved to this layer instead
-- of slaf_base_boundary. The table was dropped and re-imported,
-- but the QGIS DB Manager import failed silently (table never
-- created), diagnosed via a direct pg_tables check confirming
-- the table's absence despite appearing in QGIS's connector
-- cache. Resolved via a direct shp2pgsql command-line re-import.
-- ============================================================
"C:\Program Files\PostgreSQL\18\bin\shp2pgsql.exe" -s 5234 -d -I "Air Force Base Katunayake.shp" public.air_force_base_katunayake | "C:\Program Files\PostgreSQL\18\bin\psql.exe" -U postgres -d SL_BIA_Aerial_Info

-- Verification
SELECT id, name, ST_IsValid(geom), ST_NPoints(geom), ST_SRID(geom)
FROM air_force_base_katunayake;