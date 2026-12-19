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
tip_keys <- paste0("modules.analysis_intervention.tip_", c("name", "affected", "effects"))
form_tip_keys <- tip_keys[1:2]   # the effects tip appears once an element is chosen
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

test_that("the design inputs each carry an (i) tooltip (with a response picker shown too)", {
  proj <- cld_project(responses = "Fishing quota")
  expect_true(isolate(has_valid_cld(proj())))
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    html <- paste(as.character(output$main_ui$html), collapse = "")
    for (k in form_tip_keys) {
      expect_match(html, htmltools::htmlEscape(tr[[k]]$en, attribute = TRUE), fixed = TRUE, info = k)
    }
    expect_equal(lengths(regmatches(html, gregexpr("intervention-info", html, fixed = TRUE))), 2L)
  })
})

test_that("after Add, the saved list says to click Run Comparison until results exist", {
  proj <- cld_project()
  expect_true(isolate(has_valid_cld(proj())))
  run_label <- tr[["modules.analysis_intervention.run"]]$en
  hint <- sub("{run}", run_label, tr[[hint_key]]$en, fixed = TRUE)
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1",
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
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1",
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
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1",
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
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1",
                      add_intervention = 1)
    session$setInputs(intervention_name = "Closure", affected_nodes = "C_1", add_intervention = 2)
    rv$comparison_results[["Closure"]] <- list(
      comparison = data.frame(node = "Fish stock", change = 1, direction = "increase"),
      scaled = FALSE, scale_factor = 1, rho = 0.5)
    rv$failed_runs <- "Quota"
    rv$error_message <- "Quota: node not found"
    rv$analysis_complete <- TRUE
    session$flushReact()
    html <- paste(as.character(output$results_ui$html), collapse = "")
    expect_match(html, "Quota: node not found", fixed = TRUE)
  })
})

# ---- lasting measure (WP3 #23 rebuild) ---------------------------------------

test_that("choosing an affected element shows its direction and strength inputs", {
  proj <- cld_project()
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(affected_nodes = "A_1")
    html <- paste(as.character(output$effects_ui$html), collapse = "")
    expect_match(html, "eff_dir_A_1", fixed = TRUE)
    expect_match(html, "eff_str_A_1", fixed = TRUE)
    expect_match(html, tr[["modules.analysis_intervention.tip_effects"]]$en, fixed = TRUE)
  })
})

test_that("Add stores a signed effect from the chosen direction and strength, and Run gives directions", {
  proj <- cld_project()
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Cut effort", affected_nodes = "A_1",
                      eff_dir_A_1 = "decrease", eff_str_A_1 = "strong")
    session$setInputs(add_intervention = 1)
    expect_equal(rv$interventions[["Cut effort"]]$effects, c("Fishing effort" = -1))
    session$setInputs(run_analysis = 1)
    res <- rv$comparison_results[["Cut effort"]]
    expect_false(res$scaled)
    dirs <- setNames(res$comparison$direction, res$comparison$node)
    # Fishing effort -| Fish stock -> Income: less effort, more fish, more income
    expect_equal(dirs[["Fishing effort"]], "decrease")
    expect_equal(dirs[["Fish stock"]], "increase")
    expect_equal(dirs[["Income"]], "increase")
    # the same run twice gives the same numbers (no random draw)
    first <- res$comparison$change
    session$setInputs(run_analysis = 2)
    expect_identical(rv$comparison_results[["Cut effort"]]$comparison$change, first)
  })
})

test_that("a growing model is scaled and the page says so", {
  skip_if_not_installed("shinycssloaders")  # result tabs use withSpinner(); not installed in CI
  nodes <- data.frame(id = c("A_1", "C_1"), label = c("Fishing effort", "Fish stock"),
                      group = c("Activities", "Marine Processes & Functioning"), stringsAsFactors = FALSE)
  edges <- data.frame(from = c("A_1", "C_1"), to = c("C_1", "A_1"), polarity = c("+", "+"),
                      strength = c("strong", "strong"), stringsAsFactors = FALSE)
  proj <- shiny::reactiveVal(list(data = list(cld = list(nodes = nodes, edges = edges), isa_data = list())))
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "M", affected_nodes = "A_1")
    session$setInputs(add_intervention = 1)
    session$setInputs(run_analysis = 1)
    expect_true(rv$comparison_results[["M"]]$scaled)
    html <- paste(as.character(output$results_ui$html), collapse = "")
    expect_match(html, "intervention-scaled-note", fixed = TRUE)
  })
})

test_that("effect input IDs stay distinct for node IDs that differ only in punctuation", {
  srv_src <- deparse(body(real_intervention_server))
  expect_true(any(grepl("effect_input_id", srv_src, fixed = TRUE)))
  proj <- cld_project()
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    expect_equal(effect_input_id("eff_dir_", "A_1"), "eff_dir_A_1")   # generated IDs unchanged
    expect_false(identical(effect_input_id("eff_dir_", "D-1"), effect_input_id("eff_dir_", "D_1")))
    expect_false(identical(effect_input_id("eff_dir_", "x_44"), effect_input_id("eff_dir_", "D")))
    expect_match(effect_input_id("eff_dir_", "D-1"), "^eff_dir_[A-Za-z0-9_]+$")
  })
})

test_that("each effect selector has an accessible label naming the element", {
  proj <- cld_project()
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(affected_nodes = "A_1")
    html <- paste(as.character(output$effects_ui$html), collapse = "")
    expect_match(html, "Direction of the effect on Fishing effort", fixed = TRUE)
    expect_match(html, "Strength of the effect on Fishing effort", fixed = TRUE)
  })
})

# ---- interventions and a changed project/model -------------------------------

with_project_id <- function(proj, id) { d <- isolate(proj()); d$project_id <- id; proj(d); proj }

test_that("opening another project clears saved interventions and resets the effect choices", {
  proj <- with_project_id(cld_project(), "PROJ_A")
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1",
                      eff_dir_A_1 = "decrease", eff_str_A_1 = "strong")
    session$setInputs(add_intervention = 1)
    session$setInputs(run_analysis = 1)
    expect_length(rv$interventions, 1)
    expect_length(rv$comparison_results, 1)
    # a different project is opened
    d <- isolate(proj()); d$project_id <- "PROJ_B"; proj(d)
    session$flushReact()
    expect_length(rv$interventions, 0)
    expect_length(rv$comparison_results, 0)
    expect_false(isTRUE(rv$analysis_complete))
    # the same element ID in the new project starts from the defaults
    session$setInputs(affected_nodes = "A_1")
    html <- paste(as.character(output$effects_ui$html), collapse = "")
    expect_false(grepl('value="decrease" selected', html, fixed = TRUE))
    expect_match(html, 'value="increase" selected', fixed = TRUE)
  })
})

test_that("an edit within the same project keeps saved interventions", {
  proj <- with_project_id(cld_project(), "PROJ_A")
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1")
    session$setInputs(add_intervention = 1)
    d <- isolate(proj()); d$data$cld$edges$strength[1] <- "strong"; proj(d)
    session$flushReact()
    expect_length(rv$interventions, 1)
  })
})

test_that("Run skips an intervention whose elements are no longer in the model, with a translated notice", {
  proj <- with_project_id(cld_project(), "PROJ_A")
  testServer(real_intervention_server, args = list(project_data_reactive = proj, i18n = i18n_en), {
    session$flushReact()
    session$setInputs(intervention_name = "Quota", affected_nodes = "A_1")
    session$setInputs(add_intervention = 1)
    session$setInputs(intervention_name = "Market", affected_nodes = "GB_1")
    session$setInputs(add_intervention = 2)
    # same project, another model loaded: "Fishing effort" is gone
    d <- isolate(proj())
    d$data$cld$nodes$label[1] <- "Trawling"
    proj(d)
    session$flushReact()
    session$setInputs(run_analysis = 1)
    expect_null(rv$comparison_results[["Quota"]])
    expect_false(is.null(rv$comparison_results[["Market"]]))
    expect_length(rv$error_message, 0)
    msg <- paste(rv$skip_messages, collapse = " ")
    expect_match(msg, "Quota", fixed = TRUE)
    expect_match(msg, "Fishing effort", fixed = TRUE)
    expect_false(grepl("not in the model:", msg, fixed = TRUE))   # not the raw R error
  })
})

test_that("the skip notice text exists in all 9 languages and keeps its placeholders", {
  k <- "modules.analysis_intervention.skipped_missing_elements"
  for (l in langs) {
    v <- tr[[k]][[l]] %||% ""
    expect_true(grepl("{name}", v, fixed = TRUE) && grepl("{elements}", v, fixed = TRUE), info = l)
  }
})
