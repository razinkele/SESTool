# test-network-label-spacing.R
# User feedback 2026-12-16 "In visualization text is merging" (laguna): element
# names in the network ran into each other. The hierarchical layout asks for
# nodeSpacing = 250, but no physics was set, so vis.js ran its default
# hierarchicalRepulsion solver with nodeDistance = 120 and pulled neighbours in
# one level to ~120 apart (measured in headless Chrome on example_isa_data:
# drivers at x = -228, -109, 10), narrower than a label such as
# "Recreation Demand". nodeDistance = 170 keeps them apart (-286, -118, 51,
# 231) at the same zoom, without reshuffling the columns.
library(visNetwork)
source_for_test("functions/visnetwork_helpers.R")

test_that("the hierarchical layout keeps elements in a level far enough apart for their labels", {
  nodes <- data.frame(id = 1:2, label = c("A", "B"), level = c(1, 2))
  edges <- data.frame(from = 1, to = 2)
  for (dir in c("DU", "UD", "LR", "RL")) {
    vis <- apply_hierarchical_layout(visNetwork(nodes, edges), dir, 150)
    ph <- vis$x$options$physics
    expect_equal(ph$solver, "hierarchicalRepulsion", info = dir)
    expect_gte(ph$hierarchicalRepulsion$nodeDistance, 170)
  }
})
