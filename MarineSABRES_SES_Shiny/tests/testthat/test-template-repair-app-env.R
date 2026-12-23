# test-template-repair-app-env.R
# On load, projects saved from an AI-assistant template before PR #129 get
# their diagram links rebuilt from the saved connection list
# (repair_template_connection_matrices()). The load code is global
# (functions/data_structure.R) but the repair lived in
# modules/ai_isa/data_persistence.R, which app.R sources into the app's own
# environment, a child of the global one. The load code's exists() check could
# not see it there, so in the live app the repair never ran (found while
# working user feedback 2026-12-22 "No visualization in reports", the same
# kind of bug). The other tests source everything into .GlobalEnv and could
# not see this. This test loads the files the way the app does.

library(testthat)

tpl_app_root <- function() {
  td <- getwd()
  if (basename(td) == "testthat") dirname(dirname(td)) else td
}

# functions/ (as global.R does) into .GlobalEnv; the assistant's
# data_persistence.R into a child environment (as app.R does). Copies of the
# repair and its helpers other files put into .GlobalEnv are taken away for the
# test and put back afterwards.
with_tpl_app_environments <- function(code) {
  g <- globalenv()
  hide <- c("repair_template_connection_matrices", "build_adjacency_matrices",
            "AI_ISA_FORWARD_MATRIX", "AI_ISA_LEGACY_TEMPLATE_MATRIX")
  saved <- mget(hide, envir = g, ifnotfound = list(NULL))
  for (n in hide) if (exists(n, envir = g, inherits = FALSE)) rm(list = n, envir = g)
  on.exit({
    for (n in hide) {
      if (exists(n, envir = g, inherits = FALSE)) rm(list = n, envir = g)
      if (!is.null(saved[[n]])) assign(n, saved[[n]], envir = g)
    }
  }, add = TRUE)
  root <- tpl_app_root()
  moved <- file.path(root, "functions/ai_isa_matrices.R")
  if (file.exists(moved)) sys.source(moved, envir = g)
  sys.source(file.path(root, "functions/data_structure.R"), envir = g)
  app_env <- new.env(parent = g)
  sys.source(file.path(root, "modules/ai_isa/data_persistence.R"), envir = app_env)
  code(app_env)
}

# Old template save: 3 drivers x 2 activities, D->A and A->P connections under
# legacy matrix names, legacy matrices filled the old (wrong) way, forward
# matrices empty. Only connections 1 (D3 -> A2) and 2 (A1 -> P1) are approved.
tpl_old_project <- function() {
  el <- function(n) data.frame(id = sprintf("X%03d", seq_along(n)), name = n, description = "",
                               stringsAsFactors = FALSE)
  conns <- list(
    list(from = "D3", to = "A2", from_category = "drivers", to_category = "activities",
         polarity = "+", strength = "strong", matrix = "a_d", from_index = 3, to_index = 2),
    list(from = "A1", to = "P1", from_category = "activities", to_category = "pressures",
         polarity = "+", strength = "medium", matrix = "p_a", from_index = 1, to_index = 1),
    list(from = "D1", to = "A1", from_category = "drivers", to_category = "activities",
         polarity = "+", strength = "weak", matrix = "a_d", from_index = 1, to_index = 1)
  )
  empty <- function(r, c) matrix("", length(r), length(c), dimnames = list(r, c))
  a_d <- empty(c("A1", "A2"), c("D1", "D2", "D3")); a_d[1, 1] <- "+strong:3"   # garbled
  p_a <- empty("P1", c("A1", "A2")); p_a[1, 1] <- "+medium:3"
  list(data = list(
    isa_data = list(
      drivers = el(c("D1", "D2", "D3")), activities = el(c("A1", "A2")), pressures = el("P1"),
      adjacency_matrices = list(d_a = empty(c("D1", "D2", "D3"), c("A1", "A2")),
                                a_p = empty(c("A1", "A2"), "P1"), a_d = a_d, p_a = p_a),
      connections = list(suggested = conns, approved = c(1L, 2L))
    ),
    metadata = list()
  ))
}

test_that("loading an old template project in the app's environments rebuilds its links", {
  with_tpl_app_environments(function(app_env) {
    out <- normalize_json_project_data(tpl_old_project())
    isa <- out$data$isa_data
    m <- isa$adjacency_matrices
    expect_equal(attr(out, "repaired_template_links"), 2L)
    expect_null(m$a_d)
    expect_null(m$p_a)
    # only the approved D3 -> A2 link (the garbled D1 -> A1 cell is not taken)
    expect_equal(dim(m$d_a), c(3L, 2L))
    expect_true(nzchar(m$d_a[3, 2]))
    expect_equal(sum(!is.na(m$d_a) & m$d_a != ""), 1L)
    expect_true(nzchar(m$a_p[1, 1]))
    # keyed by element IDs and listed in "Linked to", like any converted project
    expect_equal(rownames(m$d_a), c("X001", "X002", "X003"))
    expect_equal(colnames(m$d_a), c("X001", "X002"))
    expect_equal(as.character(isa$drivers$LinkedA), c("", "", "X002"))
    expect_equal(as.character(isa$activities$LinkedP), c("X001", ""))
  })
})

test_that("the assistant module still finds the matrix builder", {
  with_tpl_app_environments(function(app_env) {
    expect_true(exists("build_adjacency_matrices", envir = app_env, mode = "function"))
    expect_true(exists("AI_ISA_FORWARD_MATRIX", envir = app_env))
  })
})

test_that("an older Standard Entry matrix under a legacy name is converted, not rebuilt from a stale connection list", {
  with_tpl_app_environments(function(app_env) {
    p <- tpl_old_project()
    # a_d the older Standard Entry way: drivers as rows, D1 -> A1
    a_d <- matrix("", 3, 2, dimnames = list(c("D1", "D2", "D3"), c("A1", "A2")))
    a_d[1, 1] <- "+medium:4"
    p$data$isa_data$adjacency_matrices$a_d <- a_d
    p$data$isa_data$adjacency_matrices$p_a <- NULL
    out <- normalize_json_project_data(p)
    m <- out$data$isa_data$adjacency_matrices
    expect_null(attr(out, "repaired_template_links"))
    expect_null(m$a_d)
    expect_identical(m$d_a[1, 1], "+medium:4")      # the matrix's own link
    expect_equal(sum(!is.na(m$d_a) & m$d_a != ""), 1L)  # not D3 -> A2 from the list
  })
})

test_that("the bundled example loads without a template repair", {
  with_tpl_app_environments(function(app_env) {
    ex <- readRDS(file.path(tpl_app_root(), "data", "example_baltic_sea_fisheries.rds"))
    out <- normalize_json_project_data(ex)
    expect_null(attr(out, "repaired_template_links"))
  })
})
