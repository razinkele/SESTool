# Feedback P47 (2026-12-03): "Could the ranges of score be given (next to the
# terminology explanations)? With only a numeric value it is not
# understandable whether the value is low or high (betweenness, eigenvector)."
# Feedback P48 (2026-12-03): "In the Simplification Methods table, could the
# terms of the methods be explained?"

source_for_test(c("functions/network_analysis.R", "modules/analysis_metrics.R",
                  "modules/analysis_simplify.R"))

root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
langs <- c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")
all_tr <- local({
  out <- list()
  for (f in list.files(file.path(root, "translations"), "\\.json$", recursive = TRUE, full.names = TRUE)) {
    if (grepl("_merged", f)) next
    tr <- jsonlite::fromJSON(f, simplifyVector = FALSE)$translation
    if (is.list(tr)) out <- c(out, tr)
  }
  out
})
key_i18n <- list(t = function(x, ...) x)

range_keys <- paste0("modules.analysis.metrics.range_",
                     c("degree", "betweenness", "closeness", "eigenvector", "pagerank", "relative"))
plain_keys <- paste0("modules.analysis.simplify.plain_",
                     c("siso", "exogenous", "weak", "low_centrality", "element_type"))

test_that("the new help texts exist in all 9 languages", {
  for (k in c(range_keys, plain_keys)) {
    expect_true(k %in% names(all_tr), info = k)
    for (l in langs) expect_true(nzchar(all_tr[[k]][[l]] %||% ""), info = paste(k, l))
  }
})

test_that("P47: the metrics guide shows a score range next to each centrality definition", {
  html <- as.character(metrics_guide_panel(key_i18n))
  for (k in range_keys) expect_true(grepl(k, html, fixed = TRUE), info = k)
  # next to the definition: each range follows its own definition
  defs <- c(degree = "number_of_direct_connections_high_degree_well_conn",
            betweenness = "how_often_a_node_lies_on_shortest_paths_between_ot",
            closeness = "how_close_a_node_is_to_all_other_nodes_high_closen",
            eigenvector = "importance_based_on_connections_to_other_important",
            pagerank = "metrics.pagerank_description")
  for (m in names(defs)) {
    d <- regexpr(defs[[m]], html, fixed = TRUE); r <- regexpr(paste0("range_", m), html, fixed = TRUE)
    expect_true(d > 0 && r > d && r - d < 400, info = m)
  }
})

# The ranges the help states must match what calculate_network_metrics() returns.
graphs <- list(
  chain = list(n = c("A", "B", "C", "D"), e = data.frame(from = c("A", "B", "C"), to = c("B", "C", "D"))),
  loop  = list(n = c("A", "B", "C"), e = data.frame(from = c("A", "B", "C"), to = c("B", "C", "A"))),
  split = list(n = c("A", "B", "C", "D", "E"), e = data.frame(from = c("A", "B", "D"), to = c("B", "C", "E"))),
  star  = list(n = c("H", "A", "B", "C"), e = data.frame(from = c("H", "H", "H", "A"), to = c("A", "B", "C", "H")))
)

test_that("P47: the stated ranges hold for the metrics the app computes", {
  for (nm in names(graphs)) {
    g <- graphs[[nm]]
    nodes <- data.frame(id = g$n, label = g$n, group = "Drivers")
    m <- suppressWarnings(calculate_network_metrics(nodes, g$e))
    n <- length(g$n)
    expect_true(all(m$degree >= 0 & m$degree <= 2 * (n - 1)), info = nm)
    expect_true(all(m$betweenness >= 0 & m$betweenness <= (n - 1) * (n - 2)), info = nm)
    expect_true(all(m$closeness >= 0 & m$closeness <= 1), info = nm)
    expect_true(all(m$eigenvector >= 0 & m$eigenvector <= 1 + 1e-9), info = nm)
    expect_equal(max(m$eigenvector), 1, tolerance = 1e-6, info = nm)
    expect_equal(sum(m$pagerank), 1, tolerance = 1e-6, info = nm)
  }
  # As the closeness text warns: a small detached pair can outscore the main group.
  ms <- calculate_network_metrics(data.frame(id = graphs$split$n, label = graphs$split$n, group = "D"), graphs$split$e)
  expect_gt(ms$closeness[4], ms$closeness[2])
})

test_that("P48: each simplification method has a plain explanation shown without ticking it", {
  html <- as.character(analysis_simplify_ui("s", key_i18n))
  methods <- c(siso = "method_siso", exogenous = "method_exogenous", weak = "method_weak_edges",
               low_centrality = "method_low_centrality", element_type = "method_element_filter")
  for (m in names(methods)) {
    box <- regexpr(paste0('id="s-', methods[[m]], '"'), html)
    expect_true(box > 0, info = m)
    rest <- substring(html, box)
    plain <- regexpr(paste0("plain_", m), rest, fixed = TRUE)
    cond <- regexpr("data-display-if", rest, fixed = TRUE)
    expect_true(plain > 0 && plain < cond, info = m)   # before the hidden details panel
  }
})

test_that("P48: the removed-elements tab explains the method names its Reason column uses", {
  html <- as.character(analysis_simplify_ui("s", key_i18n))
  tab <- substring(html, regexpr('id="s-removed_nodes_table"', html))
  for (k in plain_keys) expect_true(grepl(k, tab, fixed = TRUE), info = k)
})
