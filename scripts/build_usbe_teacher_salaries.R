# Builds usbe_teacher_salaries.csv: each LEA's mean teacher salary from USBE's "Average Administrator and
# Teacher Salaries" workbook (Decision 5, Mike 2026-12-01; extended to charters under Option A). Ut_ED_Jobs.Rmd
# joins it into salarymap2.csv every run; the app uses it as the LEA figure and, for a teaching posting with no
# posted pay, as its pay fallback.
# Yearly update: download the new workbook from https://schools.utah.gov/datastatistics/reports into reference/usbe/,
# point `src` at it, rerun from the repo root, and commit both files.
suppressMessages(library(readxl))

src <- "reference/usbe/2025AverageAdministratorTeacherSalaries.xlsx"
title <- as.character(read_excel(src, sheet = "Sheet1", col_names = FALSE)[[1]][1])
school_year <- regmatches(title, regexpr("\\d{4}-\\d{2}$", title))
if (length(school_year) != 1) stop("can't read the school year from the title: ", title)

lea <- read_excel(src, sheet = "LEA", skip = 1)
expected <- c("LEA Type", "Local Education Agency (LEA)", "Mean Teacher Salary in Dollars")
if (!all(expected %in% names(lea))) stop("the LEA sheet's columns changed: ", paste(names(lea), collapse = " | "))
lea <- lea[lea$`LEA Type` %in% c("District", "Charter"), ]

registry <- utils::read.csv("k12_district_registry.csv", colClasses = "character")
key <- function(x) tolower(gsub("\\.", "", sub(" (School )?District$", "", trimws(x))))
renamed <- c("salt lake" = "salt lake city")   # USBE's "Salt Lake District" is the registry's Salt Lake City SD
lea_key <- key(lea$`Local Education Agency (LEA)`)
lea_key <- ifelse(lea_key %in% names(renamed), renamed[lea_key], lea_key)

# All 41 USBE districts must match the registry, and every Charter row in the registry must match USBE.
dist_keys <- lea_key[lea$`LEA Type` == "District"]
unmatched <- setdiff(dist_keys, key(registry$District))
if (length(unmatched)) stop("USBE districts not in the registry: ", paste(unmatched, collapse = "; "))
if ("Sector" %in% names(registry)) {
  # Charters the 2024-25 workbook leaves out (checked 2026-12-07): no USBE figure, so no teacher-pay fallback.
  not_in_usbe <- key(c("Mana Academy Charter School"))
  missing_charters <- setdiff(setdiff(key(registry$District[registry$Sector == "Charter"]), lea_key), not_in_usbe)
  if (length(missing_charters)) stop("Registry charters not in USBE table: ", paste(missing_charters, collapse = "; "))
}

i <- match(key(registry$District), lea_key)
out <- data.frame(
  District = registry$District,
  Teacher_Avg_Salary = round(as.numeric(lea$`Mean Teacher Salary in Dollars`[i]), 2),
  Salary_Year = ifelse(is.na(i), NA_character_, school_year),
  Salary_Source = ifelse(is.na(i), NA_character_,
                         "Utah State Board of Education, Average Administrator and Teacher Salaries (mean teacher salary)"),
  stringsAsFactors = FALSE
)
utils::write.csv(out, "usbe_teacher_salaries.csv", row.names = FALSE, na = "")
message("usbe_teacher_salaries.csv: ", sum(!is.na(out$Teacher_Avg_Salary)), " of ", nrow(out),
        " districts with a ", school_year, " mean teacher salary; none: ",
        paste(out$District[is.na(out$Teacher_Avg_Salary)], collapse = "; "))
