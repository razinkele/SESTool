# test-boolean-stability-text.R
# WP3 tool review #20 ("What is Laplacian stability and what do I do with it?"):
# the Stability tab's interpretation card looked up
# modules.analysis_boolean.stability_<class>, a key built with paste0() that
# existed in no language, so its one explanatory sentence was missing.

library(testthat)
library(shiny)

source_for_test(c("functions/ses_dynamics.R", "modules/analysis_boolean.R"))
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

# f = directed Fiedler value, sc = structural (undirected) connectivity,
# nc = the Laplacian's zero-eigenvalue count, np = separate parts of the graph
for (case in list(list(f = 2, sc = 2, nc = 1L, np = 1L, cls = "high"),
                  list(f = 0.5, sc = 0.5, nc = 1L, np = 1L, cls = "moderate"),
                  list(f = 0.01, sc = 0.01, nc = 1L, np = 1L, cls = "low"),
                  # Fisheries template: directed Fiedler 0.25 and 4 zero eigenvalues,
                  # but one connected network with structural connectivity 0.155
                  list(f = 0.25, sc = 0.155, nc = 4L, np = 1L, cls = "moderate"),
                  # the sentence follows the structural value, not the directed one
                  list(f = 0.25, sc = 0.048, nc = 5L, np = 1L, cls = "low"),
                  list(f = 0.25, sc = 0, nc = 4L, np = 2L, cls = "disconnected"))) {
  test_that(sprintf("the Stability card says %s (Fiedler %s, structural %s, %d parts)", case$cls, case$f, case$sc, case$np), {
    testServer(real_boolean_server,
               args = list(project_data_reactive = reactive(list(data = list())), i18n = i18n_en), {
      rv$laplacian_results <- list(fiedler_value = case$f, n_components = case$nc, n_parts = case$np,
                                   structural_connectivity = case$sc)
      rv$analysis_complete <- TRUE
      session$flushReact()
      html <- paste(as.character(output$stability_summary$html), collapse = "")
      expect_false(grepl("modules.analysis_boolean.stability_", html, fixed = TRUE))
      expect_match(html, tr[[paste0("modules.analysis_boolean.stability_", case$cls)]]$en, fixed = TRUE)
      expect_match(html, tr[["modules.analysis_boolean.structural_connectivity"]]$en, fixed = TRUE)
    })
  })
}

test_that("separate parts come from the graph, not the Laplacian's zero eigenvalues", {
  m <- function(...) { x <- matrix(0, 4, 4, dimnames = list(letters[1:4], letters[1:4])); for (e in list(...)) x[e[1], e[2]] <- as.numeric(e[3]); x }
  star <- m(c("a", "b", "1"), c("a", "c", "-1"), c("a", "d", "1"))         # connected, signed, directed
  expect_gt(ses_laplacian_eigenvalues(star)$n_components, 1L)            # the eigenvalue count overcounts
  expect_identical(network_part_count(star), 1L)
  expect_identical(network_part_count(m(c("a", "b", "1"), c("c", "d", "1"))), 2L)
})

test_that("structural connectivity ignores direction and sign", {
  m <- function(...) { x <- matrix(0, 4, 4, dimnames = list(letters[1:4], letters[1:4])); for (e in list(...)) x[e[1], e[2]] <- as.numeric(e[3]); x }
  star <- m(c("a", "b", "1"), c("a", "c", "-1"), c("a", "d", "1"))
  flipped <- m(c("b", "a", "-1"), c("c", "a", "1"), c("d", "a", "-1"))
  expect_equal(network_structural_connectivity(star), 1)       # star K(1,3): algebraic connectivity 1
  expect_equal(network_structural_connectivity(flipped), 1)
  expect_identical(network_structural_connectivity(m(c("a", "b", "1"), c("c", "d", "1"))), 0)
})
