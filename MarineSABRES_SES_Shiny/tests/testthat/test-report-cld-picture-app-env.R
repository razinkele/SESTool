# test-report-cld-picture-app-env.R
# User feedback 2026-12-22 "No visualization in reports" (after PR #225): the
# HTML, PDF and Word reports of the live app still had no picture of the CLD.
# app.R sources functions/*.R into the global environment (local = FALSE) but
# the modules into the app's own environment, a child of it (local = TRUE).
# report_cld_picture_markdown() (global) looked for report_network_png(), which
# lived in modules/prepare_report_module.R, so in the app it never found it and
# left the picture out without a word. The other tests source everything into
# .GlobalEnv and could not see this. This test loads the files the way app.R does.

library(testthat)

app_root <- function() {
  td <- getwd()
  if (basename(td) == "testthat") dirname(dirname(td)) else td
}

# Source like app.R: functions/ into .GlobalEnv, the module into a child
# environment. Any copy of report_network_png() other test files put into
# .GlobalEnv is taken away for the test and put back afterwards.
with_app_like_environments <- function(code) {
  g <- globalenv()
  names_to_hide <- c("report_network_png", "report_cld_picture_markdown",
                     "report_cld_section", "generate_report_content",
                     "render_report_safely")
  saved <- mget(names_to_hide, envir = g, ifnotfound = list(NULL))
  for (n in names_to_hide) if (exists(n, envir = g, inherits = FALSE)) rm(list = n, envir = g)
  on.exit({
    for (n in names_to_hide) {
      if (exists(n, envir = g, inherits = FALSE)) rm(list = n, envir = g)
      if (!is.null(saved[[n]])) assign(n, saved[[n]], envir = g)
    }
  }, add = TRUE)
  sys.source(file.path(app_root(), "functions/report_generation.R"), envir = g)
  sys.source(file.path(app_root(), "functions/report_render.R"), envir = g)
  app_env <- new.env(parent = g)
  sys.source(file.path(app_root(), "modules/prepare_report_module.R"), envir = app_env)
  code(app_env)
}

app_env_project <- function() {
  list(data = list(
    isa_data = list(
      drivers = data.frame(id = "D001", name = "Food demand", description = "", stringsAsFactors = FALSE),
      activities = data.frame(id = "A001", name = "Trawling", description = "", stringsAsFactors = FALSE)
    ),
    cld = list(
      nodes = data.frame(id = c("D_1", "A_1"), label = c("Food demand", "Trawling"),
                         group = c("Drivers", "Activities"), leverage_score = c(0.4, 0.9),
                         in_degree = c(0L, 1L), out_degree = c(1L, 0L),   # set by leverage analysis
                         stringsAsFactors = FALSE),
      edges = data.frame(from = "D_1", to = "A_1", polarity = "+", stringsAsFactors = FALSE)
    ),
    analysis = list()
  ))
}

app_env_report_md <- function() {
  get("generate_report_content", envir = globalenv())(
    app_env_project(), "full",
    options = list(sections = "cld", include_regional_context = FALSE))
}

test_that("the CLD picture is in the report when the module lives in the app's environment", {
  with_app_like_environments(function(app_env) {
    md <- app_env_report_md()
    expect_match(md, "The diagram has", fixed = TRUE)
    expect_match(md, "![](", fixed = TRUE)
  })
})

test_that("the rendered HTML and Word reports carry the CLD picture in the app's environments", {
  skip_if_not(rmarkdown::pandoc_available(), "pandoc not available")
  with_app_like_environments(function(app_env) {
    md <- app_env_report_md()
    render <- get("render_report_safely", envir = globalenv())
    html <- tempfile(fileext = ".html"); docx <- tempfile(fileext = ".docx")
    on.exit(unlink(c(html, docx)), add = TRUE)
    render(md, html, "html")
    render(md, docx, "docx")
    page <- paste(readLines(html, warn = FALSE), collapse = "\n")
    expect_equal(lengths(regmatches(page, gregexpr("<img[^>]+src=\"data:image/png;base64,", page))), 1L)
    expect_length(grep("^word/media/.*\\.png$", utils::unzip(docx, list = TRUE)$Name), 1L)
  })
})

test_that("the PowerPoint report still has its network slide (module calls the moved function)", {
  skip_if_not_installed("officer")
  with_app_like_environments(function(app_env) {
    out <- tempfile(fileext = ".pptx")
    on.exit(unlink(out), add = TRUE)
    app_env$generate_ppt_report(app_env_project(), title = "T", author = "", sections = "cld",
                                output_file = out)
    expect_gte(length(grep("^ppt/media/", utils::unzip(out, list = TRUE)$Name)), 1L)
  })
})
