library(shiny)
library(bslib)
library(shinyWidgets)
library(tidyverse)
library(DT)
library(data.table)
library(leaflet)
library(plotly)
library(scales)
library(stringr)
library(readxl)
library(shinycssloaders)
library(edjobs)

FEEDBACK_REPO_DEFAULT <- "bostickmike/Utah-Education-Jobs-Dashboard"

DATA_LOAD_ISSUES <- character(0)
note_load_issue <- function(msg) DATA_LOAD_ISSUES <<- c(DATA_LOAD_ISSUES, msg)

# Where the data files are read from (edjobs 0.174.0): the set the weekly run published on the repo's `data` branch,
# downloaded when the app starts, else this app's bundled copy, whole (published_app_dir(); the footer then says
# which date it shows). Every data file below is read through data_file().
DATA_DIR <- published_app_dir("bostickmike/Utah-Education-Jobs-Dashboard")
data_file <- function(f) file.path(DATA_DIR, f)

# The tables every state reads the same way (edjobs read_dashboard_tables(), 0.156.0): first_seen_table,
# qcew_school_pay, the weekly and job-type totals, data_dictionary, he_job_duration_spells, henowsum_he,
# he_history, k12_recent / he_recent, he_new_this_week, he_faculty_current_counts and source_dates.
list2env(read_dashboard_tables(app_dir = DATA_DIR, on_missing = note_load_issue), environment())



POSTED_LISTED_NOTE <- paste0(
  "Posted / listed is the date the posting gives. Where the job board gives none, it shows the first week this ",
  "dashboard found the posting (\"First seen\"), or \"On the board since at least\" when the posting was already up ",
  "the first time this dashboard checked that board. \"About <date>\" and \"Before <date>\" are dates worked out from a board ",
  "that says \"Posted 3 weeks ago\" or \"more than 30 days ago\". ")


PAY_BANDS <- list(
  hour_lt18  = list(unit = "hour", lo = 0,     hi = 18,    label = "under $18/hr"),
  hour_18_25 = list(unit = "hour", lo = 18,    hi = 25,    label = "$18\u201325/hr"),
  hour_25p   = list(unit = "hour", lo = 25,    hi = Inf,   label = "$25+/hr"),
  year_lt60  = list(unit = "year", lo = 0,     hi = 60000, label = "under $60k/yr"),
  year_60_70 = list(unit = "year", lo = 60000, hi = 70000, label = "$60\u201370k/yr"),
  year_70p   = list(unit = "year", lo = 70000, hi = Inf,   label = "$70k+/yr")
)

#--------------------------------------------------
# Load K-12 data
#--------------------------------------------------
combineddata <- read.csv(data_file("combinedclean.csv"), fileEncoding = "UTF-8")
for (col in c("Pay_Min", "Pay_Max", "Pay_Unit", "Pay_Text",
              "Est_Pay", "Est_Pay_Unit", "Est_Occupation", "Est_Area", "Est_Year", "Role_Hint", "Board_Unchanged_Since")) {
  if (!col %in% names(combineddata)) combineddata[[col]] <- NA
}
oews_year <- na.omit(combineddata$Est_Year)[1]
# Utah's line about "Last seen on its board" (edjobs's LAST_SEEN_NOTE names a statewide feed; Utah has none).
LAST_SEEN_NOTE_UT <- paste(
  "Last seen on its board is the latest day the posting was found on its job board. Most boards are checked every",
  "day; district websites that list several jobs on one page, and Park City's board, at each update (twice a week).")
combineddata <- combineddata %>%
  validate_and_pad_schema(c("District", "title", "position", "location", "date_posted", "url", "Posting_ID"), "combinedclean.csv",
                          on_missing = note_load_issue) %>%
  mutate(`Posted Pay` = format_posted_pay(Pay_Min, Pay_Max, Pay_Unit),
         `Typical pay (BLS est.)` = format_bls_estimate(Est_Pay, Est_Pay_Unit, Est_Occupation, Est_Area, !is.na(Pay_Min)),
         .Not_Marked = is.na(classify_work_schedule(title, k12_position = position, role_hint = Role_Hint)),
         # "Last seen on its board" (edjobs 0.168.0; Utah's daily presence check since 2026-12-05): the check's key for
         # the row (its stable Posting_ID, edjobs 0.171.0) and the run date.
         .Link_Key = posting_presence_key(Posting_ID, Posting_Identity_Method), .Run_Date = Archive_Date) %>%
  select(District, title, position, location, `Posted Pay`, `Typical pay (BLS est.)`, date_posted, url,
         Posting_ID, Pay_Min, Pay_Max, Pay_Unit, Est_Pay, Est_Pay_Unit, .Not_Marked, .Link_Key, .Run_Date,
         Board_Unchanged_Since) %>%
  mutate(District = str_squish(as.character(District)),
         date_posted = format_posted_or_listed_date(date_posted),
         date_posted = fill_first_seen(date_posted, District, title, url, "K-12", lookup = first_seen_table),
         # An undated posting on a board whose postings haven't changed in 8+ weeks (edjobs 0.170.0; Mike 12-05).
         date_posted = note_board_unchanged(date_posted, Board_Unchanged_Since)) %>%
  select(-Board_Unchanged_Since) %>%
  arrange(District, title) %>%
  mutate(url = paste0('<a href="', url, '" target="_blank">', url, '</a>')) %>%
  rename(Title = title, Position = position, Location = location,
         `Posted / listed` = date_posted, Link = url)

mapdata2_k12 <- read.csv(data_file("salarymap2.csv"), fileEncoding = "UTF-8")
# Districts whose job boards aren't read yet (Data_Coverage = NOT_READ_COVERAGE, set by the pipeline): named in the
# map's and the Districts tab's notes (Decision 3, 2026-11-30).
not_read_districts <- if ("Data_Coverage" %in% names(mapdata2_k12)) {
  sort(mapdata2_k12$District[mapdata2_k12$Data_Coverage %in% NOT_READ_COVERAGE])
} else character(0)
not_read_note <- if (length(not_read_districts)) paste0(
  length(not_read_districts), " districts are marked \u201c", NOT_READ_COVERAGE, "\u201d: their job boards aren't read yet, ",
  "so the dashboard shows no openings for them and leaves them out of every count: ",
  paste(not_read_districts, collapse = ", "), ". ") else ""
for (col in c("Teacher_Avg_Salary", "Salary_Year", "Salary_Source",
              "Free_Reduced_Lunch_Share", "FRL_Year", "Child_Poverty_Basis", "Child_Poverty_Low", "Child_Poverty_High",
              "Median_Household_Income_MOE", "Median_Gross_Rent_MOE", "Mining_Employment_Share_MOE")) {
  if (!col %in% names(mapdata2_k12)) mapdata2_k12[[col]] <- NA
}
mapdata2_k12 <- mapdata2_k12 %>%
  validate_and_pad_schema(c("District", "County", "Latitude", "Longitude", "Job_Link",
                             "Teachers_Total_FTE", "Data_Coverage", "Enrollment",
                             "Median_Household_Income", "Median_Gross_Rent", "Mining_Employment_Share",
                             "Population_Change_Pct", "ACS_Year", "Child_Poverty_Rate", "SAIPE_Year"),
                           "salarymap2.csv", on_missing = note_load_issue) %>%
  rename(Name = District)

# A teaching posting with no posted pay falls back to its district's USBE mean teacher salary (Decision 5,
# 2026-12-01), as WY's does to WDE602; any other posting falls back to the BLS estimate.
k12_salary_lookup <- mapdata2_k12 %>% select(Name, Teacher_Avg_Salary, Salary_Year)
combineddata <- combineddata %>%
  left_join(k12_salary_lookup, by = c("District" = "Name")) %>%
  mutate(
    is_teacher_row = Position %in% c("Teacher", "Part-Time Teacher"),
    `District avg teacher salary (USBE)` = ifelse(
      !is_teacher_row | is.na(Teacher_Avg_Salary), "\u2014",
      paste0(scales::dollar(Teacher_Avg_Salary, accuracy = 1), " (", Salary_Year, ")")
    ),
    .fallback_value = ifelse(is_teacher_row & !is.na(Teacher_Avg_Salary), Teacher_Avg_Salary, Est_Pay),
    .fallback_unit = ifelse(is_teacher_row & !is.na(Teacher_Avg_Salary), "year", Est_Pay_Unit),
    .Pay_Value = posting_pay_value(Pay_Min, Pay_Max, Pay_Unit, .fallback_value, .fallback_unit)$value,
    .Pay_Unit = posting_pay_value(Pay_Min, Pay_Max, Pay_Unit, .fallback_value, .fallback_unit)$unit
  ) %>%
  select(District, Title, Position, Location, `Posted Pay`, `Typical pay (BLS est.)`,
         `District avg teacher salary (USBE)`, `Posted / listed`, Link, Posting_ID, .Pay_Value, .Pay_Unit, .Not_Marked, .Link_Key, .Run_Date)

# k12_district_weekly_totals, job_duration_spells, k12nowsum, k12_history and k12_teacher_current_counts: edjobs
# k12_history_tables() (0.158.0).
list2env(k12_history_tables(app_dir = DATA_DIR, on_missing = note_load_issue), environment())

# HIDDEN_COLS, NOT_MARKED_SHOWING(_HE), the collapse maps and the category palettes are edjobs exports (0.155.0).


k12sum <- read.csv(data_file("allsum.csv"), fileEncoding = "UTF-8") %>%
  validate_and_pad_schema(c("Broad_Category", "Archive_Date", "District", "sum"), "allsum.csv", on_missing = note_load_issue) %>%
  mutate(District = str_squish(as.character(District)),
         Broad_Category = dplyr::recode(Broad_Category,
                                        "English Language Arts Secondary" = "Engl. LA",
                                        "Secondary Social Studies" = "Soc. St.",
                                        "Special Education - General" = "SpEd - General",
                                        "Special Education - Resource/Life Skills" = "SpEd - Resource/LS",
                                        "CTE - Trades, Ag & Technical" = "CTE - Trades/Ag",
                                        "CTE - Business & Family Sciences" = "CTE - Biz/Family")) %>%
  filter(Broad_Category != "Other")
k12sum$Archive_Date <- as.Date(k12sum$Archive_Date)
k12sum <- latest_snapshot_per_week(k12sum) %>%
  tidyr::complete(Broad_Category, Archive_Date, District, fill = list(sum = 0))


#--------------------------------------------------
# Load Higher Ed data
#--------------------------------------------------
# The college Jobs table: edjobs he_jobs_table() (0.158.0; column types from every row of hedata.xlsx).
ccdata <- he_jobs_table(app_dir = DATA_DIR, first_seen_table = first_seen_table, on_missing = note_load_issue)
he_faculty_counts <- summarize_he_faculty_postings(ccdata$Title)

mapdata2_he <- read.csv(data_file("salarymap.csv"))
for (col in c("Median_Household_Income_MOE", "Median_Gross_Rent_MOE", "Mining_Employment_Share_MOE", "Salary_Note",
              "Data_Coverage")) {
  if (!col %in% names(mapdata2_he)) mapdata2_he[[col]] <- NA
}
mapdata2_he <- mapdata2_he %>%
  validate_and_pad_schema(c("Name", "Longitude", "Latitude", "Link", "Faculty_Avg_Salary",
                             "Faculty_Avg_Salary_Professor", "Faculty_Count", "Salary_Year",
                             "Salary_Source", "Faculty_Avg_Salary_Y1Ago", "Faculty_Avg_Salary_Y2Ago",
                             "County", "Median_Household_Income", "Median_Gross_Rent",
                             "Mining_Employment_Share", "Population_Change_Pct", "ACS_Year",
                             "Enrollment", "Enrollment_Change_Pct", "Pell_Recipient_Share", "Pell_Year"),
                           "salarymap.csv", on_missing = note_load_issue) %>%
  mutate(Salary_Year = as.character(Salary_Year), Pell_Year = as.character(Pell_Year),
         Salary_Note = as.character(Salary_Note))
not_read_colleges <- sort(mapdata2_he$Name[mapdata2_he$Data_Coverage %in% NOT_READ_COVERAGE])
not_read_he_note <- if (length(not_read_colleges)) paste0(
  length(not_read_colleges), " colleges are marked \u201c", NOT_READ_COVERAGE, "\u201d the same way: ",
  paste(not_read_colleges, collapse = ", "), ". ") else ""

he_salary_lookup <- he_salary_lookup_table(mapdata2_he)

list2env(place_he_campuses(ccdata), environment())  # .Map_Name, he_campus_points, he_unplaced_n (edjobs 0.157.0)

he_place_note <- if (any(!is.na(ccdata$Place_Basis))) paste0(
  "College postings are shown at the town the posting names (a branch campus, outreach center or field office). ",
  format(he_unplaced_n, big.mark = ","), " of ", format(nrow(ccdata), big.mark = ","),
  " current college postings don't name one Utah town (the job board gives a department, a building or no place, ",
  "or the job covers several sites or is out of state) and are shown at the institution's main campus.") else ""

ccdata <- ccdata %>%
  left_join(he_salary_lookup, by = c("Institution" = "Name")) %>%
  mutate(
    .faculty_avg = Appointment == "Faculty/instructor (non-adjunct)" & !is.na(Faculty_Avg_Salary),
    .fallback_value = ifelse(.faculty_avg, Faculty_Avg_Salary, Est_Pay),
    .fallback_unit = ifelse(.faculty_avg, "year", Est_Pay_Unit),
    .Pay_Value = posting_pay_value(Pay_Min, Pay_Max, Pay_Unit, .fallback_value, .fallback_unit)$value,
    .Pay_Unit = posting_pay_value(Pay_Min, Pay_Max, Pay_Unit, .fallback_value, .fallback_unit)$unit
  ) %>%
  select(Institution, Title, Location, Appointment, `Posted Pay`, `Typical pay (est.)`, `Avg. Salary, Full-Time Instructional Staff (IPEDS)`,
         `Posted / listed`, Link, .Pay_Value, .Pay_Unit, .Map_Name, .Job_Type, .Not_Marked)

hesum_he <- read.csv(data_file("allsum_he.csv")) %>%
  validate_and_pad_schema(c("Category", "Archive_Date", "Institution", "Job_Type", "sum"), "allsum_he.csv", on_missing = note_load_issue) %>%
  filter(Category != "Uncategorized")
hesum_he$Archive_Date <- as.Date(hesum_he$Archive_Date)
hesum_he <- latest_snapshot_per_week(hesum_he) %>%
  tidyr::complete(Category, Archive_Date, Institution, Job_Type, fill = list(sum = 0))
hesum_he$Category <- as.factor(hesum_he$Category)

list2env(trend_aggregates(k12sum, hesum_he), environment())  # last_refreshed_date, k12sum_agg, hesum_he_agg

k12_new_this_week <- find_k12_new_postings(k12_history)

if (!is.null(k12_recent)) k12_new_this_week <- find_k12_new_postings(k12_recent)

list2env(k12_map_counts(combineddata, k12_new_this_week), environment())  # k12_current_counts, _sample_titles, _weekly_new

# USBE mean teacher salary by district (Decision 5, Mike 2026-12-01; USBA's schedule table left out: its latest
# edition is FY2024).
DISTRICT_SPEC <- district_spec(
  columns = list(
    district_column("Teacher Avg Salary (%s USBE)", value = "Teacher_Avg_Salary", year_col = "Salary_Year",
                    year_fallback = "latest year", card = "Average Teacher Salary:")
  ),
  popup_lines = list(
    district_popup_line("Average teacher salary", "Teacher_Avg_Salary", year_col = "Salary_Year", suffix = " (USBE)")
  ),
  compare_bars = c("Average Salary (USBE)" = "Teacher_Avg_Salary"),
  compare_y_title = "Annual Salary ($)",
  source_notes = list(
    district_source_note("Teacher salary data:", "Salary_Source", year_col = "Salary_Year",
                         url = "https://schools.utah.gov/datastatistics/reports", url_text = "schools.utah.gov")
  ),
  saipe_scope_note = ". District-level (unlike the county context above).",
  saipe_standin_note = "",
  page_length = 50
)


# Map rows (edjobs k12_map_rows() / he_map_rows(), slice 4): Utah's own column is USBE's average teacher salary.
map_k12 <- k12_map_rows(mapdata2_k12, k12_current_counts, k12_sample_titles, k12_weekly_new, k12_teacher_current_counts,
                        columns = "Teacher_Avg_Salary")

list2env(he_map_counts(ccdata, he_new_this_week), environment())  # he_current_counts, _sample_titles, _weekly_new

# Data_Coverage: NOT_READ_COVERAGE for colleges whose job boards aren't read yet (set by the pipeline, 2026-12-01),
# else "Full".
map_he <- he_map_rows(mapdata2_he, he_current_counts, he_sample_titles, he_weekly_new, he_faculty_current_counts,
                      columns = "Salary_Note")

he_county_context <- he_county_context_table(map_k12, map_he)
map_he_campus <- he_campus_map_rows(he_campus_points, mapdata2_he, he_current_counts, he_sample_titles,
                                    he_weekly_new, he_county_context)
list2env(add_he_campus_dots(map_he, map_he_campus), environment())  # he_other_site_counts; map_he with the campus dots

list2env(map_scales(map_k12, map_he), environment())  # combined_map_data, vacancy_rate_domain, vacancy_rate_palette

map_county_choices <- county_choices(combined_map_data, "Utah")


usbe_salary_year <- unique(stats::na.omit(as.character(mapdata2_k12$Salary_Year)))[1]
usbe_salary_year <- usbe_salary_year[!is.na(usbe_salary_year)]
# Charters whose boards are read (a not-read charter stays on the map with its badge but has no postings).
charter_map_count <- if ("Sector" %in% names(mapdata2_k12)) {
  read <- if ("Data_Coverage" %in% names(mapdata2_k12)) !(mapdata2_k12$Data_Coverage %in% NOT_READ_COVERAGE) else TRUE
  sum(mapdata2_k12$Sector == "Charter" & read, na.rm = TRUE)
} else 0L
charter_map_note <- if (charter_map_count > 0) {
  paste0("Charter schools: ", charter_map_count,
         " readable public charter LEAs are included (from Teachers-Teachers widgets, school job pages, Paycom, BambooHR, AppliTrack, Edlio, Google Sites, Google Docs, and an Eddy careers page); other charter LEAs may be added in a future update.")
} else {
  "Charter schools: readable public charter LEAs (73 configured; ~71.9% of Utah charter students) appear on the map once the next weekly update runs; other charter LEAs may be added in a future update."
}
charter_directory_note <- if (charter_map_count > 0) {
  paste0("Includes ", charter_map_count,
         " public charter LEAs with machine-readable job boards (Teachers-Teachers widgets, school job pages, Paycom, BambooHR, AppliTrack, Edlio, Google Sites, Google Docs, and an Eddy careers page); other charter LEAs will be considered in a future update.")
} else {
  "Includes 73 configured public charter LEAs with machine-readable job boards (Teachers-Teachers widgets, school job pages, Paycom, BambooHR, AppliTrack, Edlio, Google Sites, Google Docs, and an Eddy careers page; ~71.9% of Utah charter students) once the next weekly update runs; other charter LEAs will be considered in a future update."
}
data_sources_footer <- sources_footer(
  "each employer's own job board (every posting links to it).",
  source_dates,
  published_data_note(DATA_DIR),
  # USBE's workbook is committed (scripts/build_usbe_teacher_salaries.R), not fetched: its school year, not a retrieval date.
  if (length(usbe_salary_year)) tags$p(paste0("Utah State Board of Education, Average Administrator and Teacher Salaries, school year ",
                                              usbe_salary_year, " (mean teacher salary by district)."))
)

# The page frame, header CSS/JS and navbar are edjobs's dashboard_page() (slice 4).
ui <- dashboard_page(
  "Utah", footer = data_sources_footer,

  home_tab_panel("Utah", "each district's and college's own job board.",
    last_refreshed_date, "Developed by Mike Bostick"),

  map_tab_panel(
    "Utah",
    about = list(
      p("Shows locations with current openings, plus districts and colleges whose job boards aren't read yet (small grey dots, marked in their popup). Circle size reflects current openings; color reflects teacher/faculty vacancy rate where available. Click a marker to jump to its filtered Jobs Table.")
    ),
    partial_note = paste0("\u201c", NOT_READ_COVERAGE, "\u201d: the district's or college's job board isn't read yet, so no openings are shown for it."),
    map_note = paste0(
      "Circle size = current openings; color = vacancy rate. ",
      not_read_note, not_read_he_note,
      charter_map_note
    ),
    county_choices = map_county_choices, pay_bands = PAY_BANDS, he_place_note = he_place_note
  ),

  nav_menu(
    "K-12", icon = icon("school"),
    jobs_tab_panel("k12", pay_note = list(POSTED_LISTED_NOTE, board_unchanged_note(sum(grepl("board unchanged since", combineddata$`Posted / listed`, ignore.case = TRUE))), " ", paste0("Posted Pay is the pay the job posting itself states (hourly, daily, annual, or a season stipend, as written); blank where the posting gives no figure. ",
        "Typical pay (BLS est.) fills in where the posting states none: the Bureau of Labor Statistics' ",
        if (!is.na(oews_year)) paste0("May ", oews_year, " ") else "",
        "median pay for that role in the posting's region (OEWS, all employers, not just schools), so treat it as a regional estimate, not this job's offer."),
      " ", LAST_SEEN_NOTE_UT)),
    k12_districts_panel(sort(unique(mapdata2_k12$Name)), c("Alpine School District", "Granite School District"),
      openings_note = "postings in this week's update (all job types) and those new since last week.",
      directory_notes = tagList(
        if (nzchar(not_read_note)) p(tags$strong("Districts not read yet: "), not_read_note),
        p(tags$strong("Charter schools: "), charter_directory_note),
        p(tags$strong("County and poverty: "), "county median household income, median rent, mining/energy share of jobs and 5-year population change (Census American Community Survey 5-year estimates, with 90% margins of error); school-age children in poverty for the district (Census SAIPE), with its approximate 90% range.")),
      directory_source = "see each group above; full definitions in the District Benchmarks download's (?) on the Data tab.",
      compare_blurb = "Select up to four school districts to evaluate staffing demand, compensation benchmarks, and community demographics side-by-side.",
      salary_card = dash_card(
          paste0("Average Teacher Salary", if (length(usbe_salary_year)) paste0(" (", usbe_salary_year, " USBE)") else " (USBE)"),
          withSpinner(plotlyOutput("k12_compare_salary_plot", height = "360px")),
          info = help_popover("Teacher salaries",
            p(tags$strong("Average Teacher Salary: "), "USBE mean salary for teachers employed at least half time",
              if (length(usbe_salary_year)) paste0(" (school year ", usbe_salary_year, ")"), "."),
            source = "Utah State Board of Education, Average Administrator and Teacher Salaries.")),
      openings_source = "each district's own job board."),
    k12_trends_panel(k12nowsum, k12sum, counting_note = tagList(
      tags$strong("How postings are counted: "),
      "each opening is read from the district's own job board. Board ads posted (or closing) before the July 1 that began the previous school year aren't counted, except substitute pools and ongoing roles.")),
    k12_spells_panel()
  ),

  nav_menu(
    "Higher Ed", icon = icon("building-columns"),
    jobs_tab_panel("he", pay_note = list(POSTED_LISTED_NOTE, "Posted Pay is the pay the job posting itself states (hourly, annual, or per credit hour, as written); blank where the posting gives no figure. Typical pay (est.) fills in for salaried staff postings that state none: the college's average pay for its full-time staff in that job category (IPEDS). Avg. Salary, Full-Time Instructional Staff is the college's IPEDS average for full-time instructional staff on 9- to 12-month contracts, all ranks (via the Urban Institute), not this job's offer.")),
    he_colleges_panel(sort(unique(mapdata2_he$Name)), c("University of Utah", "Utah Valley University"),
      salaries_note = "IPEDS average salary of full-time instructional staff on 9- to 12-month contracts, all ranks, for the latest three years, and the professor-rank average.",
      county_note = "the college's county's median income and rent (Census American Community Survey 5-year estimates)."),
    he_trends_panel(henowsum_he, hesum_he),
    he_spells_panel()
  ),

  data_tab_panel(
    tiles = list(
      data_tile("download_active_k12",
                "All current public school job openings in Utah with standardized titles, positions, locations, links, and regional salary benchmarks.",
                sources = "each district's own job board; Typical pay: BLS Occupational Employment and Wage Statistics."),
      data_tile("download_history_k12",
                paste0("Every teaching posting across updates", rows_phrase(download_rows(data_file("k12jobanalysis.csv"))),
                       ", with subject categories. Teaching jobs only.")),
      data_tile("download_spells",
                "Each posting's first and last week on the boards this dashboard tracks, with NCES LEAID, days listed, and subject flags."),
      data_tile("download_district_benchmarks",
                "District profiles: NCES LEAID, USBE mean teacher salary, NCES teacher FTE & enrollment, student-to-teacher ratios, and Census poverty/rent.",
                heading = "District Benchmarks",
                sources = "Utah State Board of Education; NCES Common Core of Data (via the Urban Institute); Census American Community Survey 5-year estimates and SAIPE."),
      data_tile("download_history_he",
                paste0("Every faculty and adjunct posting across updates", rows_phrase(download_rows(data_file("facultydata.csv"))), ".")),
      data_tile("download_he_spells"),
      data_tile("download_he_benchmarks"),
      data_tile("download_weekly_totals",
                "Open posting counts per district at each update, all job types. Postings, not vacancies.",
                label = "K-12 Weekly Totals (CSV)"),
      data_tile("download_he_weekly_totals",
                "Open posting counts per college at each update, all job types. Postings, not vacancies."),
      data_tile("download_dictionary")
    ),
    dictionary = data_dictionary,
    provenance_title = "Data Provenance & Methodology",
    provenance_intro = "This project integrates public job-board and federal context layers:",
    provenance_headers = c("Data Layer", "Source Organization", "Update Cadence", "Scope & Description"),
    provenance_table_class = "table table-striped table-hover", provenance_table_style = "font-size: 13px;",
    provenance_rows = list(
      data_provenance_row(layer = "Job Openings", source = "District & College Hiring Portals",
                          cadence = "Weekly", badge = "success",
                          description = "Read from each district's and college's own job board."),
      data_provenance_row("ccd_staffing", layer = "Staffing Headcounts & FTE"),
      data_provenance_row("ipeds_pay",
                          description = "Average salaries of full-time instructional staff on 9- to 12-month contracts (all ranks and full professor rank) for Utah's public colleges and universities."),
      data_provenance_row("county"),
      data_provenance_row("student_need")
    ),
    citation = "Bostick, M. (2026). Utah Education Jobs Dashboard.",
    repo_url = "https://github.com/bostickmike/Utah-Education-Jobs-Dashboard"
  ),

  nav_spacer(),
  feedback_nav_item(FEEDBACK_REPO_DEFAULT)
)

server <- function(input, output, session) {
  dashboard_server_shared(
    input, output, session,
    data = mget(dashboard_server_data_names(), inherits = TRUE),
    state_name = "Utah",
    feedback_repo = FEEDBACK_REPO_DEFAULT,
    timezone = "America/Denver",
    map_view = list(lng = -111.7, lat = 39.4, zoom = 6),
    he_page_length = 16,
    district_spec = DISTRICT_SPEC,
    presence_repo = "bostickmike/Utah-Education-Jobs-Dashboard"
  )
}

shinyApp(ui, server)
