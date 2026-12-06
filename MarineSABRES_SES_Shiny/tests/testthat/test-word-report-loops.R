# The Word report's "Feedback Loop Analysis" section (WP3 review, March 2026):
# it counted the two parts of the stored loop result, so it always said
# "Detected 2 feedback loops ... Reinforcing 0, Balancing 0" while the tool
# showed hundreds. It must count and list the detected loops.

library(testthat)
source_for_test("modules/prepare_report_module.R")

word_text <- function(loops) {
  skip_if_not_installed("officer")
  f <- tempfile(fileext = ".docx")
  on.exit(unlink(f))
  data <- list(data = list(analysis = list(loops = loops)))
  generate_word_report(data, "T", "A", sections = "loops", output_file = f)
  s <- officer::docx_summary(officer::read_docx(f))
  paste(s$text, collapse = "\n")
}

# The shape analysis_loops.R saves: list(loop_info = <one row per loop>, all_loops = ...)
stored_loops <- list(
  loop_info = data.frame(
    LoopID = 1:3, Name = paste0("Loop_", 1:3),
    Type = c("Reinforcing", "Reinforcing", "Balancing"),
    Length = c(3L, 4L, 2L),
    Elements = c("A → B → C", "A → B → D → E", "F → G"),
    NodeIDs = c("1,2,3", "1,2,4,5", "6,7"),
    stringsAsFactors = FALSE),
  all_loops = list(c(1, 2, 3), c(1, 2, 4, 5), c(6, 7))
)

test_that("Word loop section counts the detected loops by type", {
  txt <- word_text(stored_loops)
  expect_match(txt, "Detected 3 feedback loops", fixed = TRUE)
  expect_match(txt, "Reinforcing Loops: 2", fixed = TRUE)
  expect_match(txt, "Balancing Loops: 1", fixed = TRUE)
  expect_false(grepl("Detected 2 feedback loops", txt, fixed = TRUE))
})

test_that("Word loop table lists each loop with its type, length and elements", {
  txt <- word_text(stored_loops)
  expect_match(txt, "A → B → D → E", fixed = TRUE)
  expect_match(txt, "F → G", fixed = TRUE)
  expect_match(txt, "REINFORCING", fixed = TRUE)
  expect_match(txt, "BALANCING", fixed = TRUE)
})

test_that("Word loop section says no loops were found when there are none", {
  txt <- word_text(list(loop_info = data.frame(), all_loops = list(), detection_complete = TRUE))
  expect_match(txt, "No feedback loops", fixed = TRUE)
  expect_false(grepl("Detected", txt, fixed = TRUE))
})

test_that("Word loop section still gives the count when loops carry no type", {
  li <- stored_loops$loop_info[, c("LoopID", "Length", "Elements")]
  txt <- word_text(list(loop_info = li, all_loops = stored_loops$all_loops))
  expect_match(txt, "Detected 3 feedback loops", fixed = TRUE)
  expect_false(grepl("No feedback loops", txt, fixed = TRUE))
})
