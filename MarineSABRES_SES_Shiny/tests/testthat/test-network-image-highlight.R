# test-network-image-highlight.R
# User feedback 2026-12-16 "Shapes inconsistency" (laguna): hovering an element
# in the network turned every other Driver from an octagon into a square.
# Drivers are drawn as an image (shapes/octagon.svg); visNetwork 2.1.4 swaps a
# greyed-out image node to a square. www/vis-image-highlight.js keeps it an
# image and fades it instead. Checked here by running visNetwork's own
# highlight code under Node, before and after loading the fix.

root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
fix_js <- file.path(root, "www", "vis-image-highlight.js")

test_that("the app loads the image-highlight fix", {
  expect_true(file.exists(fix_js))
  app <- paste(readLines(file.path(root, "app.R"), warn = FALSE), collapse = "\n")
  expect_match(app, 'tags\\$script\\(src = "vis-image-highlight.js"\\)')
})

test_that("a greyed-out Driver keeps its octagon image and is faded, then restored", {
  node <- Sys.which("node")
  skip_if(!nzchar(node), "node not available")
  vis_js <- system.file("htmlwidgets", "visNetwork.js", package = "visNetwork")
  skip_if(!nzchar(vis_js), "visNetwork not installed")
  check <- file.path(root, "tests", "js", "vis_image_highlight_check.js")
  out <- system2(node, c(shQuote(check), shQuote(vis_js), shQuote(fix_js)), stdout = TRUE, stderr = TRUE)
  res <- jsonlite::fromJSON(paste(out, collapse = ""))

  # Without the fix visNetwork turns the image node into a square (the bug).
  expect_equal(res$before$dimmed$driver_shape, "square")

  # With the fix it stays an image, faded, label hidden like every greyed node.
  expect_equal(res$after$dimmed$driver_shape, "image")
  expect_lt(res$after$dimmed$driver_opacity, 1)
  expect_null(res$after$dimmed$driver_label)
  # ... and comes back whole.
  expect_equal(res$after$reset$driver_shape, "image")
  expect_equal(res$after$reset$driver_opacity, 1)
  expect_equal(res$after$reset$driver_label, "Driver")

  # A driver the loop highlight had faded (opacity 0.3) gets that fade back.
  expect_equal(res$after$faded_after_reset, 0.3)
  # A loop selected while the driver was greyed keeps its fade after the reset.
  expect_equal(res$after$loop_after_dim_reset, 0.3)

  # Ordinary shapes are untouched by the fix.
  expect_equal(res$after$dimmed$activity_shape, "hexagon")
  expect_equal(res$after$dimmed$activity_color, res$before$dimmed$activity_color)
  expect_equal(res$after$reset$activity_label, "Activity")
})
