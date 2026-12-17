ut_fixture <- function(name) here::here("tests", "testthat", "fixtures", name)

ut_mock_http <- function(drop_schoolspring_first = FALSE, empty_applitrack = character(0)) {
  applitrack <- readBin(ut_fixture("applitrack_output_park1_pay.bin"), "raw",
                        file.size(ut_fixture("applitrack_output_park1_pay.bin")))
  spring <- jsonlite::fromJSON(ut_fixture("schoolspring_lewistown.json"), simplifyVector = FALSE)
  if (drop_schoolspring_first) spring$value$jobsList <- spring$value$jobsList[-1]
  spring_page <- jsonlite::toJSON(spring, auto_unbox = TRUE, null = "null")
  spring_empty <- '{"success":true,"message":"","validationErrors":[],"value":{"page":2,"size":50,"jobsList":[]}}'
  pa_atom <- paste(readLines(ut_fixture("peopleadmin_atom_mt.xml"), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  pa_page <- paste(readLines(ut_fixture("peopleadmin_posting_msu_51221_2026-11-01.html"), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  neogov_p1 <- paste(readLines(ut_fixture("neogov_cwc.html"), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  neogov_empty <- '<div class="jobs-not-found-container"><h2 class="not-found-text">No jobs at this time.</h2></div>'
  neogov_detail <- paste(readLines(ut_fixture("neogov_posting_cwc_5473025_jsonld_2026-11-12.html"), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  ukgready <- paste(readLines(ut_fixture("ukgready_mountainland_2026-12-02.json"), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  # employment.utah.edu's search API, page 1 of 33 (2026-12-14); served as the only page.
  uu_search <- sub('"total_pages":33', '"total_pages":1',
                   paste(readLines(ut_fixture("directemployers_utah_search_2026-12-14.json"), warn = FALSE, encoding = "UTF-8"),
                         collapse = "\n"), fixed = TRUE)

  function(req) {
    u <- req$url
    if (grepl("applitrack\\.com/", u)) {
      tenant <- sub("^.*applitrack\\.com/([^/]+)/.*$", "\\1", u)
      body <- if (tenant %in% empty_applitrack) raw(0) else applitrack
      return(httr2::response(status_code = 200, url = u, body = body))
    } else if (grepl("schoolspring\\.com/api/", u)) {
      return(httr2::response(status_code = 200, url = u,
                             body = charToRaw(if (grepl("[?&]page=1(&|$)", u)) spring_page else spring_empty)))
    } else if (grepl("postings/search\\.atom", u)) {
      return(httr2::response(status_code = 200, url = u,
                             headers = list("Content-Type" = "application/atom+xml; charset=utf-8"),
                             body = charToRaw(enc2utf8(pa_atom))))
    } else if (grepl("/postings/[0-9]+", u)) {
      return(httr2::response(status_code = 200, url = u, body = charToRaw(enc2utf8(pa_page))))
    } else if (grepl("schooljobs\\.com/careers/home/index", u)) {
      return(httr2::response(status_code = 200, url = u,
                             body = charToRaw(enc2utf8(if (grepl("[?&]page=1(&|$)", u)) neogov_p1 else neogov_empty))))
    } else if (grepl("schooljobs\\.com/careers/[^/]+/jobs/", u)) {
      return(httr2::response(status_code = 200, url = u, body = charToRaw(enc2utf8(neogov_detail))))
    } else if (grepl("^https://employment\\.utah\\.edu/api/v1/solr/search", u)) {
      return(httr2::response(status_code = 200, url = u, headers = list("Content-Type" = "application/json"),
                             body = charToRaw(enc2utf8(uu_search))))
    } else if (grepl("saashr\\.com/ta/rest/ui/recruitment/companies/", u)) {
      return(httr2::response(status_code = 200, url = u,
                             headers = list("Content-Type" = "application/json"),
                             body = charToRaw(enc2utf8(ukgready))))
    }
    stop("unexpected mocked URL: ", u)
  }
}

test_that("Utah no-feed (feed = NULL) pipeline and weekly checks run end to end", {
  skip_if_not_installed("writexl")
  out <- withr::local_tempdir()
  withr::local_dir(out)
  file.copy(here::here("k12_district_registry.csv"), "k12_district_registry.csv")
  file.copy(here::here("he_institution_registry.csv"), "he_institution_registry.csv")
  file.copy(here::here("places.csv"), "places.csv")
  file.copy(here::here("oews_areas.csv"), "oews_areas.csv")
  file.copy(here::here("run_expectations.csv"), "run_expectations.csv")

  cfg_orig <- current_state_config()
  withr::defer(set_state_config(cfg_orig))
  cfg <- cfg_orig
  expect_equal(cfg_orig$drift_baseline_from, as.Date("2026-12-03"))
  cfg$drift_baseline_from <- NULL   # this test's archives are dated 10-26 and 11-02
  cfg$app_dir <- file.path(out, "Ut_Ed_Jobs")
  cfg$k12$archive_dir <- file.path(out, "Archivek12_Data")
  cfg$k12$endings_path <- file.path(out, "schoolspring_endings.csv")
  cfg$he$archive_dir <- file.path(out, "Archived_HE_Data")
  cfg$he$places <- file.path(out, "places.csv")
  set_state_config(cfg)

  k12_full <- read_k12_registry()
  k12_reg <- k12_full[k12_full$District %in% c("Alpine School District", "Ogden City School District", "North Summit School District"), ]
  he_full <- read_he_registry()
  he_reg <- he_full[he_full$Institution %in% c("University of Utah", "Southern Utah University", "Mountainland Technical College"), ]
  towns <- data.frame(
    NCES_LEAID = k12_reg$NCES_LEAID,
    Office_Town = k12_reg$City,
    School_Towns = k12_reg$City,
    CCD_Year = "2023",
    stringsAsFactors = FALSE
  )
  oews <- data.frame(
    Area_Code = "4900000", Area_Name = "Utah",
    SOC = c("252021", "252022", "252031", "259045", "119032"),
    Occupation = c("Elementary school teachers", "Middle school teachers", "Secondary school teachers",
                   "Teaching assistants", "K-12 education administrators"),
    Annual_Median = c(62000, 63000, 64000, 32000, 98000),
    Hourly_Median = c(NA, NA, NA, 18, NA),
    Year = "2025",
    stringsAsFactors = FALSE
  )

  httr2::local_mocked_responses(ut_mock_http())
  f1_k12 <- suppressMessages(scrape_k12(cfg, k12_reg, envir = asNamespace("edjobs")))
  r1_k12 <- suppressMessages(build_k12(f1_k12, cfg, k12_reg, run_date = as.Date("2026-11-02"),
                                       district_towns = towns, oews_wages = oews))
  f1_he <- suppressMessages(scrape_he(cfg, he_reg, envir = asNamespace("edjobs")))
  r1_he <- suppressMessages(run_he(f1_he, cfg, he_reg, run_date = as.Date("2026-11-02")))

  expect_setequal(unique(r1_k12$combinedclean$District), k12_reg$District[!k12_reg$Platform %in% c("NotRead", "RobotsTxt")])
  # Mountainland (UKG Ready) is RobotsTxt since 2026-12-14: not requested.
  expect_setequal(unique(r1_he$hedata$Institution), he_reg$Institution[!he_reg$Platform %in% c("NotRead", "RobotsTxt")])

  # Duplicate week 1 so an empty tenant in week 2 clears drift's min_mean_count = 3.
  file.copy(file.path(out, "Archivek12_Data", "combined_2026-11-02.csv"),
            file.path(out, "Archivek12_Data", "combined_2026-10-26.csv"))
  file.copy(file.path(out, "Archived_HE_Data", "hedata_2026-11-02.xlsx"),
            file.path(out, "Archived_HE_Data", "hedata_2026-10-26.xlsx"))
  file.copy(file.path(cfg$app_dir, "combinedclean.csv"), file.path(out, "baseline_combinedclean.csv"))
  file.copy(file.path(cfg$app_dir, "hedata.xlsx"), file.path(out, "baseline_hedata.xlsx"))

  httr2::local_mocked_responses(ut_mock_http(drop_schoolspring_first = TRUE, empty_applitrack = "alpineschools"))
  f2_k12 <- suppressMessages(scrape_k12(cfg, k12_reg, envir = asNamespace("edjobs")))
  r2_k12 <- suppressMessages(build_k12(f2_k12, cfg, k12_reg, run_date = as.Date("2026-11-09"),
                                       district_towns = towns, oews_wages = oews))
  f2_he <- suppressMessages(scrape_he(cfg, he_reg, envir = asNamespace("edjobs")))
  r2_he <- suppressMessages(run_he(f2_he, cfg, he_reg, run_date = as.Date("2026-11-09")))

  expect_output(check_run_row_counts(cfg$app_dir, baseline_dir = out, threshold = 0.5), "Sanity check passed")
  drift_out <- capture.output(flagged <- check_drift_step(cfg$app_dir, today = "2026-11-09",
                                                          out_csv = file.path(out, "drift_flagged.csv")))
  expect_false(any(grepl("Statewide feed", drift_out)))
  expect_true("Alpine School District" %in% flagged$name)

  report <- file.path(out, "drift_report.md")
  capture.output(corroborate_drift_step(flagged_path = file.path(out, "drift_flagged.csv"),
                                        results_path = file.path(out, "drift_results.csv"),
                                        report_path = report,
                                        render = function(url) "Jobs and careers available here",
                                        today = "2026-11-09"))
  md <- paste(readLines(report), collapse = "\n")
  expect_false(grepl("Statewide feed|statewide feed|On NULL", md))
  expect_true(grepl("Alpine School District", md))

  expect_output(check_pay_coverage_step(cfg$app_dir, today = "2026-11-09",
                                        out_csv = file.path(out, "pay_cov.csv"), report_path = report),
                "Pay coverage:")
  expect_output(check_title_quality_step(cfg$app_dir, today = "2026-11-09", out_dir = out, report_path = report),
                "Title lint:")
  expect_output(check_silent_sources_step(cfg$app_dir, today = "2026-11-09", n_runs = 2,
                                          out_csv = file.path(out, "silent.csv"), report_path = report,
                                          skip_platforms = "NotRead"),
                "Silent sources:")

  cal <- suppressMessages(refresh_coverage_calendar(
    "coverage_calendar.csv", "scrape_log.csv",
    k12_entities = k12_reg$District[k12_reg$Platform != "NotRead"],
    he_entities = he_reg$Institution[he_reg$Platform != "NotRead"],
    data_k12 = unique(r2_k12$archived$District),
    data_he = unique(r2_he$archived$Institution)
  ))
  expect_false("Feed" %in% cal$Segment)

  exp_out <- capture.output(exp_res <- run_expectations_step("run_expectations.csv",
                                                            run_date = as.Date("2026-11-09"),
                                                            out_csv = file.path(out, "run_exp.csv"),
                                                            report_path = report))
  # The four rows due on 2026-11-09 pass; rows due later (the private colleges', from 2026-12-12) are not yet due.
  due <- exp_res[exp_res$Status != "not_yet", ]
  expect_equal(nrow(due), 4)
  expect_true(all(due$Status == "pass"))
  expect_true(any(grepl("Run expectations", exp_out)))

  withr::local_envvar(CENSUS_API_KEY = "")
  httr2::local_mocked_responses(function(req) {
    httr2::response(status_code = 200, url = req$url,
                    headers = list("Content-Type" = "application/json"),
                    body = charToRaw('{"results":[{"unitid":"490001","leaid":"4900030","year":2024}],
                                     "schoolYears":[{"schoolYearShort":"2025","id":40}]}'))
  })
  canaries <- run_canaries(cfg)
  expect_length(canaries, 2)
  expect_true(all(vapply(canaries, `[[`, logical(1), "ok")))
})
