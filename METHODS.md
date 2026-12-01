# Methods (Phase 1 draft)

This dashboard reads public K-12 school district and public higher-education job postings in Utah directly from each employer's own job board, using the shared [edjobs](https://github.com/bostickmike/edjobs) pipeline.

- **No statewide feed:** Unlike Montana (OPI) or Wyoming (WSBA), Utah has no statewide K-12 job board; every posting is read from the employer's own board (`feed = NULL`).
- **Stale board ads:** Board postings whose posted date or closing date is before the July 1 that began the previous school year are flagged in the raw archive and excluded from current counts (except standing pools and ongoing roles).
- **Teacher pay fallback:** A teaching posting that states no pay is shown with its district's mean teacher salary from the Utah State Board of Education ("Average Administrator and Teacher Salaries", school year 2024-25), labeled with its year; any other posting with no stated pay shows the BLS occupational estimate.
- **Coverage:** Phase 1 skeleton enables districts and colleges on existing `edjobs` readers; remaining boards are added in phases 2–4 before launch.

Full methodology and live coverage counts will be completed in phase 6 once all planned readers and benchmarks are active.
