# The simplification page printed "NULL" under its "no simplification yet"
# instruction: renderPrint() prints the value of `return()`.
source_for_test("modules/analysis_simplify.R")
analysis_simplify_server <- get("analysis_simplify_server", envir = .GlobalEnv)

test_that("summary and log before any simplification do not print NULL", {
  pd <- shiny::reactiveVal(init_session_data())
  testServer(analysis_simplify_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    s <- output$simplified_summary
    expect_match(s, "no_simplification_yet|simplification", ignore.case = TRUE)
    expect_false(grepl("NULL", s))
    expect_false(grepl("NULL", output$simplification_log))
  })
})
