# Real responses from Utah boards (captured 2026-12-01), one per platform Utah reads, so a Utah-specific format
# difference fails here and not in a weekly run. Row counts are what the parsers gave on capture day.
ut_fx <- function(name) here::here("tests", "testthat", "fixtures", name)
ut_fx_text <- function(name) paste(readLines(ut_fx(name), warn = FALSE, encoding = "UTF-8"), collapse = "\n")

expect_board_rows <- function(df, n, title_col, date_col, date_format = "%Y-%m-%d") {
  expect_equal(nrow(df), n)
  expect_true(all(nzchar(trimws(df[[title_col]]))))
  expect_false(any(is.na(as.Date(df[[date_col]], format = date_format))))
}

test_that("AppliTrack: Uintah's Output.asp parses (Windows-1252, as fetch_applitrack_postings() reads it)", {
  raw <- readBin(ut_fx("applitrack_output_uintah_2026-12-01.bin"), "raw", file.size(ut_fx("applitrack_output_uintah_2026-12-01.bin")))
  df <- parse_applitrack_output(iconv(rawToChar(raw), "Windows-1252", "UTF-8"))
  expect_board_rows(df, 18, "title", "date_posted", "%m/%d/%Y")   # the board's own m/d/Y format
  expect_equal(anyDuplicated(df$job_id), 0)
})

test_that("SchoolSpring: Weber's first page parses", {
  df <- edjobs:::parse_schoolspring_json(ut_fx_text("schoolspring_weber_p1_2026-12-01.json"), "wsd.schoolspring.com")
  expect_board_rows(df, 50, "Title", "Posted_Date")
  expect_equal(anyDuplicated(df$Posting_ID), 0)
  expect_true(all(grepl("Utah", df$Location)))
})

test_that("Tyler Portico: Juab's /api/Positions parses, with posted pay", {
  df <- parse_tylerportico_positions(ut_fx_text("tylerportico_juab_2026-12-01.json"), "Juab School District",
                                     "https://juabschooldistrictut.employeeaccess.tylerapp.com/resident",
                                     fetched = as.Date("2026-12-01"))
  expect_board_rows(df, 4, "Title", "Posted_Date")
  expect_equal(sum(!is.na(df$Pay_Min)), 3)
})

test_that("Red Rover: Logan's GraphQL response parses, with posted pay", {
  df <- parse_redrover_json(ut_fx_text("redrover_logan_2026-12-01.json"), "LoganSchools")
  expect_board_rows(df, 10, "Title", "Posted_Date")
  expect_equal(sum(!is.na(df$Pay_Min)), 4)
  expect_true(all(startsWith(df$Link, "https://jobs.redroverk12.com/org/LoganSchools/opening/")))
})
