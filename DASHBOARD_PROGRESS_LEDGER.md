# Utah Education Jobs Dashboard — Progress Ledger

Project plan: workspace `claude-notes/2026-11-27_utah-research/PLAN.md`.

## Phase checklist

### Phase 1: Repo skeleton
- [x] Repo created (`bostickmike/Utah-Education-Jobs-Dashboard`, public, MIT/CC BY 4.0) — `b258211`.
- [x] `k12_district_registry.csv` (42 LEAs: 41 districts + USDB from CCD 2023; 9 AppliTrack + 5 SchoolSpring live-verified, 28 `NotRead`) — `7d94a82`.
- [ ] `places.csv` (334 Utah Census places), `he_institution_registry.csv` (16 public institutions: 7 `Neogov`, 2 `PeopleAdmin`, 7 `NotRead`), `he_ipeds_unitids.csv`, `oews_areas.csv`, `EDJOBS_VERSION` (`0.130.0`; 0.129.0: a new state's first weekly run works; 0.130.0: auto-fix step after the push, 120-minute job limit), `state_config.R`, `Ut_ED_Jobs.Rmd`, `Ut_Ed_Jobs/app.R`, `.github/` workflows/scripts, PR tests (`test-no-feed-pipeline.R`), and Phase 1 docs; colleges not read get the same `NOT_READ_COVERAGE` tier as districts (Mike 2026-12-01: `refresh_data_coverage(key = "Name")` on `salarymap.csv`, edjobs 0.128.0, named in the map note) — on `phase1-skeleton` (Decisions 1-6 taken; merging starts the weekly cron; Mike 2026-12-01: runs may start).

### Open work (phases 2–6)
- [ ] Phase 2: K-12 on existing `edjobs` readers. Still open: Beaver, Box Elder, North Summit, South Summit and Duchesne list on k12jobspot (2026-12-01: no AppliTrack tenant found by slug guesses (`boxelder` is Box Elder Elementary, another district), district sites or web search; k12jobspot's job data comes from `/api/`, which its robots.txt disallows; Beaver's and South Summit's postings send applicants to teachers-teachers.com; Duchesne has no Red Rover jobs board).
  - [x] Red Rover: Cache (org 3761, `CCSD`) and Logan (org 3763, `LoganSchools`), `RedRoverK12` in `state_config.R`; live `scrape_k12()` on the two rows 2026-12-01: 32 postings (Cache 22, Logan 10), 26 with posted pay. Read: 17 of 42 LEAs, 62.9% of district students (was 15, 58.7%). `test-registries.R` now ties registry platforms to `UT_K12_CONFIG` and requires a numeric Red Rover key. Sevier checked: SchoolSpring live (8 postings), its TedK12 board 0, so the registry stays SchoolSpring (the 11-27 survey row is out of date) — `651a2a7`.
  - [x] Utah fixtures, one per platform read (captured 2026-12-01): AppliTrack Uintah (18 postings; Granite's 2.1 MB output was too big), SchoolSpring Weber page 1 (50), Tyler Portico Juab (4, 3 with pay), Red Rover Logan (10, 4 with pay); `test-utah-board-fixtures.R` checks each parser's rows, titles, dates and ids. Tests 53/0 — `419a809`.
- [ ] Phase 3: New K-12 readers in `edjobs` (Davis, Nimble/Nebo, ERPLinq, Canyons, Tyler Portico/Juab, Tyler Munis/Park City, district pages).
- [ ] Phase 4: Higher ed unresolved boards + ApplicantPro (Dixie Tech, Utah State, technical colleges).
- [ ] Phase 5: Federal context refreshers, Utah OEWS areas, USBE mean teacher salary by LEA as the K-12 pay fallback (Decision 5, Mike 2026-12-01; USBA left out: latest edition FY2024), `salary_checks()`, `run_expectations.csv`.
  - [x] USBE mean teacher salary (Decision 5): `scripts/build_usbe_teacher_salaries.R` builds `usbe_teacher_salaries.csv` from `reference/usbe/2025AverageAdministratorTeacherSalaries.xlsx` (2024-25; 41 of 42 LEAs, USDB not in USBE's table; Salt Lake District = Salt Lake City SD); `Ut_ED_Jobs.Rmd` copies `Teacher_Avg_Salary`, `Salary_Year`, `Salary_Source` into `salarymap2.csv` each run; `app.R` uses it as a teaching posting's pay fallback (WY's WDE602 rule), shows it in the jobs table and the districts tab, and drops the stubbed USBA columns. `test-usbe-teacher-salaries.R` (rebuild reproduces the committed CSV). Tests 61/0; the app change is checked in the rehearsal — `dda2cb1`.
- [ ] Phase 6: Local `dryrun.sh` rehearsal, 2–3 weeks of manual dispatches, Connect Cloud deploy, final `METHODS.md` and `DATA_DICTIONARY.md`.
