test_that("weekly-scrape.yml calls edjobs's weekly-run workflow at the pinned tag", {
  wf <- readLines(here::here(".github/workflows/weekly-scrape.yml"))
  uses <- trimws(sub(".*uses:", "", grep("uses: bostickmike/edjobs/.github/workflows/weekly-run.yml@", wf, value = TRUE)))
  expect_length(uses, 1)
  pinned <- trimws(readLines(here::here("EDJOBS_VERSION")))
  expect_identical(uses, paste0("bostickmike/edjobs/.github/workflows/weekly-run.yml@v", pinned))
})
