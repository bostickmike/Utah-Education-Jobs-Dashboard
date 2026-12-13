# Utah (`bostickmike/Utah-Education-Jobs-Dashboard`)

Pipeline `Ut_ED_Jobs.Rmd` → dashboard `Ut_Ed_Jobs/app.R`. CI runs twice a week, Wednesdays and Saturdays (cron in
`.github/workflows/weekly-scrape.yml`, Mountain time).

## No scraper files of its own
Every board is read by edjobs. Utah has no `direct_api_scrapers.R` / `misc_*_scrapers.R`: what differs by board is
data, in these files:
- `k12_district_registry.csv`: `District, NCES_LEAID, City, County, Latitude, Longitude, Platform, Platform_Key,
  Job_Link, List_Start, List_Stop, List_Skip, Sector, Title_Pattern`. `Sector` is `District`, `Charter` or `BIE`.
  The most common platforms are `TeachersTeachers`, `CSSBoard` and `AppliTrack`. `NotRead` rows are boards that
  can't be read yet (badged on the map).
- `he_institution_registry.csv`: `Institution, County, Latitude, Longitude, Platform, Feed_URL, Job_Link,
  Location_Pattern, Town, Title_Exclude` (NEOGOV, UKG Ready, SmartRecruiters, Workday, iCIMS, PeopleAdmin, ...).
- `k12_extra_boards.csv`: a district's second board (`Board, District, Platform, Platform_Key, Job_Link`).
- `css_board_rules.csv`: each `CSSBoard` page's selectors, keyed by `Source` (`Item_CSS`, `Title_CSS`, `Link_CSS`, ...),
  read by edjobs `fetch_css_board_postings()`.
- `text_board_rules.csv`: each `TextBoard` / `TextBoardChrome` page's line rules, keyed by `Source`
  (`Start_Regex`, `Stop_Regex`, `Title_Regex`, ...), read by edjobs `fetch_text_board_postings()` /
  `fetch_text_board_chrome_postings()`.
- `state_config.R`: `UT_K12_SPECS` / `UT_HE_SPECS` (which edjobs reader each platform uses, with options) and the
  weekly checks.

`edjobs::resolve_scraper_call(name)`, reading `state_config.R`'s `scraper_sources`, resolves a source name across the
registries. `scripts/repro_scraper.R "<name>"` uses it.

## Where a fix goes
- A reader's code (any `fetch_*` / `parse_*`): edjobs, in `.edjobs/R/`, with a fixture and test there. Never copy an
  edjobs function into this repo.
- A board's row in a registry or rules CSV (new URL, new platform, changed selector or line rule): a human change in
  CI. Say exactly which row and which value you would change, with the evidence.
- Tests and fixtures in this repo: `tests/testthat/`.
