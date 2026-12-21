# test-report-sections.R
# Follow-up to PR #127: HTML, PDF and Word now share generate_report_content(),
# which ignored the Prepare Report "Include sections" checkboxes (only the
# PowerPoint builder used them). The full report now honours a section list;
# without one it is unchanged.

library(testthat)
library(shiny)

source_for_test(c("functions/report_generation.R", "functions/report_render.R",
                  "modules/prepare_report_module.R"))
# helper-stubs.R defines a stub generate_report_content() that shadows the
# real one sourced into .GlobalEnv (see feedback_testserver_stub_shadowing)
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
                         in_degree = c(0L, 1L), out_degree = c(1L, 0L),   # set by leverage analysis
                         stringsAsFactors = FALSE),
      edges = data.frame(from = "D_1", to = "A_1", polarity = "+", stringsAsFactors = FALSE)
    ),
    analysis = list()
  ))
}

all_headings <- c("## Executive Summary", "## Feedback Loop Analysis", "## Leverage Point Analysis",
                  "## Network Structure", "## Stakeholder Analysis", "## Management Recommendations")

test_that("without a section list the full report keeps every section it had", {
  out <- generate_full_content(report_project())
  for (h in all_headings) expect_true(grepl(h, out, fixed = TRUE), info = h)
  expect_false(grepl("## DAPSI(W)R(M) Elements", out, fixed = TRUE))
})

test_that("the full report contains only the chosen sections", {
  out <- generate_full_content(report_project(), sections = c("summary", "loops"))
  expect_true(grepl("## Executive Summary", out, fixed = TRUE))
  expect_true(grepl("## Feedback Loop Analysis", out, fixed = TRUE))
  for (h in c("## Leverage Point Analysis", "## Network Structure", "## Management Recommendations")) {
    expect_false(grepl(h, out, fixed = TRUE), info = h)
  }
  expect_true(grepl("## Stakeholder Analysis", out, fixed = TRUE))   # no checkbox: always shown
})

test_that("the isa and cld sections list the elements and the diagram", {
  out <- generate_full_content(report_project(), sections = c("isa", "cld"))
  expect_true(grepl("## DAPSI(W)R(M) Elements", out, fixed = TRUE))
  expect_true(grepl("Food demand", out, fixed = TRUE))
  expect_true(grepl("Trawling", out, fixed = TRUE))
  expect_true(grepl("## Causal Loop Diagram", out, fixed = TRUE))
  expect_false(grepl("## Executive Summary", out, fixed = TRUE))
})

test_that("generate_report_content passes options$sections to the full report", {
  out <- real_generate_report_content(report_project(), "full", options = list(sections = "leverage",
                                                                         include_regional_context = FALSE))
  expect_true(grepl("## Leverage Point Analysis", out, fixed = TRUE))
  expect_false(grepl("## Feedback Loop Analysis", out, fixed = TRUE))
})

test_that("Prepare Report sends the ticked sections to the HTML report", {
  real <- get("prepare_report_server", envir = .GlobalEnv)
  ready <- reactiveVal(list(data = list(
    analysis = list(loops = list(list(1))),
    cld = list(nodes = data.frame(leverage_score = 0.5))
  )))
  seen <- NULL
  stubs <- list(
    generate_report_content = function(data, report_type, ..., options = list()) { seen <<- options$sections; "# R" },
    render_report_safely = function(md, file, ...) writeLines("x", file),
    register_session_report = function(session, path) "u"
  )
  saved <- mget(names(stubs), envir = globalenv(), ifnotfound = list(NULL))
  for (n in names(stubs)) assign(n, stubs[[n]], envir = globalenv())
  withr::defer(for (n in names(saved)) {
    if (is.null(saved[[n]])) rm(list = n, envir = globalenv()) else assign(n, saved[[n]], envir = globalenv())
  })
  local_mocked_bindings(showModal = function(...) NULL, .package = "shiny")
  testServer(real, args = list(project_data_reactive = ready, i18n = list(t = function(k, ...) k)), {
    session$setInputs(report_sections = c("summary", "leverage"), generate_html = 1)
    expect_identical(seen, c("summary", "leverage"))
  })
})

# CodeRabbit on #130
test_that("an empty section list gives only the title and stakeholders, not the full report", {
  out <- generate_full_content(report_project(), sections = character(0))
  for (h in setdiff(all_headings, "## Stakeholder Analysis")) expect_false(grepl(h, out, fixed = TRUE), info = h)
  expect_true(grepl("## Stakeholder Analysis", out, fixed = TRUE))
})

test_that("strategic recommendations follow the Recommendations checkbox", {
  without <- generate_full_content(report_project(), sections = "leverage")
  with    <- generate_full_content(report_project(), sections = c("leverage", "recommendations"))
  expect_true(grepl("## Leverage Point Analysis", without, fixed = TRUE))
  expect_false(grepl("### Strategic Recommendations", without, fixed = TRUE))
  expect_true(grepl("### Strategic Recommendations", with, fixed = TRUE))
  expect_true(grepl("### Strategic Recommendations", generate_full_content(report_project()), fixed = TRUE))
})

# WP3 tool review (March 2026): the Executive Summary should open with an
# introduction explaining the report, naming only the sections it contains.
test_that("the Executive Summary opens with an introduction to the report", {
  out <- generate_full_content(report_project())
  expect_true(grepl("### About this report", out, fixed = TRUE))
  expect_true(grepl("MarineSABRES SES Toolbox", out, fixed = TRUE))
  for (s in c("The loop analysis", "The network metrics", "The leverage points",
              "management recommendations bring")) {
    expect_true(grepl(s, out, fixed = TRUE), info = s)
  }
  intro_at <- regexpr("### About this report", out, fixed = TRUE)
  expect_true(intro_at > regexpr("## Executive Summary", out, fixed = TRUE))
  expect_true(intro_at < regexpr("This report presents a comprehensive analysis", out, fixed = TRUE))
})

test_that("the introduction names only the chosen sections", {
  out <- generate_full_content(report_project(), sections = c("summary", "loops"))
  expect_true(grepl("The loop analysis", out, fixed = TRUE))
  for (s in c("The network metrics", "The leverage points", "management recommendations bring")) {
    expect_false(grepl(s, out, fixed = TRUE), info = s)
  }
  out2 <- generate_full_content(report_project(), sections = c("loops", "leverage"))
  expect_false(grepl("About this report", out2, fixed = TRUE))   # no summary, no introduction
})

test_that("the executive report type also has the introduction", {
  out <- real_generate_report_content(report_project(), report_type = "executive")
  expect_true(grepl("### About this report", out, fixed = TRUE))
})

test_that("the isa section lists template elements, whose column is 'Name'", {
  # Templates (and Excel imports) store ID/Name/... with capitals; the live
  # 1.37.11 report of the Fisheries template said "No elements have been
  # entered yet" right after "26 system elements".
  pd <- list(data = list(isa_data = list(
    drivers = data.frame(ID = "D1", Name = "Food security", Type = "Driver", stringsAsFactors = FALSE),
    activities = data.frame(ID = c("A1", "A2"), Name = c("Trawling", "Gillnetting"), stringsAsFactors = FALSE)
  )))
  out <- report_isa_elements_section(pd)
  expect_false(grepl("No elements have been entered yet", out, fixed = TRUE))
  expect_match(out, "### Drivers (1)", fixed = TRUE)
  expect_match(out, "### Activities (2)", fixed = TRUE)
  expect_match(out, "- Gillnetting", fixed = TRUE)
})

test_that("the isa section still says so when there are no elements", {
  out <- report_isa_elements_section(list(data = list(isa_data = list(
    drivers = data.frame(ID = character(0), Name = character(0))))))
  expect_match(out, "No elements have been entered yet", fixed = TRUE)
})

# User feedback 2026-12-21 "No CLD visualization in report": the report with
# the CLD section ticked had the counts of the diagram but no picture of it.
cld_picture_file <- function(md) {
  m <- regmatches(md, regexpr("!\\[\\]\\(<?[^)>]+>?\\)", md))
  if (length(m) == 0) return(NA_character_)
  gsub("^!\\[\\]\\(<?|>?\\)$", "", m)
}

test_that("the cld section of the report has a picture of the diagram", {
  out <- generate_full_content(report_project(), sections = "cld")
  file <- cld_picture_file(out)
  expect_false(is.na(file))
  expect_true(file.exists(file))
  expect_gt(file.size(file), 1000)
  # a PNG file: its first bytes are the PNG signature
  expect_identical(readBin(file, "raw", 4), as.raw(c(0x89, 0x50, 0x4e, 0x47)))
  # the picture comes before the counts
  expect_lt(as.integer(regexpr("![](", out, fixed = TRUE)),
            as.integer(regexpr("The diagram has", out, fixed = TRUE)))
})

test_that("a report without the cld section, or without a diagram, has no picture", {
  expect_true(is.na(cld_picture_file(generate_full_content(report_project(), sections = "isa"))))
  empty <- report_project()
  empty$data$cld <- NULL
  out <- generate_full_content(empty, sections = "cld")
  expect_true(grepl("No causal loop diagram has been built yet", out, fixed = TRUE))
  expect_true(is.na(cld_picture_file(out)))
})

render_test_report <- function(sections, format) {
  md <- real_generate_report_content(report_project(), "full",
                                     options = list(sections = sections, include_regional_context = FALSE))
  out <- tempfile(fileext = paste0(".", format))
  render_report_safely(md, out, format)
  out
}
# an <img> whose source is an embedded PNG (the page's own CSS can carry
# embedded PNG icons, so "data:image/png" alone proves nothing)
html_png_images <- function(file) {
  html <- paste(readLines(file, warn = FALSE), collapse = "\n")
  lengths(regmatches(html, gregexpr("<img[^>]+src=\"data:image/png;base64,", html)))
}

test_that("the rendered HTML report carries the CLD picture", {
  skip_if_not(rmarkdown::pandoc_available(), "pandoc not available")
  with_cld <- render_test_report("cld", "html")
  without <- render_test_report("isa", "html")
  on.exit(unlink(c(with_cld, without)), add = TRUE)
  expect_equal(html_png_images(without), 0L)   # negative control
  expect_equal(html_png_images(with_cld), 1L)
})

test_that("the rendered Word report carries the CLD picture", {
  skip_if_not(rmarkdown::pandoc_available(), "pandoc not available")
  media <- function(file) grep("^word/media/.*\\.png$", utils::unzip(file, list = TRUE)$Name, value = TRUE)
  with_cld <- render_test_report("cld", "docx")
  without <- render_test_report("isa", "docx")
  on.exit(unlink(c(with_cld, without)), add = TRUE)
  expect_length(media(without), 0L)
  expect_length(media(with_cld), 1L)
})

test_that("the report's LaTeX (the PDF route) includes the CLD picture", {
  # The PDF itself needs a LaTeX engine, which CI does not have. This checks
  # the step before it: pandoc's LaTeX for the report includes the PNG.
  skip_if_not(rmarkdown::pandoc_available(), "pandoc not available")
  md <- real_generate_report_content(report_project(), "full",
                                     options = list(sections = "cld", include_regional_context = FALSE))
  png <- cld_picture_file(md)
  src <- tempfile(fileext = ".md"); tex <- tempfile(fileext = ".tex")
  on.exit(unlink(c(src, tex)), add = TRUE)
  writeLines(enc2utf8(md), src, useBytes = TRUE)
  rmarkdown::pandoc_convert(src, to = "latex", from = "markdown-raw_html-raw_tex-raw_attribute",
                            output = tex)
  latex <- paste(readLines(tex, warn = FALSE), collapse = "\n")
  expect_true(grepl("\\includegraphics", latex, fixed = TRUE))
  expect_true(grepl(tools::file_path_sans_ext(basename(png)), latex, fixed = TRUE))
})
