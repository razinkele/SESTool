# tests/testthat/test-isa-graph-cache-freshness.R
# User feedback 2026-12-21 "No feedback loops?" (laguna): the model had
# Goods & Benefits -> Drivers links and Loop Detection still said "No feedback
# loops detected".
#
# Loop Detection, Leverage Points and Decision Lens took the graph cached on
# the event bus as it was. The pipeline rebuilt that cache only on cld_update,
# and an edit made in the CLD editor sets the skip flag, so no cld_update
# follows it: the analyses ran on the model as it was before the edit.
source_for_test(c("server/event_bus_setup.R", "functions/reactive_pipeline.R",
                  "functions/network_analysis.R", "functions/cld_interaction_helpers.R",
                  "modules/analysis_loops.R"))
analysis_loops_server <- get("analysis_loops_server", envir = .GlobalEnv)

cache_project <- function(close_loop = TRUE) {
  el <- function(id) data.frame(ID = id, Name = paste("Element", id), Description = "",
                                stringsAsFactors = FALSE)
  m <- function(from, to) matrix("+medium:3", 1, 1, dimnames = list(from, to))
  am <- list(d_a = m("D001", "A001"), a_p = m("A001", "P001"), p_mpf = m("P001", "MPF001"),
             mpf_es = m("MPF001", "ES001"), es_gb = m("ES001", "GB001"),
             r_a = m("R001", "A001"), r_p = m("R001", "P001"))
  if (close_loop) am$gb_d <- m("GB001", "D001")
  list(project_id = "graph-cache",
       data = list(isa_data = list(
         drivers = el("D001"), activities = el("A001"), pressures = el("P001"),
         marine_processes = el("MPF001"), ecosystem_services = el("ES001"),
         goods_benefits = el("GB001"), responses = el("R001"),
         adjacency_matrices = am)))
}

# The cache entry the pipeline would hold for `graph_of`, stamped as built
# from `signed_as` (the same project unless a stale or mislabelled cache is wanted)
cache_entry <- function(graph_of, signed_as = graph_of) {
  isa <- graph_of$data$isa_data
  nodes <- create_nodes_df(isa)
  edges <- create_edges_df(isa, isa$adjacency_matrices)
  g <- igraph::graph_from_data_frame(edges[, c("from", "to", "polarity"), drop = FALSE],
                                     directed = TRUE,
                                     vertices = nodes[, c("id", "label", "group"), drop = FALSE])
  list(graph = g, nodes = nodes, edges = edges,
       signature = create_isa_signature(signed_as$data$isa_data))
}

bus_with_cache <- function(entry) list(
  get_isa_igraph = function() entry,
  on_isa_change  = function() 0,
  emit_cld_update = function(...) invisible(NULL)
)

closes_loop <- function(edges) any(edges$from == "GB_1" & edges$to == "D_1")

test_that("the cached graph is returned only when it was built from the same ISA data", {
  open <- cache_project(close_loop = FALSE)
  closed <- cache_project(close_loop = TRUE)
  entry <- cache_entry(open)

  expect_null(get_fresh_isa_igraph(NULL, open$data$isa_data))
  expect_null(get_fresh_isa_igraph(bus_with_cache(NULL), open$data$isa_data))
  # an entry without a signature cannot be checked: not trusted
  expect_null(get_fresh_isa_igraph(bus_with_cache(entry[c("graph", "nodes", "edges")]),
                                   open$data$isa_data))
  # built before the closing link was added
  expect_null(get_fresh_isa_igraph(bus_with_cache(entry), closed$data$isa_data))
  expect_null(get_fresh_isa_igraph(bus_with_cache(entry), NULL))

  fresh <- get_fresh_isa_igraph(bus_with_cache(entry), open$data$isa_data)
  expect_identical(fresh$edges, entry$edges)
  expect_identical(fresh$signature, entry$signature)
})

run_loops_with_bus <- function(proj, bus) {
  notes <- character(0)
  testthat::local_mocked_bindings(
    showNotification = function(ui, ..., type = "default") {
      notes <<- c(notes, paste(type, paste(as.character(ui), collapse = " ")))
      invisible(NULL)
    }, .package = "shiny")
  found <- NULL
  testServer(analysis_loops_server,
             args = list(project_data_reactive = shiny::reactiveVal(proj),
                         i18n = make_test_i18n(), event_bus = bus), {
    session$setInputs(max_loop_length = 8, max_cycles = 500, include_self_loops = FALSE,
                      filter_trivial = TRUE, show_all_cycles = FALSE)
    session$setInputs(detect_loops = 1)
    found <<- if (is.null(loop_data$loops)) 0L else nrow(loop_data$loops)
  })
  list(found = found, notes = notes)
}

test_that("Loop Detection finds a loop closed after the cached graph was built", {
  # The cache still holds the model without the Goods & Benefits -> Drivers link
  stale <- cache_entry(cache_project(close_loop = FALSE))
  r <- run_loops_with_bus(cache_project(close_loop = TRUE), bus_with_cache(stale))
  expect_equal(r$found, 1L)
  expect_false(any(grepl("no_loops", r$notes)))
})

test_that("Loop Detection still uses the cached graph when it is up to date", {
  # A cache entry stamped with the project's own signature is taken as it is.
  # It is given the graph without the closing link here only so that the test
  # can tell the cached graph was the one searched.
  closed <- cache_project(close_loop = TRUE)
  mislabelled <- cache_entry(cache_project(close_loop = FALSE), signed_as = closed)
  r <- run_loops_with_bus(closed, bus_with_cache(mislabelled))
  expect_equal(r$found, 0L)
})

test_that("the pipeline rebuilds the cached graph after a CLD edit (skip flag set)", {
  pd <- shiny::reactiveVal(cache_project(close_loop = FALSE))
  bus <- create_event_bus(session_id = "graph-cache")
  wait <- ISA_DEBOUNCE_MS + 100
  testServer(
    function(input, output, session) {
      setup_reactive_pipeline(pd, bus)
    },
    {
      session$flushReact()
      session$elapse(wait)
      first <- shiny::isolate(bus$get_isa_igraph())
      expect_false(is.null(first))
      expect_false(closes_loop(first$edges))

      # What cld_visualization_module does after an edge is drawn: the synced
      # project is written, then notify_cld_edit() sets the skip flag and
      # emits isa_change. Observer 1 skips, so no cld_update follows.
      closed <- cache_project(close_loop = TRUE)
      pd(closed)
      notify_cld_edit(bus, "cld_edit_add_edge")
      session$flushReact()
      session$elapse(wait)

      after <- shiny::isolate(bus$get_isa_igraph())
      expect_true(closes_loop(after$edges))
      expect_identical(after$signature, create_isa_signature(closed$data$isa_data))
      expect_false(is.null(get_fresh_isa_igraph(bus, closed$data$isa_data)))
    }
  )
})

test_that("re-filtering keeps the loops of the search, whatever the project is now", {
  # CodeRabbit on PR #224: the saved cycles are vertex indices. Resolved
  # against a graph rebuilt after an element was added, they named other
  # elements.
  testthat::local_mocked_bindings(showNotification = function(...) invisible(NULL),
                                  .package = "shiny")
  pd <- shiny::reactiveVal(cache_project(close_loop = TRUE))
  testServer(analysis_loops_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$setInputs(max_loop_length = 8, max_cycles = 500, include_self_loops = FALSE,
                      filter_trivial = TRUE, show_all_cycles = FALSE)
    session$setInputs(detect_loops = 1)
    expect_equal(nrow(loop_data$loops), 1L)
    found <- loop_data$loops$NodeIDs

    # A second Goods & Benefits element: create_nodes_df() lists Goods &
    # Benefits first, so every later vertex index moves by one
    p <- pd()
    p$data$isa_data$goods_benefits <- data.frame(
      ID = c("GB001", "GB002"), Name = paste("Element", c("GB001", "GB002")),
      Description = "", stringsAsFactors = FALSE)
    pd(p)
    # the project now numbers its elements differently from the search
    expect_false(identical(create_nodes_df(pd()$data$isa_data)$id, loop_data$nodes$id))
    # emptied first, so the toggle has to bring the loop back (CodeRabbit on
    # PR #224: with the loops left in place a no-op observer passed too)
    loop_data$loops <- loop_data$loops[0, ]
    expect_equal(nrow(loop_data$loops), 0L)
    session$setInputs(show_all_cycles = TRUE)
    expect_equal(nrow(loop_data$loops), 1L)
    expect_identical(loop_data$loops$NodeIDs, found)
  })
})

test_that("the pipeline rebuilds the cached graph when it cannot regenerate the CLD", {
  # A second way the cache was left behind: a
  # project whose ISA data lacks a category (here: no "responses" entry) is
  # refused by validate_isa_data(). The pipeline then skips the CLD
  # regeneration on every ISA change (with a warning) and emits no cld_update.
  no_responses <- function(close_loop) {
    p <- cache_project(close_loop)
    p$data$isa_data$responses <- NULL
    p$data$isa_data$adjacency_matrices[c("r_a", "r_p")] <- NULL
    p
  }
  expect_error(validate_isa_data(no_responses(FALSE)$data$isa_data))
  pd <- shiny::reactiveVal(no_responses(close_loop = FALSE))
  bus <- create_event_bus(session_id = "graph-cache-invalid")
  wait <- ISA_DEBOUNCE_MS + 100
  suppressWarnings(testServer(   # "ISA data validation: ..." warnings are the point here
    function(input, output, session) {
      setup_reactive_pipeline(pd, bus)
    },
    {
      session$flushReact()
      session$elapse(wait)
      first <- shiny::isolate(bus$get_isa_igraph())
      expect_false(is.null(first))
      expect_false(closes_loop(first$edges))

      # Save Exercise 6: the project gets its Goods & Benefits -> Drivers link
      # and isa_change is emitted, without the skip flag
      closed <- no_responses(close_loop = TRUE)
      pd(closed)
      bus$emit_isa_change("isa_data_entry")
      session$flushReact()
      session$elapse(wait)

      after <- shiny::isolate(bus$get_isa_igraph())
      expect_true(closes_loop(after$edges))
      expect_false(is.null(get_fresh_isa_igraph(bus, closed$data$isa_data)))
    }
  ))
})
