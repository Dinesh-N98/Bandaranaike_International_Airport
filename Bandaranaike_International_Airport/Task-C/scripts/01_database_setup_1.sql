-- ================================================================
-- Task C: Geo Spatial Analysis — SL_BIA_Aerial_Info
-- Consolidated SQL Script: Days 16-18
-- Student: Dinesh | Module: CIS6008
-- Covers: database/PostGIS initialization, spatial index verification,
-- Day 17 table creation and digitization support, Day 18 attribute
-- schema completion and population.
-- Reconstructed from executed session history (see Appendix C for
-- full narrative, screenshots, and troubleshooting detail).
-- ================================================================


-- ================================================================
-- DAY 16: PostgreSQL/PostGIS Spatial Database Initialization
-- ================================================================

-- Enable the PostGIS spatial extension for this database
CREATE EXTENSION IF NOT EXISTS postgis;

-- Confirm PostGIS installed correctly and check version
SELECT PostGIS_Full_Version();
-- Result: POSTGIS="3.6.2 3.6.2" [EXTENSION] PGSQL="180" GEOS="3.14.1..." PROJ="8.2.1"

-- Confirm EPSG:5234 (Kandawala / Sri Lanka Grid) is present and correctly defined
SELECT srid, auth_name, auth_srid, srtext
FROM spatial_ref_sys
WHERE srid = 5234;

-- --- Shapefiles imported via QGIS DB Manager (Import Layer/File) ---
-- admin_regions            <- Admin Regions.shp            (EPSG:5234, no reprojection needed)
-- air_force_base_katunayake <- Air Force Base Katunayake.shp (EPSG:5234, no reprojection needed)
-- airport_places_new       <- Airport Places New.shp        (EPSG:5234, no reprojection needed)
-- NOTE: "Air Force Base Region.shp" was imported then found to have
-- Feature count = 0 (empty geometry) and was dropped:
--   DROP TABLE air_force_base_region;
-- NOTE: "Airport Places.shp" (superseded) was NOT imported —
-- "Airport Places New.shp" used instead.

-- Verify spatial (GiST) indexes exist on all imported tables
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename IN ('admin_regions', 'air_force_base_katunayake', 'airport_places_new')
ORDER BY tablename;

-- Confirm SRID/geometry-type consistency across all imported tables
SELECT f_table_name AS table_name, f_geometry_column AS geometry_column,
       coord_dimension, srid, type AS geometry_type
FROM geometry_columns
WHERE f_table_schema = 'public'
ORDER BY f_table_name;

-- --- Z-dimension anomaly fix: airport_places_new imported as XYZ (PointZ) ---
-- All 16 features confirmed to have elevation_z = 0 (placeholder, not real data)
-- First attempt (FAILED — typmod enforcement error):
--   UPDATE airport_places_new SET geom = ST_Force2D(geom);
--   -- ERROR: Column has Z dimension but geometry does not
-- Corrected single-statement fix:
ALTER TABLE airport_places_new
ALTER COLUMN geom TYPE geometry(Point, 5234)
USING ST_Force2D(geom);

-- Re-verify flattening succeeded (coord_dimension should now = 2)
SELECT f_table_name, f_geometry_column, coord_dimension, srid, type
FROM geometry_columns
WHERE f_table_name = 'airport_places_new';

-- Day 16 checkpoint backup (run from terminal, not here):
-- pg_dump -U postgres -d SL_BIA_Aerial_Info -f SL_BIA_Aerial_Info_backup_day16.sql


-- ================================================================
-- DAY 17: Digitization of Airport Infrastructure and Suburbs
-- ================================================================

-- --- Create five new spatial tables ---
CREATE TABLE control_tower (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(50) NOT NULL,
    size DOUBLE PRECISION,
    geom GEOMETRY(POINT, 5234) NOT NULL
);

CREATE TABLE runway_center_point (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(50) NOT NULL,
    size DOUBLE PRECISION,
    geom GEOMETRY(POINT, 5234) NOT NULL
);

CREATE TABLE airport_buildings (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(50) NOT NULL,
    size DOUBLE PRECISION,
    geom GEOMETRY(POLYGON, 5234) NOT NULL
);

CREATE TABLE slaf_base_boundary (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(50) NOT NULL,
    size DOUBLE PRECISION,
    geom GEOMETRY(POLYGON, 5234) NOT NULL
);

-- Fifth table (not one of the brief's four explicit names, but required
-- by the Day 17 sub-task text: "digitize the CMB runway"). POLYGON chosen
-- over LINESTRING for a defensible area (m²) size attribute and a more
-- complete final cartographic output.
CREATE TABLE runway (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(50) NOT NULL,
    size DOUBLE PRECISION,
    geom GEOMETRY(POLYGON, 5234) NOT NULL
);

-- Spatial indexes (GiST)
CREATE INDEX idx_control_tower_geom ON control_tower USING GIST (geom);
CREATE INDEX idx_rcp_geom ON runway_center_point USING GIST (geom);
CREATE INDEX idx_airport_buildings_geom ON airport_buildings USING GIST (geom);
CREATE INDEX idx_slaf_boundary_geom ON slaf_base_boundary USING GIST (geom);
CREATE INDEX idx_runway_geom ON runway USING GIST (geom);

-- Verify all five tables registered correctly
SELECT f_table_name, coord_dimension, srid, type
FROM geometry_columns
WHERE f_table_name IN ('control_tower', 'runway_center_point',
                        'airport_buildings', 'slaf_base_boundary', 'runway');

-- --- Promote Control Tower and Runway Center Point from airport_places_new ---
-- (existing KML-derived features A009/A016 — not re-digitized)
SELECT id, name, descriptio, ST_GeometryType(geom) AS geom_type, ST_SRID(geom) AS srid
FROM airport_places_new
WHERE id IN ('A009', 'A016');

INSERT INTO control_tower (name, type, size, geom)
SELECT 'BIA Control Tower', 'Control Tower', NULL, geom
FROM airport_places_new WHERE id = 'A009';

-- Name corrected from source "Runaway Center Point" typo (confirmed present
-- in both name and descriptio fields of the original KML export)
INSERT INTO runway_center_point (name, type, size, geom)
SELECT 'Runway Center Point', 'Runway Infrastructure', NULL, geom
FROM airport_places_new WHERE id = 'A016';

SELECT id, name, type, size, ST_AsText(geom) AS geometry FROM control_tower;
SELECT id, name, type, size, ST_AsText(geom) AS geometry FROM runway_center_point;

-- --- Runway polygon: digitized in QGIS, verified/corrected here ---
-- Initial trace over-included paved shoulder + turnaround loop:
--   implied_avg_width_m = 80.42 (area 265,386.39 m²) — too wide for a runway
-- Corrected via QGIS Vertex Tool to track white edge-line markings only:
SELECT id, name, type, ST_IsValid(geom) AS is_valid_geometry,
       ROUND(ST_Area(geom)::numeric, 2) AS area_sqm,
       ROUND((ST_Area(geom) / 3300)::numeric, 2) AS implied_avg_width_m
FROM runway;
-- Final result: area = 151,294.22 m², implied width = 45.85m
-- (matches BIA's known 45m operational runway width;
--  implied length ≈3,362m closely matches source descriptio ~3,300m)

-- --- SLAF Base Boundary: reference-layer investigation ---
-- Checked whether admin_regions and air_force_base_katunayake share
-- duplicate geometry (they do, for one admin_regions feature):
SELECT a.name AS admin_regions_name, b.name AS air_force_base_name,
       ST_Equals(a.geom, b.geom) AS geometries_identical,
       ROUND(ST_Area(a.geom)::numeric, 2) AS admin_area_sqm,
       ROUND(ST_Area(b.geom)::numeric, 2) AS airforce_area_sqm
FROM admin_regions a, air_force_base_katunayake b;

-- Digitized in QGIS using air_force_base_katunayake as a guide, refined
-- against the raster (extra vertices added at one corner where the
-- reference simplified a curved perimeter road/fence into a straight edge)
SELECT id, name, type, ST_IsValid(geom) AS is_valid_geometry,
       ROUND(ST_Area(geom)::numeric, 2) AS area_sqm,
       ROUND((ST_Area(geom) / 10000)::numeric, 2) AS area_hectares
FROM slaf_base_boundary;
-- Result: 388.45 hectares, valid geometry

-- --- Recovery incident: air_force_base_katunayake accidentally edited ---
-- Table dropped and QGIS GUI re-import failed silently (table never
-- recreated, despite appearing in QGIS's stale connector cache).
-- Diagnosed via direct pg_tables check, then fixed via command line:
--   shp2pgsql -s 5234 -d -I "Air Force Base Katunayake.shp" ^
--     public.air_force_base_katunayake | psql -U postgres -d SL_BIA_Aerial_Info
-- (run from terminal — see Appendix C Day 17, Section C20, for full detail)

-- --- Airport Buildings: 14 features digitized in QGIS ---
SELECT id, name, type, ST_IsValid(geom) AS is_valid_geometry,
       ROUND(ST_Area(geom)::numeric, 1) AS area_sqm
FROM airport_buildings
ORDER BY id;

-- Data-entry fix: NULL placeholder text was concatenated onto two names
-- (form field not fully cleared before typing)
UPDATE airport_buildings SET name = 'Cargo Terminal' WHERE id = 7;
UPDATE airport_buildings SET name = 'Facility Area 6' WHERE id = 13;

-- Final topology checks
SELECT a.id AS building_a, b.id AS building_b
FROM airport_buildings a, airport_buildings b
WHERE a.id < b.id AND ST_Overlaps(a.geom, b.geom);
-- Returned 0 rows — no overlaps

SELECT COUNT(*) AS total_buildings FROM airport_buildings;
-- Returned 14

-- Day 17 checkpoint backup (run from terminal):
-- pg_dump -U postgres -d SL_BIA_Aerial_Info -f SL_BIA_Aerial_Info_backup_day17.sql


-- ================================================================
-- DAY 18: Attribute Table Schema Structuring & Population
-- ================================================================

-- Add missing type/size columns to the three Day 16 imported tables
-- (these had no such columns — raw shapefile schema only)
ALTER TABLE admin_regions 
    ADD COLUMN IF NOT EXISTS type character varying,
    ADD COLUMN IF NOT EXISTS size double precision;

ALTER TABLE air_force_base_katunayake 
    ADD COLUMN IF NOT EXISTS type character varying,
    ADD COLUMN IF NOT EXISTS size double precision;

ALTER TABLE airport_places_new 
    ADD COLUMN IF NOT EXISTS type character varying,
    ADD COLUMN IF NOT EXISTS size double precision;

-- Full inventory across all eight tables (see Appendix C for full
-- per-table UNION ALL query and the inventory-query bug encountered
-- with airport_buildings' null_type count)

-- --- Populate size: polygon layers via ST_Area() (m², EPSG:5234 metric CRS) ---
UPDATE runway SET size = ROUND(ST_Area(geom)::numeric, 2) WHERE size IS NULL;
UPDATE slaf_base_boundary SET size = ROUND(ST_Area(geom)::numeric, 2) WHERE size IS NULL;
UPDATE airport_buildings SET size = ROUND(ST_Area(geom)::numeric, 2) WHERE size IS NULL;
UPDATE admin_regions SET size = ROUND(ST_Area(geom)::numeric, 2) WHERE size IS NULL;
UPDATE air_force_base_katunayake SET size = ROUND(ST_Area(geom)::numeric, 2) WHERE size IS NULL;

-- --- Populate size: point layers as 0 ---
-- (a point has no spatial extent; 0 chosen over NULL/an invented
-- buffer figure — see Appendix C Day 18, Section C25, for rationale)
UPDATE control_tower SET size = 0 WHERE size IS NULL;
UPDATE runway_center_point SET size = 0 WHERE size IS NULL;
UPDATE airport_places_new SET size = 0 WHERE size IS NULL;

-- --- Populate type: Day 16 imported tables ---
UPDATE admin_regions
SET type = 'Administrative Boundary - Airport Area'
WHERE name ILIKE '%airport%';

UPDATE admin_regions
SET type = 'Administrative Boundary - Military (Duplicate)'
WHERE name ILIKE '%airforce%' OR name ILIKE '%air force%';

UPDATE air_force_base_katunayake
SET type = 'Military Installation'
WHERE type IS NULL;

UPDATE airport_places_new SET type = 'Control Tower' WHERE name ILIKE '%control tower%';
UPDATE airport_places_new SET type = 'Runway Infrastructure' WHERE name ILIKE '%runway%' OR name ILIKE '%runaway%';
UPDATE airport_places_new SET type = 'Terminal' WHERE name ILIKE '%terminal%';
UPDATE airport_places_new SET type = 'Cargo/Logistics' WHERE name ILIKE '%cargo%';
UPDATE airport_places_new SET type = 'Military Installation' WHERE name ILIKE '%slaf%' OR name ILIKE '%air force%';
UPDATE airport_places_new SET type = 'Ground Support' WHERE name ILIKE '%airman%' OR name ILIKE '%billet%' OR name ILIKE '%practice area%';
UPDATE airport_places_new SET type = 'Commercial/Industrial' WHERE name ILIKE '%corporation%' OR name ILIKE '%petroleum%';
UPDATE airport_places_new SET type = 'Facility' WHERE type IS NULL;  -- catch-all

-- Refinement: two catch-all rows reclassified into more specific,
-- identifiable categories; one reclassified for consistency
UPDATE airport_places_new SET type = 'Emergency/Rescue Services' WHERE id = 'A003';
UPDATE airport_places_new SET type = 'Communications/Navigation' WHERE id = 'A006';
UPDATE airport_places_new SET type = 'Ground Support' WHERE id = 'A004';

-- --- Final verification: zero nulls across all eight tables ---
SELECT 'admin_regions' AS t, COUNT(*) FILTER (WHERE type IS NULL) AS null_type, COUNT(*) FILTER (WHERE size IS NULL) AS null_size FROM admin_regions
UNION ALL SELECT 'air_force_base_katunayake', COUNT(*) FILTER (WHERE type IS NULL), COUNT(*) FILTER (WHERE size IS NULL) FROM air_force_base_katunayake
UNION ALL SELECT 'airport_places_new', COUNT(*) FILTER (WHERE type IS NULL), COUNT(*) FILTER (WHERE size IS NULL) FROM airport_places_new
UNION ALL SELECT 'control_tower', COUNT(*) FILTER (WHERE type IS NULL), COUNT(*) FILTER (WHERE size IS NULL) FROM control_tower
UNION ALL SELECT 'runway_center_point', COUNT(*) FILTER (WHERE type IS NULL), COUNT(*) FILTER (WHERE size IS NULL) FROM runway_center_point
UNION ALL SELECT 'runway', COUNT(*) FILTER (WHERE type IS NULL), COUNT(*) FILTER (WHERE size IS NULL) FROM runway
UNION ALL SELECT 'slaf_base_boundary', COUNT(*) FILTER (WHERE type IS NULL), COUNT(*) FILTER (WHERE size IS NULL) FROM slaf_base_boundary
UNION ALL SELECT 'airport_buildings', COUNT(*) FILTER (WHERE type IS NULL), COUNT(*) FILTER (WHERE size IS NULL) FROM airport_buildings;
-- Result: all rows return null_type = 0, null_size = 0

-- Day 18 checkpoint backup (run from terminal):
-- pg_dump -U postgres -d SL_BIA_Aerial_Info -f SL_BIA_Aerial_Info_backup_day18.sql

-- ================================================================
-- END OF DAYS 16-18 CONSOLIDATED SCRIPT
-- ================================================================
