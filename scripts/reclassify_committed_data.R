#!/usr/bin/env Rscript
# scripts/reclassify_committed_data.R
#
# In an edjobs pin PR whose new version changes the classifier (or the posted-pay rules), brings the committed data in
# line with it, so the pin ships with its data (test-weekly-data-quality.R fails until every committed bucket equals
# what the pinned classifier gives its title). Utah's version of MT/WY's script of the same name; the rebuild is
# scripts/rebuild_history_from_archive.R (edjobs builders only).
#
# Two passes:
#   1. Guard: the previous pin (--base, default origin/main's EDJOBS_VERSION), installed with pak into a temporary
#      library, rebuilds the eleven files from the raw archives in a child process and must reproduce the committed
#      files exactly. If it doesn't, the rebuild has drifted from the weekly run and writing it would change more than
#      the classification; the script stops.
#   2. The installed edjobs (must be EDJOBS_VERSION, the new pin) rebuilds them; the script reports what moved and,
#      with --apply, writes the files that change, keeping the committed row order and formats so the diff shows only
#      what moved.
# Raw archives are never modified.
#
# Usage (repo root, EDJOBS_VERSION already bumped, the new edjobs installed with pak):
#   Rscript scripts/reclassify_committed_data.R            # dry run: report only
#   Rscript scripts/reclassify_committed_data.R --apply    # write
#   ... --base 0.150.0   the previous pin, if not origin/main's
#   ... --skip-guard     only if the guard's difference is understood and wanted

suppressPackageStartupMessages(library(edjobs))
args <- commandArgs(trailingOnly = TRUE)
apply_changes <- "--apply" %in% args
skip_guard <- "--skip-guard" %in% args
arg_value <- function(flag) { i <- match(flag, args); if (is.na(i) || i == length(args)) NULL else args[i + 1] }
source("state_config.R")
app <- current_state_config()$app_dir
pinned <- trimws(readLines("EDJOBS_VERSION", warn = FALSE)[1])
if (as.character(utils::packageVersion("edjobs")) != pinned) {
  stop("Install the pinned edjobs first (EDJOBS_VERSION ", pinned, ", installed ", utils::packageVersion("edjobs"),
       "): pak::pak(\"bostickmike/edjobs@v", pinned, "\")")
}
base <- arg_value("--base")
if (is.null(base)) base <- trimws(system2("git", c("show", "origin/main:EDJOBS_VERSION"), stdout = TRUE)[1])

files <- c("combinedclean.csv", "k12jobanalysis.csv", "allsum.csv", "allnow.csv", "k12_district_weekly_totals.csv",
           "k12_jobtype_weekly_totals.csv", "facultydata.csv", "allsum_he.csv", "allnow_he.csv",
           "he_institution_weekly_totals.csv", "he_jobtype_weekly_totals.csv")
committed <- lapply(setNames(nm = files), function(f) read.csv(file.path(app, f), colClasses = "character", check.names = FALSE))
parity <- function(rebuilt) do.call(rbind, lapply(files, function(f) rebuild_parity_row(f, committed[[f]], rebuilt[[f]])))
differs <- function(p) nzchar(p$Missing_Cols) | nzchar(p$Extra_Cols) | p$Only_Committed > 0 | p$Only_Rebuilt > 0
rebuild_in_child <- function(lib = NULL) {
  rds <- tempfile(fileext = ".rds")
  env <- if (is.null(lib)) character(0) else paste0("R_LIBS=", shQuote(paste(c(lib, .libPaths()), collapse = ":")))
  if (system2("Rscript", c("scripts/rebuild_history_from_archive.R", "--rds", rds), env = env, stdout = FALSE, stderr = FALSE) != 0) {
    stop("scripts/rebuild_history_from_archive.R failed; run it by hand to see why.")
  }
  readRDS(rds)
}

# ---- 1. guard: the previous pin must reproduce the committed data ----
if (!skip_guard) {
  if (identical(base, pinned)) stop("--base is the pinned version (", pinned, "); pass the previous pin with --base")
  lib <- tempfile("edjobs-base-lib"); dir.create(lib)
  cat("Guard: installing edjobs ", base, " into a temporary library and rebuilding with it...\n", sep = "")
  suppressMessages(pak::pkg_install(paste0("bostickmike/edjobs@v", base), lib = lib, ask = FALSE, upgrade = FALSE, dependencies = NA))
  g <- parity(rebuild_in_child(lib))
  if (any(differs(g))) {
    print(g[differs(g), c("File", "Committed_Rows", "Rebuilt_Rows", "Missing_Cols", "Extra_Cols", "Only_Committed", "Only_Rebuilt")],
          row.names = FALSE)
    cat(paste(g$File[differs(g)], substr(g$Example[differs(g)], 1, 400), sep = ": ", collapse = "\n"), "\n")
    stop("The rebuild with edjobs ", base, " doesn't reproduce the committed data, so writing a rebuild would change more ",
         "than the classification. Find out why first; --skip-guard overrides.")
  }
  cat("Guard passed: all", length(files), "files reproduced with edjobs", base, "\n\n")
} else {
  cat("--skip-guard: not checking that the previous pin reproduces the committed data.\n\n")
}

# ---- 2. rebuild with the pinned edjobs, and say what moved ----
cat("Rebuilding with edjobs ", pinned, "...\n", sep = "")
rebuilt <- rebuild_in_child()
p <- parity(rebuilt)

moves <- function(label, old, new, key_cols, cols) {
  m <- merge(old[, c(key_cols, cols)], as.data.frame(lapply(as.data.frame(new)[, c(key_cols, cols)], as.character)),
             by = key_cols, suffixes = c(".old", ".new"))
  for (col in cols) {
    a <- m[[paste0(col, ".old")]]; b <- m[[paste0(col, ".new")]]
    ch <- (is.na(a) != is.na(b)) | (!is.na(a) & !is.na(b) & a != b)
    if (!any(ch)) next
    x <- as.data.frame(dplyr::count(data.frame(from = a[ch], to = b[ch]), from, to, sort = TRUE))
    cat(sprintf("  %s %s: %d rows changed\n", label, col, sum(ch)))
    for (i in seq_len(min(nrow(x), 15))) cat(sprintf("    %4d  %s -> %s\n", x$n[i], x$from[i], x$to[i]))
  }
}
cat("\nWhat moved:\n")
moves("combinedclean.csv", committed[["combinedclean.csv"]], rebuilt[["combinedclean.csv"]], c("Posting_ID", "Archive_Date"), "position")
moves("k12jobanalysis.csv", committed[["k12jobanalysis.csv"]], rebuilt[["k12jobanalysis.csv"]], c("Posting_ID", "Archive_Date"),
      c("Category", "Broad_Category"))
moves("facultydata.csv", committed[["facultydata.csv"]], rebuilt[["facultydata.csv"]], c("Link", "Title", "Archive_Date", "Institution"),
      c("Job_Type", "Category"))
key <- function(d, cols) do.call(paste, c(lapply(as.data.frame(d)[cols], as.character), sep = "\u001f"))
for (f in c("k12jobanalysis.csv", "facultydata.csv")) {
  cols <- if (f == "k12jobanalysis.csv") c("Posting_ID", "Archive_Date") else c("Link", "Title", "Archive_Date", "Institution")
  a <- key(committed[[f]], cols); b <- key(rebuilt[[f]], cols)
  cat(sprintf("  %s: %d rows leave, %d rows enter (%d -> %d)\n", f, sum(!a %in% b), sum(!b %in% a), length(a), length(b)))
}
cat("\nFiles that change:\n")
print(p[differs(p), c("File", "Committed_Rows", "Rebuilt_Rows", "Only_Committed", "Only_Rebuilt")], row.names = FALSE)
if (!any(differs(p))) {
  cat("Nothing to write: the committed data already matches edjobs ", pinned, ".\n", sep = "")
  quit(save = "no", status = 0)
}

# Written in the committed file's own row order and formats (MT's in_committed_order()): a row keeps its committed
# position when its identity matches, a new row goes after the last committed row of its week, and a committed row
# keeps its own text wherever the rebuild differs only in what the parity check ignores (NA vs "", \r\n vs \n).
ROW_IDENTITY <- list(
  "combinedclean.csv" = c("Posting_ID", "Archive_Date"), "k12jobanalysis.csv" = c("Posting_ID", "Archive_Date"),
  "allsum.csv" = c("Broad_Category", "Archive_Date", "District"), "allnow.csv" = c("Broad_Category", "District"),
  "k12_district_weekly_totals.csv" = c("District", "Archive_Date"),
  "k12_jobtype_weekly_totals.csv" = c("Job_Type", "Archive_Date"),
  "facultydata.csv" = c("Title", "Link", "Archive_Date", "Institution"),
  "allsum_he.csv" = c("Category", "Archive_Date", "Institution", "Job_Type"),
  "allnow_he.csv" = c("Category", "Job_Type", "Institution"),
  "he_institution_weekly_totals.csv" = c("Institution", "Archive_Date"),
  "he_jobtype_weekly_totals.csv" = c("Job_Type", "Archive_Date"))
in_committed_order <- function(new, old, id_cols) {
  new <- as.data.frame(new, stringsAsFactors = FALSE)
  new[] <- lapply(new, function(x) gsub("\r\n", "\n", if (inherits(x, "Date")) format(x) else as.character(x), fixed = TRUE))
  k <- function(d) {
    base <- do.call(paste, c(lapply(d[id_cols], as.character), sep = "\u001f"))
    paste(base, stats::ave(seq_along(base), base, FUN = seq_along))   # repeated identities stay distinct
  }
  pos <- match(k(new), k(old))
  same <- function(a, b) {
    norm <- function(x) { x <- gsub("\r\n", "\n", x, fixed = TRUE); x[is.na(x) | x == ""] <- "<NA>"; x }
    norm(a) == norm(b)
  }
  hit <- which(!is.na(pos))
  for (col in intersect(names(new), names(old))) {
    keep <- hit[same(new[[col]][hit], old[[col]][pos[hit]])]
    new[[col]][keep] <- old[[col]][pos[keep]]
  }
  if ("Archive_Date" %in% id_cols) {
    last_of_week <- tapply(seq_len(nrow(old)), old$Archive_Date, max)
    pos[is.na(pos)] <- unname(last_of_week[new$Archive_Date[is.na(pos)]]) + 0.5
  }
  pos[is.na(pos)] <- Inf
  new[order(pos, seq_along(pos)), c(names(old)[names(old) %in% names(new)], setdiff(names(new), names(old))), drop = FALSE]
}

if (!apply_changes) {
  cat("\nDry run: nothing written. Rerun with --apply to write these files.\n")
} else {
  for (f in p$File[differs(p)]) {
    write_csv_keep_quoting(in_committed_order(rebuilt[[f]], committed[[f]], ROW_IDENTITY[[f]]), file.path(app, f))
  }
  cat("\nWritten:", paste(p$File[differs(p)], collapse = ", "), "\n")
  cat("Run testthat::test_dir('tests/testthat') and commit the pin with its data.\n")
}
