# tests/testthat/test-network-hover-highlight.R
# Feedback 2026-12-10 "Highlights on the network" (laguna): hovering an element
# highlighted its connections inconsistently. visNetwork's default "all"
# highlight (2.1.4) keeps every edge whose SOURCE is highlighted, so arrows from
# a neighbour to a greyed-out element stayed coloured, and labelOnly brought
# back labels of second-degree elements left grey. The "hierarchical" algorithm
# with one step each way highlights exactly the elements that affect the
# hovered one and the ones it affects, and greys every edge with a greyed end.
library(visNetwork)
source_for_test("functions/visnetwork_helpers.R")

test_that("ses_highlight_nearest: one step in each direction, no label-only ring", {
  h <- ses_highlight_nearest()
  expect_true(h$enabled)
  expect_true(h$hover)
  expect_equal(h$algorithm, "hierarchical")
  expect_equal(h$degree, list(from = 1, to = 1))
  expect_false(h$labelOnly)
  expect_false(ses_highlight_nearest(hover = FALSE)$hover)
})

test_that("the CLD and graphical SES styling use the direction-aware highlight", {
  nodes <- data.frame(id = 1:2, label = c("A", "B"))
  edges <- data.frame(from = 1, to = 2)
  for (styled in list(apply_standard_styling(visNetwork(nodes, edges)),
                      apply_graphical_ses_styling(visNetwork(nodes, edges)))) {
    hl <- styled$x$highlight
    expect_true(hl$enabled)
    expect_true(hl$hoverNearest)
    expect_equal(hl$algorithm, "hierarchical")
    expect_equal(hl$degree, list(from = 1, to = 1))
    expect_false(hl$labelOnly)
  }
})

test_that("no network view sets its own highlightNearest", {
  root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
  files <- c(list.files(file.path(root, c("modules", "server", "functions")),
                        pattern = "\\.R$", recursive = TRUE, full.names = TRUE),
             file.path(root, "app.R"))
  hits <- character(0)
  for (f in files[file.exists(files)]) {
    lines <- readLines(f, warn = FALSE)
    i <- grep("highlightNearest\\s*=", lines)
    i <- i[!grepl("ses_highlight_nearest\\(", lines[i])]
    i <- i[!grepl("^\\s*#", lines[i])]   # roxygen / comments
    if (length(i)) hits <- c(hits, paste0(basename(f), ":", i))
  }
  expect_equal(hits, character(0))
})
