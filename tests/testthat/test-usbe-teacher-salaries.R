test_that("usbe_teacher_salaries.csv covers the registry's districts, in a plausible band, one school year", {
  usbe <- utils::read.csv(here::here("usbe_teacher_salaries.csv"), stringsAsFactors = FALSE,
                          colClasses = c(Salary_Year = "character"))
  registry <- read_k12_registry()
  expect_setequal(usbe$District, registry$District)
  has <- !is.na(usbe$Teacher_Avg_Salary)
  expect_gte(sum(has), 110)   # 41 districts + USDB (under Charter in USBE) + 68 of the 69 charters (Mana: not in USBE 2024-25)
  expect_true(all(usbe$Teacher_Avg_Salary[has] > 30000 & usbe$Teacher_Avg_Salary[has] < 150000))
  expect_equal(length(unique(usbe$Salary_Year[has])), 1)
  expect_match(usbe$Salary_Year[has][1], "^\\d{4}-\\d{2}$")
  expect_true(all(is.na(usbe$Salary_Year[!has]) | usbe$Salary_Year[!has] == ""))
  expect_true(all(nzchar(usbe$Salary_Source[has])))
})

test_that("the committed CSV is what scripts/build_usbe_teacher_salaries.R makes from the committed workbook", {
  tmp <- tempfile("usbe"); dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  dir.create(file.path(tmp, "reference", "usbe"), recursive = TRUE)
  file.copy(Sys.glob(here::here("reference", "usbe", "*.xlsx")), file.path(tmp, "reference", "usbe"))
  file.copy(here::here("k12_district_registry.csv"), tmp)
  old <- setwd(tmp); on.exit(setwd(old), add = TRUE)
  suppressMessages(source(here::here("scripts", "build_usbe_teacher_salaries.R"), local = new.env()))
  expect_identical(readLines(file.path(tmp, "usbe_teacher_salaries.csv")), readLines(here::here("usbe_teacher_salaries.csv")))
})
