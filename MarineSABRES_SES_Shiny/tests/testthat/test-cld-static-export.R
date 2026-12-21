# tests/testthat/test-cld-static-export.R
# Feedback #68 "Can't export visualizations": the PNG/SVG/PDF export handed the
# CLD nodes (made for visNetwork) straight to igraph, whose plot() stopped with
# "Bad vertex shapes: triangle, dot, diamond, hexagon, image, triangleDown".
# build_cld_static_graph() must give igraph only shapes it knows, and the graph
# must plot.
source_for_test("functions/network_analysis.R")

make_cld <- function() {
  nodes <- data.frame(
    id = c("GB_1", "ES_1", "MPF_1", "P_1", "A_1", "D_1", "R_1"),
    label = c("Fish catch", "Food provision", "Fish stock", "Bycatch",
              "Fishing", "Food security", "Quota"),
    shape = c("triangle", "square", "dot", "diamond", "hexagon", "image", "triangleDown"),
    image = c(NA, NA, NA, NA, NA, "shapes/octagon.svg", NA),
    color = c("#FFF1A2", "#7CDBB4", "#A4C8E0", "#F2A07B", "#C7A2D8", "#E0C3E4", "#9DD3CB"),
    title = "<b>tooltip</b>",
    stringsAsFactors = FALSE
  )
  edges <- data.frame(
    from = c("D_1", "A_1", "P_1", "MPF_1", "ES_1", "GB_1", "R_1", "X_9"),
    to   = c("A_1", "P_1", "MPF_1", "ES_1", "GB_1", "D_1", "A_1", "A_1"),
    polarity = c("+", "+", "-", "+", "+", "+", "-", "+"),
    label = c("+", "+", "-", "+", "+", "+", "-", "+"),
    stringsAsFactors = FALSE
  )
  edges$dashes <- I(rep(list(FALSE), nrow(edges)))
  list(nodes = nodes, edges = edges)
}

test_that("build_cld_static_graph gives igraph only shapes it can draw (#68)", {
  cld <- make_cld()
  g <- build_cld_static_graph(cld$nodes, cld$edges)
  expect_equal(igraph::vcount(g), 7L)
  expect_true(all(igraph::V(g)$shape %in% igraph::shapes()))
  expect_equal(igraph::V(g)$shape[igraph::V(g)$name == "ES_1"], "square")
  expect_equal(igraph::V(g)$label[igraph::V(g)$name == "D_1"], "Food security")
  # the edge from an unknown node is dropped, the rest kept
  expect_equal(igraph::ecount(g), 7L)
  # opposing links get the opposing colour
  ecol <- igraph::E(g)$color
  expect_equal(length(unique(ecol)), 2L)
})

test_that("the static CLD graph plots to PNG, SVG and PDF without error (#68)", {
  cld <- make_cld()
  g <- build_cld_static_graph(cld$nodes, cld$edges)
  for (dev in c("png", "svg", "pdf")) {
    f <- tempfile(); on.exit(unlink(f), add = TRUE)
    if (dev == "png") grDevices::png(f, width = 800, height = 600)
    else if (dev == "svg") grDevices::svg(f, width = 8, height = 6)
    else grDevices::pdf(f, width = 8, height = 6)
    res <- tryCatch({ plot(g, edge.arrow.size = 0.5); NULL },
                    error = function(e) conditionMessage(e),
                    finally = grDevices::dev.off())
    expect_null(res, info = dev)
    expect_gt(file.size(f), 0)
  }
})

test_that("build_cld_static_graph copes with list colours and no edges", {
  cld <- make_cld()
  nodes <- cld$nodes
  nodes$color <- I(lapply(nodes$color, function(c) list(background = c, border = "#000000")))
  g <- build_cld_static_graph(nodes, NULL)
  expect_equal(igraph::ecount(g), 0L)
  expect_equal(igraph::V(g)$color[1], "#FFF1A2")
})
