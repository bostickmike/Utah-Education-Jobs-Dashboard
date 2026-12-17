# Utah Education Jobs Dashboard

A live dashboard of K-12 and higher education job openings in Utah, read from each district's, charter school's and
college's own job board, with posted pay where the posting states it and salary, staffing and Census context for
each district and college. Updated weekly.

**Live dashboard:** https://bostickmike-utah-education-jobs-dashboard.share.connect.posit.cloud

Public since 2026-12-10; the archive starts with the first update on 2026-12-01, so trend lines and listing durations
cover only the weeks since then. Built on [edjobs](https://github.com/bostickmike/edjobs), the R package shared with
the [Montana](https://github.com/bostickmike/Montana-Education-Jobs-Dashboard) and
[Wyoming](https://github.com/bostickmike/Wyoming-Education-Jobs-Dashboard) dashboards (see [Other states](#other-states)).

## What it does

- **Home**: open K-12 and college postings, each with a trend line and the change since the last update; the five
  districts, colleges, K-12 job types and college job types with the most postings, each with its own line; and a
  switch that leaves out substitute, coaching and part-time jobs.
- **Map**: every district, charter school and college with a current opening, plus the ones whose boards aren't read
  yet (small grey dots, marked in their popup). Circle size is current openings; color is the vacancy rate (openings
  as a share of teaching or faculty staff).
- **K-12 and Higher Ed menus**, each with:
  - **Jobs**: every open posting, filterable and exportable, with posted pay where the posting states it and the
    last day the posting was seen on its board. A "New this week" filter shows postings that appeared since the
    previous update.
  - **Districts** / **Colleges**: a directory with openings, vacancy rate, pay and community context per district or
    college, and a head-to-head comparison of up to four.
  - **Trends**: current counts by category with sparklines and change over time.
  - **Listing Duration**: how long postings stay listed, by job type.
- **Data**: every dataset as a download, with the data dictionary and where each source comes from.

## Coverage

Utah has no statewide K-12 job feed (Montana has OPI's, Wyoming has WSBA's), so every posting is read from the
employer's own board. Details and limits are in [METHODS.md](METHODS.md).

- **School districts:** 40 of Utah's 42 district LEAs (41 districts and the Utah Schools for the Deaf and the Blind).
  North Summit and Rich have no readable job list and are shown as not read. Wasatch's second board
  (Teachers-Teachers, `k12_extra_boards.csv`) is read too.
- **Charter schools:** 74 of Utah's 117 charter LEAs, the ones with a machine-readable job board. Two more (George
  Washington Academy and Vanguard Academy) are listed but not read: their sites refuse requests from the GitHub
  servers the update runs on. Since 2026-12-16 two of the 74 (American Preparatory Academy and Lincoln Academy) have
  returned nothing, because their job system, Paycom, disallows the reader's requests in robots.txt.
- **Bureau of Indian Education:** Aneth Community School, from BIE's national vacancies page.
- **Colleges:** 11 of Utah's 16 public colleges and universities, and from 2026-12-09 ten private ones with a Utah campus
  (Brigham Young University, Ensign College, Westminster University, Rocky Mountain University of Health Professions,
  Noorda College of Osteopathic Medicine, Eagle Gate College, Provo College, Joyce University and Arizona College of
  Nursing's Murray campus). Five technical colleges (Bridgerland, Mountainland, Southwest, Tooele and Uintah Basin) are
  listed but not read, because their job system's robots.txt asks automated readers not to. Weber State University is
  read in part: its public feed gives titles, links and dates, but not pay or closing dates. Online-only schools are
  left out.

The registries (`k12_district_registry.csv`, `he_institution_registry.csv`) name each board's platform. K-12:
Teachers-Teachers, AppliTrack, ERPLinq, SchoolSpring, Red Rover, Tyler Portico, Tyler Munis, Paycom, BambooHR,
Nimble, Canyons' and Davis's own boards, and district and school websites (Edlio, Joomla, Google Sites, a Google
Doc, and pages read with CSS or text rules from `css_board_rules.csv` / `text_board_rules.csv`). Colleges: NEOGOV,
SmartRecruiters, ADP Workforce Now, iCIMS, PeopleAdmin, Workday, ApplicantPro, JazzHR, Paylocity and
the University of Utah's own job site (employment.utah.edu, hosted by DirectEmployers).
Every reader is in edjobs.

| Data | Source |
|---|---|
| K-12 and college job postings | Each employer's own job board (every posting links to it) |
| K-12 teacher salary | Utah State Board of Education, *Average Administrator and Teacher Salaries* (mean teacher salary by LEA, 2024-25) |
| Typical pay where a posting states none | BLS Occupational Employment and Wage Statistics (K-12 non-teaching roles, by region); IPEDS average pay by staff category (colleges) |
| K-12 staffing and enrollment (for vacancy rate) | NCES Common Core of Data, from [NCES's own files](https://nces.ed.gov/ccd/files.asp) |
| College faculty salary, staffing and enrollment | IPEDS, via the [Urban Institute Education Data Portal](https://educationdata.urban.org) |
| College Pell Grant share | US Dept. of Education, Federal Student Aid, via the Urban Institute Education Data Portal |
| County context (income, rent, mining/energy jobs, population trend) | Census American Community Survey 5-Year Estimates, via the Census Data API |
| District child poverty | Census Small Area Income and Poverty Estimates (SAIPE) |
| County school pay | BLS Quarterly Census of Employment and Wages |

## Automation

A GitHub Actions workflow (`.github/workflows/weekly-scrape.yml`) runs Wednesdays (Wednesdays and Saturdays until December 2026) just after midnight
Mountain time, never on a Montana or Wyoming day, since the three dashboards share one `CENSUS_API_KEY`. It is a short
caller of edjobs's reusable `weekly-run.yml` at the pinned tag. Each run reads every source, rebuilds the derived
files, and commits them to `main`; it then publishes the app's data files to the `data` branch, which the live app
reads when it starts, and moves the `deploy` branch (the one Posit Connect Cloud deploys from) up to `main`.

The run stops before committing if the test suite fails, if K-12 or college postings fall by more than half since the
last run, or if the schema check or data-quality sweep fails. Drift (a source whose count falls far below its own
history), salary and Census coverage, posted pay, title quality and silent sources are reported in a rolling GitHub
issue without blocking the data. `presence.yml` reads the boards with lasting posting IDs. It ran daily until December
2026 and now runs only when started by hand; the Jobs table's "Last seen on its board" uses its records and each update.

## Repository layout

- `Ut_ED_Jobs.Rmd`: the pipeline. Reads every source, classifies postings, and adds each update's rows to the
  accumulated files in `Ut_Ed_Jobs/`.
- `Ut_Ed_Jobs/app.R`: the Shiny dashboard. Its tabs and most of its server come from edjobs; app.R loads the data and
  passes Utah's text and settings.
- `state_config.R`: Utah's `state_config()` (identity, reference tables, scraper sources, time zone; no statewide
  feed).
- `k12_district_registry.csv`, `k12_extra_boards.csv`, `he_institution_registry.csv`, `css_board_rules.csv`,
  `text_board_rules.csv`: every board read and how.
- `EDJOBS_VERSION`: the edjobs version this repo pins.
- `METHODS.md` and `DATA_DICTIONARY.md`: how the numbers are made, and every published file and column.
- `DASHBOARD_PROGRESS_LEDGER.md`: what has been built, with dates and commits.
- `Archivek12_Data/`, `Archived_HE_Data/`: one dated raw snapshot per update, the source of truth;
  `scripts/rebuild_history_from_archive.R` rebuilds the accumulated files from them.
- `scripts/`: the USBE salary table builder and maintenance scripts.
- `tests/testthat/`: the test suite, on fixtures captured from the live boards.

## Running locally

Requirements: R (>= 4.5.0). Install the pinned edjobs (the app and the pipeline both load it):

```r
pak::pak(paste0("bostickmike/edjobs@v", readLines("EDJOBS_VERSION")))
```

Run the dashboard against the data in the repo (no scraping):

```r
shiny::runApp("Ut_Ed_Jobs")
```

Run the full pipeline (reads every live source and needs Chrome or Chromium for the pages read with a browser; the
Census step needs a free `CENSUS_API_KEY`):

```r
rmarkdown::render("Ut_ED_Jobs.Rmd")
```

Tests: `testthat::test_dir("tests/testthat")`.

## Other states

| State | Dashboard | Repository |
|---|---|---|
| Montana | [live](https://bostickmike-montana-education-jobs-dashboard.share.connect.posit.cloud) | [bostickmike/Montana-Education-Jobs-Dashboard](https://github.com/bostickmike/Montana-Education-Jobs-Dashboard) |
| Wyoming | [live](https://bostickmike-wyoming-education-jobs-dashboard.share.connect.posit.cloud) | [bostickmike/Wyoming-Education-Jobs-Dashboard](https://github.com/bostickmike/Wyoming-Education-Jobs-Dashboard) |
| Utah | [live](https://bostickmike-utah-education-jobs-dashboard.share.connect.posit.cloud) | this repository |

All three run on [edjobs](https://github.com/bostickmike/edjobs). Day-to-day upkeep is described in edjobs's
[MAINTAINING.md](https://github.com/bostickmike/edjobs/blob/main/MAINTAINING.md).

## How to cite

> Bostick, M. (2026). *Utah Education Jobs Dashboard.* https://github.com/bostickmike/Utah-Education-Jobs-Dashboard

## License

Code: MIT (`LICENSE`). Data: CC BY 4.0 (`DATA_LICENSE.md`).

## Contact

Created by Michael Bostick. Problems with a posting or a district can be reported with the dashboard's Feedback form.
