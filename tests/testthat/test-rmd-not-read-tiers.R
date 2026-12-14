# PR checks don't knit Ut_ED_Jobs.Rmd, so a registry change can break code there that only the weekly run reaches.
# The 2026-12-02 manual run stopped in status_and_he_context: #14 made all 16 colleges read, and
# data.frame(Name = <0 names>, Data_Coverage = NOT_READ_COVERAGE) failed ("differing number of rows: 0, 1").
# This runs the Rmd's own not-read tier code (every top-level statement that names NotRead, not_read_* or
# NOT_READ_COVERAGE) against the real registries and against registries where nothing is NotRead.

rmd_not_read_statements <- function() {
  rmd <- test_path("..", "..", "Ut_ED_Jobs.Rmd")
  r_file <- tempfile(fileext = ".R")
  suppressMessages(knitr::purl(rmd, output = r_file, quiet = TRUE, documentation = 0))
  exprs <- parse(r_file, keep.source = FALSE)
  keep <- vapply(exprs, function(e) {
    any(grepl("NotRead|not_read_|NOT_READ_COVERAGE", deparse(e)))
  }, logical(1))
  exprs[keep]
}

# Evaluates the statements with refresh_data_coverage() replaced by a stub that forces and returns its tiers.
run_not_read_statements <- function(exprs, k12_reg, he_reg) {
  seen <- list()
  env <- new.env(parent = globalenv())
  env$k12_reg <- k12_reg
  env$he_reg <- he_reg
  env$NOT_READ_COVERAGE <- edjobs::NOT_READ_COVERAGE
  env$refresh_data_coverage <- function(tiers, ...) { seen[[length(seen) + 1]] <<- tiers; invisible(tiers) }
  for (e in exprs) eval(e, env)
  seen
}

test_that("the Rmd's not-read tier code runs with some, and with no, NotRead LEAs and colleges", {
  exprs <- rmd_not_read_statements()
  # Both tier frames (districts, colleges) must be found, or this test has gone vacuous.
  expect_gte(sum(vapply(exprs, function(e) any(grepl("NOT_READ_COVERAGE", deparse(e))), logical(1))), 2)

  k12 <- read_k12_registry()
  he <- read_he_registry()
  now <- run_not_read_statements(exprs, k12, he)
  expect_length(now, 1)   # the college call; the district frame is built by the statement before its call
  expect_equal(nrow(now[[1]]), sum(he$Platform %in% c("NotRead", "RobotsTxt")))
  expect_setequal(now[[1]]$Data_Coverage[he$Platform[match(now[[1]]$Name, he$Institution)] == "RobotsTxt"],
                  edjobs::ROBOTS_COVERAGE)

  all_read <- function(reg) { reg$Platform[reg$Platform %in% c("NotRead", "RobotsTxt")] <- "AppliTrack"; reg }
  none <- run_not_read_statements(exprs, all_read(k12), all_read(he))
  expect_equal(nrow(none[[1]]), 0)

  one_he <- all_read(he)
  one_he$Platform[1] <- "NotRead"
  one <- run_not_read_statements(exprs, all_read(k12), one_he)
  expect_equal(one[[1]]$Data_Coverage, edjobs::NOT_READ_COVERAGE)
})
