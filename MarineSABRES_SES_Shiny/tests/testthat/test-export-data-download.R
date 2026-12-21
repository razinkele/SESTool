# tests/testthat/test-export-data-download.R
# Feedback #67 "Can't export data: Excel": drives the real Export-page download
# handler with a CLD built by create_nodes_df()/create_edges_df() (whose edges
# carry the `dashes` list column) and checks the FILE, because the handler
# catches errors and only shows a notification.
library(shiny)
source_for_test(c("functions/visnetwork_helpers.R",
                  "functions/export_functions.R",
                  "modules/export_reports_module.R"))
if (exists("export_reports_server", envir = .GlobalEnv)) {
  export_reports_server <- get("export_reports_server", envir = .GlobalEnv)
}
i18n <- list(t = function(key) key)

fixture_isa <- function() list(
  goods_benefits = data.frame(ID = c("GB001", "GB002"), Name = c("Food", "Income"),
                              Type = "Provisioning", Description = "", Stakeholder = "",
                              Importance = "High", Trend = "Stable", stringsAsFactors = FALSE),
  ecosystem_services = data.frame(ID = "ES001", Name = "Fish stock", Type = "Provisioning",
                                  Description = "", LinkedGB = "GB001|GB002", Mechanism = "",
                                  Confidence = "High", stringsAsFactors = FALSE),
  drivers = data.frame(ID = "D001", Name = "Demand", Type = "", Description = "", LinkedA = "",
                       Trend = "", Controllability = "", stringsAsFactors = FALSE),
  adjacency_matrices = list(
    es_gb = matrix(c("+strong:4", "-weak:2"), nrow = 1, dimnames = list("ES001", c("GB001", "GB002"))),
    gb_d  = matrix(c("+medium:3", ""), nrow = 2, ncol = 1, dimnames = list(c("GB001", "GB002"), "D001"))
  )
)

fixture_project <- function() {
  pd <- init_session_data()
  isa <- fixture_isa()
  pd$data$isa_data <- isa
  pd$data$cld$nodes <- create_nodes_df(isa)
  pd$data$cld$edges <- create_edges_df(isa, isa$adjacency_matrices)
  pd
}

test_that("the fixture CLD edges carry a list column, as in the app", {
  edges <- fixture_project()$data$cld$edges
  expect_gt(nrow(edges), 0)
  expect_true(any(vapply(edges, is.list, logical(1))))
})

test_that("Export page Excel download with every component writes a readable workbook (#67)", {
  skip_if_not_installed("openxlsx")
  testServer(export_reports_server,
             args = list(project_data_reactive = reactiveVal(fixture_project()), i18n = i18n), {
    session$setInputs(export_data_format = "Excel (.xlsx)",
                      export_data_components = c("metadata", "pims", "isa_data", "cld",
                                                 "analysis", "responses"))
    path <- output$download_data
    expect_true(file.exists(path) && file.size(path) > 0)
    expect_equal(readBin(path, "raw", 2), as.raw(c(0x50, 0x4B)))
    fx <- tempfile(fileext = ".xlsx"); on.exit(unlink(fx), add = TRUE)
    file.copy(path, fx, overwrite = TRUE)
    expect_true(all(c("cld_nodes", "cld_edges", "goods_benefits") %in% openxlsx::getSheetNames(fx)))
    edges <- openxlsx::read.xlsx(fx, sheet = "cld_edges")
    expect_equal(nrow(edges), nrow(fixture_project()$data$cld$edges))
  })
})
