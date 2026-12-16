# test-loop-closure-diagram.R
# User feedback 2026-12-16 (primary:54, "No closing loop diagram"): in ISA Data
# Entry, Exercise 6 "Closing the Loop" promised a loop closure diagram but only
# showed an empty placeholder, even with Goods & Benefits -> Driver links added.

library(testthat)

source_for_test("functions/isa_form_builders.R")

drivers <- data.frame(ID = c("D001", "D002"), Name = c("Food security", "Livelihoods"),
                      stringsAsFactors = FALSE)
gbs <- data.frame(ID = c("GB001", "GB002"), Name = c("Fish catch", "Recreation"),
                  stringsAsFactors = FALSE)
loops <- data.frame(DriverID = c("D001", "D002"), GBID = c("GB001", "GB002"),
                    Effect = c("+", "-"), Strength = c("strong", "weak"),
                    Confidence = c(4L, 2L), Mechanism = "", stringsAsFactors = FALSE)

draw_to_file <- function(...) {
  f <- tempfile(fileext = ".png")
  grDevices::png(f, width = 800, height = 500)
  res <- tryCatch(draw_loop_closure_diagram(...), finally = grDevices::dev.off())
  list(res = res, file = f)
}

test_that("the diagram draws one arrow per Goods & Benefits -> Driver link", {
  out <- draw_to_file(loops, drivers, gbs, make_test_i18n())
  expect_equal(out$res$n_links, 2L)
  expect_setequal(out$res$gb_ids, c("GB001", "GB002"))
  expect_setequal(out$res$driver_ids, c("D001", "D002"))
  expect_gt(file.size(out$file), 1000)
})

test_that("links to removed elements are skipped, and nothing to draw shows the empty state", {
  stale <- rbind(loops, data.frame(DriverID = "D999", GBID = "GB001", Effect = "+",
                                   Strength = "medium", Confidence = 3L, Mechanism = ""))
  expect_equal(draw_to_file(stale, drivers, gbs, make_test_i18n())$res$n_links, 2L)

  for (empty in list(NULL, loops[0, ], data.frame())) {
    expect_equal(draw_to_file(empty, drivers, gbs, make_test_i18n())$res$n_links, 0L)
  }
  expect_equal(draw_to_file(loops, drivers[0, ], gbs, make_test_i18n())$res$n_links, 0L)
})

test_that("the same pair added twice gets two separate arrows", {
  twice <- rbind(loops, data.frame(DriverID = "D001", GBID = "GB001", Effect = "-",
                                   Strength = "weak", Confidence = 2L, Mechanism = ""))
  res <- draw_to_file(twice, drivers, gbs, make_test_i18n())$res
  expect_equal(res$n_links, 3L)
  same <- twice$DriverID == "D001" & twice$GBID == "GB001"
  expect_equal(length(unique(round(res$route_mid_y[same], 6))), 2L)
  # a pair with a single link keeps the straight route between the box centres
  single <- draw_to_file(loops, drivers, gbs, make_test_i18n())$res
  expect_equal(length(unique(round(single$route_mid_y, 6))), 2L)
})

test_that("Exercise 6 renders the real diagram, not the placeholder", {
  rel <- "modules/isa_data_entry_module.R"
  path <- Filter(file.exists, c(file.path(getwd(), "../..", rel), rel))[[1]]
  src <- paste(readLines(path, warn = FALSE), collapse = "\n")
  expect_match(src, "draw_loop_closure_diagram\\(", fixed = FALSE)
  expect_false(grepl("loop_diagram_placeholder", src, fixed = TRUE))
})
