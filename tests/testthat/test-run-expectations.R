test_that("the installed edjobs is the version EDJOBS_VERSION pins", {
  expect_equal(as.character(utils::packageVersion("edjobs")), trimws(readLines(here::here("EDJOBS_VERSION"))))
})

test_that("the committed run_expectations.csv is well formed", {
  path <- here::here("run_expectations.csv")
  skip_if_not(file.exists(path))
  exp <- edjobs::read_run_expectations(path)
  expect_equal(edjobs::validate_run_expectations(exp, root = here::here()), character(0))
})
