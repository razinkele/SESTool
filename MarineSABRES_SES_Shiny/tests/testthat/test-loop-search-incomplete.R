# Follow-up to user feedback 2026-12-21 "No feedback loops?" and CodeRabbit on
# PR #224: find_all_cycles() leaves out a strongly connected group of more
# than 30 elements above a density limit, to keep the search from hanging.
# It did so without a signal, and Loop Detection then reported "No feedback
# loops detected" and saved that as a finished search.
source_for_test(c("server/event_bus_setup.R", "functions/reactive_pipeline.R",
                  "functions/network_analysis.R", "functions/cld_interaction_helpers.R",
                  "modules/analysis_loops.R"))
analysis_loops_server <- get("analysis_loops_server", envir = .GlobalEnv)

# n elements per category, each linked to every element of the next category,
# Goods & Benefits back to Drivers. n = 6: one group of 36 elements with 216
# links (17% density), above the 15% limit for groups of 31 to 50.
chain_project <- function(n, close_loop = TRUE) {
  ids <- function(prefix) sprintf("%s%03d", prefix, seq_len(n))
  el <- function(prefix) data.frame(ID = ids(prefix), Name = paste("Element", ids(prefix)),
                                    Description = "", stringsAsFactors = FALSE)
  full <- function(from, to) matrix("+medium:3", n, n, dimnames = list(ids(from), ids(to)))
  am <- list(d_a = full("D", "A"), a_p = full("A", "P"), p_mpf = full("P", "MPF"),
             mpf_es = full("MPF", "ES"), es_gb = full("ES", "GB"))
  if (close_loop) am$gb_d <- full("GB", "D")
  list(project_id = paste0("chain-", n),
       data = list(isa_data = list(
         drivers = el("D"), activities = el("A"), pressures = el("P"),
         marine_processes = el("MPF"), ecosystem_services = el("ES"),
         goods_benefits = el("GB"), responses = el("R")[0, ],
         adjacency_matrices = am)))
}
chain_graph <- function(n, close_loop = TRUE) {
  isa <- chain_project(n, close_loop)$data$isa_data
  list(nodes = create_nodes_df(isa), edges = create_edges_df(isa, isa$adjacency_matrices))
}

test_that("a dense group the search leaves out is reported, not returned as 'no loops'", {
  g <- chain_graph(6)
  expect_equal(nrow(g$nodes), 36L)
  expect_equal(nrow(g$edges), 216L)
  cycles <- find_all_cycles(g$nodes, g$edges, max_length = 8, max_cycles = 500)
  expect_length(cycles, 0)
  expect_equal(attr(cycles, "skipped_components"), 1L)
})

test_that("a complete search carries no such mark", {
  one <- chain_graph(1)
  cycles <- find_all_cycles(one$nodes, one$edges, max_length = 8, max_cycles = 500)
  expect_length(cycles, 1)
  expect_null(attr(cycles, "skipped_components"))

  open <- chain_graph(6, close_loop = FALSE)             # no loop to find, nothing left out
  none <- find_all_cycles(open$nodes, open$edges, max_length = 8, max_cycles = 500)
  expect_identical(none, list())
})

loops_notifications <- function(project, env = parent.frame()) {
  seen <- character(0)
  testthat::local_mocked_bindings(
    showNotification = function(ui, ...) {
      seen <<- c(seen, paste(as.character(ui), collapse = " "))
      invisible(NULL)
    }, .package = "shiny", .env = env)
  pd <- shiny::reactiveVal(project)
  state <- NULL
  testServer(analysis_loops_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$setInputs(max_loop_length = 8, max_cycles = 500, include_self_loops = FALSE,
                      filter_trivial = TRUE, show_all_cycles = FALSE)
    session$setInputs(detect_loops = 1)
    state <<- list(loops = loop_data$loops, complete = loop_data$detection_complete,
                   saved = pd()$data$analysis$loops)
  })
  c(state, list(seen = seen))
}

test_that("Loop Detection says the search is incomplete and does not save it as finished", {
  i18n <- make_test_i18n()
  res <- loops_notifications(chain_project(6))
  expect_null(res$loops)
  expect_false(isTRUE(res$complete))
  expect_null(res$saved)                                  # not recorded as a finished search
  expect_true(any(grepl(i18n$t("modules.analysis.loops.search_incomplete_dense"), res$seen, fixed = TRUE)))
  expect_false(any(grepl(i18n$t("modules.analysis.loops.analysis_no_loops_found"), res$seen, fixed = TRUE)))
})

test_that("a finished search without loops still says so and is saved", {
  i18n <- make_test_i18n()
  res <- loops_notifications(chain_project(6, close_loop = FALSE))
  expect_true(isTRUE(res$complete))
  expect_true(isTRUE(res$saved$detection_complete))
  expect_true(any(grepl(i18n$t("modules.analysis.loops.analysis_no_loops_found"), res$seen, fixed = TRUE)))
  expect_false(any(grepl(i18n$t("modules.analysis.loops.search_incomplete_dense"), res$seen, fixed = TRUE)))
})
