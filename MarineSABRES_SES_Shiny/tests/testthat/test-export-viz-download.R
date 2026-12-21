# tests/testthat/test-export-viz-download.R
# Feedback #68 "Can't export visualizations": drives the real Export-page
# image download with a CLD built by create_nodes_df()/create_edges_df()
# (vis.js shapes incl. the driver octagon image) and checks the FILE, because
# the handler catches errors and only shows a notification.
library(shiny)
source_for_test(c("functions/visnetwork_helpers.R",
                  "functions/network_analysis.R",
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

test_that("the fixture CLD nodes carry vis.js shapes igraph cannot draw", {
  shapes <- fixture_project()$data$cld$nodes$shape
  expect_true(any(!shapes %in% igraph::shapes()))
})

signature <- list(
  "PNG (.png)" = as.raw(c(0x89, 0x50, 0x4E, 0x47)),   # \x89PNG
  "PDF (.pdf)" = charToRaw("%PDF"),
  "SVG (.svg)" = NULL
)

for (fmt in names(signature)) {
  test_that(paste("Export page", fmt, "network download writes the image (#68)"), {
    testServer(export_reports_server,
               args = list(project_data_reactive = reactiveVal(fixture_project()), i18n = i18n), {
      session$setInputs(export_viz_format = fmt, export_viz_width = 800, export_viz_height = 600)
      path <- output$download_viz
      expect_true(file.exists(path) && file.size(path) > 0)
      sig <- signature[[fmt]]
      if (is.null(sig)) {
        expect_match(paste(readLines(path, n = 5, warn = FALSE), collapse = "\n"), "<svg|<\\?xml")
      } else {
        expect_equal(readBin(path, "raw", length(sig)), sig)
      }
    })
  })
}
