#!/usr/bin/env Rscript
# scripts/rebuild_history_from_archive.R
#
# Rebuilds Utah's accumulated K-12 and higher-ed datasets from the raw archives (Archivek12_Data/combined_*.csv,
# Archived_HE_Data/hedata_*.xlsx), every run at once, with the edjobs builders the weekly run uses one run at a
# time (build_k12() -> build_k12_combinedclean() + write_k12_history(); run_he() -> finish_he_rows() +
# write_he_history()). Only edjobs exports and state_config.R are used, so the same file works for any state built
# on edjobs without state-local helpers (MT/WY have their own versions, which call their state-local code).
#
# Uses:
#   1. scripts/reclassify_committed_data.R: after an edjobs pin that changes the classifier, the committed history
#      files are rebuilt with the new classifier (first checking that the old pin reproduces them).
#   2. Disaster recovery: Rscript scripts/rebuild_history_from_archive.R --write overwrites the files.
#   3. Rscript scripts/rebuild_history_from_archive.R --rds <path> saves the rebuilt tables (a list named by file)
#      without writing, so another process (for example one with a different edjobs installed) can compare them.
#      The command line is edjobs rebuild_history_main() (0.179.0), the same entry every state has.
#
# Raw archives are never modified. Run from the repo root.

suppressPackageStartupMessages({ library(dplyr); library(edjobs) })
source("state_config.R")

# K-12: each archived run read back as text, its stale board ads left out, then the combinedclean step the weekly
# build runs on that run's rows (counted_archive_rows(), then distinct(), as build_k12() does).
rebuild_k12_history_from_archive <- function(config = current_state_config(), registry = read_k12_registry()) {
  k12 <- config$k12
  files <- sort(list.files(k12$archive_dir, pattern = "^combined_.*\\.csv$", full.names = TRUE))
  if (!length(files)) stop("rebuild_k12_history_from_archive(): no archives in ", k12$archive_dir)
  if (!is.null(k12$combinedclean)) stop("rebuild_k12_history_from_archive(): a custom k12$combinedclean isn't supported yet")
  wages <- utils::read.csv(file.path(config$app_dir, "oews_role_wages.csv"), stringsAsFactors = FALSE,
                           colClasses = c(Area_Code = "character", SOC = "character", Year = "character"))
  abbr <- datasets::state.abb[match(config$state, datasets::state.name)]
  runs <- lapply(files, function(f) {
    run_date <- as.Date(sub("^combined_(.*)\\.csv$", "\\1", basename(f)))
    df <- utils::read.csv(f, stringsAsFactors = FALSE, check.names = FALSE, na.strings = "NA")
    df$Archive_Date <- as.Date(df$Archive_Date)
    if ("date_posted" %in% names(df)) df$date_posted <- as.Date(df$date_posted)
    counted <- dplyr::distinct(counted_archive_rows(df, run_date, feed_label = config$feed$label))
    build_k12_combinedclean(counted, wages, registry[c("District", "County")], state = abbr)
  })
  cc <- dplyr::bind_rows(runs)
  # The weekly run marks undated postings on a board unchanged for 8+ weeks (edjobs add_board_unchanged_since(), in
  # build_k12()); the rebuild does the same to the latest run, so combinedclean.csv rebuilds exactly (2026-12-09).
  c(list(combinedclean = add_board_unchanged_since(runs[[length(runs)]], k12$archive_dir)),
    build_k12_history(cc, id_col = k12$history_id_col))
}

# Higher ed: each archived run's rows as run_he() finishes them (finish_he_rows(), the state's after_finish,
# canonical institution names), then build_he_history() over every run.
rebuild_he_history_from_archive <- function(config = current_state_config()) {
  he <- if (is.null(config$he)) he_config() else config$he
  files <- sort(list.files(he$archive_dir, pattern = "^hedata_.*\\.xlsx$", full.names = TRUE))
  if (!length(files)) stop("rebuild_he_history_from_archive(): no archives in ", he$archive_dir)
  runs <- lapply(files, function(f) {
    # trim_ws = FALSE: titles as scraped (trailing spaces kept, as run_he() writes them).
    out <- finish_he_rows(as.data.frame(readxl::read_xlsx(f, trim_ws = FALSE)), config$app_dir, he$canonicalize)
    if (!is.null(he$after_finish)) out <- he$after_finish(out)
    out$Archive_Date <- as.Date(out$Archive_Date)
    out$Institution <- he$canonicalize(out$Institution)
    out
  })
  build_he_history(dplyr::bind_rows(runs))
}

rebuild_history_main(function() committed_history_files(rebuild_k12_history_from_archive(), rebuild_he_history_from_archive()),
                     app_dir = current_state_config()$app_dir)
