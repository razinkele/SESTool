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
  expect_true("Food security" %in% isolate(pd())$data$isa_data$drivers$Name)   # Standard Entry columns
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
  expect_true("Food security" %in% p$drivers$Name)
  expect_true("Fishing" %in% p$activities$Name)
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

# ---------------------------------------------------------------------------
# Save after an edit in the assistant: the project gets only what changed in
# the assistant since it loaded the project. Every other row, column, ID and
# matrix cell stays as Standard Entry saved it.
# ---------------------------------------------------------------------------
recover_edit_save <- function(edit, id = "merge") {
  pd <- shiny::reactiveVal(standard_entry_project())
  before <- isolate(pd())
  out <- NULL
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus(id)), {
    for (i in 1:3) session$flushReact()
    edit(rv)
    session$setInputs(save_to_isa = 1)
    for (i in 1:3) session$flushReact()
    out <<- list(snapshot_current = identical(recovery_snapshot(rv), rv$recovered_snapshot))
  })
  c(list(before = before$data$isa_data, after = isolate(pd())$data$isa_data), out)
}
add_ai_element <- function(rv, cat, name) {
  rv$elements[[cat]] <- c(rv$elements[[cat]],
                          list(list(name = name, description = "", timestamp = Sys.time())))
}

test_that("an assistant edit and Save keeps every Standard Entry field and ID", {
  r <- recover_edit_save(function(rv) add_ai_element(rv, "activities", "Fishing"), "merge1")
  b <- r$before; a <- r$after
  for (k in c("goods_benefits", "ecosystem_services")) expect_identical(a[[k]], b[[k]], info = k)
  expect_equal(a$goods_benefits$Stakeholder, "Fishers")
  expect_equal(a$ecosystem_services$Mechanism, "Spawning grounds")
  expect_identical(a$adjacency_matrices$es_gb, b$adjacency_matrices$es_gb)
  expect_equal(a$activities$Name, "Fishing")
  expect_match(a$activities$ID, "^A0*1$")
  expect_length(validate_matrix_alignment(a), 0)
  expect_true(r$snapshot_current)       # the next Save starts from what was saved
})

test_that("a link approved in the assistant is written by ID and survives a Standard Entry rebuild", {
  r <- recover_edit_save(function(rv) {
    add_ai_element(rv, "activities", "Fishing")
    add_ai_element(rv, "pressures", "Abrasion")
    rv$suggested_connections <- c(rv$suggested_connections, list(list(
      from_type = "activities", from_index = 1, from_name = "Fishing",
      to_type = "pressures", to_index = 1, to_name = "Abrasion",
      polarity = "+", strength = "medium", confidence = 3, matrix = "a_p")))
    rv$approved_connections <- c(rv$approved_connections, length(rv$suggested_connections))
  }, "merge2")
  a <- r$after
  aid <- a$activities$ID; pid <- a$pressures$ID
  expect_equal(a$adjacency_matrices$a_p[aid, pid], "+medium:3")
  expect_true(a$user_edited_matrices$a_p[aid, pid])
  # Standard Entry rebuilds a_p from the (empty) LinkedP column on its next save:
  rb <- rebuild_matrix_from_linked(a$activities, "LinkedP", aid, pid,
                                   existing_matrix = a$adjacency_matrices$a_p,
                                   user_edited_matrix = a$user_edited_matrices$a_p)
  expect_equal(rb$matrix[aid, pid], "+medium:3")
  expect_identical(a$adjacency_matrices$es_gb, r$before$adjacency_matrices$es_gb)
  expect_length(validate_matrix_alignment(a), 0)
})

test_that("an element deleted in the assistant leaves the table, its matrix rows and Linked-to columns", {
  r <- recover_edit_save(function(rv) rv$elements$welfare <- list(), "merge3")
  a <- r$after; b <- r$before
  gid <- b$goods_benefits$ID
  expect_equal(nrow(a$goods_benefits), 0)
  expect_false(gid %in% colnames(a$adjacency_matrices$es_gb))
  expect_false(grepl(gid, a$ecosystem_services$LinkedGB, fixed = TRUE))
  expect_equal(a$ecosystem_services$Mechanism, "Spawning grounds")   # the ES row is untouched otherwise
  expect_length(validate_matrix_alignment(a), 0)
})

test_that("a description changed in the assistant updates only that cell", {
  r <- recover_edit_save(function(rv) rv$elements$welfare[[1]]$description <- "new text", "merge4")
  a <- r$after; b <- r$before
  expect_equal(a$goods_benefits$Description, "new text")
  b$goods_benefits$Description <- "new text"
  expect_identical(a$goods_benefits, b$goods_benefits)
})

test_that("after a merge save, Standard Entry loads the project, mints the next ID and keeps the assistant's link", {
  r <- recover_edit_save(function(rv) {
    add_ai_element(rv, "activities", "Fishing")
    add_ai_element(rv, "pressures", "Abrasion")
    rv$suggested_connections <- c(rv$suggested_connections, list(list(
      from_type = "activities", from_index = 1, from_name = "Fishing",
      to_type = "pressures", to_index = 1, to_name = "Abrasion",
      polarity = "+", strength = "medium", confidence = 3, matrix = "a_p")))
    rv$approved_connections <- c(rv$approved_connections, length(rv$suggested_connections))
  }, "merge5")
  pd <- shiny::reactiveVal(list(project_id = "p33", data = list(isa_data = r$after)))
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("merge5-se")), {
    for (i in 1:3) session$flushReact()
    session$setInputs(add_a = 1)
    ids <- session$getReturned()()$a_panel_ids
    new_id <- setdiff(ids, r$after$activities$ID)
    expect_length(new_id, 1)
    do.call(session$setInputs, setNames(list("Tourism"), paste0("a_name_", new_id)))
    session$setInputs(save_ex4 = 1)
    for (i in 1:3) session$flushReact()
  })
  a <- isolate(pd())$data$isa_data
  expect_false(anyDuplicated(a$activities$ID) > 0)
  expect_setequal(a$activities$Name, c("Fishing", "Tourism"))
  fid <- a$activities$ID[a$activities$Name == "Fishing"]
  pid <- a$pressures$ID[a$pressures$Name == "Abrasion"]
  expect_equal(a$adjacency_matrices$a_p[fid, pid], "+medium:3")
  expect_equal(a$goods_benefits$Stakeholder, "Fishers")
})

test_that("an assistant edit and Save changes nothing else in the project", {
  pd <- shiny::reactiveVal(standard_entry_project())
  before <- isolate(pd())
  before$data$metadata <- list(regional_sea = "Baltic Sea", ecosystem_type = "Lagoon")
  before$data$isa_data$metadata <- list(project_name = "Curonian case", created_by = "Standard Entry")
  pd(before)
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("merge6")), {
    for (i in 1:3) session$flushReact()
    add_ai_element(rv, "activities", "Fishing")
    session$setInputs(save_to_isa = 1)
  })
  after <- isolate(pd())
  expect_identical(after$data$metadata, before$data$metadata)
  expect_equal(after$data$isa_data$metadata$created_by, "Standard Entry")
  expect_equal(after$data$isa_data$metadata$project_name, "Curonian case")
  b <- before$data$isa_data; a <- after$data$isa_data
  for (k in setdiff(union(names(a), names(b)),
                    c("activities", "adjacency_matrices", "user_edited_matrices", "metadata"))) {
    expect_identical(a[[k]], b[[k]], info = k)
  }
  for (k in names(b$adjacency_matrices)) {
    if (!grepl("(^a_)|(_a$)", k)) expect_identical(a$adjacency_matrices[[k]], b$adjacency_matrices[[k]], info = k)
  }
  expect_null(a$connections)        # links stay in the matrices of a Standard Entry project
})

snapshot_of <- function(isa) {
  el <- function(df) lapply(seq_len(nrow(df)), function(i)
    list(name = df$Name[i], description = df$Description[i], timestamp = Sys.time()))
  list(elements = list(drivers = list(), activities = list(), pressures = list(), states = list(),
                       impacts = el(isa$ecosystem_services), welfare = el(isa$goods_benefits),
                       responses = list()),
       suggested = list(), approved = list(), context = list())
}

test_that("a link new to the assistant does not replace one Standard Entry set", {
  p <- standard_entry_project()
  isa <- p$data$isa_data
  base <- snapshot_of(isa)
  cur <- base
  cur$suggested <- list(list(from_type = "impacts", from_index = 1, from_name = "Fish provision",
                             to_type = "welfare", to_index = 1, to_name = "Fish catch",
                             polarity = "-", strength = "strong", confidence = 5, matrix = "es_gb"))
  cur$approved <- 1
  rv <- list(elements = cur$elements, suggested_connections = cur$suggested,
             approved_connections = cur$approved, context = list())
  out <- merge_into_project(rv, p, base)
  expect_identical(out$data$isa_data$adjacency_matrices$es_gb, isa$adjacency_matrices$es_gb)
})

test_that("matrices keyed by element name are merged into, re-keyed by ID", {
  p <- standard_entry_project()
  isa <- p$data$isa_data
  m <- isa$adjacency_matrices$es_gb
  dimnames(m) <- list(isa$ecosystem_services$Name, isa$goods_benefits$Name)
  p$data$isa_data$adjacency_matrices$es_gb <- m
  p$data$isa_data$user_edited_matrices$es_gb <- NULL
  base <- snapshot_of(isa)
  cur <- base
  cur$elements$activities <- list(list(name = "Fishing", description = "", timestamp = Sys.time()))
  rv <- list(elements = cur$elements, suggested_connections = list(), approved_connections = list(),
             context = list())
  out <- merge_into_project(rv, p, base)
  expect_false(is.null(out))
  e <- out$data$isa_data$adjacency_matrices$es_gb
  expect_equal(dimnames(e), list(isa$ecosystem_services$ID, isa$goods_benefits$ID))
  expect_equal(unname(e[1, 1]), unname(m[1, 1]))
  expect_equal(out$data$isa_data$goods_benefits$Stakeholder, "Fishers")
  expect_length(validate_matrix_alignment(out$data$isa_data), 0)
})

test_that("a model built in the assistant: after its first Save, later Saves keep what Standard Entry added", {
  pd <- shiny::reactiveVal(list(project_id = "nb", data = list(isa_data = list())))
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("nobase")), {
    for (i in 1:2) session$flushReact()
    rv$current_step <- 5
    add_ai_element(rv, "welfare", "Fish catch")
    session$setInputs(save_to_isa = 1)
    for (i in 1:3) session$flushReact()
    expect_equal(rv$current_step, 5)              # saving mid-way does not jump to the end
    # Standard Entry fills in the stakeholder
    p <- isolate(pd()); gb <- p$data$isa_data$goods_benefits
    sc <- intersect(c("Stakeholder", "stakeholder"), names(gb))[1]
    gb[[sc]] <- "Fishers"; p$data$isa_data$goods_benefits <- gb; pd(p)
    for (i in 1:3) session$flushReact()
    expect_equal(rv$current_step, 5)
    add_ai_element(rv, "activities", "Fishing")
    session$setInputs(save_to_isa = 2)
    for (i in 1:3) session$flushReact()
  })
  a <- isolate(pd())$data$isa_data
  sc <- intersect(c("Stakeholder", "stakeholder"), names(a$goods_benefits))[1]
  expect_equal(a$goods_benefits[[sc]], "Fishers")
  nc <- intersect(c("Name", "name"), names(a$activities))[1]
  expect_equal(a$activities[[nc]], "Fishing")
})

test_that("a project saved to JSON and loaded again is merged into, not rewritten", {
  p <- standard_entry_project()
  js <- jsonlite::toJSON(with_matrix_dimnames_sidecar(p), auto_unbox = TRUE, null = "null", na = "null")
  loaded <- normalize_json_project_data(jsonlite::fromJSON(js, simplifyVector = TRUE))
  isa <- loaded$data$isa_data
  col <- function(df, n) df[[intersect(c(n, tolower(n)), names(df))[1]]]
  el <- function(df) lapply(seq_len(nrow(df)), function(i)
    list(name = col(df, "Name")[i], description = col(df, "Description")[i], timestamp = Sys.time()))
  base <- list(elements = list(drivers = list(), activities = list(), pressures = list(), states = list(),
                               impacts = el(isa$ecosystem_services), welfare = el(isa$goods_benefits),
                               responses = list()),
               suggested = list(), approved = list(), context = list())
  cur <- base
  cur$elements$activities <- list(list(name = "Fishing", description = "", timestamp = Sys.time()))
  rv <- list(elements = cur$elements, suggested_connections = list(), approved_connections = list(),
             context = list())
  out <- merge_into_project(rv, loaded, base)
  expect_false(is.null(out))
  expect_equal(col(out$data$isa_data$goods_benefits, "Stakeholder"), "Fishers")
  expect_identical(out$data$isa_data$adjacency_matrices$es_gb, isa$adjacency_matrices$es_gb)
})

test_that("suggestions still waiting for review survive a Save and the reload after it", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("pending")), {
    for (i in 1:3) session$flushReact()
    add_ai_element(rv, "activities", "Fishing")
    add_ai_element(rv, "pressures", "Abrasion")
    add_ai_element(rv, "drivers", "Food security")
    mk <- function(ft, fn, tt, tn, m) list(from_type = ft, from_index = 1, from_name = fn,
                                         to_type = tt, to_index = 1, to_name = tn, polarity = "+",
                                         strength = "medium", confidence = 3, matrix = m)
    n0 <- length(rv$suggested_connections)
    rv$suggested_connections <- c(rv$suggested_connections,
      list(mk("activities", "Fishing", "pressures", "Abrasion", "a_p"),
           mk("drivers", "Food security", "activities", "Fishing", "d_a")))
    rv$approved_connections <- c(rv$approved_connections, n0 + 1)     # only the first approved
    session$setInputs(save_to_isa = 1)
    for (i in 1:3) session$flushReact()
    key <- function(cn) paste(cn$from_name, cn$to_name)
    sug <- vapply(rv$suggested_connections, key, "")
    expect_true("Food security Fishing" %in% sug)                     # still there
    appr <- vapply(rv$suggested_connections[unlist(rv$approved_connections)], key, "")
    expect_true("Fishing Abrasion" %in% appr)
    expect_false("Food security Fishing" %in% appr)                   # and still not approved
    # a second Save has nothing new
    before <- isolate(pd())
    session$setInputs(save_to_isa = 2)
    expect_identical(isolate(pd())$data$isa_data, before$data$isa_data)
  })
})

test_that("an assistant-built model with responses: responses get IDs and later Saves still merge", {
  pd <- shiny::reactiveVal(list(project_id = "resp", data = list(isa_data = list())))
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("resp")), {
    for (i in 1:2) session$flushReact()
    add_ai_element(rv, "welfare", "Fish catch")
    add_ai_element(rv, "responses", "Fishing quotas")
    session$setInputs(save_to_isa = 1)
    for (i in 1:3) session$flushReact()
    r <- isolate(pd())$data$isa_data$responses
    idc <- intersect(c("ID", "id"), names(r))[1]
    expect_false(is.na(idc))
    expect_match(r[[idc]], "^R0*1$")
    p <- isolate(pd()); gb <- p$data$isa_data$goods_benefits
    sc <- intersect(c("Stakeholder", "stakeholder"), names(gb))[1]
    gb[[sc]] <- "Fishers"; p$data$isa_data$goods_benefits <- gb; pd(p)
    for (i in 1:3) session$flushReact()
    add_ai_element(rv, "activities", "Fishing")
    session$setInputs(save_to_isa = 2)
    for (i in 1:3) session$flushReact()
  })
  a <- isolate(pd())$data$isa_data
  sc <- intersect(c("Stakeholder", "stakeholder"), names(a$goods_benefits))[1]
  expect_equal(a$goods_benefits[[sc]], "Fishers")
})

test_that("merge gives IDs to a table that has none instead of rewriting the project", {
  p <- standard_entry_project()
  p$data$isa_data$responses <- data.frame(name = "Fishing quotas", description = "", indicator = "",
                                          stringsAsFactors = FALSE)
  isa <- p$data$isa_data
  base <- snapshot_of(isa)
  base$elements$responses <- list(list(name = "Fishing quotas", description = "", timestamp = Sys.time()))
  cur <- base
  cur$elements$activities <- list(list(name = "Fishing", description = "", timestamp = Sys.time()))
  rv <- list(elements = cur$elements, suggested_connections = list(), approved_connections = list(),
             context = list())
  out <- merge_into_project(rv, p, base)
  expect_false(is.null(out))
  expect_equal(out$data$isa_data$responses$id, "R001")   # the table's own (lowercase) column style
  expect_equal(out$data$isa_data$goods_benefits$Stakeholder, "Fishers")
})

test_that("the assistant's own Save does not reload it: rows keep their positions, a second Save changes nothing", {
  pd <- shiny::reactiveVal(standard_entry_project())
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("noreload")), {
    for (i in 1:3) session$flushReact()
    add_ai_element(rv, "activities", "Fishing")
    add_ai_element(rv, "pressures", "Abrasion")
    add_ai_element(rv, "drivers", "Food security")
    mk <- function(ft, fn, tt, tn, m) list(from_type = ft, from_index = 1, from_name = fn,
                                         to_type = tt, to_index = 1, to_name = tn, polarity = "+",
                                         strength = "medium", confidence = 3, matrix = m)
    n0 <- length(rv$suggested_connections)
    rv$suggested_connections <- c(rv$suggested_connections,
      list(mk("activities", "Fishing", "pressures", "Abrasion", "a_p"),
           mk("drivers", "Food security", "activities", "Fishing", "d_a"),
           mk("welfare", "Fish catch", "drivers", "Food security", "gb_d")))
    rv$approved_connections <- c(rv$approved_connections, n0 + 1:3)
    session$setInputs(save_to_isa = 1)
    for (i in 1:3) session$flushReact()
    expect_gte(length(unlist(rv$approved_connections)), 3)
    isa <- isolate(pd())$data$isa_data
    expect_true(project_matches_assistant(isa, rv))
    # a within-category link the assistant does not model does not count
    pid <- isa$pressures[[intersect(c("ID", "id"), names(isa$pressures))[1]]][1]
    isa$adjacency_matrices$p_p <- matrix("+medium:3", 1, 1, dimnames = list(pid, pid))
    expect_true(project_matches_assistant(isa, rv))
    # a link removed in Standard Entry does
    isa$adjacency_matrices$a_p[] <- ""
    expect_false(project_matches_assistant(isa, rv))
    # the review panel rejects the second of the approved links (on_reject)
    mid <- sort(unlist(rv$approved_connections))[2]
    rv$approved_connections <- setdiff(unlist(rv$approved_connections), mid)
    sug_before <- rv$suggested_connections
    appr_before <- rv$approved_connections
    session$setInputs(save_to_isa = 2)
    for (i in 1:3) session$flushReact()
    key <- function(cn) paste(cn$from_name, cn$to_name)
    expect_identical(vapply(rv$suggested_connections, key, ""), vapply(sug_before, key, ""))
    expect_identical(sort(unlist(rv$approved_connections)), sort(unlist(appr_before)))
    after2 <- isolate(pd())$data$isa_data
    session$setInputs(save_to_isa = 3)
    for (i in 1:3) session$flushReact()
    expect_identical(isolate(pd())$data$isa_data$adjacency_matrices, after2$adjacency_matrices)
  })
})

test_that("adding an element and going through the review again keeps the project's links on Save", {
  pd <- shiny::reactiveVal(standard_entry_project())
  cells_before <- local({
    m <- isolate(pd())$data$isa_data$adjacency_matrices
    sum(vapply(m, function(x) sum(nzchar(x[!is.na(x)])), 0))
  })
  expect_gt(cells_before, 0)
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("regen")), {
    for (i in 1:3) session$flushReact()
    review <- which(vapply(QUESTION_FLOW, function(s) s$type, "") == "connection_review") - 1L
    rv$current_step <- review
    move_to_previous_step()
    add_ai_element(rv, "activities", "Fishing")
    move_to_next_step()
    expect_equal(rv$current_step, review)
    session$setInputs(save_to_isa = 1)
    for (i in 1:3) session$flushReact()
  })
  m <- isolate(pd())$data$isa_data$adjacency_matrices
  expect_gte(sum(vapply(m, function(x) sum(nzchar(x[!is.na(x)])), 0)), cells_before)
})
