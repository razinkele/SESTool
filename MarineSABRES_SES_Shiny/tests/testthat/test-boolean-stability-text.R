# test-boolean-stability-text.R
# WP3 tool review #20 ("What is Laplacian stability and what do I do with it?"):
# the Stability tab's interpretation card looked up
# modules.analysis_boolean.stability_<class>, a key built with paste0() that
# existed in no language, so its one explanatory sentence was missing.

library(testthat)
library(shiny)

source_for_test("modules/analysis_boolean.R")
# helper-stubs.R may shadow the module server; use the real one
real_boolean_server <- get("analysis_boolean_server", envir = .GlobalEnv)

stab_keys <- paste0("modules.analysis_boolean.stability_", c("high", "moderate", "low", "disconnected"))
langs <- c("en", "es", "fr", "de", "lt", "pt", "it", "no", "el")
tr <- jsonlite::fromJSON(file.path(getwd(), "..", "..", "translations", "modules", "analysis_boolean.json"),
                         simplifyVector = FALSE)$translation
if (is.null(tr)) {
  tr <- jsonlite::fromJSON(file.path("translations", "modules", "analysis_boolean.json"),
                           simplifyVector = FALSE)$translation
}

test_that("the three stability sentences exist in all 9 languages", {
  for (k in stab_keys) {
    expect_true(!is.null(tr[[k]]), info = k)
    for (l in langs) expect_true(nzchar(tr[[k]][[l]] %||% ""), info = paste(k, l))
  }
})

test_that("the module names each stability key literally (visible to the i18n audit)", {
  src <- paste(readLines(file.path(getwd(), "..", "..", "modules", "analysis_boolean.R"), warn = FALSE),
               collapse = "\n")
  for (k in stab_keys) expect_match(src, paste0('i18n$t("', k, '")'), fixed = TRUE)
  expect_false(grepl('paste0("modules.analysis_boolean.stability_"', src, fixed = TRUE))
})

i18n_en <- list(t = function(key, ...) {
  v <- tr[[key]]
  if (is.null(v)) key else v$en
}, get_translation_language = function() "en")

for (case in list(list(f = 2, nc = 1L, cls = "high"), list(f = 0.5, nc = 1L, cls = "moderate"),
                  list(f = 0.01, nc = 1L, cls = "low"),
                  # live run: Fisheries template gave Fiedler 0.25 with 4 components
                  list(f = 0.25, nc = 4L, cls = "disconnected"))) {
  test_that(paste("the Stability card explains a", case$cls, "Fiedler value"), {
    testServer(real_boolean_server,
               args = list(project_data_reactive = reactive(list(data = list())), i18n = i18n_en), {
      rv$laplacian_results <- list(fiedler_value = case$f, n_components = case$nc)
      rv$analysis_complete <- TRUE
      session$flushReact()
      html <- paste(as.character(output$stability_summary$html), collapse = "")
      expect_false(grepl("modules.analysis_boolean.stability_", html, fixed = TRUE))
      expect_match(html, tr[[paste0("modules.analysis_boolean.stability_", case$cls)]]$en, fixed = TRUE)
    })
  })
}
