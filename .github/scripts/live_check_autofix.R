# Live check for scraper-fix PRs (pr-tests.yml): re-runs the scraper the PR's linked auto-fix issue names against the
# live site with the PR's code, writes /tmp/live_check.md (posted as a PR comment) and exits non-zero only on the
# failures edjobs::summarize_live_check() defines. edjobs::live_check_autofix_step(); a PR with no linked auto-fix
# issue is not applicable. Utah has no scraper files of its own: every board is read by edjobs through the
# registries and state_config.R's specs.
suppressMessages({ library(httr2); library(rvest); library(dplyr); library(chromote) })
library(edjobs)
source("state_config.R")
quit(status = if (live_check_autofix_step()) 0 else 1)
