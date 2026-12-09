test_that("weekly-scrape.yml calls edjobs's weekly-run workflow at the pinned tag", {
  wf <- readLines(here::here(".github/workflows/weekly-scrape.yml"))
  uses <- trimws(sub(".*uses:", "", grep("uses: bostickmike/edjobs/.github/workflows/weekly-run.yml@", wf, value = TRUE)))
  expect_length(uses, 1)
  pinned <- trimws(readLines(here::here("EDJOBS_VERSION")))
  expect_identical(uses, paste0("bostickmike/edjobs/.github/workflows/weekly-run.yml@v", pinned))
})

# Every other edjobs workflow or action this repo calls follows the pin too (edjobs stale_edjobs_refs(), 0.180.0).
test_that("every edjobs reference in .github/ is at the pinned tag", {
  stale <- edjobs::stale_edjobs_refs(here::here())
  expect(nrow(stale) == 0, paste(c("Not at the pinned tag:", paste0(stale$file, ":", stale$line, " ", stale$uses)), collapse = "\n"))
})
