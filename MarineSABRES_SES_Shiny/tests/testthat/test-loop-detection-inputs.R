# tests/testthat/test-loop-detection-inputs.R
# User feedback 2026-12-16 "No feedback loops" (laguna): "the feedback loops
# can't be created. They say: error". Two things on the Loop Detection page:
# - an emptied "Max loop length" or "Max cycles" box stopped detection with
#   "missing value where TRUE/FALSE needed";
# - a model with no link back to an earlier element only said "No feedback
#   loops found", without saying which links close a loop.
source_for_test(c("functions/network_analysis.R", "modules/analysis_loops.R"))
analysis_loops_server <- get("analysis_loops_server", envir = .GlobalEnv)

loop_project <- function(close_loop = TRUE) {
  el <- function(id) data.frame(ID = id, Name = paste("Element", id), Description = "",
                                stringsAsFactors = FALSE)
  m <- function(from, to) matrix("+medium:3", 1, 1, dimnames = list(from, to))
  am <- list(d_a = m("D001", "A001"), a_p = m("A001", "P001"), p_mpf = m("P001", "MPF001"),
             mpf_es = m("MPF001", "ES001"), es_gb = m("ES001", "GB001"),
             r_a = m("R001", "A001"), r_p = m("R001", "P001"))
  if (close_loop) am$gb_d <- m("GB001", "D001")
  list(project_id = "loops-inputs",
       data = list(isa_data = list(
         drivers = el("D001"), activities = el("A001"), pressures = el("P001"),
         marine_processes = el("MPF001"), ecosystem_services = el("ES001"),
         goods_benefits = el("GB001"), responses = el("R001"),
         adjacency_matrices = am)))
}

run_detection <- function(proj, max_loop_length = 8, max_cycles = 500) {
  notes <- list()
  testthat::local_mocked_bindings(
    showNotification = function(ui, ..., type = "default") {
      notes[[length(notes) + 1]] <<- list(type = type, text = paste(as.character(ui), collapse = " "))
      invisible(NULL)
    }, .package = "shiny")
  pd <- shiny::reactiveVal(proj)
  status <- NULL
  testServer(analysis_loops_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$setInputs(max_loop_length = max_loop_length, max_cycles = max_cycles,
                      include_self_loops = FALSE, filter_trivial = TRUE, show_all_cycles = FALSE)
    session$setInputs(detect_loops = 1)
    status <<- output$detection_status
  })
  list(notes = notes, status = status,
       types = vapply(notes, `[[`, "", "type"),
       texts = vapply(notes, `[[`, "", "text"))
}

test_that("an emptied Max cycles box falls back to the default and finds the loop", {
  r <- run_detection(loop_project(), max_cycles = NA)
  expect_false("error" %in% r$types)
  expect_true(any(grepl("detection_complete_found", r$texts)))
})

test_that("an emptied Max loop length box falls back to the default and finds the loop", {
  r <- run_detection(loop_project(), max_loop_length = NA)
  expect_false("error" %in% r$types)
  expect_true(any(grepl("detection_complete_found", r$texts)))
})

test_that("limits out of range are clamped instead of failing", {
  expect_equal(loop_detection_limits(NA, NA), list(max_length = 8, max_cycles = 500))
  expect_equal(loop_detection_limits(NULL, NULL), list(max_length = 8, max_cycles = 500))
  expect_equal(loop_detection_limits(25, 9999), list(max_length = 10, max_cycles = 500))
  expect_equal(loop_detection_limits(1, 0), list(max_length = 3, max_cycles = 50))
  expect_equal(loop_detection_limits(6, 200), list(max_length = 6, max_cycles = 200))
})

test_that("with no link back to an earlier element the page says which links close a loop", {
  r <- run_detection(loop_project(close_loop = FALSE))
  expect_false("error" %in% r$types)
  warn <- r$texts[r$types == "warning"]
  expect_true(any(grepl("analysis_no_loops_found", warn)))
  expect_true(any(grepl("no_loops_hint", warn)))
  expect_match(r$status, "no_loops_hint")
})

test_that("the no-loops hint is translated in all 9 languages", {
  root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
  tr <- jsonlite::fromJSON(file.path(root, "translations", "modules", "analysis_tools.json"),
                           simplifyVector = FALSE)
  entries <- tr$translation %||% tr
  hint <- entries[["modules.analysis.loops.no_loops_hint"]]
  expect_false(is.null(hint))
  for (lang in c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")) {
    expect_true(nzchar(hint[[lang]] %||% ""), info = lang)
  }
})

test_that("a search that finds no loops clears the loops of the previous search", {
  # CodeRabbit on PR #219: the status said "no loops" while the table and the
  # exports still showed the loops of the search before.
  choices_sent <- list()
  testthat::local_mocked_bindings(
    showNotification = function(...) invisible(NULL),
    updateSelectInput = function(session, inputId, ..., choices = NULL) {
      if (identical(inputId, "selected_loop")) choices_sent[[length(choices_sent) + 1]] <<- choices
      invisible(NULL)
    }, .package = "shiny")
  pd <- shiny::reactiveVal(loop_project())
  testServer(analysis_loops_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$setInputs(max_loop_length = 8, max_cycles = 500, include_self_loops = FALSE,
                      filter_trivial = TRUE, show_all_cycles = FALSE)
    session$setInputs(detect_loops = 1)
    expect_gt(nrow(loop_data$loops), 0)
    pd(loop_project(close_loop = FALSE))
    session$setInputs(detect_loops = 2)
    expect_null(loop_data$loops)
    expect_null(loop_data$all_loops)
    expect_true(loop_data$detection_complete)
    # The table and chart are blank, not "Error:" placeholders
    expect_error(output$loops_table, class = "shiny.silent.error")
    expect_error(output$loop_type_plot, class = "shiny.silent.error")
  })
  # The loop dropdown no longer offers the old loop IDs
  expect_gt(length(choices_sent), 1)
  expect_match(as.character(choices_sent[[length(choices_sent)]]), "no_loops_detected")
})
