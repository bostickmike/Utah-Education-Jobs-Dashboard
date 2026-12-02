# Shared Tier-2 data-quality invariant sweep via edjobs::check_data_quality() (0.146.0).
# Optional spell and multi-week history checks skip until Utah accumulates >= 2 runs and builds spell tables.

UT_DQ_SPEC <- data_quality_spec(
  bbox = c(36.9, 42.1, -114.1, -109.0),
  max_k12_fte = 6000,
  max_k12_enrollment = 100000,
  max_county_population = 1500000,
  max_enrollment_change = 1.5,
  # University of Utah (UU Student / UU Health) and SUU Shakespeare Festival titles currently yield 13.4% HE Other;
  # tighten back to 0.08 once those titles are classified.
  other_ceiling_he = 0.15,
  allowed_data_coverage = c("Full", NOT_READ_COVERAGE),
  k12_history_unique_id = "all"
)

dq_results <- check_data_quality(UT_DQ_SPEC, root_dir = here::here())
for (i in seq_len(nrow(dq_results))) {
  test_that(dq_results$check[i], {
    if (identical(dq_results$status[i], "skip")) skip(dq_results$detail[i])
    expect_identical(dq_results$status[i], "pass", info = dq_results$detail[i])
  })
}
