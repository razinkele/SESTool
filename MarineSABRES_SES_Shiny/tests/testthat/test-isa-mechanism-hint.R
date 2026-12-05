# Feedback P34 (2026-11-24): "In ISA Data Entry, in ex 2a - what is a
# mechanism?" The field showed only its label. The manual defines it (Exercise
# 2a: "how the service provides the benefit"); the field now says so.

source_for_test("functions/isa_form_builders.R")
key_i18n <- list(t = function(x, ...) x)
root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
tr <- jsonlite::fromJSON(file.path(root, "translations/modules/isa_data_entry.json"),
                         simplifyVector = FALSE)$translation

mech <- function(fields) Filter(function(f) identical(f$id, "mechanism"), fields)[[1]]

test_that("P34: the Mechanism fields in Exercises 2a and 2b explain what to write", {
  es <- mech(isa_fields_es(key_i18n, character()))
  mpf <- mech(isa_fields_mpf(key_i18n, character()))
  expect_equal(es$placeholder, "modules.isa.data_entry.common.mechanism_hint_es")
  expect_equal(mpf$placeholder, "modules.isa.data_entry.common.mechanism_hint_mpf")
  for (k in c(es$placeholder, mpf$placeholder)) {
    for (l in c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")) {
      expect_true(nzchar(tr[[k]][[l]] %||% ""), info = paste(k, l))
    }
  }
})
