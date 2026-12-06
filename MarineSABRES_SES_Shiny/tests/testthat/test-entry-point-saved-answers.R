# Getting Started answers are saved in the project (WP3 review, March 2026:
# users re-enter the same information later; proposal step 1). Reaching the
# recommendations saves them as ids in project_data$data$entry_point, Start
# over removes them, and opening a project restores them.

library(testthat)
library(shiny)
source_for_test(c("config/entry_points.R", "modules/entry_point_module.R"))
real_entry_point_server <- get("entry_point_server", envir = .GlobalEnv)
# helper-stubs.R replaces reactiveVal with a non-reactive closure; the restore
# test needs a real one, so these tests use shiny::reactiveVal explicitly.
i18n <- list(t = function(key) key, get_translation_language = function() "en")

test_that("reaching the recommendations saves the answers as ids", {
  proj <- shiny::reactiveVal(list(project_id = "P1", data = list()))
  testServer(real_entry_point_server, args = list(project_data_reactive = proj, i18n = i18n), {
    session$flushReact()          # the restore observer's first run happens here
    rv$ep0_selected <- c("policy_creator", "fisher")
    rv$ep1_selected <- "food_security"
    rv$ep2_selected <- c("fisheries")
    rv$ep4_selected <- character(0)
    session$setInputs(ep4_get_recommendations = 1)
    saved <- project_data_reactive()$data$entry_point
    expect_identical(saved$role, c("policy_creator", "fisher"))
    expect_identical(saved$needs, "food_security")
    expect_identical(saved$sectors, "fisheries")
    expect_identical(saved$risks, character(0))
    expect_identical(saved$topics, character(0))
    expect_match(saved$completed_at, "^\\d{4}-\\d{2}-\\d{2}T")
  })
})

test_that("skipping the last step also saves, and Start over removes them", {
  proj <- shiny::reactiveVal(list(project_id = "P1", data = list(other = 1)))
  testServer(real_entry_point_server, args = list(project_data_reactive = proj, i18n = i18n), {
    session$flushReact()
    rv$ep0_selected <- "sme"
    session$setInputs(ep4_skip = 1)
    expect_identical(project_data_reactive()$data$entry_point$role, "sme")
    session$setInputs(start_over = 1)
    expect_false("entry_point" %in% names(project_data_reactive()$data))
    expect_identical(project_data_reactive()$data$other, 1)          # nothing else touched
  })
})

test_that("opening a project restores its saved answers", {
  proj <- shiny::reactiveVal(list(project_id = "P1", data = list()))
  testServer(real_entry_point_server, args = list(project_data_reactive = proj, i18n = i18n), {
    session$flushReact()
    project_data_reactive(list(project_id = "P2", data = list(entry_point = list(
      role = "engo_worker", needs = list(), sectors = "tourism", risks = NULL, topics = c("mpa", "litter")))))
    session$flushReact()
    expect_identical(rv$ep0_selected, "engo_worker")
    expect_identical(rv$ep1_selected, character(0))
    expect_identical(rv$ep2_selected, "tourism")
    expect_identical(rv$ep4_selected, c("mpa", "litter"))
  })
})

test_that("saved answers survive RDS and JSON save/load, empty ones included", {
  ans <- entry_point_answers(list(ep0_selected = "fisher", ep1_selected = c("food_security", "livelihoods"),
                                  ep2_selected = NULL, ep3_selected = character(0), ep4_selected = "mpa"))
  data <- list(project_id = "P1", data = list(entry_point = ans))
  f <- tempfile(fileext = ".rds"); on.exit(unlink(f)); saveRDS(data, f)
  expect_identical(normalize_entry_point_answers(readRDS(f)$data$entry_point)[1:5], ans[1:5])
  # project_io.R loads JSON with fromJSON(simplifyVector = TRUE); writers use auto_unbox
  js <- jsonlite::fromJSON(jsonlite::toJSON(data, auto_unbox = TRUE), simplifyVector = TRUE)
  back <- normalize_entry_point_answers(js$data$entry_point)
  expect_identical(back$role, "fisher")
  expect_identical(back$needs, c("food_security", "livelihoods"))
  expect_identical(back$sectors, character(0))
  expect_identical(back$risks, character(0))
  expect_identical(back$topics, "mpa")
  expect_null(normalize_entry_point_answers(NULL))
})

test_that("a read-only project reactive is left alone (no error)", {
  testServer(real_entry_point_server, args = list(project_data_reactive = reactive(list()), i18n = i18n), {
    session$flushReact()
    expect_no_error(session$setInputs(ep4_skip = 1))
    expect_identical(rv$current_screen, "recommendations")
  })
})

test_that("opening a project without saved answers does not keep the previous project's", {
  proj <- shiny::reactiveVal(list(project_id = "A", data = list(entry_point = list(role = "fisher", topics = "mpa"))))
  testServer(real_entry_point_server, args = list(project_data_reactive = proj, i18n = i18n), {
    session$flushReact()
    expect_identical(rv$ep0_selected, "fisher")
    project_data_reactive(list(project_id = "B", data = list()))
    session$flushReact()
    expect_length(rv$ep0_selected, 0)
    expect_length(rv$ep4_selected, 0)
    session$setInputs(ep4_skip = 1)
    expect_identical(project_data_reactive()$data$entry_point$role, character(0))
  })
})

test_that("other writes to the same project do not clear answers being entered", {
  proj <- shiny::reactiveVal(list(project_id = "P1", data = list()))
  testServer(real_entry_point_server, args = list(project_data_reactive = proj, i18n = i18n), {
    session$flushReact()
    rv$ep0_selected <- "fisher"
    rv$ep2_selected <- "fisheries"
    pd <- project_data_reactive(); pd$data$isa_data <- list(x = 1)
    project_data_reactive(pd)               # e.g. a template load or an auto-save
    session$flushReact()
    expect_identical(rv$ep0_selected, "fisher")
    expect_identical(rv$ep2_selected, "fisheries")
  })
})
