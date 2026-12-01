# Utah Education Jobs Dashboard — Progress Ledger

Project plan: workspace `claude-notes/2026-11-27_utah-research/PLAN.md`.

## Phase checklist

### Phase 1: Repo skeleton
- [x] Repo created (`bostickmike/Utah-Education-Jobs-Dashboard`, public, MIT/CC BY 4.0) — `b258211`.
- [x] `k12_district_registry.csv` (42 LEAs: 41 districts + USDB from CCD 2023; 9 AppliTrack + 5 SchoolSpring live-verified, 28 `NotRead`) — `7d94a82`.
- [ ] `places.csv` (334 Utah Census places), `he_institution_registry.csv` (16 public institutions: 7 `Neogov`, 2 `PeopleAdmin`, 7 `NotRead`), `he_ipeds_unitids.csv`, `oews_areas.csv`, `EDJOBS_VERSION` (`0.129.0`; a new state's first weekly run works), `state_config.R`, `Ut_ED_Jobs.Rmd`, `Ut_Ed_Jobs/app.R`, `.github/` workflows/scripts, PR tests (`test-no-feed-pipeline.R`), and Phase 1 docs; colleges not read get the same `NOT_READ_COVERAGE` tier as districts (Mike 2026-12-01: `refresh_data_coverage(key = "Name")` on `salarymap.csv`, edjobs 0.128.0, named in the map note) — on `phase1-skeleton` (Decisions 1-6 taken; merging starts the weekly cron; Mike 2026-12-01: runs may start).

### Open work (phases 2–6)
- [ ] Phase 2: K-12 on existing `edjobs` readers (find missing AppliTrack tenants for Beaver/Box Elder/North Summit/South Summit, verify Red Rover / TedK12, capture Utah fixtures).
- [ ] Phase 3: New K-12 readers in `edjobs` (Davis, Nimble/Nebo, ERPLinq, Canyons, Tyler Portico/Juab, Tyler Munis/Park City, district pages).
- [ ] Phase 4: Higher ed unresolved boards + ApplicantPro (Dixie Tech, Utah State, technical colleges).
- [ ] Phase 5: Federal context refreshers, Utah OEWS areas, USBE mean teacher salary by LEA as the K-12 pay fallback (Decision 5, Mike 2026-12-01; USBA left out: latest edition FY2024), `salary_checks()`, `run_expectations.csv`.
- [ ] Phase 6: Local `dryrun.sh` rehearsal, 2–3 weeks of manual dispatches, Connect Cloud deploy, final `METHODS.md` and `DATA_DICTIONARY.md`.
