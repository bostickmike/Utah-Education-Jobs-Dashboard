# Utah's state configuration for edjobs (drawn from edjobs/inst/toystate/state_config.R).
library(edjobs)

# District pages' text-board and CSS-board rules (text_board_rules.csv, css_board_rules.csv) are read when a source is
# looked up, by edjobs text_board_rules() / css_board_rules(), which default to these files (0.179.0).

ut_text_board_url <- function(row) {
  pk <- as.character(row$Platform_Key)
  if (length(pk) && !is.na(pk[1]) && nzchar(pk[1])) pk[1] else row$Job_Link
}

UT_K12_CONFIG <- k12_config(
  platforms = list(applitrack = "AppliTrack", schoolspring = "SchoolSpring", tylerportico = "TylerPortico",
                   tylermunis = "TylerMunis", redrover = "RedRoverK12", dsdjobs = "DSDJobs", nimble = "Nimble",
                   erplinq = "ERPLinq", canyons = "Canyons", joomla = "Joomla",
                   teachersteachers = "TeachersTeachers", paycom = "Paycom", bamboohr = "BambooHR",
                   edlio = "Edlio", googledoc = "GoogleDoc", googlesites = "GoogleSites",
                   textboard = "TextBoard", textboardchrome = "TextBoardChrome", cssboard = "CSSBoard",
                   # Aneth Community School, a Bureau of Indian Education school (edjobs 0.183.0, Mike 2026-12-10): BIE's
                   # national vacancies page, its town in Platform_Key. Most weeks it has no opening.
                   bie = "BIE",
                   # Edith Bowen Laboratory School, a public charter run by Utah State University (edjobs 0.189.0, Mike
                   # 2026-12-10): USU's iCIMS portal, the postings whose titles name the school (Title_Pattern); USU's
                   # college row drops the same titles (Title_Exclude), so each job is counted once.
                   icims = "iCIMS"),
  expected_cols = list(
    AppliTrack = c("title", "position", "position2", "date_posted", "location", "closing_date"),
    SchoolSpring = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    # Juab (edjobs 0.125.0): employeeaccess.tylerapp.com, posted pay from salaryRange.
    TylerPortico = c("Title", "Location", "Posted_Date", "Link"),
    # Park City (edjobs 0.150.0): munisselfservice.com ESS, chromote All-rows view, posted pay.
    TylerMunis = c("Title", "Location", "Posted_Date", "Posting_ID", "Link", "Pay_Min", "Pay_Max", "Pay_Unit", "Pay_Text"),
    # Cache and Logan (2026-12-01): api.redroverk12.com; Platform_Key is the board's numeric org id.
    RedRoverK12 = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    # Phase 3 (edjobs 0.131.0-0.135.0, 2026-12-01): Davis, Nebo, six ERPLinq districts, Canyons; Wayne's Joomla page.
    DSDJobs = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    Nimble = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    ERPLinq = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    Canyons = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    Joomla = c("Title", "Location", "Posted_Date", "Link"),
    # Beaver (edjobs 0.139.0), South Summit & charters: teachers-teachers.com widgets; Platform_Key is widget id or "<id>|<district>".
    TeachersTeachers = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    # Charter ATS and school pages (edjobs 0.150.0): Paycom, BambooHR, Edlio, Google Docs, text/CSS boards.
    Paycom = c("Title", "Location", "Posted_Date", "Link", "Pay_Min", "Pay_Max", "Pay_Unit", "Pay_Text"),
    BambooHR = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    Edlio = c("Title", "Location", "Posted_Date", "Link"),
    GoogleDoc = c("Title", "Location", "Posted_Date", "Link"),
    GoogleSites = c("Title", "Location", "Posted_Date", "Link"),
    TextBoard = c("Title", "Location", "Posted_Date", "Link"),
    TextBoardChrome = c("Title", "Location", "Posted_Date", "Link"),
    CSSBoard = c("Title", "Location", "Posted_Date", "Link"),
    # Aneth (edjobs 0.183.0): bie.edu/current-vacancies, posted pay and closing dates.
    BIE = c("Title", "Location", "Posted_Date", "Close_Date", "Posting_ID", "Link"),
    # Edith Bowen (edjobs 0.189.0): careers-usu.icims.com search pages, posted pay from Advertised Salary.
    iCIMS = c("Title", "Location", "Posted_Date", "Posting_ID", "Link")
  ),
  after = list(SchoolSpring = function(df, row) if ("Link" %in% names(df)) add_schoolspring_details(df) else df),
  fill_locations = TRUE,
  refresh_endings = TRUE,
  history_id_col = "Posting_ID"
)

# BYU's Workday site: the list only, no job records (Mike 2026-12-11). Its tenant refused job-record requests with HTTP
# 429 on 12-09, first this Mac's after a burst, then the evening's GitHub run at the first record. The list still gives each job's title, link and a posted date ("Posted 3 Days Ago"; none
# for "30+ Days Ago"); records add pay and exact dates. Back on once edjobs paces requests per vendor.
UT_WORKDAY_LIST_ONLY <- c("byu.wd1.myworkdayjobs.com")
UT_HE_SPECS <- scraper_specs(
  Workday = scraper_spec("fetch_workday_postings",
                         list("Feed_URL", details = function(row) !any(vapply(UT_WORKDAY_LIST_ONLY, grepl, logical(1),
                                                                                x = row$Feed_URL, fixed = TRUE))),
                         parse_fn = "parse_workday_jobs")
)

UT_HE_CONFIG <- he_config(
  # Private colleges from 2026-12-09 (Mike: every degree-granting college with a campus in Utah, nonprofit or
  # for-profit, except online-only schools): Workday, ADP, JazzHR, SmartRecruiters and Paylocity (edjobs 0.182.0).
  platforms = list(peopleadmin = "PeopleAdmin", neogov = "Neogov", icims = "iCIMS", applicantpro = "ApplicantPro",
                   ukgready = "UKGReady", workday = "Workday", adp = "AdpWorkforceNow", jazzhr = "JazzHR",
                   smartrecruiters = "SmartRecruiters", paylocity = "Paylocity",
                   # University of Utah from its own job site (edjobs 0.199.0): utah.peopleadmin.com's robots.txt
                   # disallows crawlers (Mike 2026-12-13: obey robots.txt).
                   directemployers = "DirectEmployers"),
  places = normalizePath(if (file.exists("places.csv")) "places.csv" else here::here("places.csv"))
)

# Independent charters, USDB and BIE schools (Aneth, 2026-12-10) do not have Census SAIPE geographic district poverty
# rates.
ut_saipe_gaps <- local({
  reg <- read_k12_registry()
  c("Utah Schools for the Deaf and the Blind",
    if ("Sector" %in% names(reg)) reg$District[reg$Sector %in% c("Charter", "BIE")])
})

UT_K12_SPECS <- scraper_specs(
  TextBoard = text_board_spec(text_board_rules, ut_text_board_url, "City", "District"),
  TextBoardChrome = text_board_spec(text_board_rules, ut_text_board_url, "City", "District", session = TRUE),
  CSSBoard = css_board_spec(css_board_rules, "Job_Link", "City", "District")
)

set_state_config(state_config(
  state = "Utah",
  fips = "49",
  app_dir = "Ut_Ed_Jobs",
  timezone = "America/Denver",
  county_suffix = ", Utah",
  oews_areas = normalizePath(if (file.exists("oews_areas.csv")) "oews_areas.csv" else here::here("oews_areas.csv")),
  feed = NULL,
  # The first archive that counts toward the drift check's per-source baselines (2026-12-05): 12-01 predates the
  # charter boards and 12-02 used old source labels (GoogleDoc, GoogleSites, Joomla). Drift keeps one run per ISO
  # week, so this changes nothing today (12-01..12-05 are one week); it keeps those two runs out if that changes.
  drift_baseline_from = "2026-12-03",
  saipe_gaps = ut_saipe_gaps,
  k12 = UT_K12_CONFIG,
  he = UT_HE_CONFIG,
  # What the weekly salary drift check watches (edjobs salary_drift_step()); phase 5, 2026-12-01.
  salary_checks = salary_checks(
    coverage = data.frame(
      name = c("K-12 mean teacher salary (USBE)", "K-12 teacher FTE (CCD)", "HE avg faculty salary (IPEDS)",
               "HE fall enrollment FTE (IPEDS)", "HE 5-year enrollment trend (IPEDS)", "HE Pell Grant recipient share (FSA)"),
      file = rep(c("salarymap2.csv", "salarymap.csv"), c(2, 4)),
      column = c("Teacher_Avg_Salary", "Teachers_Total_FTE", "Faculty_Avg_Salary", "Enrollment",
                 "Enrollment_Change_Pct", "Pell_Recipient_Share")),
    bounds = data.frame(
      name = c("K-12 mean teacher salary (USBE)", "HE avg faculty salary (IPEDS)"),
      file = c("salarymap2.csv", "salarymap.csv"),
      column = c("Teacher_Avg_Salary", "Faculty_Avg_Salary"),
      min_ok = c(30000, 30000), max_ok = c(150000, 150000)),
    yoy = data.frame(file = "salarymap.csv", current = "Faculty_Avg_Salary", prior = "Faculty_Avg_Salary_Y1Ago")),
  scraper_sources = list(
    scraper_registry(read_k12_registry, "District", "k12_district_registry.csv", specs = UT_K12_SPECS),
    # A district's second board (edjobs 0.176.0): Wasatch SD's teaching jobs on Teachers-Teachers.
    k12_extra_boards_source(UT_K12_SPECS),
    scraper_registry(read_he_registry, "Institution", "he_institution_registry.csv", specs = UT_HE_SPECS)
  )
))
