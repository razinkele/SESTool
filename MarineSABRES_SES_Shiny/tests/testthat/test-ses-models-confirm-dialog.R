# Load-confirmation dialog of the SES Models browser (2026-11-27).
# It was a shinyBS bsModal inside the tab, i.e. inside section.content, which
# www/bs4dash-custom.css gives position: relative; z-index: 1. That stacking
# context kept the dialog under the body-level backdrop (z-index 1040): Yes/No
# could not be clicked and "Loading this model will replace your current
# project data. Continue?" stayed stuck. It is now a showModal() dialog.

source_for_test("modules/ses_models_module.R")

cd_i18n <- list(t = function(key, ...) key)

test_that("the SES Models tab no longer embeds a bsModal", {
  ui <- htmltools::renderTags(ses_models_ui("sm", cd_i18n))$html
  expect_false(grepl("sbs-modal", ui, fixed = TRUE))
  expect_false(grepl("sm-confirm_modal", ui, fixed = TRUE))
})

test_that("the confirmation is a modalDialog with namespaced Yes/No buttons", {
  dlg <- ses_models_confirm_dialog(shiny::NS("sm"), "Martinique.xlsx", cd_i18n)
  html <- as.character(dlg)
  expect_true(grepl("modal-dialog", html, fixed = TRUE))
  expect_true(grepl('id="sm-confirm_yes"', html, fixed = TRUE))
  expect_true(grepl('id="sm-confirm_no"', html, fixed = TRUE))
  expect_true(grepl("Martinique.xlsx", html, fixed = TRUE))
  expect_true(grepl("modules.ses_models.confirm_message", html, fixed = TRUE))
})

test_that("the server opens and closes the dialog with showModal/removeModal", {
  src <- paste(readLines(file.path(getwd(), "..", "..", "modules", "ses_models_module.R"), warn = FALSE),
               collapse = "\n")
  if (!nzchar(src)) src <- paste(readLines("modules/ses_models_module.R", warn = FALSE), collapse = "\n")
  expect_false(grepl("toggleModal(", src, fixed = TRUE))
  expect_true(grepl("showModal(ses_models_confirm_dialog(", src, fixed = TRUE))
})
