# test-intervention-hints.R
# WP3 tool review #22 ("add (i) info next to the field titles") and #23
# ("comparison showed no results after adding an intervention": Add only
# stores the intervention; nothing said that Run Comparison computes it).

library(testthat)
library(shiny)

source_for_test(c("functions/ses_dynamics.R", "functions/network_analysis.R", "functions/scenario_network.R",
                  "functions/intervention_designer.R", "functions/intervention_designer_job.R",
                  "modules/intervention_designer_module.R", "modules/analysis_intervention.R"))
real_intervention_server <- get("analysis_intervention_server", envir = .GlobalEnv)

tr_file <- file.path(getwd(), "..", "..", "translations", "modules", "analysis_intervention.json")
tr <- jsonlite::fromJSON(tr_file, simplifyVector = FALSE)$translation
langs <- c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")
tip_keys <- paste0("modules.analysis_intervention.tip_", c("name", "affected", "indicators", "effect_range", "iterations"))
hint_key <- "modules.analysis_intervention.run_hint"

i18n_en <- list(t = function(key, ...) { v <- tr[[key]]; if (is.null(v)) key else v$en },
                get_translation_language = function() "en")

# a small connected CLD: Fishing effort -> Fish stock -> Income
cld_project <- function(responses = NULL) {
  nodes <- data.frame(id = c("A_1", "C_1", "GB_1"), label = c("Fishing effort", "Fish stock", "Income"),
                      group = c("Activities", "Marine Processes & Functioning", "Goods & Benefits"),
                      stringsAsFactors = FALSE)
  edges <- data.frame(from = c("A_1", "C_1"), to = c("C_1", "GB_1"), polarity = c("-", "+"),
                      strength = c("medium", "medium"), stringsAsFactors = FALSE)
  isa <- if (is.null(responses)) list() else list(responses = data.frame(name = responses, stringsAsFactors = FALSE))
  shiny::reactiveVal(list(data = list(cld = list(nodes = nodes, edges = edges), isa_data = isa)))
}

test_that("the tooltip and hint texts exist in all 9 languages", {
  for (k in c(tip_keys, hint_key)) {
    expect_true(!is.null(tr[[k]]), info = k)
    for (l in langs) expect_true(nzchar(tr[[k]][[l]] %||% ""), info = paste(k, l))
  }
  for (l in langs) expect_match(tr[[hint_key]][[l]], "{run}", fixed = TRUE, info = l)
})

test_that("the five design inputs each carry an (i) tooltip (with a response picker shown too)", {
  proj <- cld_project(responses = "Fishing quota")
  expect_true(isolate(has_valid_cld(proj())))
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    html <- paste(as.character(output$main_ui$html), collapse = "")
    for (k in tip_keys) {
      expect_match(html, htmltools::htmlEscape(tr[[k]]$en, attribute = TRUE), fixed = TRUE, info = k)
    }
    expect_equal(lengths(regmatches(html, gregexpr("intervention-info", html, fixed = TRUE))), 5L)
  })
})

test_that("after Add, the saved list says to click Run Comparison until results exist", {
  proj <- cld_project()
  expect_true(isolate(has_valid_cld(proj())))
  run_label <- tr[["modules.analysis_intervention.run"]]$en
  hint <- sub("{run}", run_label, tr[[hint_key]]$en, fixed = TRUE)
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1", effect_range = c(-0.5, 0.5),
                      add_intervention = 1)
    expect_true("Quota" %in% names(rv$interventions))
    html <- paste(as.character(output$interventions_list$html), collapse = "")
    expect_match(html, htmltools::htmlEscape(hint), fixed = TRUE)
    rv$comparison_results[["Quota"]] <- data.frame(node = "Fish stock")
    session$flushReact()
    html <- paste(as.character(output$interventions_list$html), collapse = "")
    expect_false(grepl(htmltools::htmlEscape(hint), html, fixed = TRUE))
  })
})

test_that("after a run, a newly added intervention is flagged as not in the results", {
  proj <- cld_project()
  expect_true(isolate(has_valid_cld(proj())))
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1", effect_range = c(-0.5, 0.5),
                      add_intervention = 1)
    rv$comparison_results[["Quota"]] <- data.frame(node = "Fish stock")
    rv$analysis_complete <- TRUE
    session$setInputs(intervention_name = "Closure", affected_nodes = "C_1", add_intervention = 2)
    html <- paste(as.character(output$interventions_list$html), collapse = "")
    expect_match(html, "<strong>Closure</strong>", fixed = TRUE)
    # re-adding a name that already has a result drops the stale result
    session$setInputs(intervention_name = "Quota", affected_nodes = "C_1", add_intervention = 3)
    expect_false("Quota" %in% names(rv$comparison_results))
  })
})

test_that("saving results into the project does not rebuild the form", {
  proj <- cld_project()
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    spec <- form_spec()
    d <- isolate(proj()); d$data$analysis <- list(dynamics = list(interventions = list())); d$last_modified <- Sys.time()
    proj(d)
    session$flushReact()
    expect_identical(form_spec(), spec)
  })
})

test_that("an intervention whose run failed is left to the error box, not the hint", {
  proj <- cld_project()
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1", effect_range = c(-0.5, 0.5),
                      add_intervention = 1)
    rv$failed_runs <- "Quota"
    rv$error_message <- "Quota: failed"
    session$flushReact()
    html <- paste(as.character(output$interventions_list$html), collapse = "")
    expect_false(grepl("intervention-run-hint", html, fixed = TRUE))
    # adding it again asks for a new run
    session$setInputs(add_intervention = 2)
    html <- paste(as.character(output$interventions_list$html), collapse = "")
    expect_match(html, "intervention-run-hint", fixed = TRUE)
  })
})

test_that("the (i) icons can be reached and opened with the keyboard", {
  html <- as.character(intervention_info_label("Label", "Tip text"))
  expect_match(html, 'tabindex="0"', fixed = TRUE)
  expect_match(html, 'role="button"', fixed = TRUE)
  expect_match(html, "onkeydown=", fixed = TRUE)
  expect_match(html, "intervention-tip-text d-none", fixed = TRUE)
})

test_that("with one failed and one successful run, the error box stays next to the results", {
  skip_if_not_installed("shinycssloaders")  # result tabs use withSpinner(); not installed in CI
  proj <- cld_project()
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1", effect_range = c(-0.5, 0.5),
                      add_intervention = 1)
    session$setInputs(intervention_name = "Closure", affected_nodes = "C_1", add_intervention = 2)
    rv$comparison_results[["Closure"]] <- data.frame(node = "Fish stock", state_original = 1,
                                                     state_intervention = 2, delta = 1,
                                                     change_direction = "Improved")
    rv$failed_runs <- "Quota"
    rv$error_message <- "Quota: node not found"
    rv$analysis_complete <- TRUE
    session$flushReact()
    html <- paste(as.character(output$results_ui$html), collapse = "")
    expect_match(html, "Quota: node not found", fixed = TRUE)
  })
})
