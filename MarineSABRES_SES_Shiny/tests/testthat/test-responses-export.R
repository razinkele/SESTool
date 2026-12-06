# The "responses" data-export component (found while triaging the WP3 review,
# March 2026): it read data$responses, which the app never stores, so the
# exported file never had the response measures in it.

library(testthat)

test_that("responses export takes the register the Response module saves", {
  measures <- data.frame(ResponseID = c("R1", "R2"), Name = c("MPA", "Quota"),
                         stringsAsFactors = FALSE)
  milestones <- data.frame(ResponseID = "R1", Milestone = "Consultation",
                           stringsAsFactors = FALSE)
  data <- list(data = list(response_measures = list(
    measures = measures, impacts = data.frame(ResponseID = character()),
    milestones = milestones, counter = 2)))
  out <- response_export_components(data)
  expect_named(out, c("response_measures", "response_milestones"))
  expect_equal(out$response_measures$Name, c("MPA", "Quota"))
})

test_that("responses export is empty when no measures were entered", {
  expect_length(response_export_components(list(data = list())), 0)
  expect_length(response_export_components(list(data = list(responses = data.frame(x = 1)))), 0)
})

test_that("both export paths use the helper, not data$responses", {
  root <- normalizePath(file.path(getwd(), "..", ".."))
  for (f in c("modules/export_reports_module.R", "server/export_handlers.R")) {
    src <- paste(readLines(file.path(root, f), warn = FALSE), collapse = "\n")
    expect_false(grepl("data$data$responses", src, fixed = TRUE), label = f)
    expect_true(grepl("response_export_components(data)", src, fixed = TRUE), label = f)
  }
})

test_that("an Excel export of the responses component has the measures sheet", {
  skip_if_not_installed("openxlsx")
  data <- list(data = list(response_measures = list(
    measures = data.frame(ResponseID = "R1", Name = "MPA", stringsAsFactors = FALSE))))
  f <- tempfile(fileext = ".xlsx"); on.exit(unlink(f))
  write_data_export(response_export_components(data), "Excel (.xlsx)", f)
  expect_equal(openxlsx::getSheetNames(f), "response_measures")
  expect_equal(openxlsx::read.xlsx(f, "response_measures")$Name, "MPA")
})

test_that("responses export survives a project saved and loaded (JSON and RDS)", {
  data <- list(data = list(response_measures = list(
    measures = data.frame(ID = c("R1", "R2"), Name = c("MPA", "Quota"), stringsAsFactors = FALSE),
    impacts = data.frame(ResponseID = "R1", ProblemType = "Pressure", stringsAsFactors = FALSE),
    milestones = data.frame(ResponseID = character(), Milestone = character()),
    counter = 2)))
  # JSON: project_io.R loads with fromJSON(simplifyVector = TRUE)
  js <- jsonlite::fromJSON(jsonlite::toJSON(data, auto_unbox = TRUE), simplifyVector = TRUE)
  out <- response_export_components(js)
  expect_equal(out$response_measures$Name, c("MPA", "Quota"))
  expect_equal(out$response_impacts$ProblemType, "Pressure")
  expect_null(out$response_milestones)
  # a register saved as a list of rows (older JSON) still exports
  rows <- list(data = list(response_measures = list(
    measures = list(list(ID = "R1", Name = "MPA"), list(ID = "R2", Name = "Quota")))))
  expect_equal(response_export_components(rows)$response_measures$Name, c("MPA", "Quota"))
  # RDS
  f <- tempfile(fileext = ".rds"); on.exit(unlink(f)); saveRDS(data, f)
  expect_equal(response_export_components(readRDS(f))$response_measures$Name, c("MPA", "Quota"))
})
