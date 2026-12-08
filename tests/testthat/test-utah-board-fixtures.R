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

test_that("TeachersTeachers: South Summit's widget 399 parses", {
  df <- parse_teachersteachers_jobs(ut_fx_text("teachersteachers_widget399_southsummit_2026-12-01.json"))
  expect_board_rows(df, 7, "Title", "Posted_Date")
  expect_equal(anyDuplicated(df$Posting_ID), 0)
  expect_equal(unique(df$Location), "Kamas, UT")
})

test_that("CSSBoard: Emery's accordion openings parse and exclude the empty-certified notice", {
  rule <- css_board_rule(ut_css_board_rules(), "Emery School District")
  df <- parse_css_board(ut_fx_text("css_board_emery_2026-12-01.html"),
                        "https://www.emeryschools.org/employment-opportunities", "Huntington", rule)
  expect_equal(nrow(df), 6)
  expect_false(any(grepl("No certified positions", df$Title, ignore.case = TRUE)))
  expect_true(all(df$Location == "Huntington"))
})

test_that("TextBoardChrome: Box Elder's ESP and certificated pages parse without dropping duplicate titles", {
  rule <- text_board_rule(ut_text_board_rules(), "Box Elder School District")
  esp <- parse_text_board_lines(readLines(ut_fx("text_board_boxelder_esp_2026-12-01.txt"), warn = FALSE, encoding = "UTF-8"),
                                "https://www.besd.net/page/esp-jobs", "Brigham City", rule)
  cert <- parse_text_board_lines(readLines(ut_fx("text_board_boxelder_cert_2026-12-01.txt"), warn = FALSE, encoding = "UTF-8"),
                                 "https://www.besd.net/page/certificated-jobs", "Brigham City", rule)
  expect_equal(nrow(esp), 30)
  expect_equal(nrow(cert), 4)   # 5th entry is "(Internal) Head Color Guard Coach", excluded by rule
  expect_true("Board Certified Behavior Analyst - Box Elder School District" %in% cert$Title)
  expect_equal(sum(esp$Title == "Functional Skills Para - Golden Spike"), 2)
})

test_that("CSSBoard: Garfield, Piute, and Daggett captured boards parse with generic forms/placeholders excluded", {
  garfield <- parse_css_board(ut_fx_text("css_board_garfield_2026-12-01.html"),
                              "https://www.garfk12.org/job-postings", "Panguitch",
                              css_board_rule(ut_css_board_rules(), "Garfield School District"))
  expect_equal(nrow(garfield), 2)
  expect_true("Substitute/Activity Bus Drivers" %in% garfield$Title)

  piute <- parse_css_board(ut_fx_text("css_board_piute_2026-12-01.html"),
                           "https://www.piutek12.org/employees/job-openings.html", "Junction",
                           css_board_rule(ut_css_board_rules(), "Piute School District"))
  expect_equal(nrow(piute), 1)
  expect_equal(piute$Title, "Substitutes")

  daggett <- parse_css_board(ut_fx_text("css_board_daggett_2026-12-01.html"),
                             "https://www.dsdf.org/employment-opportunities", "Manila",
                             css_board_rule(ut_css_board_rules(), "Daggett School District"))
  expect_equal(nrow(daggett), 0)
})

test_that("TylerPortico: Duchesne's empty /api/Positions JSON returns 0 rows cleanly", {
  df <- parse_tylerportico_positions(ut_fx_text("tylerportico_duchesne_2026-12-01.json"),
                                     "Duchesne School District",
                                     "https://duchesnecntschdtut.employeeaccess.tylerapp.com/resident")
  expect_equal(nrow(df), 0)
})

test_that("TextBoardChrome: USDB Cornerstone capture parses all 13 USDB postings", {
  rule <- text_board_rule(ut_text_board_rules(), "Utah Schools for the Deaf and the Blind")
  df <- parse_text_board_lines(readLines(ut_fx("text_board_usdb_2026-12-01.txt"), warn = FALSE, encoding = "UTF-8"),
                               "https://utdgohcm.csod.com/ux/ats/careersite/4/home?c=utdgohcm&sq=USDB", "Ogden", rule)
  expect_equal(nrow(df), 13)
  expect_equal(sum(df$Title == "Educational Interpreter, USDB"), 3)
  expect_true("Paraprofessional for the Deaf/Hard of Hearing, USDB" %in% df$Title)
})

test_that("GoogleDoc: Karl G. Maeser charter doc parses openings and skips the trailing period", {
  df <- parse_googledoc_postings(ut_fx_text("googledoc_maeser_2026-12-01.txt"),
                                 "Lindon", "https://maeserprep.org/careers/",
                                 skip_section = "^[.]$")
  expect_equal(nrow(df), 5)
  expect_false("." %in% df$Title)
  expect_true(any(grepl("Digital Literacy teacher", df$Title)))
})

test_that("TeachersTeachers: Syracuse Arts Academy charter widget 73 parses", {
  df <- parse_teachersteachers_jobs(ut_fx_text("teachersteachers_widget73_syracusearts_2026-12-01.json"))
  expect_board_rows(df, 16, "Title", "Posted_Date")
  expect_equal(anyDuplicated(df$Posting_ID), 0)
  expect_true(all(grepl("Syracuse, UT", df$Location)))
})

test_that("TeachersTeachers: shared charter widget 601 filters by district and campus alias", {
  raw <- ut_fx_text("teachersteachers_widget601_charters_2026-12-02.json")
  jh <- parse_teachersteachers_jobs(raw, employer = "John Hancock Charter School")
  expect_board_rows(jh, 6, "Title", "Posted_Date")
  expect_true(all(grepl("Pleasant Grove", jh$Location)))

  uma <- parse_teachersteachers_jobs(raw, employer = "Utah Military Academy;Valdez Peterson Campus, Utah Military Academy")
  expect_board_rows(uma, 7, "Title", "Posted_Date")
  expect_true(any(grepl("Lehi", uma$Location)))
  expect_true(any(grepl("Riverdale", uma$Location)))
})

test_that("TylerMunis: Park City ESS All-rows HTML parses 14 postings with posted pay and stable IDs", {
  df <- parse_tylermunis_html(ut_fx_text("tylermunis_parkcity_2026-12-02.html"),
                              "https://pcsd.munisselfservice.com/ess/employmentopportunities/default.aspx",
                              "Park City")
  expect_equal(nrow(df), 14)
  expect_equal(anyDuplicated(df$Posting_ID), 0)
  expect_true(all(startsWith(df$Posting_ID, "tylermunis:")))
  expect_equal(sum(!is.na(df$Pay_Min)), 11)
})

test_that("Paycom: American Preparatory Academy JSON parses 11 postings", {
  df <- parse_paycom_postings(ut_fx_text("paycom_apa_2026-12-02.json"), "C126D0FB88263FB854A5139FECF46E55")
  expect_equal(nrow(df), 11)
  expect_true(all(nzchar(trimws(df$Title))))
  expect_true(all(grepl("/jobs/\\d+$", df$Link)))
})

test_that("BambooHR: Providence Hall JSON parses 7 postings with stable IDs", {
  df <- parse_bamboohr_postings(ut_fx_text("bamboohr_providencehall_2026-12-02.json"),
                                "https://providencehall.bamboohr.com/careers", "Herriman")
  expect_equal(nrow(df), 7)
  expect_equal(anyDuplicated(df$Posting_ID), 0)
  expect_true(all(startsWith(df$Posting_ID, "bamboohr:")))
})

test_that("CSSBoard: Spectrum Academy and George Washington Academy captured boards parse cleanly", {
  sp <- parse_css_board(ut_fx_text("css_board_spectrum_2026-12-02.html"),
                        "https://www.spectrumcharter.org/career-opportunities", "North Salt Lake",
                        css_board_rule(ut_css_board_rules(), "Spectrum Academy"))
  expect_equal(nrow(sp), 8)
  expect_true("Speech-Language Pathologist" %in% sp$Title)

  gwa <- parse_css_board(ut_fx_text("css_board_gwa_2026-12-02.html"),
                         "https://gwacademy.org/Careers", "St. George",
                         css_board_rule(ut_css_board_rules(), "George Washington Academy"))
  expect_equal(nrow(gwa), 3)
  expect_false(any(grepl("^Learn More$", gwa$Title)))
  expect_true(all(grepl("/Event/", gwa$Link)))
})

test_that("Edlio: Reagan Academy captured jobs page parses", {
  df <- parse_edlio_postings(ut_fx_text("edlio_reagan_2026-12-02.html"),
                             "https://www.reaganacademy.org/apps/jobs/", "Springville")
  expect_equal(nrow(df), 1)
  expect_true(grepl("Substitute", df$Title[1]))
})

test_that("UKGReady: Mountainland Technical College JSON parses 45 requisitions with posted pay", {
  df <- parse_ukgready_requisitions(ut_fx_text("ukgready_mountainland_2026-12-02.json"),
                                    "https://secure7.saashr.com/ta/6211708.careers?CareersSearch")
  expect_equal(nrow(df), 45)
  expect_equal(anyDuplicated(df$Posting_ID), 0)
  expect_true(all(startsWith(df$Posting_ID, "ukgready:6211708:")))
  expect_equal(sum(!is.na(df$Pay_Min)), 43)
})

test_that("GoogleSites: City Academy captured employment site parses substitute opening", {
  df <- parse_googlesites_postings(ut_fx_text("googlesites_cityacademy_2026-12-02.html"),
                                   "https://sites.google.com/cityacademyslc.org/caemployment/home",
                                   "Salt Lake City")
  expect_equal(nrow(df), 1)
  expect_equal(df$Title[1], "Opening for substitute teachers")
})

test_that("TeachersTeachers: shared charter widget 1115 filters Mountain Sunrise and Salt Lake Academy", {
  raw <- ut_fx_text("teachersteachers_widget1115_charters_2026-12-02.json")
  ms <- parse_teachersteachers_jobs(raw, employer = "Mountain Sunrise Academy")
  expect_board_rows(ms, 1, "Title", "Posted_Date")
  expect_true(grepl("Saratoga Springs", ms$Location[1]))

  sla <- parse_teachersteachers_jobs(raw, employer = "Salt Lake Academy")
  expect_board_rows(sla, 1, "Title", "Posted_Date")
  expect_true(grepl("Herriman", sla$Location[1]))
})

test_that("CSSBoard: Batch 4 charter fixtures parse cleanly (live openings and empty Canyon Rim)", {
  rules <- ut_css_board_rules()

  ames <- parse_css_board(ut_fx_text("css_board_ames_2026-12-02.html"),
                          "https://www.ames-slc.org/employment", "Salt Lake City",
                          css_board_rule(rules, "Academy for Math Engineering & Science"))
  expect_equal(nrow(ames), 1)
  expect_equal(ames$Title[1], "Special Education Aide")
  expect_match(ames$Link[1], "\\.pdf$")

  canyon <- parse_css_board(ut_fx_text("css_board_canyonrim_2026-12-02.html"),
                            "https://www.canyonrimacademy.org/employment", "Salt Lake City",
                            css_board_rule(rules, "Canyon Rim Academy"))
  expect_equal(nrow(canyon), 0)

  prom <- parse_css_board(ut_fx_text("css_board_promontory_2026-12-02.html"),
                          "https://www.promontoryschool.org/employment-opportunities", "Perry",
                          css_board_rule(rules, "Promontory School of Expeditionary Learning"))
  expect_equal(nrow(prom), 2)
  expect_setequal(prom$Title, c("SPED Aide", "Subs"))
  expect_true(all(prom$Location == "Perry"))

  terra <- parse_css_board(ut_fx_text("css_board_terra_2026-12-02.html"),
                           "https://www.theterraacademy.org/en-US/employment-cb41d058", "Vernal",
                           css_board_rule(rules, "Terra Academy"))
  expect_equal(nrow(terra), 5)
  expect_true("Part Time Custodian Position" %in% terra$Title)
  expect_true("Mental Health School Navigator" %in% terra$Title)
  expect_true(all(terra$Location == "Vernal"))

  van <- parse_css_board(ut_fx_text("css_board_vanguard_2026-12-02.html"),
                         "https://vanguardcharter.org/employment/", "West Valley City",
                         css_board_rule(rules, "Vanguard Academy"))
  expect_equal(nrow(van), 4)
  expect_true("Activities Coordinator" %in% van$Title)
  expect_true(all(van$Location == "West Valley City"))

  voy <- parse_css_board(ut_fx_text("css_board_voyage_2026-12-02.html"),
                         "https://www.voyageacademyutah.org/employment-opportunities", "Clinton",
                         css_board_rule(rules, "Voyage Academy"))
  expect_equal(nrow(voy), 3)
  expect_setequal(voy$Title, c("Substitute", "Kitchen Aide", "Paraprofessional"))
  expect_true(all(voy$Location == "Clinton"))

  ww <- parse_css_board(ut_fx_text("css_board_wasatchwaldorf_2026-12-02.html"),
                        "https://www.wasatchwaldorf.org/job-openings", "Holladay",
                        css_board_rule(rules, "Wasatch Waldorf Charter School"))
  expect_equal(nrow(ww), 2)
  expect_true("Special Education Teacher – K-8" %in% ww$Title)
  expect_true(all(ww$Location == "Holladay"))
})

test_that("Charter batch 5: CSS boards, widget 75 and the Eddy text board parse their 2026-12-07 captures", {
  rules <- ut_css_board_rules()
  css <- function(file, url, place, source) parse_css_board(ut_fx_text(file), url, place, css_board_rule(rules, source))

  fpa <- css("css_board_freedomprep_2026-12-07.html", "https://www.freedomprep.net/main/utah-county", "Provo",
             "Freedom Preparatory Academy")
  expect_equal(nrow(fpa), 6)
  expect_true(all(c("Special Education Paraeducator - Provo", "Bus Drivers") %in% fpa$Title))
  expect_true(all(fpa$Location == "Provo"))

  # Its St. George page (edjobs 0.175.0 `More_Pages`): the same selectors, that page's town.
  fpa_rule <- css_board_rule(rules, "Freedom Preparatory Academy")
  expect_equal(edjobs:::css_board_more_pages(fpa_rule$More_Pages),
               data.frame(url = "https://www.freedomprep.net/main/washington-county", place = "St. George"))
  fpw <- css("css_board_freedomprep_washington_2026-12-08.html", "https://www.freedomprep.net/main/washington-county",
             "St. George", "Freedom Preparatory Academy")
  expect_equal(nrow(fpw), 4)
  expect_true("Special Education Paraeducator - St. George" %in% fpw$Title)
  expect_false(any(fpw$Title %in% fpa$Title))

  ccid <- css("css_board_ccid_2026-12-07.html", "https://www.ccidschool.org/employment", "Providence",
              "The Center for Creativity Innovation and Discovery")
  expect_equal(ccid$Title, "Special Education Aide / Support Staff")

  rock <- css("css_board_rockwell_2026-12-07.html", "https://www.rockwellcharter.org/careers", "Eagle Mountain",
              "Rockwell Charter High School")
  expect_setequal(rock$Title, c("Full-Time Nutrition Manager", "Part-Time Chemistry, Environmental Science Teacher"))

  # The page keeps a hidden "No open positions at this time" heading next to the live one.
  aea <- css("css_board_athenian_2026-12-07.html", "https://athenianschools.com/jobs/", "American Fork",
             "Athenian eAcademy")
  expect_equal(aea$Title, "Teacher")

  mana <- css("css_board_mana_2026-12-07.html", "https://www.themanaacademy.org/jobs", "West Valley City",
              "Mana Academy Charter School")
  expect_equal(mana$Title, "Paraprofessional Educator")

  expect_equal(nrow(parse_teachersteachers_jobs(ut_fx_text("teachersteachers_widget75_scholar_2026-12-07.json"))), 0)

  # Merit Prep's Eddy board was empty on 12-07; another Eddy board's capture shows the listing layout it will read.
  merit <- text_board_rule(ut_text_board_rules(), "Merit College Preparatory Academy")
  eddy <- function(file) parse_text_board_lines(readLines(ut_fx(file), warn = FALSE, encoding = "UTF-8"),
                                                "https://app.eddy.com/careers/meritacademy.org", "Springville", merit)
  expect_equal(nrow(eddy("text_board_eddy_merit_empty_2026-12-07.txt")), 0)
  vwh <- eddy("text_board_eddy_valleywomenshealth_2026-12-07.txt")
  expect_equal(nrow(vwh), 11)
  expect_true(all(c("Medical Assistant (MA)", "Certified Nurse Midwife- Full Time") %in% vwh$Title))
  expect_false(any(grepl("\\| ", vwh$Title)))
})

test_that("Charter batch 6: Pinnacle Canyon, Wallace Stegner, Uintah River, Utah International, Pacific Heritage parse their captures", {
  pca <- parse_text_board(ut_fx_text("text_board_pinnacle_2026-12-08.html"), "https://www.pcaschool.com/joinourteam", "Price",
                          text_board_rule(ut_text_board_rules(), "Pinnacle Canyon Academy"))
  expect_equal(pca$Title, "PART-TIME JANITORIAL/SNOW REMOVAL")
  expect_equal(pca$Location, "Price")

  # Widget 167, found through its employer page's GetPageData (the widget scans can't name an empty widget).
  expect_equal(nrow(parse_teachersteachers_jobs(ut_fx_text("teachersteachers_widget167_stegner_2026-12-08.json"))), 0)
  expect_equal(nrow(parse_teachersteachers_jobs(ut_fx_text("teachersteachers_widget291_uintahriver_2026-12-08.json"))), 0)

  rules <- ut_css_board_rules()
  css <- function(file, url, place, source) parse_css_board(ut_fx_text(file), url, place, css_board_rule(rules, source))
  uic <- "Utah International Charter School"
  expect_equal(nrow(css("css_board_utahintl_empty_2026-12-08.html", "https://utahinternational.org/employees/",
                        "Salt Lake City", uic)), 0)
  # Archived copy (web.archive.org, 2026-05-19) from when the board listed openings, each linked to a Drive file.
  uw <- css("css_board_utahintl_wayback_2026-05-19.html", "https://utahinternational.org/employees/", "Salt Lake City", uic)
  expect_equal(uw$Title, c("Middle School PE/Health Teacher", "High School Physics Teacher"))
  expect_true(all(startsWith(uw$Link, "https://drive.google.com/")))

  pha <- "Pacific Heritage Academy"
  expect_equal(nrow(css("css_board_phlearning_2026-12-08.html", "https://phlearning.org/employment/", "Salt Lake City", pha)),
               0)   # only "Substitute Teacher" today, excluded
  pw <- css("css_board_phlearning_wayback_2026-05-18.html", "https://phlearning.org/employment/", "Salt Lake City", pha)
  expect_equal(pw$Title, "Cultural Specialist - Polynesian & Hispanic Heritage")
  # A page without the board's marker is an error, not an empty board.
  expect_error(css("text_board_pinnacle_2026-12-08.html", "https://phlearning.org/employment/", "Salt Lake City", pha),
               "board's marker")
})

test_that("Charter batch 7: Soldier Hollow's widget parses its capture", {
  # Widget 1247 (employer 6624, "Soldier Hollow Charter School, Heber, UT"); its K12JobSpot listing is marked "(TT)".
  expect_equal(nrow(parse_teachersteachers_jobs(ut_fx_text("teachersteachers_widget1247_soldierhollow_2026-12-08.json"))), 0)
})
