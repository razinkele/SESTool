# The bundled example project (data/example_baltic_sea_fisheries.rds, from
# data/example_baltic_sea_fisheries.R) keeps its links under the older
# reverse matrix names (a_d, p_a, mpf_p, es_mpf, gb_es, d_gb), keyed by element
# names. It holds the feedback loop
#   Commercial cod catch (GB) -> Market demand (D) -> ... -> Commercial cod catch.
# Loop Detection found no loops in it on the live site (2026-12-22 check). This
# pins what the diagram and the cycle search make of the file as shipped.
source_for_test(c("functions/visnetwork_helpers.R", "functions/network_analysis.R"))

example_isa <- function() {
  td <- getwd()
  root <- if (basename(td) == "testthat") dirname(dirname(td)) else td
  p <- readRDS(file.path(root, "data", "example_baltic_sea_fisheries.rds"))
  isa <- if (!is.null(p$data$isa_data)) p$data$isa_data else p$isa_data
  testthat::expect_false(is.null(isa))
  isa
}

test_that("the example project's diagram has links in every step of the chain", {
  isa <- example_isa()
  am <- isa$adjacency_matrices
  message("example matrices: ", paste(sprintf("%s %dx%d (%d links)", names(am),
          vapply(am, nrow, 1L), vapply(am, ncol, 1L),
          vapply(am, function(m) sum(!is.na(m) & nzchar(m)), 1L)), collapse = "; "))
  nodes <- create_nodes_df(isa)
  edges <- create_edges_df(isa, am)
  message("nodes ", nrow(nodes), ", edges ", nrow(edges))
  expect_gt(nrow(edges), 0)
  pre <- function(x) sub("_.*$", "", x)
  steps <- unique(paste(pre(edges$from), pre(edges$to), sep = ">"))
  message("steps: ", paste(sort(steps), collapse = ", "))
  for (s in c("D>A", "A>P", "P>MPF", "MPF>ES", "ES>GB", "GB>D")) {
    expect_true(s %in% steps, info = s)
  }
  # every edge joins two nodes of the diagram
  expect_true(all(edges$from %in% nodes$id) && all(edges$to %in% nodes$id))
})

test_that("Loop Detection's cycle search finds the example project's feedback loops", {
  isa <- example_isa()
  nodes <- create_nodes_df(isa)
  edges <- create_edges_df(isa, isa$adjacency_matrices)
  cycles <- find_all_cycles(nodes, edges, max_length = 8, max_cycles = 500)
  message("cycles found: ", length(cycles))
  expect_gt(length(cycles), 0)
  expect_null(attr(cycles, "skipped_components"))
})
