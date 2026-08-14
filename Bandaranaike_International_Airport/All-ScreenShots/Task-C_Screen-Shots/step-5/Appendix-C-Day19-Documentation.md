# Appendix C — Task C: Geo Spatial Analysis
## Day 19: Geoprocessing Analysis - SMR Radar Suitability

**Student**: Dinesh
**Module**: CIS6008 – Analytics and Business Intelligence
**Database**: `SL_BIA_Aerial_Info`
**Tools**: PostgreSQL 18 / PostGIS 3.6.2, QGIS

---

### C30. ICAO SMR Criteria

Per the assignment brief, the Surface Movement Radar (SMR) must be sited approximately **300m from the CMB Control Tower** and approximately **200m from the Runway Center Point (RCP)**. The candidate SMR deployment zone is the geometric intersection of a 300m buffer around the Control Tower and a 200m buffer around the RCP — the only area satisfying both distance criteria simultaneously.

---

### C31. Buffer Creation

Buffers were created via SQL (`ST_Buffer()`), saved as permanent PostGIS tables for reproducibility, and independently cross-checked against the theoretical area of a perfect circle (Area = π × r²) before proceeding.

```sql
-- ============================================================
-- Task C, Day 19: Create 300m Control Tower buffer and 200m 
-- Runway Center Point buffer, per ICAO SMR placement criteria
-- ============================================================
CREATE TABLE control_tower_buffer_300m AS
SELECT id, name, type, ST_Buffer(geom, 300) AS geom
FROM control_tower;

CREATE TABLE rcp_buffer_200m AS
SELECT id, name, type, ST_Buffer(geom, 200) AS geom
FROM runway_center_point;

CREATE INDEX idx_ct_buffer_geom ON control_tower_buffer_300m USING GIST (geom);
CREATE INDEX idx_rcp_buffer_geom ON rcp_buffer_200m USING GIST (geom);

SELECT 'control_tower_buffer_300m' AS layer, 
       ROUND(ST_Area(geom)::numeric, 2) AS area_sqm, 
       ST_IsValid(geom) AS is_valid
FROM control_tower_buffer_300m
UNION ALL
SELECT 'rcp_buffer_200m', ROUND(ST_Area(geom)::numeric, 2), ST_IsValid(geom)
FROM rcp_buffer_200m;
```

**Result:**

| Buffer | Actual area | Theoretical area (πr²) | Difference |
|---|---|---|---|
| control_tower_buffer_300m | 280,930.06 m² | 282,743.34 m² | -0.64% |
| rcp_buffer_200m | 124,857.81 m² | 125,663.71 m² | -0.64% |

Both buffers returned `is_valid = true`. The consistent ~0.64% shortfall against the theoretical circle area on both buffers (identical ratio despite different radii) was identified as an expected artefact of PostGIS's polygon-segment approximation of a true circle (`ST_Buffer()` renders circles as many-sided polygons, using the same default segment count regardless of radius), rather than a computational error.

**📸 Screenshot: SC-C26** <br>
![](ss/C26.png) <br>
*Figure C26: Control Tower and RCP buffers loaded in QGIS alongside their source points, at a wide zoom showing spatial context relative to the runway and terminal.*

---

### C32. Distance Sanity-Check

Before interpreting the intersection result, the actual distance between the Control Tower and RCP was measured directly, to confirm the buffers were geometrically capable of overlapping at all.

```sql
SELECT ROUND(ST_Distance(a.geom, b.geom)::numeric, 2) AS tower_to_rcp_distance_m
FROM control_tower a, runway_center_point b;
```

**Result**: 408.28 m.

Since the sum of the two buffer radii (300m + 200m = 500m) exceeds the actual point-to-point distance (408.28m), the two circles were confirmed geometrically capable of overlapping, consistent with obtaining a non-empty intersection in the following step.

---

### C33. Intersection — SMR Suitability Zone

```sql
-- ============================================================
-- Task C, Day 19: Intersect the Control Tower and RCP buffers
-- to find the SMR suitability candidate zone — the area that
-- satisfies BOTH the 300m tower and 200m RCP distance criteria
-- ============================================================
CREATE TABLE smr_suitability_zone AS
SELECT 
    'SMR Candidate Zone' AS name,
    'Radar Suitability - SMR' AS type,
    ST_Intersection(a.geom, b.geom) AS geom
FROM control_tower_buffer_300m a, rcp_buffer_200m b;

CREATE INDEX idx_smr_zone_geom ON smr_suitability_zone USING GIST (geom);

SELECT name, type,
       ST_IsValid(geom) AS is_valid,
       ST_IsEmpty(geom) AS is_empty,
       ROUND(ST_Area(geom)::numeric, 2) AS area_sqm,
       ST_GeometryType(geom) AS geom_type
FROM smr_suitability_zone;
```

**Result**: `is_valid = true`, `is_empty = false`, `area_sqm = 17,058.77`, `geom_type = ST_Polygon`.

A valid, non-empty, single-polygon intersection was obtained, confirming a genuine SMR suitability zone exists under the given criteria. The zone is comparatively small and elongated (a lens/vesica shape) relative to either individual buffer (280,930.06 m² and 124,857.81 m² respectively) — a direct consequence of the Control Tower and RCP being relatively far apart (408.28m) relative to their buffer radii, leaving only a narrow sliver of overlap near the midpoint between the two points, rather than a broad shared area.

**Justification statement for report body:**
> "Applying ICAO SMR siting criteria (approximately 300m from the Control Tower, approximately 200m from the Runway Center Point) via buffer intersection yielded a valid, non-empty candidate zone of 17,058.77 m². The relatively constrained size of this zone reflects the 408.28m separation between the Control Tower and RCP relative to their respective buffer radii, meaning the suitability area is a narrow overlap sliver near the midpoint between the two reference points rather than a broad shared region. This is a genuine finding with practical implications: the SMR siting candidate area, while valid, offers limited spatial flexibility for final placement."

**📸 Screenshot: SC-C27** <br>
![](ss/C27.png) <br>
*Figure C27: Closer zoom in QGIS showing the hatched SMR suitability zone (intersection of the two buffers) against the georeferenced raster, positioned over open taxiway/apron area near the terminal.*

---

### C34. Preliminary Building Overlap Check

As an early preview relevant to Day 21's building-count metric, a check was run to determine whether any digitized building currently falls within the SMR suitability zone.

```sql
-- ============================================================
-- Task C, Day 19 (preview for Day 21): Confirm building overlap 
-- with SMR zone using an explicit COUNT to remove ambiguity
-- ============================================================
SELECT COUNT(*) AS buildings_in_smr_zone
FROM airport_buildings b, smr_suitability_zone s
WHERE ST_Intersects(b.geom, s.geom);
```

**Result**: `buildings_in_smr_zone = 0`.

No digitized buildings currently occupy the SMR suitability zone, consistent with visual inspection in QGIS showing the intersection zone positioned over open taxiway/grass area rather than any structure. This is a genuine, reportable finding — the SMR candidate area is currently unobstructed by existing infrastructure.

**Justification statement for report body:**
> "A preliminary check confirmed zero digitized buildings intersect the SMR suitability zone, indicating the candidate area is currently unobstructed by existing airport infrastructure — a favourable finding for practical deployment feasibility, to be incorporated into the full building/land-area calculations at Day 21."

---

### C35. Database Backup (Day 19 Checkpoint)

```bash
cd D:\BI-Assesment\Task-C\outputs\sql
"C:\Program Files\PostgreSQL\18\bin\pg_dump.exe" -U postgres -d SL_BIA_Aerial_Info -f SL_BIA_Aerial_Info_backup_day19.sql
```

**Result**: `SL_BIA_Aerial_Info_backup_day19.sql` created successfully, 33 KB, up from 28 KB at Day 18, reflecting the three new buffer/intersection tables (`control_tower_buffer_300m`, `rcp_buffer_200m`, `smr_suitability_zone`).

---

### Checklist Cross-Reference (Day 19 — 1st Class Quality Criteria)

| Criterion | Status |
|---|---|
| Buffer operations executed on projected layers in metric units | ✅ Section C31 — all geometries in EPSG:5234, a metric projected CRS; buffer distances specified directly in metres |
| Suitability intersection zone represents the area meeting both tower and RCP distance criteria | ✅ Section C33 — valid, non-empty, single-polygon intersection confirmed via ST_IsValid/ST_IsEmpty |

---

### Additional Rigour Beyond the Checklist

- **Buffer areas independently cross-checked** against the theoretical geometry of a perfect circle before proceeding, rather than trusting `ST_Buffer()`'s output uncritically (Section C31).
- **Geometric feasibility of an overlap confirmed via direct distance measurement** before interpreting the intersection result, rather than only checking the output after the fact (Section C32).
- **An AI-generated illustrative map was correctly identified and rejected** as unsuitable for academic appendix evidence, and replaced with genuine QGIS canvas screenshots showing the actual project state, layer panel, and coordinate/CRS readout (Section C31, C33).
- **A zero-result query was explicitly re-verified** with an unambiguous COUNT rather than left as an unclear empty result set (Section C34).

---

### Next Steps (Not Yet Completed)

- Day 20: Geoprocessing Analysis - PSR & SSR Radar Suitability — apply ICAO PSR/SSR criteria (2–3km ring buffer from the RCP, intersected with the SLAF base boundary) to identify the co-located PSR/SSR candidate zone
