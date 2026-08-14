-- Create the PSR/SSR ring buffer: annulus between 2000m and 3000m from RCP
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

-- Add spatial index (consistent with Day 16-19 convention)
CREATE INDEX idx_rcp_ring_buffer_2_3km_geom
    ON rcp_ring_buffer_2_3km USING GIST (geom);

-- Confirm SRID is correctly inherited as 5234
SELECT id, name, type, ST_SRID(geom) AS srid, ST_Area(geom) AS area_m2
FROM rcp_ring_buffer_2_3km;


-- Distance sanity check: how far is the RCP from the SLAF base boundary?
-- ST_Distance returns 0 if RCP is inside/touching the polygon already
SELECT
    ST_Distance(rcp.geom, slaf.geom) AS min_distance_m,
    ST_Within(rcp.geom, slaf.geom) AS rcp_inside_slaf
FROM runway_center_point rcp, slaf_base_boundary slaf;

-- Does the SLAF boundary intersect the ring at all?
SELECT ST_Intersects(ring.geom, slaf.geom) AS ring_touches_slaf
FROM rcp_ring_buffer_2_3km ring, slaf_base_boundary slaf;


-- PSR/SSR suitability zone: intersection of the 2-3km ring and the SLAF base boundary
-- If empty, that is itself a valid finding to report (see note above)
CREATE TABLE psr_ssr_suitability_zone AS
SELECT
    1 AS id,
    'PSR/SSR Suitability Zone' AS name,
    'Radar Suitability' AS type,
    ST_Area(ST_Intersection(ring.geom, slaf.geom)) AS size,
    ST_Intersection(ring.geom, slaf.geom) AS geom
FROM rcp_ring_buffer_2_3km ring, slaf_base_boundary slaf;

-- Add spatial index (consistency with prior tables)
CREATE INDEX idx_psr_ssr_suitability_zone_geom
    ON psr_ssr_suitability_zone USING GIST (geom);

-- Inspect the result
SELECT id, name, type, size AS area_m2, ST_SRID(geom) AS srid, ST_IsEmpty(geom) AS is_empty
FROM psr_ssr_suitability_zone;


-- Check whether any digitized airport buildings fall within the PSR/SSR suitability zone
SELECT
    b.id, b.name, b.type, b.size AS building_area_m2
FROM airport_buildings b, psr_ssr_suitability_zone z
WHERE ST_Intersects(b.geom, z.geom);

-- Count check (in case the above returns nothing, confirm explicitly)
SELECT COUNT(*) AS buildings_in_psr_ssr_zone
FROM airport_buildings b, psr_ssr_suitability_zone z
WHERE ST_Intersects(b.geom, z.geom);


-- ============================================================
-- Task C, Day 20: Verify the actual SLAF-boundary-to-runway 
-- distance and characterise where the PSR/SSR overlap sits 
-- within the ring, before stating either as a finding
-- ============================================================

-- Closest distance from SLAF boundary to the runway polygon
SELECT ROUND(ST_Distance(s.geom, r.geom)::numeric, 2) AS slaf_to_runway_distance_m
FROM slaf_base_boundary s, runway r;

-- What proportion of the theoretical ring does the actual
-- PSR/SSR intersection represent?
SELECT 
    ROUND((83504.83 / 15607225.76 * 100)::numeric, 3) AS pct_of_ring_area;


-- Check actual column names for both zone tables before combining
SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'smr_suitability_zone'
ORDER BY ordinal_position;

SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'psr_ssr_suitability_zone'
ORDER BY ordinal_position;

-- Confirm what's actually in psr_ssr_suitability_zone right now
SELECT * FROM psr_ssr_suitability_zone;


-- Confirm actual columns/data in smr_suitability_zone right now
SELECT * FROM smr_suitability_zone;

-- Check for duplicate table names across schemas
SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_name IN ('smr_suitability_zone', 'psr_ssr_suitability_zone');


-- Combine SMR and PSR/SSR suitability zones into one reference table
-- Adjusted for the schema mismatch: smr_suitability_zone has no id/size
-- columns, so area is computed directly via ST_Area() for both zones,
-- and a synthetic id is generated with ROW_NUMBER() for consistency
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
        ST_Area(geom) AS area_m2,   -- using ST_Area directly, not the size column, for consistency with SMR
        geom
    FROM psr_ssr_suitability_zone
) combined;

-- Spatial index
CREATE INDEX idx_combined_suitability_zones_geom
    ON combined_suitability_zones USING GIST (geom);

-- Confirm contents and total combined area
SELECT id, zone_label, name, area_m2, ST_SRID(geom) AS srid
FROM combined_suitability_zones;

SELECT SUM(area_m2) AS total_suitability_area_m2
FROM combined_suitability_zones;


-- Metric 1: Total buildings within the suitability zone(s)
-- DISTINCT on building id prevents double-counting if a building
-- happened to intersect both the SMR and PSR/SSR zones
SELECT COUNT(DISTINCT b.id) AS total_buildings_in_suitability_zones
FROM airport_buildings b
JOIN combined_suitability_zones z
  ON ST_Intersects(b.geom, z.geom);

-- Supporting detail: which buildings, in which zone (if any)
SELECT b.id, b.name, b.type, ROUND(b.size::numeric, 1) AS building_area_m2, z.zone_label
FROM airport_buildings b
JOIN combined_suitability_zones z
  ON ST_Intersects(b.geom, z.geom);


-- Metric 2: Total land area occupied by buildings within the suitability zone(s)
-- Uses ST_Intersection (not full building size) so that only the portion
-- of a building actually inside a suitability zone counts as "occupied"
-- — correct even if no building currently straddles a boundary
SELECT
    COALESCE(SUM(ST_Area(ST_Intersection(b.geom, z.geom))), 0) AS total_occupied_area_m2
FROM airport_buildings b
JOIN combined_suitability_zones z
  ON ST_Intersects(b.geom, z.geom);



-- Metric 3: Total remaining land area available for radar deployment
-- = Total Suitability Zone Area − Total Occupied Building Area
-- Computed properly via ST_Difference per zone (subtracting any building
-- geometries that fall within that zone), not a manual subtraction,
-- so the query remains correct even where buildings do overlap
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

-- Combined total remaining area across both zones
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