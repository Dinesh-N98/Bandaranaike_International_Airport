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