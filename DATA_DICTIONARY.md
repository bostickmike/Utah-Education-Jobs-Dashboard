# Data Dictionary (Phase 1 draft)

Input registries and reference tables currently committed in the repository:

- `k12_district_registry.csv`: `District`, `NCES_LEAID`, `City`, `County`, `Latitude`, `Longitude`, `Platform`, `Platform_Key`, `Job_Link`, `List_Start`, `List_Stop`, `List_Skip`.
- `he_institution_registry.csv`: `Institution`, `County`, `Latitude`, `Longitude`, `Platform`, `Feed_URL`, `Job_Link`, `Town`.
- `places.csv`: Utah Census 2024 Gazetteer places (`Town`, `County`, `Latitude`, `Longitude`, `Census_Place`, `GEOID`).
- `he_ipeds_unitids.csv`: IPEDS `unitid` and `Name` for Utah's 16 public colleges and universities.
- `usbe_teacher_salaries.csv`: `District` (registry name), `Teacher_Avg_Salary` (USBE mean teacher salary, educators employed at least half time), `Salary_Year` (school year, e.g. `2024-25`), `Salary_Source`. Built by `scripts/build_usbe_teacher_salaries.R` from the USBE workbook in `reference/usbe/`; the pipeline copies these columns into `salarymap2.csv` each run. USDB has no figure.
- `oews_areas.csv`: Utah BLS OEWS area definitions (`state_fips`, `state_abbr`, `area_code`, `area_name`, `area_type`, `county`).

Derived dashboard tables under `Ut_Ed_Jobs/` will be documented in `DATA_DICTIONARY.md` and `Ut_Ed_Jobs/data_dictionary.csv` in phase 6 once the first live runs are produced.
