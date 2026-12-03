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

first_seen_table <- tryCatch(read.csv("posting_first_seen.csv", colClasses = "character", fileEncoding = "UTF-8"),
                             error = function(e) NULL, warning = function(w) NULL)

relative_posted_label <- function(posted, run_date, first_seen = NA) {
  out <- as.character(posted)
  s <- sub("^posted ", "", tolower(trimws(gsub("\\s+", " ", out))))
  exact <- !is.na(s) & grepl("^(today|\\d+ (hour|day|week|month)s? ago)$", s)
  n <- suppressWarnings(as.numeric(sub("^(\\d+).*", "\\1", s)))
  n[s %in% "today"] <- 0
  unit <- ifelse(grepl("week", s), 7, ifelse(grepl("month", s), 30, ifelse(grepl("day", s), 1, 0)))
  out[exact] <- paste("About", format(run_date - n[exact] * unit[exact]))
  more <- !is.na(s) & grepl("^more than \\d+ days? ago$", s)
  if (any(more)) {
    bound <- run_date - as.numeric(sub("^more than (\\d+).*", "\\1", s[more]))
    seen <- suppressWarnings(as.Date(rep_len(first_seen, length(out))[more]))
    bound <- as.Date(ifelse(!is.na(seen) & seen < bound, seen, bound), origin = "1970-01-01")
    out[more] <- paste("Before", format(bound))
  }
  out
}

first_seen_date <- function(district, title, url, segment, lookup = first_seen_table) {
  if (is.null(lookup) || !all(c("Segment", "Key", "First_Seen") %in% names(lookup))) return(rep(NA_character_, length(title)))
  lookup <- lookup[lookup$Segment == segment, , drop = FALSE]
  lookup$First_Seen[match(first_seen_key(district, title, url), lookup$Key)]
}

POSTED_LISTED_NOTE <- paste0(
  "Posted / listed is the date the posting gives. Where the job board gives none, it shows the first week this ",
  "dashboard found the posting (\"First seen\"), or \"On the board since at least\" when the posting was already up ",
  "the first time this dashboard checked that board. \"About <date>\" and \"Before <date>\" are dates worked out from a board ",
  "that says \"Posted 3 weeks ago\" or \"more than 30 days ago\". ")

format_he_estimate <- function(est_pay, est_unit, category, institution, year, source, has_posted_pay) {
  tooltip <- paste0("IPEDS average for full-time ", category, " staff, ", institution)
  format_pay_estimate(est_pay, est_unit, tooltip, has_posted_pay)
}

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
combineddata <- read.csv("combinedclean.csv", fileEncoding = "UTF-8")
for (col in c("Pay_Min", "Pay_Max", "Pay_Unit", "Pay_Text",
              "Est_Pay", "Est_Pay_Unit", "Est_Occupation", "Est_Area", "Est_Year", "Role_Hint")) {
  if (!col %in% names(combineddata)) combineddata[[col]] <- NA
}
oews_year <- na.omit(combineddata$Est_Year)[1]
combineddata <- combineddata %>%
  validate_and_pad_schema(c("District", "title", "position", "location", "date_posted", "url", "Posting_ID"), "combinedclean.csv",
                          on_missing = note_load_issue) %>%
  mutate(`Posted Pay` = format_posted_pay(Pay_Min, Pay_Max, Pay_Unit),
         `Typical pay (BLS est.)` = format_bls_estimate(Est_Pay, Est_Pay_Unit, Est_Occupation, Est_Area, !is.na(Pay_Min)),
         .Not_Marked = is.na(classify_work_schedule(title, k12_position = position, role_hint = Role_Hint))) %>%
  select(District, title, position, location, `Posted Pay`, `Typical pay (BLS est.)`, date_posted, url,
         Posting_ID, Pay_Min, Pay_Max, Pay_Unit, Est_Pay, Est_Pay_Unit, .Not_Marked) %>%
  mutate(District = str_squish(as.character(District)),
         date_posted = format_posted_or_listed_date(date_posted),
         date_posted = fill_first_seen(date_posted, District, title, url, "K-12", lookup = first_seen_table)) %>%
  arrange(District, title) %>%
  mutate(url = paste0('<a href="', url, '" target="_blank">', url, '</a>')) %>%
  rename(Title = title, Position = position, Location = location,
         `Posted / listed` = date_posted, Link = url)

qcew_school_pay <- if (file.exists("qcew_county_school_pay.csv")) {
  read.csv("qcew_county_school_pay.csv", stringsAsFactors = FALSE, colClasses = c(Year = "character"))
} else {
  data.frame(County = character(0), Avg_Annual_Pay = numeric(0), Year = character(0))
}

mapdata2_k12 <- read.csv("salarymap2.csv", fileEncoding = "UTF-8")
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
         `District avg teacher salary (USBE)`, `Posted / listed`, Link, Posting_ID, .Pay_Value, .Pay_Unit, .Not_Marked)

k12_district_weekly_totals <- read.csv("k12_district_weekly_totals.csv", fileEncoding = "UTF-8") %>%
  validate_and_pad_schema(c("District", "Archive_Date", "n", "n_not_marked"), "k12_district_weekly_totals.csv", on_missing = note_load_issue) %>%
  mutate(Archive_Date = as.Date(Archive_Date)) %>%
  latest_snapshot_per_week()

he_institution_weekly_totals <- read.csv("he_institution_weekly_totals.csv", fileEncoding = "UTF-8") %>%
  validate_and_pad_schema(c("Institution", "Archive_Date", "n", "n_not_marked"), "he_institution_weekly_totals.csv", on_missing = note_load_issue) %>%
  mutate(Archive_Date = as.Date(Archive_Date)) %>%
  latest_snapshot_per_week()

read_jobtype_totals <- function(f) {
  read.csv(f, fileEncoding = "UTF-8", stringsAsFactors = FALSE) %>%
    validate_and_pad_schema(c("Job_Type", "Archive_Date", "n", "n_not_marked"), f, on_missing = note_load_issue) %>%
    mutate(Archive_Date = as.Date(Archive_Date)) %>%
    latest_snapshot_per_week()
}
k12_jobtype_weekly_totals <- read_jobtype_totals("k12_jobtype_weekly_totals.csv")
he_jobtype_weekly_totals <- read_jobtype_totals("he_jobtype_weekly_totals.csv")

HIDDEN_COLS <- c(".Pay_Value", ".Pay_Unit", ".Map_Name", ".Job_Type", ".Not_Marked")
NOT_MARKED_SHOWING <- "excluding substitutes, coaching and postings marked part-time, student or temporary"
NOT_MARKED_SHOWING_HE <- "excluding adjunct, part-time, student and temporary postings"

data_dictionary <- if (file.exists("data_dictionary.csv")) {
  read.csv("data_dictionary.csv", stringsAsFactors = FALSE)
} else {
  data.frame(Dataset = character(0), File_Name = character(0), Column_Name = character(0),
             Data_Type = character(0), Primary_Authority = character(0), Definition = character(0))
}

job_duration_spells <- if (file.exists("job_duration_spells.csv")) {
  relabel_spell_status(read.csv("job_duration_spells.csv", fileEncoding = "UTF-8", stringsAsFactors = FALSE))
} else {
  data.frame()
}

he_job_duration_spells <- if (file.exists("he_job_duration_spells.csv")) {
  relabel_spell_status(read.csv("he_job_duration_spells.csv", fileEncoding = "UTF-8", stringsAsFactors = FALSE))
} else {
  data.frame()
}

k12sum <- read.csv("allsum.csv", fileEncoding = "UTF-8") %>%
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

k12nowsum <- read.csv("allnow.csv", fileEncoding = "UTF-8") %>%
  validate_and_pad_schema(c("Broad_Category", "Sum", "District"), "allnow.csv", on_missing = note_load_issue) %>%
  mutate(Broad_Category = dplyr::recode(Broad_Category,
                                        "English Language Arts Secondary" = "Engl. LA",
                                        "Secondary Social Studies" = "Soc. St.",
                                        "Special Education - General" = "SpEd - General",
                                        "Special Education - Resource/Life Skills" = "SpEd - Resource/LS",
                                        "CTE - Trades, Ag & Technical" = "CTE - Trades/Ag",
                                        "CTE - Business & Family Sciences" = "CTE - Biz/Family"),
         District = str_squish(iconv(District, from = "", to = "UTF-8"))) %>%
  filter(Broad_Category != "Other")

#--------------------------------------------------
# Load Higher Ed data
#--------------------------------------------------
# Column types from every row: readxl guesses from the first 1,000 by default, and Campus_Town / Campus_County are
# blank in all of them on Utah's 1,456-row file (2026-12-01), so the 66 campus placements read as NA.
ccdata <- read_xlsx("hedata.xlsx", guess_max = 1e6)
for (col in c("Pay_Min", "Pay_Max", "Pay_Unit", "Pay_Text",
              "Est_Pay", "Est_Pay_Unit", "Est_Occupation", "Est_Area", "Est_Year", "Est_Source",
              "Campus_Town", "Campus_County", "Campus_Latitude", "Campus_Longitude", "Place_Basis")) {
  if (!col %in% names(ccdata)) ccdata[[col]] <- NA
}
for (col in c("Campus_Town", "Campus_County", "Place_Basis")) ccdata[[col]] <- as.character(ccdata[[col]])
for (col in c("Campus_Latitude", "Campus_Longitude")) ccdata[[col]] <- as.numeric(ccdata[[col]])
he_run_date <- suppressWarnings(max(as.Date(substr(as.character(ccdata$Archive_Date), 1, 10)), na.rm = TRUE))
if (!is.finite(he_run_date)) he_run_date <- Sys.Date()

ccdata <- ccdata %>%
  validate_and_pad_schema(c("Institution", "Title", "Location", "Posted_Date", "Link"), "hedata.xlsx", on_missing = note_load_issue) %>%
  mutate(`Posted Pay` = format_posted_pay(Pay_Min, Pay_Max, Pay_Unit),
         `Typical pay (est.)` = format_he_estimate(Est_Pay, Est_Pay_Unit, Est_Occupation, Est_Area, Est_Year, Est_Source,
                                                   !is.na(Pay_Min))) %>%
  select(Institution, Title, Location, `Posted Pay`, `Typical pay (est.)`, Posted_Date, Link,
         Pay_Min, Pay_Max, Pay_Unit, Est_Pay, Est_Pay_Unit,
         Campus_Town, Campus_County, Campus_Latitude, Campus_Longitude, Place_Basis) %>%
  arrange(Institution, Title) %>%
  mutate(
    Appointment = classify_he_appointment(Title),
    .Job_Type = classify_he_job_type(Title),
    .Not_Marked = is.na(classify_work_schedule(Title, he_job_type = .Job_Type)),
    Posted_Date = format_posted_or_listed_date(Posted_Date),
    Posted_Date = fill_first_seen(Posted_Date, Institution, Title, Link, "HE", lookup = first_seen_table),
    Posted_Date = relative_posted_label(Posted_Date, he_run_date, first_seen_date(Institution, Title, Link, "HE"))
  ) %>%
  rename(`Posted / listed` = Posted_Date)
ccdata$Link <- paste0('<a href="', ccdata$Link, '" target="_blank">', ccdata$Link, '</a>')
he_faculty_counts <- summarize_he_faculty_postings(ccdata$Title)

mapdata2_he <- read.csv("salarymap.csv")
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

he_salary_lookup <- mapdata2_he %>%
  select(Name, Faculty_Avg_Salary) %>%
  mutate(
    `Avg. Salary, Full-Time Instructional Staff (IPEDS)` = ifelse(
      is.na(Faculty_Avg_Salary),
      "\u2014",
      scales::dollar(Faculty_Avg_Salary, accuracy = 1)
    )
  )

ccdata$.Map_Name <- he_map_name(ccdata$Institution, ccdata$Campus_Town)
he_campus_points <- ccdata %>%
  filter(!is.na(Campus_Town), !is.na(Campus_Latitude), !is.na(Campus_Longitude)) %>%
  distinct(.Map_Name, Institution, Campus_Town, Campus_County, Campus_Latitude, Campus_Longitude)
ccdata$.Map_Name <- ifelse(ccdata$.Map_Name %in% he_campus_points$.Map_Name, ccdata$.Map_Name, ccdata$Institution)

he_unplaced_n <- sum(ccdata$Place_Basis %in% c("no_town", "out_of_state"))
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

hesum_he <- read.csv("allsum_he.csv") %>%
  validate_and_pad_schema(c("Category", "Archive_Date", "Institution", "Job_Type", "sum"), "allsum_he.csv", on_missing = note_load_issue) %>%
  filter(Category != "Uncategorized")
hesum_he$Archive_Date <- as.Date(hesum_he$Archive_Date)
hesum_he <- latest_snapshot_per_week(hesum_he) %>%
  tidyr::complete(Category, Archive_Date, Institution, Job_Type, fill = list(sum = 0))
WINDOW_WEEKS <- 52
hesum_he$Category <- as.factor(hesum_he$Category)

henowsum_he <- read.csv("allnow_he.csv") %>%
  validate_and_pad_schema(c("Category", "Job_Type", "Sum", "Institution"), "allnow_he.csv", on_missing = note_load_issue) %>%
  filter(Category != "Uncategorized")

last_refreshed_date <- format(max(k12sum$Archive_Date, hesum_he$Archive_Date, na.rm = TRUE), "%B %d, %Y")

k12_collapse_map <- c(
  "Elementary" = "Elementary & Early Childhood",
  "Early Childhood" = "Elementary & Early Childhood",
  "SpEd - General" = "Special Education",
  "SpEd - Resource/LS" = "Special Education",
  "Math" = "Core Academic",
  "Science" = "Core Academic",
  "Engl. LA" = "Core Academic",
  "Soc. St." = "Core Academic",
  "Language" = "Core Academic",
  "CTE - Trades/Ag" = "CTE",
  "CTE - Biz/Family" = "CTE",
  "Music" = "Arts & Enrichment",
  "Art" = "Arts & Enrichment",
  "Physical Education" = "Arts & Enrichment",
  "Library Media" = "Arts & Enrichment",
  "Gifted and Talented" = "Arts & Enrichment"
)

k12sum_agg <- k12sum %>%
  mutate(Broad_Category = dplyr::recode(Broad_Category, !!!k12_collapse_map)) %>%
  group_by(Broad_Category, Archive_Date, District) %>%
  summarize(sum = sum(sum), .groups = "drop")

he_collapse_map <- c(
  "CTE - Trades & Engineering" = "CTE / Career-Technical",
  "CTE - Health Sciences" = "CTE / Career-Technical",
  "CTE - Business & Computing" = "CTE / Career-Technical",
  "Culinary/Hospitality" = "CTE / Career-Technical",
  "Science" = "STEM",
  "Math" = "STEM",
  "Humanities" = "Humanities & Social Sciences",
  "Social Science" = "Humanities & Social Sciences",
  "History" = "Humanities & Social Sciences",
  "Language" = "Humanities & Social Sciences",
  "Criminal Justice" = "Humanities & Social Sciences",
  "Legal" = "Humanities & Social Sciences",
  "Human Services" = "Humanities & Social Sciences",
  "Education" = "Humanities & Social Sciences",
  "The Arts" = "Arts & Physical Education",
  "Physical Education" = "Arts & Physical Education",
  "Extension/Outreach" = "Extension/Outreach & Library",
  "Library" = "Extension/Outreach & Library"
)

hesum_he_agg <- hesum_he %>%
  mutate(Category = dplyr::recode(as.character(Category), !!!he_collapse_map)) %>%
  group_by(Category, Archive_Date, Institution, Job_Type) %>%
  summarize(sum = sum(sum), .groups = "drop")

EXT_HUES <- c("#8B5E34", "#5C7A99", "#7A7A3D", "#767671", "#2E8B87",
              "#C77DA8", "#B8860B", "#6B5B95", "#4A6670", "#D97757")
BASE8 <- c("#2a78d6", "#eb6834", "#1baf7a", "#eda100", "#e87ba4", "#008300", "#4a3aa7", "#e34948")

K12_CATEGORY_COLORS_AGG <- setNames(BASE8[1:5], c(
  "Special Education", "Core Academic", "Elementary & Early Childhood",
  "Arts & Enrichment", "CTE"
))
K12_CATEGORY_COLORS_DETAIL <- setNames(c(BASE8, EXT_HUES[1:8]), c(
  "Elementary", "SpEd - General", "SpEd - Resource/LS", "Music", "Math",
  "Engl. LA", "Science", "CTE - Trades/Ag", "Language", "CTE - Biz/Family",
  "Soc. St.", "Physical Education", "Early Childhood", "Art", "Library Media",
  "Gifted and Talented"
))
HE_CATEGORY_COLORS_AGG <- setNames(BASE8[1:5], c(
  "CTE / Career-Technical", "Humanities & Social Sciences", "STEM",
  "Arts & Physical Education", "Extension/Outreach & Library"
))
HE_CATEGORY_COLORS_DETAIL <- setNames(c(BASE8, EXT_HUES), c(
  "CTE - Trades & Engineering", "Science", "CTE - Health Sciences", "CTE - Business & Computing",
  "The Arts", "Humanities", "Social Science", "Extension/Outreach", "Math",
  "History", "Education", "Culinary/Hospitality", "Physical Education",
  "Library", "Language", "Criminal Justice", "Legal", "Human Services"
))

k12_history <- read.csv("k12jobanalysis.csv", fileEncoding = "UTF-8") %>%
  validate_and_pad_schema(c("title", "Archive_Date", "location", "District", "Posting_ID"), "k12jobanalysis.csv",
                          on_missing = note_load_issue) %>%
  mutate(Archive_Date = as.Date(Archive_Date)) %>%
  latest_snapshot_per_week()
k12_new_this_week <- find_k12_new_postings(k12_history)

he_history <- read.csv("facultydata.csv", fileEncoding = "UTF-8") %>%
  validate_and_pad_schema(c("Title", "Location", "Institution", "Link", "Archive_Date", "Job_Type", "Category"), "facultydata.csv", on_missing = note_load_issue) %>%
  mutate(Archive_Date = as.Date(Archive_Date)) %>%
  latest_snapshot_per_week() %>%
  filter(Job_Type %in% c("Instructor/Teacher/Faculty", "Adjunct/Part-Time Faculty")) %>%
  mutate(Appointment = dplyr::recode(
    Job_Type,
    "Instructor/Teacher/Faculty" = "Faculty/instructor (non-adjunct)",
    "Adjunct/Part-Time Faculty" = "Adjunct/part-time faculty"
  ))

read_recent_postings <- function(f) {
  d <- tryCatch(read.csv(f, colClasses = "character", fileEncoding = "UTF-8"), error = function(e) NULL)
  if (!is.null(d) && length(unique(d$Archive_Date)) >= 2) d else NULL
}
k12_recent <- read_recent_postings("k12_recent_postings.csv")
if (!is.null(k12_recent)) k12_new_this_week <- find_k12_new_postings(k12_recent)
he_recent <- read_recent_postings("he_recent_postings.csv")
he_new_this_week <- find_he_new_postings(if (is.null(he_recent)) he_history else he_recent)

k12_current_counts <- combineddata %>% count(District, name = "CurrentCount")
k12_sample_titles <- combineddata %>%
  group_by(District) %>%
  summarize(SampleTitles = paste(head(Title, 3), collapse = "; "), .groups = "drop")
k12_weekly_new <- k12_new_this_week %>% count(District, name = "WeeklyNew")

VACANCY_RATE_MIN_FTE <- 10
IPEDS_SALARY_SOURCE_URL <- "https://educationdata.urban.org"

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

k12_teacher_current_counts <- k12_history %>%
  filter(Archive_Date == max(Archive_Date)) %>%
  count(District, name = "TeacherCurrentCount")

map_k12 <- mapdata2_k12 %>%
  left_join(k12_current_counts, by = c("Name" = "District")) %>%
  left_join(k12_sample_titles, by = c("Name" = "District")) %>%
  left_join(k12_weekly_new, by = c("Name" = "District")) %>%
  left_join(k12_teacher_current_counts, by = c("Name" = "District")) %>%
  mutate(
    CurrentCount = coalesce(CurrentCount, 0L),
    WeeklyNew = coalesce(WeeklyNew, 0L),
    SampleTitles = coalesce(SampleTitles, ""),
    Type = "K-12 District",
    FRL_Year = as.character(FRL_Year),
    Salary_Year = as.character(Salary_Year),
    Salary_Source = as.character(Salary_Source),
    TeacherCurrentCount = coalesce(TeacherCurrentCount, 0L),
    Vacancy_Rate = ifelse(!is.na(Teachers_Total_FTE) & Teachers_Total_FTE >= VACANCY_RATE_MIN_FTE,
                           TeacherCurrentCount / Teachers_Total_FTE, NA_real_),
    Vacancy_Numerator = TeacherCurrentCount, Vacancy_Denominator = Teachers_Total_FTE,
    Vacancy_Rate_Shared = FALSE,
    Faculty_Avg_Salary = NA_real_, Faculty_Avg_Salary_Professor = NA_real_, Faculty_Count = NA_real_,
    Faculty_Avg_Salary_Y1Ago = NA_real_, Faculty_Avg_Salary_Y2Ago = NA_real_,
    Salary_Note = NA_character_,
    Students_Per_Teacher = ifelse(!is.na(Teachers_Total_FTE) & Teachers_Total_FTE > 0,
                                   Enrollment / Teachers_Total_FTE, NA_real_),
    Enrollment_Change_Pct = NA_real_,
    Pell_Recipient_Share = NA_real_, Pell_Year = NA_character_
  ) %>%
  select(Name, Longitude, Latitude, Type, CurrentCount, WeeklyNew, SampleTitles,
         Link = Job_Link, Teacher_Avg_Salary, Salary_Year, Salary_Source,
         Faculty_Avg_Salary, Faculty_Avg_Salary_Professor, Faculty_Count,
         Faculty_Avg_Salary_Y1Ago, Faculty_Avg_Salary_Y2Ago, Salary_Note,
         Vacancy_Rate, Vacancy_Numerator, Vacancy_Denominator, Vacancy_Rate_Shared, County,
         Data_Coverage, Enrollment, Students_Per_Teacher, Enrollment_Change_Pct, Pell_Recipient_Share, Pell_Year,
         Median_Household_Income, Median_Gross_Rent, Mining_Employment_Share, Population_Change_Pct, ACS_Year,
         Median_Household_Income_MOE, Median_Gross_Rent_MOE, Mining_Employment_Share_MOE,
         Child_Poverty_Rate, Child_Poverty_Low, Child_Poverty_High, SAIPE_Year, Child_Poverty_Basis, Free_Reduced_Lunch_Share, FRL_Year)

he_current_counts <- ccdata %>% count(Institution = .Map_Name, name = "CurrentCount")
he_sample_titles <- ccdata %>%
  group_by(Institution = .Map_Name) %>%
  summarize(SampleTitles = paste(head(Title, 3), collapse = "; "), .groups = "drop")
he_weekly_new <- he_new_this_week %>%
  left_join(ccdata %>% distinct(Institution, Title, Location, .Map_Name) %>%
              distinct(Institution, Title, Location, .keep_all = TRUE),
            by = c("Institution", "Title", "Location")) %>%
  count(Institution = coalesce(.Map_Name, Institution), name = "WeeklyNew")
he_faculty_current_counts <- he_history %>%
  filter(Archive_Date == max(Archive_Date), Job_Type == "Instructor/Teacher/Faculty") %>%
  count(Institution, name = "FacultyCurrentCount")

map_he <- mapdata2_he %>%
  left_join(he_current_counts, by = c("Name" = "Institution")) %>%
  left_join(he_sample_titles, by = c("Name" = "Institution")) %>%
  left_join(he_weekly_new, by = c("Name" = "Institution")) %>%
  left_join(he_faculty_current_counts, by = c("Name" = "Institution")) %>%
  mutate(
    CurrentCount = coalesce(CurrentCount, 0L),
    WeeklyNew = coalesce(WeeklyNew, 0L),
    SampleTitles = coalesce(SampleTitles, ""),
    Type = "Higher Ed Institution",
    FacultyCurrentCount = coalesce(FacultyCurrentCount, 0L),
    Vacancy_Rate_Shared = FALSE,
    Vacancy_Numerator = FacultyCurrentCount,
    Vacancy_Rate = ifelse(!is.na(Faculty_Count) & Faculty_Count >= VACANCY_RATE_MIN_FTE,
                           Vacancy_Numerator / Faculty_Count, NA_real_),
    Vacancy_Denominator = Faculty_Count,
    Teacher_Avg_Salary = NA_real_,
    Salary_Source = as.character(Salary_Source),
    # NOT_READ_COVERAGE for colleges whose job boards aren't read yet (set by the pipeline, 2026-12-01).
    Data_Coverage = coalesce(as.character(Data_Coverage), "Full"),
    Students_Per_Teacher = ifelse(!is.na(Faculty_Count) & Faculty_Count > 0,
                                   Enrollment / Faculty_Count, NA_real_),
    Child_Poverty_Rate = NA_real_, Child_Poverty_Low = NA_real_, Child_Poverty_High = NA_real_, SAIPE_Year = NA_integer_,
    Child_Poverty_Basis = NA_character_, Free_Reduced_Lunch_Share = NA_real_, FRL_Year = NA_character_
  ) %>%
  select(Name, Longitude, Latitude, Type, CurrentCount, WeeklyNew, SampleTitles,
         Link, Teacher_Avg_Salary, Salary_Year, Salary_Source,
         Faculty_Avg_Salary, Faculty_Avg_Salary_Professor, Faculty_Count,
         Faculty_Avg_Salary_Y1Ago, Faculty_Avg_Salary_Y2Ago, Salary_Note,
         Vacancy_Rate, Vacancy_Numerator, Vacancy_Denominator, Vacancy_Rate_Shared, County,
         Data_Coverage, Enrollment, Students_Per_Teacher, Enrollment_Change_Pct, Pell_Recipient_Share, Pell_Year,
         Median_Household_Income, Median_Gross_Rent, Mining_Employment_Share, Population_Change_Pct, ACS_Year,
         Median_Household_Income_MOE, Median_Gross_Rent_MOE, Mining_Employment_Share_MOE,
         Child_Poverty_Rate, Child_Poverty_Low, Child_Poverty_High, SAIPE_Year, Child_Poverty_Basis, Free_Reduced_Lunch_Share, FRL_Year)

he_county_context <- bind_rows(map_k12, map_he) %>%
  filter(!is.na(County), !is.na(Median_Household_Income)) %>%
  distinct(County, .keep_all = TRUE) %>%
  select(County, Median_Household_Income, Median_Gross_Rent, Mining_Employment_Share, Population_Change_Pct, ACS_Year,
         Median_Household_Income_MOE, Median_Gross_Rent_MOE, Mining_Employment_Share_MOE)
map_he_campus <- he_campus_points %>%
  transmute(Name = .Map_Name, Campus_Of = Institution, Longitude = Campus_Longitude, Latitude = Campus_Latitude,
            County = Campus_County, Link = mapdata2_he$Link[match(Institution, mapdata2_he$Name)]) %>%
  left_join(he_current_counts, by = c("Name" = "Institution")) %>%
  left_join(he_sample_titles, by = c("Name" = "Institution")) %>%
  left_join(he_weekly_new, by = c("Name" = "Institution")) %>%
  left_join(he_county_context, by = "County") %>%
  mutate(CurrentCount = coalesce(CurrentCount, 0L), WeeklyNew = coalesce(WeeklyNew, 0L),
         SampleTitles = coalesce(SampleTitles, ""), Type = "Higher Ed Institution", Data_Coverage = "Full",
         Vacancy_Rate_Shared = FALSE,
         Campus_Note = paste0("A campus or site of ", Campus_Of, ". Its salary, vacancy and enrollment figures are on the ",
                              Campus_Of, " dot."))
he_other_site_counts <- map_he_campus %>% group_by(Campus_Of) %>% summarize(n = sum(CurrentCount), .groups = "drop")
map_he <- map_he %>%
  mutate(Campus_Of = NA_character_,
         Campus_Note = {
           n <- he_other_site_counts$n[match(Name, he_other_site_counts$Campus_Of)]
           ifelse(!is.na(n) & n > 0, paste0("Plus ", n, " opening", ifelse(n == 1, "", "s"),
                                            " at other campuses or sites (their own dots)."), NA_character_)
         }) %>%
  bind_rows(map_he_campus)

combined_map_data <- bind_rows(map_k12, map_he)

map_county_choices <- c("All Counties" = "all", setNames(
  sort(unique(na.omit(combined_map_data$County))),
  sort(unique(na.omit(combined_map_data$County)))
))

vacancy_rate_domain <- compute_vacancy_rate_domain(combined_map_data$Vacancy_Rate)
vacancy_rate_palette <- colorNumeric(palette = "YlOrRd", domain = vacancy_rate_domain, na.color = "#9e9e9e")

app_theme <- bs_theme(
  version = 5,
  preset = "shiny",
  primary = "#2a78d6",
  base_font = font_collection(font_google("Inter", local = FALSE), "system-ui", "-apple-system", "Segoe UI", "Roboto", "sans-serif"),
  "font-size-base" = "0.925rem"
)

source_dates <- tryCatch(read.csv("source_retrieved_dates.csv", stringsAsFactors = FALSE, colClasses = "character"),
                         error = function(e) data.frame(Source = character(0), Retrieved = character(0)))

usbe_salary_year <- unique(stats::na.omit(as.character(mapdata2_k12$Salary_Year)))[1]
usbe_salary_year <- usbe_salary_year[!is.na(usbe_salary_year)]
# Charters whose boards are read (a not-read charter stays on the map with its badge but has no postings).
charter_map_count <- if ("Sector" %in% names(mapdata2_k12)) {
  read <- if ("Data_Coverage" %in% names(mapdata2_k12)) !(mapdata2_k12$Data_Coverage %in% NOT_READ_COVERAGE) else TRUE
  sum(mapdata2_k12$Sector == "Charter" & read, na.rm = TRUE)
} else 0L
charter_map_note <- if (charter_map_count > 0) {
  paste0("Charter schools: ", charter_map_count,
         " readable public charter LEAs are included (from Teachers-Teachers widgets, school job pages, Paycom, BambooHR, AppliTrack, Edlio, Google Sites, and Google Docs); other charter LEAs may be added in a future update.")
} else {
  "Charter schools: readable public charter LEAs (60 configured; ~62.5% of Utah charter students) appear on the map once the next weekly update runs; other charter LEAs may be added in a future update."
}
charter_directory_note <- if (charter_map_count > 0) {
  paste0("Includes ", charter_map_count,
         " public charter LEAs with machine-readable job boards (Teachers-Teachers widgets, school job pages, Paycom, BambooHR, AppliTrack, Edlio, Google Sites, and Google Docs); other charter LEAs will be considered in a future update.")
} else {
  "Includes 60 configured public charter LEAs with machine-readable job boards (Teachers-Teachers widgets, school job pages, Paycom, BambooHR, AppliTrack, Edlio, Google Sites, and Google Docs; ~62.5% of Utah charter students) once the next weekly update runs; other charter LEAs will be considered in a future update."
}
data_sources_footer <- tags$footer(
  class = "data-sources-footer",
  tags$p(tags$strong("Data sources."), "Job postings: each employer's own job board (every posting links to it)."),
  # USBE's workbook is committed (scripts/build_usbe_teacher_salaries.R), not fetched: its school year, not a retrieval date.
  if (length(usbe_salary_year)) tags$p(paste0("Utah State Board of Education, Average Administrator and Teacher Salaries, school year ",
                                              usbe_salary_year, " (mean teacher salary by district).")),
  tags$p(
    paste0("U.S. Census Bureau: American Community Survey 5-Year Estimates", footer_retrieved("Census ACS", source_dates),
           "; Small Area Income and Poverty Estimates", footer_retrieved("Census SAIPE", source_dates), "."),
    paste0("U.S. Bureau of Labor Statistics, Occupational Employment and Wage Statistics", footer_retrieved("BLS OEWS", source_dates),
           " and Quarterly Census of Employment and Wages", footer_retrieved("BLS QCEW", source_dates), "."),
    HTML(paste0("NCES Common Core of Data", footer_retrieved("Urban CCD", source_dates), ", IPEDS", footer_retrieved("Urban IPEDS", source_dates),
                " and Federal Student Aid Title IV data", footer_retrieved("Urban FSA", source_dates), ", via Education Data Portal, Urban Institute, ",
                "under <a href=\"https://opendatacommons.org/licenses/by/1-0/\" target=\"_blank\" rel=\"noopener\">ODC Attribution License</a>."))
  ),
  tags$p(
    "This product uses the Census Bureau Data API but is not endorsed or certified by the Census Bureau.",
    "BLS.gov cannot vouch for the data or analyses derived from these data after the data have been retrieved from BLS.gov."
  ),
  built_with_edjobs()
)

ui <- page_navbar(
  id = "sidebar_tabs",
  title = tags$span(icon("graduation-cap"), " Utah Education Jobs"),
  window_title = "Utah Education Jobs",
  theme = app_theme,
  fillable = FALSE,
  footer = data_sources_footer,
  navbar_options = navbar_options(theme = "dark", bg = "#1e293b"),
  header = tags$head(
    tags$style(HTML("
    .bslib-page-navbar > .navbar .navbar-brand { font-weight: 600; font-size: 1.1rem; }
    .navbar .dropdown-header { font-size: 11px; letter-spacing: 0.08em; text-transform: uppercase; }
    h1.page-title { font-size: 1.6rem; font-weight: 600; margin: 4px 0 14px; }
    h3.page-title { font-size: 1.3rem; font-weight: 600; margin: 4px 0 8px; }
    .card { margin-bottom: 1rem; }
    .data-sources-footer { border-top: 1px solid var(--bs-border-color); margin: 24px 0 0; padding: 12px 16px 16px; font-size: 0.78rem; color: var(--bs-secondary-color); }
    .data-sources-footer p { margin: 0 0 4px; }
    .bslib-value-box .value-box-title { font-size: 0.85rem; }
    .bslib-value-box .value-box-showcase svg { max-width: 100%; height: auto; }
    .download-tile { border: 1px solid var(--bs-border-color); border-radius: 8px; padding: 14px;
                     height: 100%; display: flex; flex-direction: column; background: var(--bs-tertiary-bg); }
    .download-tile h4 { font-size: 15px; font-weight: 600; margin-top: 0; }
    .download-tile p { font-size: 12px; color: var(--bs-secondary-color); flex-grow: 1; }
    .leaflet-tooltip {
      max-width: min(800px, 92vw) !important; min-width: min(320px, 85vw) !important;
      white-space: normal !important; background-color: rgba(255,255,255,0.95);
      padding: 6px 10px; border-radius: 6px; border: 1px solid gray; font-size: 14px;
      display: inline-block; box-sizing: border-box;
    }
    @media (max-width: 767px) { .leaflet-container { height: 480px !important; } }
    .table-toolbar { display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap;
      gap: 10px; margin-bottom: 12px; background: #f8fafc; padding: 10px 14px; border-radius: 6px; border: 1px solid #e2e8f0; }
    .table-toolbar .form-group { margin-bottom: 0; }
    .trends-table-container { width: 100%; overflow-x: auto; margin-top: 10px; }
    .trends-table-container table { width: 100% !important; max-width: 980px !important; margin: 0 auto;
      border-collapse: separate; border-spacing: 0; border-radius: 6px; overflow: hidden;
      border: 1px solid #e2e8f0; background: #ffffff; font-size: 13.5px; }
    .trends-table-container th { background-color: #f8fafc !important; color: #334155; font-weight: 600; font-size: 12px;
      text-transform: uppercase; letter-spacing: 0.04em; padding: 10px 14px !important; border-bottom: 2px solid #e2e8f0 !important; }
    .trends-table-container td { padding: 8px 14px !important; border-bottom: 1px solid #f1f5f9; color: #1e293b; vertical-align: middle !important; }
    .trends-table-container tr:last-child td { border-bottom: none; }
    .trends-table-container tr:hover td { background-color: #f8fafc; }
    .dt-buttons .btn { background: transparent !important; color: var(--bs-body-color) !important;
      border: 1px solid var(--bs-border-color) !important; padding: 0.2rem 0.75rem !important; font-size: 0.8rem !important; }
    .dt-buttons .btn:hover { background: var(--bs-tertiary-bg) !important; }
    #map_filter_count .badge { white-space: normal; text-align: left; line-height: 1.4; }
    .info-pop { font-size: 0.85rem; font-weight: 500; text-decoration: none; white-space: nowrap; }
    .info-popover { --bs-popover-max-width: 420px; font-size: 0.85rem; }
    .help-popover .popover-body { max-height: 60vh; overflow-y: auto; }
    .help-pop { color: var(--bs-secondary-color); font-size: 0.95rem; text-decoration: none; }
    .help-pop:hover, .help-pop:focus { color: var(--bs-primary); }
    .help-columns dt { font-weight: 600; margin-top: 4px; }
    .help-columns dd { margin: 0 0 2px; }
    .map-chips { margin-top: -8px; font-size: 12px; color: #64748b; line-height: 1.9; }
    .map-chips a { margin-right: 8px; font-weight: 500; }
    .bslib-sidebar-layout > .sidebar .form-group { margin-bottom: 0.75rem; }
    .page-sidebar { border: none; --_sidebar-bg: transparent; }
    @media (max-width: 575.98px) {
      .bslib-sidebar-layout.sidebar-collapsed > .collapse-toggle { width: auto; padding: 4px 10px; border: 1px solid var(--bs-border-color); border-radius: 6px; }
      .bslib-sidebar-layout.sidebar-collapsed > .collapse-toggle::after { content: 'Filters'; margin-left: 6px; font-size: 0.9rem; }
      #top_k12_job_types th:nth-child(3), #top_k12_job_types td:nth-child(3),
      #top_he_job_types th:nth-child(3), #top_he_job_types td:nth-child(3) { display: none; }
    }
  ")),
    tags$script(HTML("
    $(document).on('shown.bs.tab', function() {
      if ($.fn.dataTable) $.fn.dataTable.tables({ visible: true, api: true }).columns.adjust();
      var menu = document.querySelector('.navbar-collapse.show');
      if (menu && window.bootstrap) bootstrap.Collapse.getOrCreateInstance(menu).hide();
    });
  "))
  ),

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
    jobs_tab_panel("k12", pay_note = list(POSTED_LISTED_NOTE, paste0("Posted Pay is the pay the job posting itself states (hourly, daily, annual, or a season stipend, as written); blank where the posting gives no figure. ",
        "Typical pay (BLS est.) fills in where the posting states none: the Bureau of Labor Statistics' ",
        if (!is.na(oews_year)) paste0("May ", oews_year, " ") else "",
        "median pay for that role in the posting's region (OEWS, all employers, not just schools), so treat it as a regional estimate, not this job's offer."))),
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
                paste0("Every teaching posting across updates", rows_phrase(download_rows("k12jobanalysis.csv")),
                       ", with subject categories. Teaching jobs only.")),
      data_tile("download_spells",
                "Each posting's first and last week on the boards this dashboard tracks, with NCES LEAID, days listed, and subject flags."),
      data_tile("download_district_benchmarks",
                "District profiles: NCES LEAID, USBE mean teacher salary, NCES teacher FTE & enrollment, student-to-teacher ratios, and Census poverty/rent.",
                heading = "District Benchmarks",
                sources = "Utah State Board of Education; NCES Common Core of Data (via the Urban Institute); Census American Community Survey 5-year estimates and SAIPE."),
      data_tile("download_history_he",
                paste0("Every faculty and adjunct posting across updates", rows_phrase(download_rows("facultydata.csv")), ".")),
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
    district_spec = DISTRICT_SPEC
  )
}

shinyApp(ui, server)
