# CLAUDE.md

Guidance for coding agents working in `Utah-Education-Jobs-Dashboard`.

## What this is

An R pipeline + Shiny dashboard of K-12 and higher-education job openings in Utah, built on the shared [edjobs](https://github.com/bostickmike/edjobs) package (`EDJOBS_VERSION`). Modeled on `edjobs/inst/toystate/` rather than copying state-local helper files from Montana or Wyoming.

## Commands

Run tests (against the pinned `edjobs` version in `EDJOBS_VERSION`):

```r
testthat::test_dir("tests/testthat")
```

Render the weekly pipeline (`Ut_ED_Jobs.Rmd`):

```r
rmarkdown::render("Ut_ED_Jobs.Rmd")
```

Run the Shiny dashboard against committed data in `Ut_Ed_Jobs/`:

```r
shiny::runApp("Ut_Ed_Jobs")
```

## Architecture

- `state_config.R` defines Utah's `state_config()` (`fips = "49"`, `timezone = "America/Denver"`, `county_suffix = ", Utah"`, `feed = NULL`, `k12_config()`, `he_config()`, `scraper_sources`) and loads `edjobs`.
- `k12_district_registry.csv` (118 rows: 42 district LEAs (41 districts + USDB), 75 charter LEAs, 1 BIE school; `Sector`) and `he_institution_registry.csv` (16 public colleges/universities and, from 2026-12-09, 10 private ones; a row's `Location_Pattern` keeps only its campus's postings from a board shared by several, edjobs 0.182.0) drive both scraping and map entities. Rows with `Platform = "NotRead"` stay in the registries (with `Job_Link` where known) and are skipped by `scrape_k12()` / `scrape_he()` until their reader is enabled in phases 2–4.
- `places.csv` (334 Utah Census places) and `he_ipeds_unitids.csv` (IPEDS unit IDs; every college but Noorda, which IPEDS doesn't list yet) support `place_he_postings()` and `refresh_he_context()`.
- `oews_areas.csv` supplies Utah's BLS OEWS area rows until Utah is added to `edjobs/inst/extdata/oews_area_definitions.csv` (phase 5).
- `Ut_ED_Jobs.Rmd` calls `edjobs::scrape_k12()`, `edjobs::build_k12()`, `edjobs::scrape_he()`, `edjobs::run_he()`, and the `edjobs` context/status refreshers directly with no state-local R helper modules.
- `Ut_Ed_Jobs/app.R` is deployed standalone to Posit Connect Cloud and calls `edjobs` UI panel helpers and `dashboard_server_shared()`.
- `.github/workflows/weekly-scrape.yml` calls `edjobs`'s reusable `weekly-run.yml@v<EDJOBS_VERSION>` on Wednesdays (`17 7 * * 3` UTC; Wednesdays and Saturdays until December 2026) so it never collides with Montana (Mon) or Wyoming (Tue) on the shared `CENSUS_API_KEY`.
