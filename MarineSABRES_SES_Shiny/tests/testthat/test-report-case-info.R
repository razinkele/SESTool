# tests/testthat/test-report-case-info.R
library(testthat)
library(shiny)

source_for_test(c("functions/report_generation.R", "modules/prepare_report_module.R"))
# helper-stubs.R defines a stub generate_report_content() that shadows the
# real one sourced into .GlobalEnv
real_generate_report_content <- get("generate_report_content", envir = .GlobalEnv)

report_project <- function() {
  list(data = list(
    isa_data = list(
      drivers = data.frame(id = "D001", name = "Food demand", description = "", stringsAsFactors = FALSE),
      activities = data.frame(id = "A001", name = "Trawling", description = "", stringsAsFactors = FALSE)
    ),
    cld = list(
      nodes = data.frame(id = c("D_1", "A_1"), label = c("Food demand", "Trawling"),
                         group = c("Drivers", "Activities"), leverage_score = c(0.4, 0.9),
                         in_degree = c(0L, 1L), out_degree = c(1L, 0L),
                         stringsAsFactors = FALSE),
      edges = data.frame(from = "D_1", to = "A_1", polarity = "+", stringsAsFactors = FALSE)
    ),
    analysis = list()
  ))
}

# User feedback 2026-12-21 "No Exercise 0 information in report": the case
# name, description and scope saved in ISA Data Entry, Exercise 0 were in no report.
case_project <- function() {
  p <- report_project()
  p$data$isa_data$case_info <- list(
    name = "Curonian Lagoon fisheries", description = "Declining catches\nand *eutrophication*",
    geographic_scope = "Curonian Lagoon", temporal_scope = "2000-2025",
    welfare_impacts = "", key_stakeholders = "Fishers, municipality")
  p
}

test_that("report_case_info returns the saved Exercise 0 fields, without the empty ones", {
  info <- report_case_info(case_project())
  expect_equal(info$label, c("Case study", "Description", "Geographic scope", "Temporal scope",
                             "Key stakeholders"))
  expect_equal(info$value[1], "Curonian Lagoon fisheries")
  expect_equal(nrow(report_case_info(report_project())), 0L)
  empty <- case_project()
  empty$data$isa_data$case_info <- list(name = "", description = NULL)
  expect_equal(nrow(report_case_info(empty)), 0L)
})

test_that("every report type carries the Exercise 0 case information", {
  for (type in c("full", "executive", "technical", "presentation")) {
    out <- real_generate_report_content(case_project(), type,
                                        options = list(include_regional_context = FALSE))
    expect_true(grepl("## Case Study", out, fixed = TRUE), info = type)
    expect_true(grepl("**Case study:** Curonian Lagoon fisheries", out, fixed = TRUE), info = type)
    expect_true(grepl("**Temporal scope:** 2000-2025", out, fixed = TRUE), info = type)
    expect_false(grepl("Welfare impacts", out, fixed = TRUE), info = type)          # left empty
    # user text is one Markdown-safe line
    expect_true(grepl("Declining catches and \\*eutrophication\\*", out, fixed = TRUE), info = type)
  }
})

test_that("a report of a project without Exercise 0 has no Case Study block", {
  out <- real_generate_report_content(report_project(), "full",
                                      options = list(include_regional_context = FALSE))
  expect_false(grepl("## Case Study", out, fixed = TRUE))
})

test_that("user text is escaped for Markdown", {
  # The escaper left "*", "_", "|" ... as they were (R's default regex reads a
  # backslash inside [...] literally), so e.g. a "|" in a name broke a table row.
  expect_equal(.report_md_text("a*b_c|d#e<f>[g]`h`"),
               "a\\*b\\_c\\|d\\#e\\<f\\>\\[g\\]\\`h\\`")
  expect_equal(.report_md_text("back\\slash"), "back\\\\slash")
  expect_equal(.report_md_text("two\nlines"), "two lines")
  expect_equal(.report_md_text("Fish stock (cod) & 50% more"), "Fish stock (cod) & 50% more")
})
