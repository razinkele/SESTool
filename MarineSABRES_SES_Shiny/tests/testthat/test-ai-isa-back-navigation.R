# test-ai-isa-back-navigation.R
# D6.2 issue register item 16 ("No 'Back' button; going back loses entries"):
# back-navigation in the AI assistant was partial. The connection review step
# had no Back button; returning to an element step and coming forward again
# regenerated the suggested connections while the assistant kept its approvals
# as positions in the old list, so they could name different connections; and
# Back disappeared while the "Other" text box was open.
#
# Drives the REAL assistant server via testServer() (pattern of
# test-ai-isa-recovery-loop.R) and calls its navigation closures directly.

library(testthat)
library(shiny)

local({
  td   <- getwd()
  root <- if (basename(td) == "testthat") dirname(dirname(td)) else td
  old_wd <- setwd(root)
  on.exit(setwd(old_wd), add = TRUE)
  for (sm in c("modules/ai_isa/connection_generator.R", "modules/ai_isa/ui_components.R",
               "modules/ai_isa/question_flow.R", "modules/ai_isa/data_persistence.R",
               "modules/ai_isa/ui_renderers.R", "modules/ai_isa/template_handlers.R",
               "modules/ai_isa/action_handlers.R", "modules/ai_isa/step_navigation.R",
               "modules/ai_isa_assistant_module.R")) {
    tryCatch(sys.source(file.path(root, sm), envir = .GlobalEnv),
             error = function(e) message("could not source ", sm, ": ", e$message))
  }
})

ai_isa_assistant_server <- get("ai_isa_assistant_server", envir = .GlobalEnv)
i18n_stub <- list(t = function(key, ...) key, get_translation_language = function() "en")
empty_project <- function() reactiveVal(list(project_id = "p", data = list(isa_data = list(), metadata = list())))

# Elements that link D -> A -> P, so the generator proposes connections.
some_elements <- function() {
  list(
    drivers    = list(list(name = "Food demand"), list(name = "Recreation demand")),
    activities = list(list(name = "Commercial fishing"), list(name = "Coastal tourism")),
    pressures  = list(list(name = "Fish extraction"), list(name = "Litter")),
    states = list(), impacts = list(), welfare = list(), responses = list(), measures = list()
  )
}

conn_key <- function(cn) paste(cn$from_type, cn$from_name, cn$to_type, cn$to_name, sep = "|")
review_step <- function(flow) which(vapply(flow, function(s) s$type, "") == "connection_review") - 1L

test_that("D6.2 #16: Back is offered on the connection review step", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    rv$elements <- some_elements()
    rv$current_step <- review_step(QUESTION_FLOW)
    session$flushReact()
    html <- paste(as.character(output$input_area$html), collapse = "")
    expect_match(html, session$ns("go_back"), fixed = TRUE)
  })
})

test_that("D6.2 #16: leaving the review and coming back unchanged keeps connections and approvals", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    rv$elements <- some_elements()
    rv$current_step <- review_step(QUESTION_FLOW) - 1L
    move_to_next_step()
    expect_equal(rv$current_step, review_step(QUESTION_FLOW))
    expect_gt(length(rv$suggested_connections), 1)

    rv$suggested_connections[[1]]$polarity <- "-"      # an amendment
    rv$approved_connections <- c(1L, 2L)
    before <- rv$suggested_connections

    move_to_previous_step()
    move_to_next_step()

    expect_equal(rv$current_step, review_step(QUESTION_FLOW))
    expect_identical(rv$suggested_connections, before)
    expect_identical(as.integer(unlist(rv$approved_connections)), c(1L, 2L))
  })
})

test_that("D6.2 #16: a changed element set keeps the approvals on the same connections", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    rv$elements <- some_elements()
    rv$current_step <- review_step(QUESTION_FLOW) - 1L
    move_to_next_step()
    rv$approved_connections <- c(1L, 2L)
    kept_keys <- vapply(rv$suggested_connections[1:2], conn_key, "")

    move_to_previous_step()
    els <- rv$elements
    els$drivers <- c(list(list(name = "Coastal development")), els$drivers)  # shifts positions
    rv$elements <- els
    move_to_next_step()

    expect_true(any(vapply(rv$suggested_connections,
                           function(cn) identical(cn$from_name, "Coastal development"), TRUE)))
    # approvals follow their connections by name, never by position
    approved_keys <- vapply(rv$suggested_connections[unlist(rv$approved_connections)], conn_key, "")
    expect_setequal(approved_keys, kept_keys)
    # and no connection is listed twice
    all_keys <- vapply(rv$suggested_connections, conn_key, "")
    expect_false(any(duplicated(all_keys)))
  })
})


test_that("a changed element set drops only the approvals whose element is gone", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    rv$elements <- some_elements()
    rv$current_step <- review_step(QUESTION_FLOW) - 1L
    move_to_next_step()
    rv$approved_connections <- seq_along(rv$suggested_connections)
    gone <- "Litter"
    move_to_previous_step()
    els <- rv$elements
    els$pressures <- Filter(function(e) e$name != gone, els$pressures)
    els$drivers <- c(els$drivers, list(list(name = "Coastal development")))
    rv$elements <- els
    move_to_next_step()
    approved <- rv$suggested_connections[unlist(rv$approved_connections)]
    expect_gt(length(approved), 0)
    expect_false(any(vapply(approved, function(cn) gone %in% c(cn$from_name, cn$to_name), TRUE)))
    # new suggestions wait for review
    expect_gt(length(rv$suggested_connections), length(approved))
  })
})

test_that("after a template load, Back and Finish with no change keep the connections and approvals", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    session$setInputs(template_overfishing = 1)
    session$flushReact()
    n <- length(rv$suggested_connections)
    expect_gt(n, 0)
    appr <- as.integer(unlist(rv$approved_connections))
    before <- vapply(rv$suggested_connections, function(cn) paste(cn$from_name %||% cn$from, cn$to_name %||% cn$to), "")
    rv$current_step <- review_step(QUESTION_FLOW)
    move_to_previous_step()
    move_to_next_step()
    after <- vapply(rv$suggested_connections, function(cn) paste(cn$from_name %||% cn$from, cn$to_name %||% cn$to), "")
    expect_identical(after, before)
    expect_identical(as.integer(unlist(rv$approved_connections)), appr)
  })
})

test_that("D6.2 #16: Back closes the 'Other' text box so the next step shows its buttons", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = empty_project(), i18n = i18n_stub), {
    rv$current_step <- 4L
    rv$show_text_input <- TRUE
    move_to_previous_step()
    expect_equal(rv$current_step, 3L)
    expect_false(isTRUE(rv$show_text_input))
  })
})
