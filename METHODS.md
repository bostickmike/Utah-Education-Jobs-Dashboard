# Methods

This dashboard reads public K-12 school district, public charter school, Bureau of Indian Education school, and public and private college job postings in Utah directly from each employer's own job board, using the shared [edjobs](https://github.com/bostickmike/edjobs) pipeline. Scheduled updates run twice weekly (Wednesdays and Saturdays at 07:17 UTC) and append snapshots over time without historical backfill prior to launch (`2026-12-01`).

## Collection and Identity

- **No statewide feed:** Unlike Montana (OPI) or Wyoming (WSBA), Utah has no statewide K-12 job feed; every posting is read directly from the employer's own board (`feed = NULL` in `state_config.R`).
- **One posting, one ID:** Postings with per-posting links or API IDs receive stable platform identifiers; boards without per-posting links use package fallback posting IDs based on source, normalized title, and location. Volunteer intake forms, generic "send resume" templates, and `[Internal]`-only postings are excluded.
- **Stale board ads:** Postings whose posted date or closing date is before the July 1 that began the previous school year are flagged in the raw archive and excluded from current counts (except substitute pools and ongoing roles).
- **Duration and status:** Weekly `posting_status.csv` checks verify whether open board URLs remain live; `posting_first_seen.csv`, `job_duration_spells.csv`, and `he_job_duration_spells.csv` track observed open durations across scheduled runs.

## Last seen on its board

The K-12 Jobs table's "Last seen on its board" is the latest day the posting was found on its job board. A daily
check reads every board whose postings each have a lasting ID or a page of their own (AppliTrack, SchoolSpring, Red
Rover, Tyler Portico, Canyons, dsdjobs, ERPLinq, Nimble, Teachers-Teachers, Paycom, BambooHR and Edlio: about 90% of
Utah's K-12 postings) and keeps the days it saw each posting; the date is the later of that and the last update.
Postings on district websites that list several jobs on one page, and on Park City's Tyler Munis board (read with a
browser), show the date of the last update (twice a week). The table
still lists a posting until the next update finds it gone: an earlier date than today's, on a board checked daily,
means the posting has since come down from that board. The check began 2026-12-05 (these platforms 2026-12-06).

## Coverage

- **Public School Districts (and USDB):** **40 of 42** LEAs are read (**99.7%** of NCES CCD 2023 district enrollment) across `AppliTrack`, `SchoolSpring`, `ERPLinq`, `TylerPortico`, `TylerMunis`, `RedRoverK12`, `DSDJobs`, `Nimble`, `Canyons`, `TeachersTeachers`, `Joomla`, `CSSBoard`, `TextBoard`, and `TextBoardChrome`. Two small rural districts (`North Summit School District` and `Rich School District`) have standing application PDFs only or no public jobs board and remain marked `Postings not read yet`.
  - **Districts with a second board** (`k12_extra_boards.csv`, edjobs 0.176.0): Wasatch School District posts classified jobs on ERPLinq and teaching and administrator jobs on Teachers-Teachers; both are read, and the second board's postings carry its name as their source ("Wasatch School District (Teachers-Teachers)"). Canyons School District's two boards are read by a reader of its own.
- **Public Charter Schools (Option A):** **74 of 117** CCD charter LEAs (**57,760 of 79,827** students, **72.4%** of CCD charter enrollment) with machine-readable hiring portals or school job pages are included (two more, George Washington Academy and Vanguard Academy, are in the registry as not read: their sites refuse requests from the GitHub servers the weekly update runs on) and tagged `Sector = "Charter"` across `TeachersTeachers`, `CSSBoard`, `Paycom`, `BambooHR`, `AppliTrack`, `Edlio`, `GoogleSites`, `GoogleDoc`, and `TextBoardChrome` (Merit Prep's Eddy careers page). Freedom Preparatory Academy is read from its Utah County (Provo) page only; its St. George campus page is not yet read. Remaining unread charters are outside the current registry pending future review (or Option B expansion).
- **Bureau of Indian Education schools (from 2026-12-10):** Aneth Community School (Montezuma Creek, San Juan County), run by the Bureau of Indian Education, is read from BIE's national vacancies page (`bie.edu/current-vacancies`: its USAJOBS listings and the schools' own announcements, with open and closing dates and posted pay), keeping the jobs in Aneth or Montezuma Creek; most weeks it has none. NCES files BIE schools under their own code, so its CCD figures come from that list; USBE and Census SAIPE have no figures for it. Naa Tsis'aan Community School (Navajo Mountain), a tribally run BIE-funded school, is not read: its openings are a scanned "open until filled" notice with no text.
- **Higher Education:** **16 of 16** Utah public colleges and universities (**100%**) are read across `Neogov`, `PeopleAdmin`, `iCIMS`, `ApplicantPro`, and `UKGReady`. From 2026-12-09 the list also takes in every private college with a Utah campus, nonprofit or for-profit (IPEDS), except online-only schools (Western Governors University, Nightingale College): Brigham Young University and Ensign College (`Workday`), Westminster University and Rocky Mountain University of Health Professions (`AdpWorkforceNow`), Noorda College of Osteopathic Medicine (`JazzHR`), Eagle Gate College (Layton, Murray) and Provo College (`SmartRecruiters`, one Unitek Learning board for campuses in six states, each read for its own town), Joyce University of Nursing and Health Sciences (`Paylocity`, its Draper jobs; most of its board is clinical instructors in other states) and Arizona College of Nursing's Murray campus (`iCIMS`, its Utah jobs). BYU's and Ensign's postings state a Church of Jesus Christ of Latter-day Saints membership requirement. Not read: Neumont College of Computer Science (an application form, no list), Fortis College Salt Lake City (no job board found), Midwives College of Utah (no jobs page). Noorda is not in IPEDS yet, so it has no IPEDS context columns. Posting locations are placed to Utah cities/counties via `places.csv` so multi-campus postings map to campus towns.

## Compensation Benchmarks and Context

- **Posted pay first:** Any wage or salary printed on a posting is parsed (`Pay_Min`, `Pay_Max`, `Pay_Unit`, `Pay_Text`) and displayed first.
- **K-12 fallbacks:** Teaching postings with no posted pay fall back to the LEA's 2024–25 mean teacher salary from the Utah State Board of Education (*Average Administrator and Teacher Salaries*, rebuilt by `scripts/build_usbe_teacher_salaries.R`); non-teaching K-12 postings with no posted pay show regional BLS Occupational Employment and Wage Statistics (OEWS) medians (`oews_areas.csv`). USBA schedule tables are omitted because their latest public edition is FY2024.
- **Higher Ed fallbacks & context:** Salaried staff/faculty postings without posted pay show IPEDS institutional averages for full-time staff by occupational category (`ipeds_staff_salaries.csv`) and full-time instructional staff averages (`salarymap.csv`). District and college profile maps integrate NCES CCD FTE/enrollment/FRL, Census ACS 5-year county context (with 90% MOEs), Census SAIPE district child poverty (omitted for charters, USDB and Aneth Community School, which have no Census boundaries), BLS QCEW county school pay, and FSA Pell share.

## Quality Controls

- Before any scheduled data commit, `.github/scripts/verify_schema.R` validates every CSV and `hedata.xlsx` against `schema_check.R`, `run_expectations_step()` checks `run_expectations.csv`, and `check_data_quality()` / `salary_checks()` verify Utah demographic bounds and salary coverage.
