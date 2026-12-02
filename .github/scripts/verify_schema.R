# Blocking schema-drift check, run right after sanity_check.R (before anything gets committed) -- see
# schema_check.R's header for why this has to be a hard gate. The check is edjobs::check_app_schemas();
# the required columns are this state's REQUIRED_SCHEMAS / REQUIRED_SCHEMAS_XLSX (plus any OPTIONAL_SCHEMAS
# files already present on disk).
source("state_config.R")
source("schema_check.R")
present_optional <- OPTIONAL_SCHEMAS[file.exists(file.path(current_state_config()$app_dir, names(OPTIONAL_SCHEMAS)))]
check_app_schemas(c(REQUIRED_SCHEMAS, present_optional), REQUIRED_SCHEMAS_XLSX)
