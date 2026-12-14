test_that("Utah K-12, HE, places, OEWS, and IPEDS unitid tables are well formed and aligned", {
  k12 <- read_k12_registry()
  expect_equal(nrow(k12), 119)
  expect_true("Sector" %in% names(k12))
  expect_equal(sum(k12$Sector == "District"), 42)
  expect_equal(sum(k12$Sector == "Charter"), 76)
  # Aneth Community School (2026-12-10): CCD files Bureau of Indian Education schools under FIPS 59, not Utah's 49.
  expect_equal(k12$District[k12$Sector == "BIE"], "Aneth Community School")
  expect_true(all(grepl("^49\\d{5}$", k12$NCES_LEAID[k12$Sector != "BIE"])))
  expect_true(all(grepl("^59\\d{5}$", k12$NCES_LEAID[k12$Sector == "BIE"])))
  expect_equal(anyDuplicated(k12$District), 0)
  expect_equal(anyDuplicated(k12$NCES_LEAID), 0)
  # Every platform but NotRead must be one scrape_k12() reads through UT_K12_CONFIG, or its rows are silently skipped.
  expect_true(all(k12$Platform %in% c(unlist(UT_K12_CONFIG$platforms), "NotRead", "RobotsTxt")))
  expect_true(all(unlist(UT_K12_CONFIG$platforms) %in% names(UT_K12_CONFIG$expected_cols)))
  # A school posting on another employer's board (edjobs 0.189.0): Edith Bowen Laboratory School reads USU's portal for
  # its own titles, and USU's college row drops the same titles, so each job is counted once.
  eb <- k12[nzchar(k12$Title_Pattern), ]
  expect_equal(eb$District, "Edith Bowen Laboratory School")
  he_reg <- read_he_registry()
  owner <- he_reg[he_reg$Feed_URL == eb$Job_Link, ]
  expect_equal(owner$Institution, "Utah State University")
  expect_equal(owner$Title_Exclude, eb$Title_Pattern)
  rr <- k12[k12$Platform == "RedRoverK12", ]
  expect_true(all(grepl("^\\d+$", rr$Platform_Key)))   # the numeric org id the API takes, not the slug

  he <- read_he_registry()
  # 16 public + 10 private colleges (2026-12-09, Mike: every degree-granting college with a Utah campus but online-only).
  expect_equal(nrow(he), 26)
  # A board listing several states' or campuses' jobs keeps this row's (edjobs 0.182.0 Location_Pattern).
  shared <- he[he$Platform == "SmartRecruiters", ]
  expect_equal(sort(shared$Location_Pattern), c("^Layton, UT$", "^Murray, UT$", "^Provo, UT$"))
  expect_true(all(nzchar(he$Location_Pattern[he$Platform == "Paylocity" | he$Institution ==
                                               "Arizona College of Nursing-Salt Lake City"])))
  expect_equal(anyDuplicated(he$Institution), 0)
  expect_true(all(he$Platform %in% c(unlist(UT_HE_CONFIG$platforms), "NotRead", "RobotsTxt")))

  places <- read_state_places(here::here("places.csv"))
  expect_true(all(he$Town %in% places$Town))
  expect_true(all(paste(he$Town, he$County) %in% paste(places$Town, places$County)))

  unitids <- utils::read.csv(here::here("he_ipeds_unitids.csv"), stringsAsFactors = FALSE)
  # Noorda College of Osteopathic Medicine (opened 2021) is not in IPEDS yet: no IPEDS context columns.
  expect_setequal(unitids$Name, setdiff(he$Institution, "Noorda College of Osteopathic Medicine"))
  expect_equal(anyDuplicated(unitids$unitid), 0)

  expect_equal(oews_state_areas("UT")$code[1], "4900000")
})

test_that("extra boards (edjobs 0.176.0): Wasatch's Teachers-Teachers board, read under its own name", {
  extra <- read_k12_extra_boards()
  expect_equal(extra$Board, "Wasatch School District (Teachers-Teachers)")
  expect_equal(extra$District, "Wasatch School District")
  expect_equal(extra$Posting_Source, extra$Board)
  expect_true(all(extra$Platform %in% unlist(UT_K12_CONFIG$platforms)))   # scrape_k12() reads it
  call <- resolve_scraper_call("Wasatch School District (Teachers-Teachers)")
  expect_equal(call$fn, "fetch_teachersteachers_postings")
  expect_equal(call$args[[1]], "94")
  # Its 2026-12-08 capture: two teaching jobs, which the district's own (ERPLinq, classified) board doesn't list.
  jobs <- parse_teachersteachers_jobs(paste(readLines(test_path("fixtures", "teachersteachers_widget94_wasatch_2026-12-08.json"),
                                                      warn = FALSE), collapse = "\n"))
  expect_equal(sort(jobs$Title), c("Teacher - 5th Grade @ WLA, open until closed",
                                   "Teacher - English Dual Immersion Grade 1 @ JRS, open until filled"))
})
