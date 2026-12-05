# Feedback P35 / P40 (2026-11-24, 2026-12-02): "Complete columns U-AA in the
# Master Data Sheet. Link MPF to ES from Exercise 2a." and "What does this
# mean: Complete columns L-R in the Master Data Sheet??". The Standard Entry
# instructions were copied from the Excel workbook; the web form has no Master
# Data Sheet and no lettered columns. Each exercise now says what to enter and
# which "Linked to" field to fill, in the field's own label.

root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
langs <- c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")

load_translation_sources <- function() {
  files <- list.files(file.path(root, "translations"), pattern = "\\.json$",
                      recursive = TRUE, full.names = TRUE)
  files <- files[!grepl("_merged", files)]
  out <- list()
  for (f in files) {
    tr <- jsonlite::fromJSON(f, simplifyVector = FALSE)$translation
    if (is.list(tr)) out <- c(out, tr)
  }
  out
}
tr <- load_translation_sources()
module_src <- paste(readLines(file.path(root, "modules/isa_data_entry_module.R"),
                              warn = FALSE, encoding = "UTF-8"), collapse = "\n")

instruction_keys <- paste0("modules.isa.data_entry.instructions.",
                           c("ex1", "ex2a", "ex2b", "ex3", "ex4", "ex5"))
linked_label_keys <- c(ex2a = "modules.isa.data_entry.common.linked_to_gb",
                       ex2b = "modules.isa.data_entry.common.linked_to_es",
                       ex3  = "modules.isa.data_entry.common.linked_to_mpf",
                       ex4  = "modules.isa.data_entry.common.linked_to_pressure",
                       ex5  = "modules.isa.data_entry.common.linked_to_activity")

test_that("no Standard Entry text refers to the Excel Master Data Sheet or its columns", {
  bad <- character()
  for (k in names(tr)) {
    for (l in langs) {
      v <- tr[[k]][[l]]
      if (is.character(v) && grepl("Master Data Sheet|columns [A-Z]{1,2}-[A-Z]{1,2}\\b", v)) {
        bad <- c(bad, paste(k, l))
      }
    }
  }
  expect_equal(bad, character())
  expect_false(grepl("complete_columns_", module_src, fixed = TRUE))
})

test_that("each exercise shows a plain instruction, translated in all 9 languages", {
  for (k in instruction_keys) {
    expect_true(k %in% names(tr), info = k)
    expect_true(grepl(k, module_src, fixed = TRUE), info = k)
    for (l in langs) {
      v <- tr[[k]][[l]]
      expect_true(is.character(v) && nzchar(v), info = paste(k, l))
      if (l != "en") expect_false(identical(v, tr[[k]][["en"]]), info = paste(k, l))
    }
  }
})

test_that("each linking instruction quotes the 'Linked to' field label as it appears on screen", {
  for (ex in names(linked_label_keys)) {
    k <- paste0("modules.isa.data_entry.instructions.", ex)
    for (l in langs) {
      label <- tr[[linked_label_keys[[ex]]]][[l]]
      expect_true(grepl(label, tr[[k]][[l]], fixed = TRUE), info = paste(k, l, label))
    }
  }
})
