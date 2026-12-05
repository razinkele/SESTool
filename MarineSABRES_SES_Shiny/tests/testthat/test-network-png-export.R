# Feedback P49 (2026-12-03): "When you want to download a png of network, the
# quality is super bad." visNetwork's visExport() screenshots the widget with
# html2canvas 0.5.0 at screen resolution, so a ~600 px network becomes a ~600 px
# PNG. vis_export_png_hd() replaces it: the button re-renders the vis canvas at
# a higher pixel ratio (the view the user sees, 3x sharper) on a white
# background and downloads that.

source_for_test("functions/visnetwork_helpers.R")

modules_with_network_png <- c(
  "modules/analysis_loops.R",
  "modules/analysis_leverage.R",
  "modules/analysis_simplify.R"
)

test_that("vis_export_png_hd adds a render hook carrying the label, file name and scale", {
  expect_true(exists("vis_export_png_hd", mode = "function"))
  g <- visNetwork::visNetwork(
    data.frame(id = 1:2, label = c("A", "B")),
    data.frame(from = 1, to = 2)
  )
  out <- vis_export_png_hd(g, name = "loop", label = "Download PNG")
  expect_s3_class(out, "visNetwork")
  hooks <- out$jsHooks$render
  expect_length(hooks, 1L)
  expect_equal(hooks[[1]]$data$name, "loop")
  expect_equal(hooks[[1]]$data$label, "Download PNG")
  expect_equal(hooks[[1]]$data$scale, 3)
  expect_equal(hooks[[1]]$data$max_side, 8000)
})

test_that("the hook re-renders the vis canvas at a higher pixel ratio and restores it", {
  g <- visNetwork::visNetwork(data.frame(id = 1, label = "A"), data.frame(from = 1, to = 1))
  js <- vis_export_png_hd(g, name = "n", label = "x")$jsHooks$render[[1]]$code
  # Looks the network up at click time (the widget rebuilds it on re-render).
  expect_match(js, "HTMLWidgets.find", fixed = TRUE)
  # Higher pixel ratio through the canvas instance, restored in a finally block.
  expect_match(js, "_determinePixelRatio", fixed = TRUE)
  expect_match(js, "finally", fixed = TRUE)
  # Labels: vis skips labels drawn under drawThreshold px, so a zoomed-out view
  # exported without any names; the export draws all labels.
  expect_match(js, "drawThreshold", fixed = TRUE)
  # The exact view is put back (the resize round-trip can shift it slightly).
  expect_match(js, "moveTo", fixed = TRUE)
  # White background (the vis canvas is transparent) and a real PNG download.
  expect_match(js, "#ffffff", fixed = TRUE)
  expect_match(js, "toBlob", fixed = TRUE)
  expect_match(js, "image/png", fixed = TRUE)
  # One button per widget, even after a re-render.
  expect_match(js, "ses-png-export", fixed = TRUE)
  # No html2canvas screenshot.
  expect_false(grepl("html2canvas", js, fixed = TRUE))
})

test_that("the scale is capped so no canvas side exceeds max_side", {
  g <- visNetwork::visNetwork(data.frame(id = 1, label = "A"), data.frame(from = 1, to = 1))
  out <- vis_export_png_hd(g, name = "n", label = "x", scale = 5, max_side = 4000)
  expect_equal(out$jsHooks$render[[1]]$data$scale, 5)
  expect_equal(out$jsHooks$render[[1]]$data$max_side, 4000)
  expect_match(out$jsHooks$render[[1]]$code, "max_side", fixed = TRUE)
  expect_error(vis_export_png_hd(g, name = "n", label = "x", scale = 0))
})

test_that("network PNG buttons use the sharp export, not visExport", {
  for (f in modules_with_network_png) {
    src <- paste(readLines(file.path(getwd(), "..", "..", f), warn = FALSE), collapse = "\n")
    expect_false(grepl("visExport(", src, fixed = TRUE), info = f)
    expect_true(grepl("vis_export_png_hd(", src, fixed = TRUE), info = f)
  }
})
