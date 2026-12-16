# tests/testthat/test-standard-entry-table-editing.R
# Feedback 2026-12-10 "Not possible to edit" / 2026-12-14 "No data" (laguna):
# after loading a saved project the Standard Entry showed Exercise 0 empty and
# the loaded elements could only be looked at — never corrected or deleted.
# Drives the real module: a loaded project, then a table cell edit, a delete,
# and the Exercise 0 form.
source_for_test(c("functions/data_structure.R",
                  "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R",
                  "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R",
                  "functions/persistent_storage.R",
                  "server/event_bus_setup.R",
                  "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

loaded_project <- function() {
  gb <- data.frame(ID = c("GB001", "GB002"), Name = c("Fish catch", "Tourism"),
                   Type = c("Provisioning", "Cultural"), Description = c("", ""),
                   stringsAsFactors = FALSE)
  es <- data.frame(ID = "ES001", Name = "Fish stock", Type = "Provisioning",
                   Description = "", LinkedGB = "GB001", stringsAsFactors = FALSE)
  es_gb <- matrix("+", 1, 2, dimnames = list("ES001", c("GB001", "GB002")))
  list(project_id = "tbl-edit",
       data = list(isa_data = list(
         goods_benefits = gb, ecosystem_services = es,
         adjacency_matrices = list(es_gb = es_gb),
         case_info = list(name = "Curonian Lagoon", description = "Lagoon fisheries",
                          geographic_scope = "Lithuania", temporal_scope = "2000-2024",
                          welfare_impacts = "", key_stakeholders = "Fishers"))))
}

col0 <- function(df, name) match(tolower(name), tolower(names(df))) - 1L  # DT is 0-based

test_that("Exercise 0 shows the case info of a loaded project", {
  pd <- shiny::reactiveVal(loaded_project())
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    html <- output$exercise_0_content$html
    expect_match(html, 'value="Curonian Lagoon"', fixed = TRUE)
    expect_match(html, 'value="Lithuania"', fixed = TRUE)
    expect_match(html, "Lagoon fisheries", fixed = TRUE)
  })
})

test_that("a loaded element's name and description can be edited in its table", {
  pd <- shiny::reactiveVal(loaded_project())
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    gb <- isolate(pd())$data$isa_data$goods_benefits
    session$setInputs(gb_table_cell_edit = list(row = 1, col = col0(gb, "name"), value = "Fish landings"))
    session$setInputs(gb_table_cell_edit = list(row = 2, col = col0(gb, "description"), value = "Beach visits"))

    saved <- isolate(pd())$data$isa_data
    nm <- saved$goods_benefits[[match("name", tolower(names(saved$goods_benefits)))]]
    ds <- saved$goods_benefits[[match("description", tolower(names(saved$goods_benefits)))]]
    expect_equal(nm, c("Fish landings", "Tourism"))
    expect_equal(ds[2], "Beach visits")
    # ID-keyed connections are untouched by a rename
    expect_equal(saved$adjacency_matrices$es_gb["ES001", "GB001"], "+")
  })
})

test_that("an edit to the ID column or a blank name is refused", {
  pd <- shiny::reactiveVal(loaded_project())
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    before <- isolate(pd())$data$isa_data$goods_benefits
    session$setInputs(gb_table_cell_edit = list(row = 1, col = col0(before, "id"), value = "GB999"))
    session$setInputs(gb_table_cell_edit = list(row = 1, col = col0(before, "name"), value = " "))
    expect_identical(isolate(pd())$data$isa_data$goods_benefits, before)
  })
})

test_that("selected loaded elements are deleted with their connections and links", {
  pd <- shiny::reactiveVal(loaded_project())
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    session$setInputs(gb_table_rows_selected = 1L)
    session$setInputs(gb_delete_selected = 1)
    # nothing is deleted until the confirmation
    expect_equal(nrow(isolate(pd())$data$isa_data$goods_benefits), 2)
    session$setInputs(gb_delete_confirm = 1)

    saved <- isolate(pd())$data$isa_data
    gb_ids <- saved$goods_benefits[[match("id", tolower(names(saved$goods_benefits)))]]
    expect_equal(gb_ids, "GB002")
    expect_equal(colnames(saved$adjacency_matrices$es_gb), "GB002")
    linked <- saved$ecosystem_services[[match("linkedgb", tolower(names(saved$ecosystem_services)))]]
    expect_false(grepl("GB001", linked))
    expect_false("GB001" %in% session$getReturned()()$gb_panel_ids)
  })
})

test_that("Exercise 0 falls back to the project name at the project root", {
  prj <- loaded_project()
  prj$project_name <- "Klaipeda strait"
  prj$data$isa_data$case_info <- NULL
  pd <- shiny::reactiveVal(prj)
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    expect_match(output$exercise_0_content$html, 'value="Klaipeda strait"', fixed = TRUE)
  })
})

test_that("Exercise 0 follows a switch between two projects without case info", {
  a <- loaded_project(); a$project_name <- "Project A"; a$data$isa_data$case_info <- NULL
  b <- a; b$project_id <- "tbl-edit-b"; b$project_name <- "Project B"
  pd <- shiny::reactiveVal(a)
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    expect_match(output$exercise_0_content$html, 'value="Project A"', fixed = TRUE)
    pd(b)
    session$flushReact()
    expect_match(output$exercise_0_content$html, 'value="Project B"', fixed = TRUE)
  })
})

test_that("deleting a response drops it from an open response form's links", {
  prj <- loaded_project()
  prj$data$isa_data$responses <- data.frame(ID = "R001", Name = "Quota", stringsAsFactors = FALSE)
  pd <- shiny::reactiveVal(prj)
  msgs <- list()
  # the test session refuses a replaced sendInputMessage: record the update calls
  local_mocked_bindings(updateSelectInput = function(session, inputId, label = NULL,
                                                     choices = NULL, selected = NULL) {
    msgs[[inputId]] <<- list(choices = choices, value = selected)
  }, .package = "shiny")
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    session$setInputs(add_response = 1)
    r2 <- tail(session$getReturned()()$r_panel_ids, 1)
    do.call(session$setInputs, setNames(list("Closure", "R001: Quota"),
                                        paste0(c("r_name_", "r_linkedr_"), r2)))
    r_rows <- isolate(pd())$data$isa_data$responses
    session$setInputs(r_table_rows_selected = match("R001", r_rows[[match("id", tolower(names(r_rows)))]]))
    session$setInputs(r_delete_selected = 1)
    session$setInputs(r_delete_confirm = 1)
    upd <- msgs[[paste0("r_linkedr_", r2)]]
    expect_false(is.null(upd))
    expect_false(any(grepl("R001", unlist(upd$value))))
  })
})
