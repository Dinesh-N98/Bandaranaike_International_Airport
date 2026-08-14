-- ================================================================
-- Task C: Geo Spatial Analysis — SL_BIA_Aerial_Info
-- Consolidated SQL Script: Days 19-21
-- Student: Dinesh | Module: CIS6008
-- Covers: Day 19 SMR suitability, Day 20 PSR/SSR suitability,
-- Day 21 combined metrics (building count, occupied area, remaining
-- available land).
-- NOTE ON DAY 19: reconstructed from executed session/narrative
-- history (exact original statements not preserved verbatim) —
-- verify against your own RStudio/pgAdmin history before treating
-- as the literal audit trail. Days 20-21 are transcribed directly
-- from confirmed session output.
-- Reconstructed/consolidated for Appendix C — see the day-specific
-- Appendix C documentation files for full narrative, screenshots,
-- and troubleshooting detail.
-- ================================================================


-- ================================================================
-- DAY 19: Geoprocessing Analysis — SMR Radar Suitability
-- ================================================================

-- ICAO SMR criteria: ~300m from Control Tower, ~200m from Runway
-- Center Point (RCP). Candidate zone = intersection of both buffers.

-- --- Buffer creation ---
CREATE TABLE control_tower_buffer_300m AS
SELECT
    'Control Tower Buffer 300m' AS name,
    'Buffer Zone' AS type,
    ST_Buffer(geom, 300) AS geom
FROM control_tower;

CREATE TABLE rcp_buffer_200m AS
SELECT
    'RCP Buffer 200m' AS name,
    'Buffer Zone' AS type,
    ST_Buffer(geom, 200) AS geom
FROM runway_center_point;

CREATE INDEX idx_control_tower_buffer_300m_geom
    ON control_tower_buffer_300m USING GIST (geom);
CREATE INDEX idx_rcp_buffer_200m_geom
    ON rcp_buffer_200m USING GIST (geom);

-- --- Buffer area validation against theoretical circle area ---
-- Theoretical: pi * 300^2 = 282,743.34 m² ; pi * 200^2 = 125,663.71 m²
-- Actual PostGIS areas showed ~0.64% shortfall (polygon approximation
-- of a true circle), consistent with the shortfall pattern seen
-- again in Day 20's ring buffer.
SELECT ST_Area(geom) AS control_tower_buffer_area_m2 FROM control_tower_buffer_300m;
SELECT ST_Area(geom) AS rcp_buffer_area_m2 FROM rcp_buffer_200m;

-- --- Distance sanity check: Control Tower to RCP ---
-- Confirms 300m + 200m > actual distance, so overlap is geometrically
-- possible before running the intersection.
SELECT ST_Distance(ct.geom, rcp.geom) AS control_tower_to_rcp_distance_m
FROM control_tower ct, runway_center_point rcp;
-- Result: 408.28 m

-- --- SMR suitability zone: intersection of the two buffers ---
CREATE TABLE smr_suitability_zone AS
SELECT
    'SMR Candidate Zone' AS name,
    'Radar Suitability - SMR' AS type,
    ST_Intersection(ct.geom, rcp.geom) AS geom
FROM control_tower_buffer_300m ct, rcp_buffer_200m rcp;

CREATE INDEX idx_smr_suitability_zone_geom
    ON smr_suitability_zone USING GIST (geom);

SELECT name, type, ST_Area(geom) AS area_m2, ST_SRID(geom) AS srid
FROM smr_suitability_zone;
-- Result: 17,058.77 m², SRID 5234

-- --- Building overlap check ---
SELECT COUNT(*) AS buildings_in_smr_zone
FROM airport_buildings b, smr_suitability_zone z
WHERE ST_Intersects(b.geom, z.geom);
-- Result: 0

-- Day 19 checkpoint backup (run from terminal):
-- pg_dump -U postgres -d SL_BIA_Aerial_Info -f SL_BIA_Aerial_Info_backup_day19.sql


-- ================================================================
-- DAY 20: Geoprocessing Analysis — PSR & SSR Radar Suitability
-- ================================================================

-- ICAO PSR/SSR criteria: co-located, 2-3km from RCP, within the
-- adjacent SLAF base premises.

-- --- Ring buffer (2km-3km annulus) around the RCP ---
-- Method: outer circle (3000m) minus inner circle (2000m) = ring
CREATE TABLE rcp_ring_buffer_2_3km AS
SELECT
    1 AS id,
    'RCP Ring Buffer 2-3km' AS name,
    'PSR/SSR Search Ring' AS type,
    ST_Difference(
        ST_Buffer(geom, 3000),  -- outer boundary: 3km from RCP
        ST_Buffer(geom, 2000)   -- inner boundary: 2km from RCP (subtracted out)
    ) AS geom
FROM runway_center_point;

CREATE INDEX idx_rcp_ring_buffer_2_3km_geom
    ON rcp_ring_buffer_2_3km USING GIST (geom);

SELECT id, name, type, ST_SRID(geom) AS srid, ST_Area(geom) AS area_m2
FROM rcp_ring_buffer_2_3km;
-- Result: 15,607,225.76 m² (theoretical: 15,707,963 m², ~0.64% shortfall)

-- --- Distance sanity check: RCP to SLAF base boundary ---
-- Uses slaf_base_boundary (Day 17 digitized polygon) as the
-- authoritative SLAF geometry, NOT air_force_base_katunayake
-- (confirmed duplicate of an admin_regions feature — see Day 17).
SELECT
    ST_Distance(rcp.geom, slaf.geom) AS min_distance_m,
    ST_Within(rcp.geom, slaf.geom) AS rcp_inside_slaf
FROM runway_center_point rcp, slaf_base_boundary slaf;
-- Result: 120.20 m, false

SELECT ST_Intersects(ring.geom, slaf.geom) AS ring_touches_slaf
FROM rcp_ring_buffer_2_3km ring, slaf_base_boundary slaf;
-- Result: true

-- --- PSR/SSR suitability zone: intersection of ring and SLAF boundary ---
CREATE TABLE psr_ssr_suitability_zone AS
SELECT
    1 AS id,
    'PSR/SSR Suitability Zone' AS name,
    'Radar Suitability' AS type,
    ST_Area(ST_Intersection(ring.geom, slaf.geom)) AS size,
    ST_Intersection(ring.geom, slaf.geom) AS geom
FROM rcp_ring_buffer_2_3km ring, slaf_base_boundary slaf;

CREATE INDEX idx_psr_ssr_suitability_zone_geom
    ON psr_ssr_suitability_zone USING GIST (geom);

SELECT id, name, type, size AS area_m2, ST_SRID(geom) AS srid, ST_IsEmpty(geom) AS is_empty
FROM psr_ssr_suitability_zone;
-- Result: 83,504.83 m², SRID 5234, not empty

-- --- Supporting metrics: quantifying the siting constraint ---
SELECT ROUND(ST_Distance(s.geom, r.geom)::numeric, 2) AS slaf_to_runway_distance_m
FROM slaf_base_boundary s, runway r;
-- Result: 76.52 m

SELECT ROUND((83504.83 / 15607225.76 * 100)::numeric, 3) AS pct_of_ring_area;
-- Result: 0.535%

-- --- Building overlap check ---
SELECT b.id, b.name, b.type, b.size AS building_area_m2
FROM airport_buildings b, psr_ssr_suitability_zone z
WHERE ST_Intersects(b.geom, z.geom);

SELECT COUNT(*) AS buildings_in_psr_ssr_zone
FROM airport_buildings b, psr_ssr_suitability_zone z
WHERE ST_Intersects(b.geom, z.geom);
-- Result: 0

-- Day 20 checkpoint backup (run from terminal):
-- pg_dump -U postgres -d SL_BIA_Aerial_Info -f SL_BIA_Aerial_Info_backup_day20.sql


-- ================================================================
-- DAY 21: Spatial Queries and Calculations (Combined Metrics)
-- ================================================================

-- --- Combine SMR and PSR/SSR zones into one reference table ---
-- NOTE: smr_suitability_zone (Day 19) was created without id/size
-- columns (only name, type, geom), unlike psr_ssr_suitability_zone
-- (Day 20), which has the full 5-column schema. This mismatch was
-- diagnosed via information_schema.columns and SELECT * checks
-- rather than assumed. Resolved by computing area directly via
-- ST_Area() for both zones (not relying on a size column) and
-- generating a synthetic id with ROW_NUMBER(), avoiding any
-- destructive ALTER TABLE on the already-backed-up Day 19 table.
CREATE TABLE combined_suitability_zones AS
SELECT
    ROW_NUMBER() OVER () AS id,
    zone_label, name, type, area_m2, geom
FROM (
    SELECT
        'SMR' AS zone_label,
        name, type,
        ST_Area(geom) AS area_m2,
        geom
    FROM smr_suitability_zone

    UNION ALL

    SELECT
        'PSR/SSR' AS zone_label,
        name, type,
        ST_Area(geom) AS area_m2,
        geom
    FROM psr_ssr_suitability_zone
) combined;

CREATE INDEX idx_combined_suitability_zones_geom
    ON combined_suitability_zones USING GIST (geom);

SELECT id, zone_label, name, area_m2, ST_SRID(geom) AS srid
FROM combined_suitability_zones;

SELECT SUM(area_m2) AS total_suitability_area_m2
FROM combined_suitability_zones;
-- Result: SMR 17,058.77 m² + PSR/SSR 83,504.83 m² = 100,563.59 m²

-- --- Metric 1: Total buildings within suitability zone(s) ---
-- DISTINCT guards against double-counting a building that could
-- theoretically intersect both zones.
SELECT COUNT(DISTINCT b.id) AS total_buildings_in_suitability_zones
FROM airport_buildings b
JOIN combined_suitability_zones z
  ON ST_Intersects(b.geom, z.geom);
-- Result: 0

SELECT b.id, b.name, b.type, ROUND(b.size::numeric, 1) AS building_area_m2, z.zone_label
FROM airport_buildings b
JOIN combined_suitability_zones z
  ON ST_Intersects(b.geom, z.geom);
-- Result: no rows

-- --- Metric 2: Total land area occupied by buildings within zones ---
-- Uses ST_Intersection (not full building footprint size) so only
-- the portion of a building actually inside a zone counts as
-- "occupied" — correct even if a building were to straddle a
-- boundary. COALESCE guards against NULL from an empty join.
SELECT
    COALESCE(SUM(ST_Area(ST_Intersection(b.geom, z.geom))), 0) AS total_occupied_area_m2
FROM airport_buildings b
JOIN combined_suitability_zones z
  ON ST_Intersects(b.geom, z.geom);
-- Result: 0 m²

-- --- Metric 3: Total remaining land available for radar deployment ---
-- = Total Suitability Zone Area - Total Occupied Building Area.
-- Computed via ST_Difference per zone (subtracting any intersecting
-- building geometries), not a manual subtraction, so the query
-- remains structurally correct even where buildings do overlap.
WITH zone_minus_buildings AS (
    SELECT
        z.id,
        z.zone_label,
        ST_Difference(
            z.geom,
            COALESCE(
                (SELECT ST_Union(b.geom)
                 FROM airport_buildings b
                 WHERE ST_Intersects(b.geom, z.geom)),
                ST_GeomFromText('POLYGON EMPTY', 5234)  -- handles zones with no intersecting buildings
            )
        ) AS remaining_geom
    FROM combined_suitability_zones z
)
SELECT
    zone_label,
    ROUND(ST_Area(remaining_geom)::numeric, 2) AS remaining_area_m2
FROM zone_minus_buildings;
-- Result: SMR 17,058.77 m², PSR/SSR 83,504.83 m²

WITH zone_minus_buildings AS (
    SELECT
        z.id,
        ST_Difference(
            z.geom,
            COALESCE(
                (SELECT ST_Union(b.geom)
                 FROM airport_buildings b
                 WHERE ST_Intersects(b.geom, z.geom)),
                ST_GeomFromText('POLYGON EMPTY', 5234)
            )
        ) AS remaining_geom
    FROM combined_suitability_zones z
)
SELECT ROUND(SUM(ST_Area(remaining_geom))::numeric, 2) AS total_remaining_area_m2
FROM zone_minus_buildings;
-- Result: 100,563.59 m² (= total suitability area, since occupied = 0)

-- Day 21 checkpoint backup (run from terminal):
-- pg_dump -U postgres -d SL_BIA_Aerial_Info -f SL_BIA_Aerial_Info_backup_day21.sql

-- ================================================================
-- END OF DAYS 19-21 CONSOLIDATED SCRIPT
-- ================================================================
