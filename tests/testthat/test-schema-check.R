test_that("every dataset app.R actually reads has a REQUIRED_SCHEMAS or OPTIONAL_SCHEMAS entry", {
  app_r_path <- here::here("Ut_Ed_Jobs", "app.R")
  skip_if_not(file.exists(app_r_path), "app.R not found -- skipping")
  app_r_text <- paste(readLines(app_r_path, warn = FALSE), collapse = "\n")

  read_targets <- regmatches(app_r_text, gregexpr('read(\\.csv|_xlsx)\\((data_file\\()?"([^"]+)"', app_r_text))[[1]]
  file_names <- unique(sub('.*"([^"]+)"$', "\\1", read_targets))

  expect_true(length(file_names) > 0)
  known_entries <- c(names(REQUIRED_SCHEMAS), names(OPTIONAL_SCHEMAS), names(REQUIRED_SCHEMAS_XLSX))
  missing_schema_entries <- setdiff(file_names, known_entries)
  expect_equal(missing_schema_entries, character(0))
})

test_that("the currently committed datasets pass the schema check (regression against real data)", {
  ut_ed_jobs_dir <- here::here("Ut_Ed_Jobs")
  skip_if_not(dir.exists(ut_ed_jobs_dir), "Ut_Ed_Jobs/ not found -- skipping")

  problems <- list()
  for (f in names(REQUIRED_SCHEMAS)) {
    path <- file.path(ut_ed_jobs_dir, f)
    expect_true(file.exists(path), info = paste("Required dataset missing:", f))
    if (file.exists(path)) {
      actual_cols <- names(read.csv(path, nrows = 1, check.names = FALSE))
      result <- check_file_schema(f, actual_cols, REQUIRED_SCHEMAS[[f]])
      if (!is.null(result)) problems[[length(problems) + 1]] <- result
    }
  }
  for (f in names(OPTIONAL_SCHEMAS)) {
    path <- file.path(ut_ed_jobs_dir, f)
    if (file.exists(path)) {
      actual_cols <- names(read.csv(path, nrows = 1, check.names = FALSE))
      result <- check_file_schema(f, actual_cols, OPTIONAL_SCHEMAS[[f]])
      if (!is.null(result)) problems[[length(problems) + 1]] <- result
    }
  }
  for (f in names(REQUIRED_SCHEMAS_XLSX)) {
    path <- file.path(ut_ed_jobs_dir, f)
    expect_true(file.exists(path), info = paste("Required workbook missing:", f))
    if (file.exists(path)) {
      actual_cols <- names(readxl::read_xlsx(path, n_max = 1))
      result <- check_file_schema(f, actual_cols, REQUIRED_SCHEMAS_XLSX[[f]])
      if (!is.null(result)) problems[[length(problems) + 1]] <- result
    }
  }

  if (length(problems) > 0) {
    print(do.call(rbind, problems))
  }
  expect_equal(length(problems), 0)
})
