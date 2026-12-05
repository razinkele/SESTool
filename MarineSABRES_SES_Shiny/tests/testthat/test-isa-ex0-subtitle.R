# Feedback P31 (2026-11-24): "Why is the first step called 'Exercise 0:
# Complexity' when it only sets the context?" The name follows the ISA
# handbook ("Unfolding complexity"); a line under the heading now says what
# the step is for.

source_for_test(c("functions/data_structure.R", "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R", "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R", "functions/persistent_storage.R",
                  "server/event_bus_setup.R", "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)
root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
tr <- jsonlite::fromJSON(file.path(root, "translations/modules/isa_data_entry.json"),
                         simplifyVector = FALSE)$translation

test_that("P31: Exercise 0 says it sets the case context", {
  key <- "modules.isa.data_entry.ex0.sets_context"
  pd <- shiny::reactiveVal(list(project_id = "p31", data = list(isa_data = list())))
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = list(t = function(x, ...) x),
                         event_bus = create_event_bus("p31")), {
    session$flushReact()
    expect_match(output$exercise_0_content$html, key, fixed = TRUE)
  })
  for (l in c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")) {
    expect_true(nzchar(tr[[key]][[l]] %||% ""), info = l)
  }
})
