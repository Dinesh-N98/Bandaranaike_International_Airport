# Bandaranaike International Airport Analysis Project

## Project Title
Bandaranaike International Airport (BIA) Analysis and Decision Support Project

## Author / Student Name
Student Name: [Your Full Name]

## Course / Module
CIS6008 - Analytics and Business Intelligence

## Overview
This repository contains the complete project work for the airport and aviation analysis assessment. The project is divided into four independent tasks, each completed using a different analytical toolset or platform. The overall objective is to investigate airport operations, airline demand, network relationships, and spatial suitability using data analysis, statistical modeling, network analysis, GIS, and dashboard reporting.

The project was developed as a multi-method analytics assignment and is organized into separate task folders to keep the workflows isolated and easy to understand.

---

## Task Summary

### Task A: Regression Analysis
- Focus: Air transport demand and operational analysis
- Tools: R, RStudio, tidyverse, ggplot2, patchwork
- Deliverables: descriptive statistics, visual diagnostics, model fitting, output tables and charts
- Main script: `Task-A/scripts/01_regression_analysis.R`

### Task B: Social Network Analysis (SNA)
- Focus: Stakeholder and aviation network relationships
- Tools: R, RStudio, igraph, ggraph, tidygraph
- Deliverables: network maps, centrality metrics, vulnerability analysis, output CSVs and figures
- Main script: `Task-B/scripts/01_sna_analysis.R`

### Task C: GIS and Spatial Analysis
- Focus: Airport spatial context, suitability analysis, and GIS-based mapping
- Tools: QGIS, SQL, shapefiles, geospatial datasets
- Deliverables: geospatial layers, map outputs, database setup scripts, suitability analysis
- Main scripts: `Task-C/scripts/*.sql` and QGIS project files under `Task-C/qgis_project/`

### Task D: Dashboard / Reporting
- Focus: KPI reporting and operational summary in a dashboard-style format
- Tools: Power BI / DAX, dashboard assets, reporting templates
- Deliverables: KPI measures, data model calculations, dashboard design assets
- Relevant file: `Task-D/scripts/dax.txt`

---

## Repository Structure

```text
Bandaranaike_International_Airport/
├── README.md
├── Task-A/
│   ├── data/
│   │   └── Air_Transport_Data.csv
│   ├── outputs/
│   │   ├── figures/
│   │   ├── models/
│   │   └── tables/
│   └── scripts/
│       └── 01_regression_analysis.R
│
├── Task-B/
│   ├── data/
│   │   └── SriLanka_Aviation_SNA_Dataset.csv
│   ├── outputs/
│   │   ├── figures/
│   │   └── tables/
│   └── scripts/
│       └── 01_sna_analysis.R
│
├── Task-C/
│   ├── data/
│   │   ├── shapefiles/
│   │   ├── raster files/
│   │   └── geospatial datasets
│   ├── outputs/
│   │   ├── Final_GCP_Points/
│   │   ├── kml/
│   │   ├── maps/
│   │   ├── rasters/
│   │   └── sql/
│   ├── qgis_project/
│   │   └── Task-C.qgz
│   └── scripts/
│       ├── 01_database_setup_1.sql
│       ├── 02_database_setup_2.sql
│       ├── 02_database_setup_3.sql
│       ├── 02_radar_suitability_step-1.sql
│       └── 05_radar_suitability_step-2.sql
│
└── Task-D/
    ├── data/
    │   └── BIA_CMB_Dataset.csv
    ├── reports/
    │   └── dashboard/
    └── scripts/
        └── dax.txt
```

---

## How to Reproduce / Run Each Task

### Task A: Regression Analysis
1. Open RStudio.
2. Set the working directory to `Task-A`.
3. Open `Task-A/scripts/01_regression_analysis.R`.
4. Run the script in sequence.
5. Check generated outputs under `Task-A/outputs/`.

Typical output files include:
- descriptive statistics CSV
- histograms and boxplots
- Q-Q plots
- regression-related model files or summaries

### Task B: Social Network Analysis
1. Open RStudio.
2. Set the working directory to `Task-B`.
3. Open `Task-B/scripts/01_sna_analysis.R`.
4. Install required packages if prompted.
5. Run the script.
6. Review network maps and centrality tables in `Task-B/outputs/`.

Typical output files include:
- stakeholder network map
- comparison layouts
- centrality metrics CSV
- vulnerability analysis CSV

### Task C: GIS and Spatial Analysis
1. Open QGIS.
2. Load the QGIS project file at `Task-C/qgis_project/Task-C.qgz`.
3. Ensure all spatial datasets in `Task-C/data/` are available.
4. Review and run the SQL scripts in order as needed for database setup and suitability analysis.
5. Export maps or relevant outputs to the `Task-C/outputs/` folders.

Typical output folders include:
- `Final_GCP_Points/`
- `kml/`
- `maps/`
- `rasters/`
- `sql/`

### Task D: Dashboard / Reporting
1. Open the dashboard/reporting project in Power BI or the provided dashboard source files.
2. Review the dataset in `Task-D/data/BIA_CMB_Dataset.csv`.
3. Use the formula definitions in `Task-D/scripts/dax.txt` as the supporting DAX logic.
4. Validate the dashboard KPI outputs and visual components.

---

## Tools Used

- R / RStudio
- Python (not used directly in the core scripts here; included only as an environment possibility if needed)
- QGIS
- SQL
- Power BI / DAX
- CSV data files, GIS shapefiles, raster datasets, and dashboard assets

---

## Final Submission / Documentation Link
This repository is intended to support the final documentation submission by providing the full project source, datasets, analytical scripts, GIS work, and dashboard outputs in one accessible location.

Final report / portfolio link:

GitHub repository link:

---

## Demonstration Screenshots


Example references in the project documentation:

- Task A: [Task A demonstration](All-ScreenShots\Task-A_Screen-Shots\1.png)
- Task B: [Task B demonstration](All-ScreenShots\Task-B_Screen-Shots\1.png)
- Task C: [Task C demonstration](All-ScreenShots\Task-C_Screen-Shots\step-1)
- Task D: [Task D demonstration](All-ScreenShots\Task-D_Screen-Shots\1.png)

---

## Notes
- This project was organized as separate tasks because each task used a different toolset and data workflow.
- The repository structure supports reproducibility and transparent documentation of the complete airport analysis process.
- Large generated outputs and geospatial assets may be stored in the repository or in a linked storage location depending on institutional upload limits.

---

## License
This project is for academic and assessment purposes.

## Contact / Submission Information <br>
Author: M W K D Narada Kumara <br>
Course: CIS6008 <br>
Institution: ICBT Campus / Cardiff Metropolitan University
