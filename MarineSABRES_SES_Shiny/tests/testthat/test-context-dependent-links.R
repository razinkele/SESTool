# Feedback 2026-12-14 "Multi-directional connections" (laguna log line 53):
# a connection can be reinforcing or opposing depending on the situation.
# Such a link keeps its sign ("+" or "-", which every analysis uses) and is
# flagged context-dependent by a ":ctx" token in its matrix cell. The diagram
# marks it "+*" / "-*" (dashes already show the delay), its tooltip says so,
# and the loop details say when a loop runs through one.

source_for_test(c("functions/visnetwork_helpers.R",
                  "functions/cld_interaction_helpers.R",
                  "functions/network_analysis.R",
                  "functions/isa_form_builders.R",
                  "modules/ai_isa/data_persistence.R"))

# ---- cell grammar -----------------------------------------------------------

test_that("feedback-53: parse_connection_value reads the :ctx token", {
  a <- parse_connection_value("+strong:4:ctx")
  expect_true(a$context_dependent)
  expect_equal(a$polarity, "+"); expect_equal(a$strength, "strong"); expect_equal(a$confidence, 4L)
  expect_true(is.na(a$delay))

  b <- parse_connection_value("-weak:2:short-term:2.5:ctx")
  expect_true(b$context_dependent)
  expect_equal(b$delay, "short-term"); expect_equal(b$delay_years, 2.5)

  expect_false(parse_connection_value("+strong:4")$context_dependent)
  expect_false(parse_connection_value("+strong:4:long-term")$context_dependent)
  expect_false(parse_connection_value("-medium")$context_dependent)
})

test_that("feedback-53: set_connection_context_flag adds the token once and removes it", {
  expect_equal(set_connection_context_flag("+strong:4", TRUE), "+strong:4:ctx")
  expect_equal(set_connection_context_flag("+strong:4:ctx", TRUE), "+strong:4:ctx")
  expect_equal(set_connection_context_flag("+strong:4:ctx", FALSE), "+strong:4")
  expect_equal(set_connection_context_flag("-weak:2:long-term:12", TRUE), "-weak:2:long-term:12:ctx")
  # a bare cell gets its confidence first, so a parser without the token
  # never reads "ctx" as the confidence
  expect_equal(set_connection_context_flag("+medium", TRUE),
               paste0("+medium:", CONFIDENCE_DEFAULT, ":ctx"))
  expect_equal(set_connection_context_flag("", TRUE), "")
  expect_true(is.na(set_connection_context_flag(NA_character_, TRUE)))
})

# ---- diagram ----------------------------------------------------------------

ctx_isa <- function() list(
  drivers = data.frame(ID = c("D001", "D002"), Name = c("Demand", "Policy"), stringsAsFactors = FALSE),
  activities = data.frame(ID = c("A001", "A002"), Name = c("Fishing", "Tourism"), stringsAsFactors = FALSE),
  adjacency_matrices = list(
    d_a = matrix(c("+strong:4:ctx", "", "", "-weak:2:long-term"), 2, 2,
                 dimnames = list(c("D001", "D002"), c("A001", "A002")))
  )
)

test_that("feedback-53: create_edges_df flags the edge, marks its label and keeps the plain sign", {
  isa <- ctx_isa()
  edges <- create_edges_df(isa, isa$adjacency_matrices)
  e1 <- edges[edges$from == "D_1" & edges$to == "A_1", ]
  e2 <- edges[edges$from == "D_2" & edges$to == "A_2", ]
  expect_true(e1$context_dependent); expect_false(e2$context_dependent)
  expect_equal(e1$polarity, "+")                          # analyses see the sign
  expect_equal(e1$label, paste0("+", CONNECTION_CONTEXT_MARK))
  expect_equal(e2$label, "-")
  expect_match(e1$title, "Context-dependent", fixed = TRUE)
  expect_false(grepl("Context-dependent", e2$title, fixed = TRUE))
  expect_false(isTRUE(unlist(e1$dashes)[1]))              # no delay: still solid
  expect_equal(unlist(e2$dashes), unlist(delay_to_dashes("long-term")))
})

round_trip_ctx <- function(isa, mutate_edges = identity) {
  nodes <- create_nodes_df(isa)
  edges <- mutate_edges(create_edges_df(isa, isa$adjacency_matrices))
  pd <- list(project_id = "p", data = list(cld = list(nodes = nodes, edges = edges), isa_data = isa))
  sync_cld_to_isa_data(pd)$data$isa_data$adjacency_matrices
}

test_that("feedback-53: a CLD round trip keeps the flag; the dialog value sets and clears it", {
  am <- round_trip_ctx(ctx_isa())
  expect_equal(am$d_a["D001", "A001"], "+strong:4:ctx")
  expect_equal(am$d_a["D002", "A002"], "-weak:2:long-term")

  am <- round_trip_ctx(ctx_isa(), function(e) {
    e$context_dependent[e$from == "D_1" & e$to == "A_1"] <- FALSE
    e$context_dependent[e$from == "D_2" & e$to == "A_2"] <- TRUE
    e
  })
  expect_equal(am$d_a["D001", "A001"], "+strong:4")
  expect_equal(am$d_a["D002", "A002"], "-weak:2:long-term:ctx")
})

test_that("feedback-53: an edge row without a flag value leaves the cell's token alone", {
  am <- round_trip_ctx(ctx_isa(), function(e) { e$context_dependent <- NA; e })
  expect_equal(am$d_a["D001", "A001"], "+strong:4:ctx")
  am <- round_trip_ctx(ctx_isa(), function(e) { e$context_dependent <- NULL; e })
  expect_equal(am$d_a["D001", "A001"], "+strong:4:ctx")
})

test_that("feedback-53: a sign edit in the CLD keeps the flag", {
  am <- round_trip_ctx(ctx_isa(), function(e) {
    i <- e$from == "D_1" & e$to == "A_1"
    e$polarity[i] <- "-"; e$label[i] <- "-"
    e
  })
  expect_equal(am$d_a["D001", "A001"], "-strong:4:ctx")
})

# ---- other writers ------------------------------------------------------------

test_that("feedback-53: the matrix cell editor keeps a typed :ctx", {
  am <- list(d_a = matrix("", 1, 1, dimnames = list("D001", "A001")))
  res <- apply_matrix_cell_edit(am, list(), "d_a", 1, 1, "+strong:4:ctx")
  expect_null(res$error)
  expect_equal(res$am$d_a[1, 1], "+strong:4:ctx")
  res <- apply_matrix_cell_edit(am, list(), "d_a", 1, 1, "+strong:4")
  expect_equal(res$am$d_a[1, 1], "+strong:4")
})

test_that("feedback-53: a link the AI assistant changes keeps the diagram's flag", {
  expect_equal(.ai_isa_keep_context_flag("+strong:4:ctx", "-medium:3"), "-medium:3:ctx")
  expect_equal(.ai_isa_keep_context_flag("+strong:4", "-medium:3"), "-medium:3")
  expect_equal(.ai_isa_keep_context_flag("+strong:4:ctx", ""), "")      # removed stays removed
  expect_equal(.ai_isa_keep_context_flag("", "+weak:2"), "+weak:2")
})

# An assistant-built project (no recovered base): its auto-save rebuilds the
# matrices from the connection list, which knows no flag.
assistant_rv <- function(polarity = "+") list(
  elements = list(drivers = list(list(name = "Demand"), list(name = "Policy")),
                  activities = list(list(name = "Fishing"), list(name = "Tourism")),
                  pressures = list(), states = list(), impacts = list(), welfare = list(),
                  responses = list()),
  suggested_connections = list(
    list(from_type = "drivers", to_type = "activities", from_index = 1, to_index = 1,
         from_name = "Demand", to_name = "Fishing", polarity = polarity, strength = "strong",
         confidence = 4, matrix = "d_a"),
    list(from_type = "drivers", to_type = "activities", from_index = 2, to_index = 2,
         from_name = "Policy", to_name = "Tourism", polarity = "-", strength = "weak",
         confidence = 2, matrix = "d_a")),
  approved_connections = c(1L, 2L)
)

test_that("feedback-53: the assistant's full-rewrite save keeps a flag set in the diagram", {
  rv <- assistant_rv()
  before <- build_adjacency_matrices(rv$elements, rv$suggested_connections, rv$approved_connections, 3)
  before$d_a["Demand", "Fishing"] <- set_connection_context_flag(before$d_a["Demand", "Fishing"], TRUE)
  pd <- list(data = list(isa_data = list(adjacency_matrices = before),
                         metadata = list(data_source = "ai_assistant")))
  after <- save_to_project_format(rv, pd, 3)$data$isa_data$adjacency_matrices
  expect_equal(after$d_a["Demand", "Fishing"], "+strong:4:ctx")
  expect_equal(after$d_a["Policy", "Tourism"], "-weak:2")

  # a sign changed in the assistant keeps the flag too
  after2 <- save_to_project_format(assistant_rv("-"), pd, 3)$data$isa_data$adjacency_matrices
  expect_equal(after2$d_a["Demand", "Fishing"], "-strong:4:ctx")
})

test_that("feedback-53: flags in ID-keyed matrices are carried over through the element tables", {
  old <- list(d_a = matrix(c("+strong:4:ctx", "", "", "-weak:2"), 2, 2,
                           dimnames = list(c("D001", "D002"), c("A001", "A002"))))
  new <- list(d_a = matrix(c("+strong:4", "", "", "-weak:2"), 2, 2,
                           dimnames = list(c("Demand", "Policy"), c("Fishing", "Tourism"))))
  isa <- list(drivers = data.frame(ID = c("D001", "D002"), Name = c("Demand", "Policy")),
              activities = data.frame(ID = c("A001", "A002"), Name = c("Fishing", "Tourism")))
  out <- .ai_isa_carry_context_flags(old, new, isa)
  expect_equal(out$d_a["Demand", "Fishing"], "+strong:4:ctx")
  expect_equal(out$d_a["Policy", "Tourism"], "-weak:2")
  # a link the rebuild removed is not brought back
  new$d_a["Demand", "Fishing"] <- ""
  expect_equal(.ai_isa_carry_context_flags(old, new, isa)$d_a["Demand", "Fishing"], "")
})

test_that("feedback-53: the parser works where utils.R is sourced without constants.R", {
  env <- new.env(parent = baseenv())
  env$CONFIDENCE_LEVELS <- 1:5; env$CONFIDENCE_DEFAULT <- 3L
  env$DELAY_CATEGORIES <- c("immediate", "short-term", "medium-term", "long-term")
  env$parse_connection_value <- parse_connection_value
  env$.connection_context_token <- .connection_context_token
  environment(env$parse_connection_value) <- env
  environment(env$.connection_context_token) <- env
  expect_true(env$parse_connection_value("+strong:4:ctx")$context_dependent)
})

# ---- loops ------------------------------------------------------------------

test_that("feedback-53: loop_context_dependent_links finds the flagged links of a loop, closing link included", {
  edges <- data.frame(from = c("D_1", "A_1", "P_1"), to = c("A_1", "P_1", "D_1"),
                      polarity = c("+", "-", "+"), context_dependent = c(FALSE, TRUE, TRUE),
                      stringsAsFactors = FALSE)
  hit <- loop_context_dependent_links(c("D_1", "A_1", "P_1"), edges)
  expect_equal(paste(hit$from, hit$to), c("A_1 P_1", "P_1 D_1"))
  expect_equal(nrow(loop_context_dependent_links(c("D_1", "A_1", "P_1"),
                                                  edges[, c("from", "to", "polarity")])), 0)
  edges$context_dependent <- FALSE
  expect_equal(nrow(loop_context_dependent_links(c("D_1", "A_1", "P_1"), edges)), 0)
  # the flag does not change the loop's type: the chosen signs decide it
  expect_equal(classify_loop_type(c("D_1", "A_1", "P_1"), edges = edges), "Balancing")
})
