# "Need help choosing?" on the Create SES page (WP3 review follow-up,
# 2026-12-06): each tip was built from hard-coded English fragments around a
# translated tool name ("Πρότυπα to jumpstart your analysis ..."). Each tip is
# now one translated sentence with a {tool} placeholder for the bold name.

library(testthat)
library(shiny)
source_for_test("modules/create_ses_module.R")

tip_keys <- c("modules.ses.creation.tip_ai_assistant",
              "modules.ses.creation.tip_standard_entry",
              "modules.ses.creation.tip_template_based")
langs <- c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")

tr <- jsonlite::fromJSON(file.path(getwd(), "../../translations/modules/ses_creation.json"),
                         simplifyVector = FALSE)$translation

test_that("every tip has all 9 languages with exactly one {tool} placeholder", {
  for (k in tip_keys) {
    expect_true(k %in% names(tr), info = k)
    for (l in langs) {
      v <- tr[[k]][[l]]
      expect_true(is.character(v) && nzchar(v), info = paste(k, l))
      expect_identical(lengths(regmatches(v, gregexpr("{tool}", v, fixed = TRUE))), 1L,
                       info = paste(k, l))
    }
  }
})

test_that("the tip puts the bold tool name where the placeholder is, inline", {
  html <- as.character(create_ses_help_tip("Question?", "Avant {tool}, après.", "Outil"))
  expect_match(html, "<strong>Question[?]</strong> Avant <strong>Outil</strong>, après[.]", fixed = FALSE)
})

test_that("text is escaped and a tip without a placeholder still shows the tool", {
  html <- as.character(create_ses_help_tip("Q", "Use <it>", "T&S"))
  expect_match(html, "Use &lt;it&gt;<strong>T&amp;S</strong>")
})

test_that("the Create SES page has none of the old English fragments", {
  src <- paste(readLines(file.path(getwd(), "../../modules/create_ses_module.R"), warn = FALSE),
               collapse = "\n")
  for (frag in c("Start with the ", "for guided learning", "for maximum control",
                 "to jumpstart your analysis")) {
    expect_false(grepl(frag, src, fixed = TRUE), info = frag)
  }
})
