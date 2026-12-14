# Shared Tier-2 data-quality invariant sweep via edjobs::check_data_quality() (0.146.0).
# Optional spell and multi-week history checks skip until Utah accumulates >= 2 runs and builds spell tables.

UT_DQ_SPEC <- data_quality_spec(
  bbox = c(36.9, 42.1, -114.1, -109.0),
  max_k12_fte = 6000,
  max_k12_enrollment = 100000,
  max_county_population = 1500000,
  # Ensign College (added 2026-12-09) more than tripled: IPEDS fall enrollment 1,829 (2020), 2,663 (2021), 4,058
  # (2022), +223% over five years in the rehearsal. 2.5 still catches a misread (a lost digit is +900%).
  max_enrollment_change = 2.5,
  # Utah's college titles were classified in edjobs 0.151.0 (Other 13.4% -> 1.2% of committed hedata), so the
  # ceiling is back to the 0.08 default.
  other_ceiling_he = 0.08,
  # ROBOTS_COVERAGE: a board whose robots.txt disallows readers (Platform RobotsTxt, edjobs 0.201.0; Ut_ED_Jobs.Rmd).
  allowed_data_coverage = c("Full", NOT_READ_COVERAGE, edjobs::ROBOTS_COVERAGE),
  k12_history_unique_id = "all"
)

dq_results <- check_data_quality(UT_DQ_SPEC, root_dir = here::here())
for (i in seq_len(nrow(dq_results))) {
  test_that(dq_results$check[i], {
    if (identical(dq_results$status[i], "skip")) skip(dq_results$detail[i])
    expect_identical(dq_results$status[i], "pass", info = dq_results$detail[i])
  })
}
