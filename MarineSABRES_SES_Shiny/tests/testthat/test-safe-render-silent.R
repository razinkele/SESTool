# tests/testthat/test-safe-render-silent.R
# req() and validate() stop an output with a "shiny.silent.error" condition,
# which also has class "error". The safe_render* wrappers used to catch it and
# show an "Error:" placeholder where Shiny leaves the output blank (or shows
# the validate() message). CodeRabbit on PR #219: after a loop search found
# nothing, the loop tables and charts showed error boxes.
library(shiny)

wrappers <- c("safe_renderUI", "safe_renderDT", "safe_renderPlot",
              "safe_renderTable", "safe_renderVisNetwork")

for (w in wrappers) {
  local({
    wrapper <- get(w, mode = "function")

    test_that(paste(w, "leaves a req()-stopped output blank, not an error placeholder"), {
      server <- function(input, output, session) {
        output$out <- wrapper({ req(NULL); "never reached" })
      }
      testServer(server, {
        expect_error(output$out, class = "shiny.silent.error")
      })
    })

    test_that(paste(w, "passes a validate() message through"), {
      server <- function(input, output, session) {
        output$out <- wrapper({ shiny::validate(shiny::need(FALSE, "Run the search first")); "never reached" })  # jsonlite::validate masks it in tests
      }
      testServer(server, {
        expect_error(output$out, "Run the search first")
      })
    })

    test_that(paste(w, "still turns a real error into its placeholder"), {
      server <- function(input, output, session) {
        output$out <- wrapper({ stop("boom") })
      }
      testServer(server, {
        expect_no_error(output$out)
      })
    })
  })
}
