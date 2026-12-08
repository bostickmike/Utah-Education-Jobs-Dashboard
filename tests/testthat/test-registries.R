test_that("Utah K-12, HE, places, OEWS, and IPEDS unitid tables are well formed and aligned", {
  k12 <- read_k12_registry()
  expect_equal(nrow(k12), 116)
  expect_true("Sector" %in% names(k12))
  expect_equal(sum(k12$Sector == "District"), 42)
  expect_equal(sum(k12$Sector == "Charter"), 74)
  expect_true(all(grepl("^49\\d{5}$", k12$NCES_LEAID)))
  expect_equal(anyDuplicated(k12$District), 0)
  expect_equal(anyDuplicated(k12$NCES_LEAID), 0)
  # Every platform but NotRead must be one scrape_k12() reads through UT_K12_CONFIG, or its rows are silently skipped.
  expect_true(all(k12$Platform %in% c(unlist(UT_K12_CONFIG$platforms), "NotRead")))
  expect_true(all(unlist(UT_K12_CONFIG$platforms) %in% names(UT_K12_CONFIG$expected_cols)))
  rr <- k12[k12$Platform == "RedRoverK12", ]
  expect_true(all(grepl("^\\d+$", rr$Platform_Key)))   # the numeric org id the API takes, not the slug

  he <- read_he_registry()
  expect_equal(nrow(he), 16)
  expect_equal(anyDuplicated(he$Institution), 0)
  expect_true(all(he$Platform %in% c(unlist(UT_HE_CONFIG$platforms), "NotRead")))

  places <- read_state_places(here::here("places.csv"))
  expect_true(all(he$Town %in% places$Town))
  expect_true(all(paste(he$Town, he$County) %in% paste(places$Town, places$County)))

  unitids <- utils::read.csv(here::here("he_ipeds_unitids.csv"), stringsAsFactors = FALSE)
  expect_setequal(unitids$Name, he$Institution)
  expect_equal(anyDuplicated(unitids$unitid), 0)

  expect_equal(oews_state_areas("UT")$code[1], "4900000")
})
