# Schema-drift guard for every dataset Ut_Ed_Jobs/app.R reads by name.
#
# Validated by .github/scripts/verify_schema.R on every weekly run (via edjobs::check_app_schemas())
# before any data commit, and by tests/testthat/test-schema-check.R on every PR.
#
# REQUIRED_SCHEMAS lists the datasets Utah's pipeline always writes today; OPTIONAL_SCHEMAS lists
# files app.R reads conditionally (with file.exists()/tryCatch) that aren't built on the first run
# yet (spells, first-seen table, IPEDS staff salaries, data dictionary) and are checked whenever
# present on disk.
suppressMessages(library(edjobs))

REQUIRED_SCHEMAS <- list(
  "combinedclean.csv" = c("title", "date_posted", "position", "location", "url", "Posting_ID",
                          "District", "Close_Date", "Pay_Min", "Pay_Max", "Pay_Unit", "Pay_Text",
                          "Est_Pay", "Est_Pay_Unit", "Est_Occupation", "Est_Area", "Est_Year", "Role_Hint"),
  "k12jobanalysis.csv" = c("title", "Archive_Date", "location", "Posting_ID", "District"),
  "k12_recent_postings.csv" = c("Archive_Date", "Posting_ID", "title", "location", "District"),
  "allsum.csv" = c("Broad_Category", "Archive_Date", "District", "sum"),
  "allnow.csv" = c("Broad_Category", "Sum", "District"),
  "k12_district_weekly_totals.csv" = c("District", "Archive_Date", "n", "n_not_marked"),
  "k12_jobtype_weekly_totals.csv" = c("Job_Type", "Archive_Date", "n", "n_not_marked"),
  "salarymap2.csv" = c("District", "NCES_LEAID", "County", "Latitude", "Longitude", "Job_Link",
                        "Data_Coverage", "Teacher_Avg_Salary", "Salary_Year", "Salary_Source",
                        "Teachers_Total_FTE", "Enrollment", "Free_Reduced_Lunch_Share", "FRL_Year",
                        "Median_Household_Income", "Median_Gross_Rent", "Mining_Employment_Share",
                        "Population_Change_Pct", "ACS_Year", "Median_Household_Income_MOE",
                        "Median_Gross_Rent_MOE", "Mining_Employment_Share_MOE",
                        "Child_Poverty_Rate", "SAIPE_Year", "Child_Poverty_Low", "Child_Poverty_High"),
  "facultydata.csv" = c("Title", "Location", "Institution", "Link", "Archive_Date", "Job_Type", "Category"),
  "he_recent_postings.csv" = c("Archive_Date", "Title", "Location", "Institution"),
  "allsum_he.csv" = c("Category", "Archive_Date", "Institution", "Job_Type", "sum"),
  "allnow_he.csv" = c("Category", "Job_Type", "Sum", "Institution"),
  "he_institution_weekly_totals.csv" = c("Institution", "Archive_Date", "n", "n_not_marked"),
  "he_jobtype_weekly_totals.csv" = c("Job_Type", "Archive_Date", "n", "n_not_marked"),
  "salarymap.csv" = c("Name", "County", "Longitude", "Latitude", "Link",
                       "Faculty_Avg_Salary", "Faculty_Avg_Salary_Professor", "Faculty_Count",
                       "Salary_Year", "Salary_Source", "Faculty_Avg_Salary_Y1Ago", "Faculty_Avg_Salary_Y2Ago",
                       "Enrollment", "Enrollment_Year", "Enrollment_Change_Pct",
                       "Pell_Recipient_Share", "Pell_Year",
                       "Median_Household_Income", "Median_Gross_Rent", "Mining_Employment_Share",
                       "Population_Change_Pct", "ACS_Year",
                       "Median_Household_Income_MOE", "Median_Gross_Rent_MOE",
                       "Mining_Employment_Share_MOE", "Data_Coverage"),
  "qcew_county_school_pay.csv" = c("County", "Avg_Annual_Pay", "Year"),
  "source_retrieved_dates.csv" = c("Source", "Retrieved"),
  "oews_role_wages.csv" = c("Area_Code", "Area_Name", "SOC", "Occupation", "Annual_Median", "Hourly_Median", "Year")
)

OPTIONAL_SCHEMAS <- list(
  "posting_first_seen.csv" = c("Segment", "Key", "First_Seen", "Left_Censored"),
  "data_dictionary.csv" = c("Dataset", "File_Name", "Column_Name", "Data_Type", "Primary_Authority", "Definition"),
  "job_duration_spells.csv" = c("District", "Title", "Category", "Broad_Category", "Position",
                                "First_Seen_Date", "Last_Seen_Date", "Weeks_Observed", "Estimated_Days_Open", "Status"),
  "he_job_duration_spells.csv" = c("Institution", "Title", "Category", "Job_Type",
                                   "First_Seen_Date", "Last_Seen_Date", "Weeks_Observed", "Estimated_Days_Open", "Status"),
  "ipeds_staff_salaries.csv" = c("IPEDS_UNITID", "Staff_Category", "Category_Label", "Avg_Salary", "Year")
)

REQUIRED_SCHEMAS_XLSX <- list(
  "hedata.xlsx" = c("Title", "Location", "Posted_Date", "Institution", "Link", "Close_Date",
                    "Pay_Min", "Pay_Max", "Pay_Unit", "Pay_Text", "Archive_Date",
                    "Campus_Town", "Campus_County", "Campus_Latitude", "Campus_Longitude", "Place_Basis")
)
