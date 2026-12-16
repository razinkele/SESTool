# test-network-legend-zoom.R
# User feedback 2026-12-16 "Legend" (laguna): "It's really hard to make the
# legend the proper size once you move, could there be like a button: fit to
# screen?". visNetwork's legend is a small network of its own, and visLegend()
# leaves zoom on, so scrolling over it zoomed it with no way back. With zoom
# off the legend always stays fitted to its panel.
library(visNetwork)
source_for_test("functions/visnetwork_helpers.R")

test_that("the CLD legend cannot be zoomed out of shape", {
  nodes <- data.frame(id = 1:2, label = c("A", "B"), group = c("Drivers", "Activities"))
  edges <- data.frame(from = 1, to = 2)
  styled <- apply_standard_styling(visNetwork(nodes, edges))
  expect_false(is.null(styled$x$legend))
  expect_false(styled$x$legend$zoom)
})

test_that("no visLegend() call leaves legend zoom on", {
  root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
  files <- c(list.files(file.path(root, c("modules", "server", "functions")),
                        pattern = "\\.R$", recursive = TRUE, full.names = TRUE),
             file.path(root, "app.R"))
  hits <- character(0)
  for (f in files[file.exists(files)]) {
    txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
    txt <- gsub('"[^"\n]*"', '""', txt)   # e.g. "DAPSI(W)R(M)" would unbalance the brackets
    txt <- gsub("#[^\n]*", "", txt)        # comments that mention visLegend()
    calls <- regmatches(txt, gregexpr("visLegend\\((?:[^()]|\\((?:[^()]|\\([^()]*\\))*\\))*\\)", txt, perl = TRUE))[[1]]
    calls <- calls[!grepl("zoom\\s*=\\s*FALSE", calls)]
    if (length(calls)) hits <- c(hits, paste0(basename(f), ": ", substr(gsub("\\s+", " ", calls), 1, 60)))
  }
  expect_equal(hits, character(0))
})
