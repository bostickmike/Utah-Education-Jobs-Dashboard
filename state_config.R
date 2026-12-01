# Utah's state configuration for edjobs (drawn from edjobs/inst/toystate/state_config.R).
library(edjobs)

UT_K12_CONFIG <- k12_config(
  platforms = list(applitrack = "AppliTrack", schoolspring = "SchoolSpring", tylerportico = "TylerPortico",
                   redrover = "RedRoverK12"),
  expected_cols = list(
    AppliTrack = c("title", "position", "position2", "date_posted", "location", "closing_date"),
    SchoolSpring = c("Title", "Location", "Posted_Date", "Posting_ID", "Link"),
    # Juab (edjobs 0.125.0): employeeaccess.tylerapp.com, posted pay from salaryRange.
    TylerPortico = c("Title", "Location", "Posted_Date", "Link"),
    # Cache and Logan (2026-12-01): api.redroverk12.com; Platform_Key is the board's numeric org id.
    RedRoverK12 = c("Title", "Location", "Posted_Date", "Posting_ID", "Link")
  ),
  after = list(SchoolSpring = function(df, row) if ("Link" %in% names(df)) add_schoolspring_details(df) else df),
  fill_locations = TRUE,
  refresh_endings = TRUE,
  history_id_col = "Posting_ID"
)

UT_HE_CONFIG <- he_config(
  platforms = list(peopleadmin = "PeopleAdmin", neogov = "Neogov"),
  places = normalizePath(if (file.exists("places.csv")) "places.csv" else here::here("places.csv"))
)

set_state_config(state_config(
  state = "Utah",
  fips = "49",
  app_dir = "Ut_Ed_Jobs",
  timezone = "America/Denver",
  county_suffix = ", Utah",
  oews_areas = normalizePath(if (file.exists("oews_areas.csv")) "oews_areas.csv" else here::here("oews_areas.csv")),
  feed = NULL,
  k12 = UT_K12_CONFIG,
  he = UT_HE_CONFIG,
  scraper_sources = list(
    scraper_registry(read_k12_registry, "District", "k12_district_registry.csv", specs = scraper_specs()),
    scraper_registry(read_he_registry, "Institution", "he_institution_registry.csv", specs = scraper_specs())
  )
))
