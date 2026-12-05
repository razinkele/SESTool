# Feedback P33 (2026-11-24): after saving Exercise 1 in Standard Entry, the
# Goods & Benefits table showed no Stakeholder, Importance or Trend (and the
# Type was replaced by "Good/Benefit/Welfare").
#
# Cause: the AI assistant module runs in every session, opened or not. Its
# recovery observer copies a project that has elements into the assistant and
# sets step 11; reaching step 11 fires the assistant's one-time auto-save,
# which rewrote every element table and rebuilt the connection matrices in the
# assistant's own format. A project the assistant only loaded has nothing new
# to save: recovery must leave the project as it is.

source_for_test(c("functions/data_structure.R", "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R", "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R", "functions/persistent_storage.R",
                  "server/event_bus_setup.R", "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

local({
  td <- getwd()
  root <- if (basename(td) == "testthat") dirname(dirname(td)) else td
  old_wd <- setwd(root)                     # the module sources its parts by relative path
  on.exit(setwd(old_wd), add = TRUE)
  for (sm in c("modules/ai_isa/connection_generator.R", "modules/ai_isa/ui_components.R",
               "modules/ai_isa/question_flow.R", "modules/ai_isa/data_persistence.R",
               "modules/ai_isa/ui_renderers.R", "modules/ai_isa/template_handlers.R",
               "modules/ai_isa/action_handlers.R", "modules/ai_isa/step_navigation.R",
               "modules/ai_isa_assistant_module.R")) {
    sys.source(file.path(root, sm), envir = .GlobalEnv)
  }
})
ai_isa_assistant_server <- get("ai_isa_assistant_server", envir = .GlobalEnv)

# A project as Standard Entry saves it: one Good & Benefit with Stakeholder,
# Importance and Trend, one Ecosystem Service linked to it with a sign.
standard_entry_project <- function() {
  pd <- shiny::reactiveVal(list(project_id = "p33", data = list(isa_data = list())))
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("p33-se")), {
    session$flushReact()
    session$setInputs(add_gb = 1)
    g <- session$getReturned()()$gb_panel_ids[[1]]
    do.call(session$setInputs, setNames(
      list("Fish catch", "Provisioning", "d", "Fishers", "High", "Stable"),
      paste0(c("gb_name_", "gb_type_", "gb_desc_", "gb_stakeholder_", "gb_importance_", "gb_trend_"), g)))
    session$setInputs(save_ex1 = 1)
    session$setInputs(add_es = 1)
    e <- session$getReturned()()$es_panel_ids[[1]]
    do.call(session$setInputs, setNames(
      list("Fish provision", "Provisioning", "d", paste0(g, ": Fish catch"), "Spawning grounds", "4"),
      paste0(c("es_name_", "es_type_", "es_desc_", "es_linkedgb_", "es_mechanism_", "es_confidence_"), e)))
    session$setInputs(save_ex2a = 1)
    answer_sign_dialog(session, sign_choice$pending(), setNames("+", paste0(e, "|", g)))
  })
  isolate(pd())
}

test_that("P33: the fixture is a real Standard Entry project", {
  p <- standard_entry_project()
  gb <- p$data$isa_data$goods_benefits
  expect_equal(gb$Stakeholder, "Fishers")
  expect_equal(gb$Importance, "High")
  expect_equal(gb$Trend, "Stable")
  expect_equal(gb$Type, "Provisioning")
  expect_equal(nrow(p$data$isa_data$ecosystem_services), 1)
  expect_true(any(nzchar(unlist(p$data$isa_data$adjacency_matrices))))
})

test_that("P33: the AI assistant's recovery does not rewrite a Standard Entry project", {
  before <- standard_entry_project()
  pd <- shiny::reactiveVal(before)
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("p33-ai")), {
    for (i in 1:3) session$flushReact()
    expect_equal(rv$current_step, 11)                 # the project was recovered into the assistant
    expect_gt(length(rv$elements$welfare), 0)
  })
  after <- isolate(pd())
  gb <- after$data$isa_data$goods_benefits
  expect_equal(gb$Stakeholder, "Fishers")
  expect_equal(gb$Importance, "High")
  expect_equal(gb$Trend, "Stable")
  expect_equal(gb$Type, "Provisioning")
  expect_equal(after$data$isa_data$ecosystem_services$Mechanism,
               before$data$isa_data$ecosystem_services$Mechanism)
  # Nothing in the project's ISA data changes: element tables and matrices alike.
  expect_identical(after$data$isa_data, before$data$isa_data)
})

# The step-11 auto-save itself must keep working for frameworks the assistant
# builds: a fresh session, and a session that recovered a project and then
# started over.
wizard_elements <- function() {
  el <- function(n) list(name = n, description = "", timestamp = Sys.time())
  list(drivers = list(el("Food security")), activities = list(el("Fishing")),
       pressures = list(el("Fish removal")), states = list(el("Fish stock")),
       impacts = list(el("Fish provision")), welfare = list(el("Fish catch")),
       responses = list())
}

test_that("a framework built in the assistant is still auto-saved at step 11", {
  pd <- shiny::reactiveVal(list(project_id = "wiz", data = list(isa_data = list())))
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("wiz")), {
    session$flushReact()
    rv$elements <- wizard_elements()
    rv$current_step <- 11
    session$flushReact()
  })
  expect_equal(nrow(isolate(pd())$data$isa_data$goods_benefits), 1)
  expect_equal(nrow(isolate(pd())$data$isa_data$drivers), 1)
})

test_that("after recovering a project and starting over, a new framework is auto-saved", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("wiz2")), {
    for (i in 1:3) session$flushReact()
    expect_true(isTRUE(rv$auto_saved_step_10))   # recovered: nothing to save
    session$setInputs(confirm_start_over = 1)
    expect_false(isTRUE(rv$auto_saved_step_10))
    rv$elements <- wizard_elements()
    rv$current_step <- 11
    session$flushReact()
  })
  expect_equal(isolate(pd())$data$isa_data$drivers$name, "Food security")
})

# Save in the assistant right after it loaded a project, with nothing changed
# there, rewrote the project in the assistant's format (Type, Stakeholder,
# Importance, Trend and Mechanism lost, matrices re-keyed by name). With
# nothing new in the assistant, Save writes nothing and says so.
test_that("Save with nothing changed since recovery leaves the project untouched", {
  before <- standard_entry_project()
  pd <- shiny::reactiveVal(before)
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("save0")), {
    for (i in 1:3) session$flushReact()
    session$setInputs(save_to_isa = 1)
  })
  expect_identical(isolate(pd())$data$isa_data, before$data$isa_data)
})

test_that("Save after a change in the assistant still saves", {
  before <- standard_entry_project()
  pd <- shiny::reactiveVal(before)
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("save1")), {
    for (i in 1:3) session$flushReact()
    rv$elements$drivers <- c(rv$elements$drivers,
                             list(list(name = "Food security", description = "", timestamp = Sys.time())))
    session$setInputs(save_to_isa = 1)
  })
  expect_true("Food security" %in% isolate(pd())$data$isa_data$drivers$name)
})

test_that("after Start over, Save saves the new framework", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("save2")), {
    for (i in 1:3) session$flushReact()
    session$setInputs(confirm_start_over = 1)
    rv$elements <- wizard_elements()
    session$setInputs(save_to_isa = 1)
  })
  expect_equal(isolate(pd())$data$isa_data$drivers$name, "Food security")
})

test_that("Save after changing only the project context still saves it", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("save3")), {
    for (i in 1:3) session$flushReact()
    rv$context$project_name <- "Curonian Lagoon"
    session$setInputs(save_to_isa = 1)
  })
  expect_equal(isolate(pd())$data$isa_data$metadata$project_name, "Curonian Lagoon")
})

# While the assistant still holds only what it loaded, it follows the project:
# work saved in Standard Entry afterwards is reloaded into it, so an
# assistant Save later cannot write the stale copy over that work.
add_driver_in_project <- function(pd, name) {
  p <- isolate(pd())
  d <- p$data$isa_data$drivers
  new <- data.frame(ID = "D001", Name = name, Description = "", stringsAsFactors = FALSE)
  p$data$isa_data$drivers <- if (is.data.frame(d) && nrow(d) > 0) rbind(d[, names(new)], new) else new
  pd(p)
}

test_that("an untouched assistant reloads the project after Standard Entry saves", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("refresh1")), {
    for (i in 1:3) session$flushReact()
    add_driver_in_project(pd, "Food security")
    for (i in 1:3) session$flushReact()
    expect_true("Food security" %in% vapply(rv$elements$drivers, `[[`, "", "name"))
    # still nothing of its own to save
    before <- isolate(pd())
    session$setInputs(save_to_isa = 1)
    expect_identical(isolate(pd())$data$isa_data, before$data$isa_data)
  })
})

test_that("an element added in Standard Entry survives a later edit and Save in the assistant", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("refresh2")), {
    for (i in 1:3) session$flushReact()
    add_driver_in_project(pd, "Food security")
    for (i in 1:3) session$flushReact()
    rv$elements$activities <- c(rv$elements$activities,
                                list(list(name = "Fishing", description = "", timestamp = Sys.time())))
    session$setInputs(save_to_isa = 1)
  })
  p <- isolate(pd())$data$isa_data
  expect_true("Food security" %in% p$drivers$name)
  expect_true("Fishing" %in% p$activities$name)
})

test_that("an assistant with its own edits is not reloaded when the project changes", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("refresh3")), {
    for (i in 1:3) session$flushReact()
    rv$elements$activities <- list(list(name = "Fishing", description = "", timestamp = Sys.time()))
    add_driver_in_project(pd, "Food security")
    for (i in 1:3) session$flushReact()
    expect_equal(vapply(rv$elements$activities, `[[`, "", "name"), "Fishing")
    expect_false("Food security" %in% vapply(rv$elements$drivers, `[[`, "", "name"))
  })
})
