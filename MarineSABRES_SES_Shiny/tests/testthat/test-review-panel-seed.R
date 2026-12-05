# tests/testthat/test-review-panel-seed.R
# The AI assistant counts connections from a template, a recovered project or
# an earlier review as approved, but its review panel listed them as pending
# ("0 approved"). The panel now starts from the approvals its parent passes in.

library(testthat)
library(shiny)

local({
  td   <- getwd()
  root <- if (basename(td) == "testthat") dirname(dirname(td)) else td
  old_wd <- setwd(root)
  on.exit(setwd(old_wd), add = TRUE)
  for (sm in c("modules/connection_review_tabbed.R",
               "modules/ai_isa/connection_generator.R", "modules/ai_isa/ui_components.R",
               "modules/ai_isa/question_flow.R", "modules/ai_isa/data_persistence.R",
               "modules/ai_isa/ui_renderers.R", "modules/ai_isa/template_handlers.R",
               "modules/ai_isa/action_handlers.R", "modules/ai_isa/step_navigation.R",
               "modules/ai_isa_assistant_module.R")) {
    tryCatch(sys.source(file.path(root, sm), envir = .GlobalEnv),
             error = function(e) message("could not source ", sm, ": ", e$message))
  }
})

connection_review_tabbed_server <- get("connection_review_tabbed_server", envir = .GlobalEnv)
ai_isa_assistant_server <- get("ai_isa_assistant_server", envir = .GlobalEnv)

seed_conns <- function() {
  lapply(1:3, function(i) list(from_type = "driver", to_type = "activity",
                               from_name = paste("Driver", i), to_name = paste("Activity", i),
                               polarity = "+", strength = "medium", confidence = 3))
}
seed_i18n <- list(t = function(key, ...) switch(key,
  "common.misc.all_d_connections_in_s_approved" = "%d in %s",
  "common.misc.all_d_connections_in_s_rejected" = "%d in %s",
  key), get_translation_language = function() "en")

test_that("the panel starts with the approvals its parent passes in", {
  conns <- shiny::reactiveVal(seed_conns())
  testServer(connection_review_tabbed_server,
             args = list(connections_reactive = conns, i18n = seed_i18n,
                         initial_approved = function() list(1L, 3L, 9L)), {
    session$flushReact()
    expect_setequal(rv$approved, c(1L, 3L))   # 9 is not a connection: left out
    expect_match(as.character(output$tab_badge_drivers_activities$html %||%
                                output$tab_badge_drivers_activities), "2/3", fixed = TRUE)
  })
})

test_that("without initial approvals the panel starts with none (import and template review)", {
  conns <- shiny::reactiveVal(seed_conns())
  testServer(connection_review_tabbed_server,
             args = list(connections_reactive = conns, i18n = seed_i18n), {
    session$flushReact()
    expect_length(rv$approved, 0)
  })
})

test_that("rejecting a connection that started approved tells the parent", {
  conns <- shiny::reactiveVal(seed_conns())
  rejected <- integer(0)
  testServer(connection_review_tabbed_server,
             args = list(connections_reactive = conns, i18n = seed_i18n,
                         initial_approved = function() 1:3,
                         on_reject = function(i, c) rejected <<- c(rejected, i)), {
    session$flushReact()
    session$setInputs(batch_tabs = "drivers_activities")
    session$setInputs(reject_2 = 1)
    expect_equal(rejected, 2L)
    expect_setequal(rv$approved, c(1L, 3L))
  })
})

test_that("a new list of connections takes the parent's approvals at that moment", {
  conns <- shiny::reactiveVal(seed_conns())
  appr <- 1L
  testServer(connection_review_tabbed_server,
             args = list(connections_reactive = conns, i18n = seed_i18n,
                         initial_approved = function() appr), {
    session$flushReact()
    expect_equal(rv$approved, 1L)
    appr <<- 2L
    connections_reactive(seed_conns()[2:3])
    session$flushReact()
    expect_equal(rv$approved, 2L)
  })
})

# --- In the assistant -------------------------------------------------------

i18n_stub <- list(t = function(key, ...) key, get_translation_language = function() "en")
empty_project <- function() reactiveVal(list(project_id = "p", data = list(isa_data = list(), metadata = list())))
review_step <- function(flow) which(vapply(flow, function(s) s$type, "") == "connection_review") - 1L

test_that("after a template load the assistant's panel shows the template links approved", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    session$setInputs(template_overfishing = 1)
    session$flushReact()
    expect_gt(length(rv$approved_connections), 0)
    expect_setequal(as.integer(conn_review_status()$approved), as.integer(unlist(rv$approved_connections)))
  })
})

test_that("after reviewing again with a new element, the panel shows the kept links approved", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    rv$elements <- list(
      drivers    = list(list(name = "Food demand"), list(name = "Recreation demand")),
      activities = list(list(name = "Commercial fishing"), list(name = "Coastal tourism")),
      pressures  = list(list(name = "Fish extraction"), list(name = "Litter")),
      states = list(), impacts = list(), welfare = list(), responses = list(), measures = list())
    rv$current_step <- review_step(QUESTION_FLOW) - 1L
    move_to_next_step()
    rv$approved_connections <- c(1L, 2L)
    move_to_previous_step()
    els <- rv$elements
    els$drivers <- c(list(list(name = "Coastal development")), els$drivers)
    rv$elements <- els
    move_to_next_step()
    session$flushReact()
    kept <- as.integer(unlist(rv$approved_connections))
    expect_length(kept, 2)
    expect_setequal(as.integer(conn_review_status()$approved), kept)
    expect_gt(length(rv$suggested_connections), length(kept))   # new ones stay pending
  })
})
