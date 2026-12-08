# test-analysis-bot-project-data.R
# New Project ended the session: create_empty_project() stores bot_data as a
# list of per-category data frames, and the BOT page's "load ISA data"
# observer called nrow() on it, so `if (TRUE && NULL > 0)` errored and
# Shiny closed the session.

library(testthat)
library(shiny)

source_for_test("modules/analysis_bot.R")
real_bot_server <- get("analysis_bot_server", envir = .GlobalEnv)
i18n_stub <- list(t = function(key, ...) key)

with_bot_rows <- function() {
  p <- create_empty_project()
  p$data$isa_data$bot_data <- data.frame(Year = c(2002, 2001), Value = c(5, 3))
  p
}

test_that("an empty new project does not break the BOT page's ISA observer", {
  proj <- shiny::reactiveVal(create_empty_project())
  expect_type(isolate(proj())$data$isa_data$bot_data, "list")   # the shape that crashed
  expect_false(is.data.frame(isolate(proj())$data$isa_data$bot_data))
  testServer(real_bot_server, args = list(project_data_reactive = proj, i18n = i18n_stub), {
    # setInputs() flushes, so the observer error surfaces here
    expect_no_warning(expect_no_error(session$setInputs(data_input_method = "isa")))
    expect_equal(nrow(bot_rv$timeseries_data), 0)
  })
})

test_that("ISA BOT data with Year and Value is still loaded, in year order", {
  proj <- shiny::reactiveVal(with_bot_rows())
  testServer(real_bot_server, args = list(project_data_reactive = proj, i18n = i18n_stub), {
    session$setInputs(data_input_method = "isa")
    session$flushReact()
    expect_equal(bot_rv$timeseries_data$Year, c(2001, 2002))
  })
})

test_that("switching from a project with BOT rows to New Project clears the series", {
  proj <- shiny::reactiveVal(with_bot_rows())
  testServer(real_bot_server, args = list(project_data_reactive = proj, i18n = i18n_stub), {
    session$setInputs(data_input_method = "isa")
    session$flushReact()
    expect_equal(nrow(bot_rv$timeseries_data), 2)
    proj(create_empty_project())
    expect_no_warning(expect_no_error(session$flushReact()))
    expect_equal(nrow(bot_rv$timeseries_data), 0)   # not the old project's series
  })
})

test_that("points added by hand stay when switching back to ISA mode in a project without BOT data", {
  proj <- shiny::reactiveVal(create_empty_project())
  testServer(real_bot_server, args = list(project_data_reactive = proj, i18n = i18n_stub), {
    session$setInputs(data_input_method = "manual", manual_year = 2005, manual_value = 7)
    session$setInputs(add_datapoint = 1)
    expect_equal(nrow(bot_rv$timeseries_data), 1)
    expect_no_warning(expect_no_error(session$setInputs(data_input_method = "isa")))
    expect_equal(bot_rv$timeseries_data$Year, 2005)
  })
})
