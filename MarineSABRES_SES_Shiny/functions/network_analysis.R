# functions/network_analysis.R
# Network analysis functions for loop detection and metrics calculation
# Note: igraph is loaded in global.R

# ============================================================================
# CONSTANTS: CONFIDENCE_DEFAULT, CONFIDENCE_OPACITY, EDGE_COLORS
# Defined in constants.R (loaded before this file)
# ============================================================================

# ============================================================================
# NETWORK METRICS FUNCTIONS
# ============================================================================

#' Calculate all network metrics
#'
#' @param nodes Nodes dataframe OR igraph object
#' @param edges Edges dataframe (optional if nodes is an igraph object)
#' @return List of metric vectors
calculate_network_metrics <- function(nodes, edges = NULL) {

  # Handle different input types
  if (inherits(nodes, "igraph")) {
    # If nodes is actually an igraph object
    g <- nodes
  } else {
    # Create igraph object from data
    g <- create_igraph_from_data(nodes, edges)
  }

  # Require a graph with at least one edge for metrics
  if (vcount(g) == 0 || ecount(g) == 0) {
    stop("No valid edges found")
  }

  # Check if graph is connected (handle disconnected graphs gracefully)
  graph_connected <- is_connected(g, mode = "weak")

  # For disconnected graphs, calculate diameter on largest component
  safe_diameter <- tryCatch({
    if (graph_connected) {
      diameter(g, directed = TRUE)
    } else {
      # Use largest component for diameter
      comp <- components(g, mode = "weak")
      largest_comp <- which.max(comp$csize)
      subg <- induced_subgraph(g, which(comp$membership == largest_comp))
      diameter(subg, directed = TRUE)
    }
  }, error = function(e) 0)

  safe_avg_path <- tryCatch({
    d <- mean_distance(g, directed = TRUE)
    if (is.nan(d) || is.infinite(d)) 0 else d
  }, error = function(e) 0)

  # Closeness can return Inf/NaN for disconnected graphs
  safe_closeness <- tryCatch({
    cl <- closeness(g, mode = "all")
    cl[is.nan(cl) | is.infinite(cl)] <- 0
    cl
  }, error = function(e) rep(0, vcount(g)))

  metrics <- list(
    nodes = vcount(g),
    edges = ecount(g),
    density = edge_density(g),
    connected = graph_connected,
    diameter = safe_diameter,
    avg_path_length = safe_avg_path,
    degree = degree(g, mode = "all"),
    indegree = degree(g, mode = "in"),
    outdegree = degree(g, mode = "out"),
    betweenness = tryCatch(betweenness(g, directed = TRUE), error = function(e) rep(0, vcount(g))),
    closeness = safe_closeness,
    eigenvector = safe_eigen_centrality(g),
    pagerank = tryCatch(page_rank(g)$vector, error = function(e) rep(0, vcount(g)))
  )

  return(metrics)
}

#' Eigenvector centrality that never hangs on a disconnected graph
#'
#' igraph's ARPACK-based eigen_centrality() can fail to converge, or hang, on
#' a graph that is not weakly connected. This runs it only on the largest
#' weakly connected component (zero for every other vertex) and returns zeros
#' on any error or on an edgeless graph. Shared by calculate_network_metrics()
#' and calculate_all_centralities() (the metrics path was unguarded until
#' 2026-10-13).
#'
#' @param g igraph object
#' @return Numeric vector of length vcount(g)
safe_eigen_centrality <- function(g) {
  n <- vcount(g)
  if (n == 0) return(numeric(0))
  if (ecount(g) == 0) return(rep(0, n))
  tryCatch({
    if (is_connected(g, mode = "weak")) {
      eigen_centrality(g, directed = TRUE)$vector
    } else {
      comp <- components(g, mode = "weak")
      ev <- rep(0, n)
      largest <- which.max(comp$csize)
      vids <- which(comp$membership == largest)
      if (length(vids) > 1) {
        sub_g <- induced_subgraph(g, vids)
        sub_ev <- tryCatch(eigen_centrality(sub_g, directed = TRUE)$vector,
                           error = function(e) rep(0, length(vids)))
        ev[vids] <- sub_ev
      }
      ev
    }
  }, error = function(e) rep(0, n))
}

#' Create igraph object from nodes and edges
#'
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @return igraph object
create_igraph_from_data <- function(nodes, edges) {

  # Validate that all edges reference existing nodes
  valid_node_ids <- nodes$id

  # Filter edges to only include those referencing existing nodes
  valid_edges <- edges %>%
    filter(from %in% valid_node_ids & to %in% valid_node_ids)

  if (nrow(valid_edges) < nrow(edges)) {
    invalid_count <- nrow(edges) - nrow(valid_edges)
    debug_log(sprintf(
      "Removed %d edges referencing non-existent nodes. Check data consistency.",
      invalid_count
    ), "NETWORK_ANALYSIS")
  }

  # Handle case with no edges - create graph with nodes only
  if (nrow(valid_edges) == 0) {
    debug_log("No edges found, creating graph with nodes only", "NETWORK_ANALYSIS")
    # Create graph with no edges
    g <- igraph::graph_from_data_frame(
      d = data.frame(from = character(0), to = character(0)),
      vertices = nodes,
      directed = TRUE
    )
    return(g)
  }

  # Select available columns - must include 'from' and 'to'
  if (!all(c("from", "to") %in% names(valid_edges))) {
    stop("Edges dataframe must contain 'from' and 'to' columns")
  }
  allowed_extra <- c("polarity", "strength", "confidence", "link_type")
  cols_to_use <- c("from", "to", intersect(allowed_extra, names(valid_edges)))

  graph_from_data_frame(
    valid_edges[, cols_to_use, drop = FALSE],
    directed = TRUE,
    vertices = nodes
  )
}

#' Build an igraph object directly from an 'isa' structure (list with $nodes and $edges)
#'
#' @param isa list with components 'nodes' and 'edges' (data.frames)
#' @return igraph object or NULL
build_network_from_isa <- function(isa) {
  if (is.null(isa)) return(NULL)
  nodes <- isa$nodes
  edges <- isa$edges
  if (is.null(nodes) || is.null(edges)) return(NULL)
  create_igraph_from_data(nodes, edges)
}

#' Calculate basic centrality metrics and return as a named list
#'
#' @param graph igraph object
#' @return named list of numeric vectors
calculate_centrality <- function(graph) {
  if (is.null(graph) || !inherits(graph, "igraph")) return(list())
  list(
    degree = igraph::degree(graph, mode = "all"),
    betweenness = igraph::betweenness(graph, directed = TRUE),
    closeness = tryCatch({
      cl <- igraph::closeness(graph, mode = "all")
      cl[is.nan(cl) | is.infinite(cl)] <- 0
      cl
    }, error = function(e) rep(0, vcount(graph)))
  )
}

#' Detect feedback loops (simple cycles) up to a maximum length
#'
#' For each vertex v, finds all simple out-paths from v (up to max_length hops)
#' and keeps those whose terminal vertex has a direct edge back to v — i.e. the
#' path closes a cycle.  Duplicate cycles (same set of vertices, different
#' starting vertex) are suppressed by only recording a cycle when v equals the
#' lexicographically smallest vertex name in the cycle.
#'
#' NOTE: `igraph::all_simple_paths(from = v, to = v)` always returns an empty
#' set because igraph requires `from != to`.  The previous implementation
#' relied on that call and therefore always returned zero cycles (L16 bug).
#'
#' @param graph igraph directed graph
#' @param max_length integer maximum cycle length (number of edges, not nodes)
#' @return data.frame with one column `path` (character strings, e.g. "A->B->C->A")
detect_feedback_loops <- function(graph, max_length = 5) {
  if (!inherits(graph, "igraph")) return(data.frame(path = character(0)))
  node_names <- igraph::V(graph)$name
  result <- data.frame(path = character(0), stringsAsFactors = FALSE)

  for (v in node_names) {
    # Find all simple out-paths from v of length 1..(max_length-1) edges.
    # cutoff is the number of *edges*, so cutoff = max_length - 1 limits path
    # length to max_length nodes including the start (which is the convention
    # used by the rest of the app — a "3-cycle" has 3 nodes).
    paths <- igraph::all_simple_paths(graph, from = v, mode = "out",
                                      cutoff = max_length - 1L)

    for (p in paths) {
      if (length(p) < 2L) next            # need at least 2 nodes
      path_names <- igraph::V(graph)$name[as.numeric(p)]
      last_node  <- path_names[length(path_names)]

      # Check whether the last node has a direct edge back to v (closes cycle)
      if (!igraph::are_adjacent(graph, last_node, v)) next

      # De-duplicate: only record the cycle when v is the lexicographically
      # smallest vertex in the cycle (canonical representative).
      if (v != min(path_names)) next

      path_str <- paste(c(path_names, v), collapse = "->")
      result <- rbind(result, data.frame(path = path_str, stringsAsFactors = FALSE))
    }
  }
  result
}

#' Simplify network by removing low-importance nodes
#' @param graph igraph object
#' @param threshold numeric proportion threshold (0-1)
#' @return simplified igraph object
simplify_network <- function(graph, threshold = NULL) {
  if (!inherits(graph, "igraph")) return(graph)
  if (is.null(threshold)) return(graph)
  deg <- igraph::degree(graph)
  keep <- deg >= threshold * max(deg)
  igraph::induced_subgraph(graph, igraph::V(graph)[keep])
}

#' Rank node importance using PageRank
#' @param graph igraph object
#' @return data.frame with node and importance
rank_node_importance <- function(graph) {
  if (!inherits(graph, "igraph")) return(data.frame())
  pr <- igraph::page_rank(graph)$vector
  data.frame(node = igraph::V(graph)$name, importance = pr)
}

#' Find simple pathways between two nodes (limited search)
#' @param graph igraph object
#' @param from source node id
#' @param to target node id
#' @return list of pathways or data.frame
find_pathways <- function(graph, from, to) {
  if (!inherits(graph, "igraph")) return(list())
  paths <- igraph::all_simple_paths(graph, from = from, to = to, mode = "out")
  lapply(paths, function(p) igraph::V(graph)$name[as.numeric(p)])
}

#' Calculate MICMAC analysis
#'
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @return Dataframe with influence and exposure scores
calculate_micmac <- function(nodes, edges) {

  tryCatch({
    # Input validation
    if (is.null(nodes) || nrow(nodes) == 0) {
      stop("Nodes dataframe is empty or NULL")
    }
    if (is.null(edges) || nrow(edges) == 0) {
      debug_log("Edges dataframe is empty - returning zero influence/exposure", "NETWORK_ANALYSIS")
      return(data.frame(
        node_id = nodes$id,
        influence = 0,
        exposure = 0,
        quadrant = "Undifferentiated"
      ))
    }
    if (!"id" %in% names(nodes)) {
      stop("Nodes dataframe must have 'id' column")
    }
    if (!all(c("from", "to") %in% names(edges))) {
      stop("Edges dataframe must have 'from' and 'to' columns")
    }

    # Create adjacency matrix
    adj <- create_numeric_adjacency_matrix(nodes, edges)

    # Calculate direct influence and exposure
    influence_direct <- rowSums(adj != 0)
    exposure_direct <- colSums(adj != 0)

    # Calculate indirect influence (matrix multiplication)
    adj_squared <- adj %*% adj
    influence_indirect <- rowSums(adj_squared != 0)
    exposure_indirect <- colSums(adj_squared != 0)

    # Total influence and exposure
    micmac <- data.frame(
      node_id = nodes$id,
      influence = influence_direct + influence_indirect,
      exposure = exposure_direct + exposure_indirect
    )

    # Classify nodes into quadrants against the MEAN (classic MICMAC axes).
    # The median with a strict '>' put every node in "Autonomous" whenever
    # values tied at the median, e.g. a plain D->A->P->MPF->ES->GB->R->D cycle
    # (review 2026-10-07 N37). When every node has the same influence AND the
    # same exposure there is no structure to rank, so say so instead of
    # calling everything low priority.
    mean_influence <- mean(micmac$influence)
    mean_exposure <- mean(micmac$exposure)
    undifferentiated <- length(unique(micmac$influence)) == 1 &&
      length(unique(micmac$exposure)) == 1

    micmac$quadrant <- if (undifferentiated) {
      rep("Undifferentiated", nrow(micmac))
    } else {
      case_when(
        micmac$influence > mean_influence & micmac$exposure > mean_exposure ~ "Relay",
        micmac$influence > mean_influence & micmac$exposure <= mean_exposure ~ "Influential",
        micmac$influence <= mean_influence & micmac$exposure > mean_exposure ~ "Dependent",
        TRUE ~ "Autonomous"
      )
    }

    return(micmac)

  }, error = function(e) {
    stop(paste("Error in MICMAC analysis:", e$message))
  })
}

#' Create numeric adjacency matrix from edges
#'
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @return Numeric matrix
create_numeric_adjacency_matrix <- function(nodes, edges) {

  tryCatch({
    # Input validation
    if (is.null(nodes) || nrow(nodes) == 0) {
      stop("Nodes dataframe is empty or NULL")
    }
    if (is.null(edges) || nrow(edges) == 0) {
      # Return empty matrix if no edges
      n <- nrow(nodes)
      adj <- matrix(0, nrow = n, ncol = n)
      rownames(adj) <- nodes$id
      colnames(adj) <- nodes$id
      return(adj)
    }
    if (!"id" %in% names(nodes)) {
      stop("Nodes dataframe must have 'id' column")
    }
    if (!all(c("from", "to") %in% names(edges))) {
      stop("Edges dataframe must have 'from' and 'to' columns")
    }

    n <- nrow(nodes)
    adj <- matrix(0, nrow = n, ncol = n)
    rownames(adj) <- nodes$id
    colnames(adj) <- nodes$id

    # Pre-build named lookup for O(1) index access (instead of O(n) which() per edge)
    node_idx <- setNames(seq_len(nrow(nodes)), nodes$id)

    # Vectorized edge lookup
    from_indices <- node_idx[edges$from]
    to_indices <- node_idx[edges$to]

    # Find valid edges (both endpoints exist)
    valid <- !is.na(from_indices) & !is.na(to_indices)
    if (any(!valid)) {
      debug_log(sprintf("Skipped %d edges referencing non-existent nodes.", sum(!valid)), "NETWORK_ANALYSIS")
    }

    # Fill adjacency matrix using matrix indexing (fully vectorized)
    if (any(valid)) {
      adj[cbind(from_indices[valid], to_indices[valid])] <- 1
    }

    return(adj)

  }, error = function(e) {
    stop(paste("Error creating adjacency matrix:", e$message))
  })
}

# ============================================================================
# DAPSIRWRM FRAMEWORK VALIDATION
# ============================================================================

#' Check if a transition follows valid DAPSIRWRM framework logic
#'
#' Implements rules from DAPSIWRM_FRAMEWORK_RULES.md plus the ExUP exception
#' (D → P for exogenic unmanaged pressures like climate change).
#' Uses an 8-element model (D, A, P, C/S, ES, GB, R, M) with HW collapsed into GB.
#' GB→D represents the collapsed pathway of Rules 6 (GB→HW) + 7 (HW→D).
#' M is kept as a distinct type for template-loaded data (template_loader.R).
#'
#' NOTE: Rule 15 (D → GB/W direct shortcut) was REMOVED 2026-06-05 as non-canonical.
#' Drivers reach human welfare ONLY via the A → P → S → ES → GB cascade; there is no
#' direct Driver → Goods&Benefits forward edge. See: Elliott, Burdon & Atkins (2017),
#' doi:10.1016/j.marpolbul.2017.03.049. This aligns the transition validator with
#' DAPSIWRM_ADJACENCY_RULES in functions/dapsiwrm_connection_rules.R.
#'
#' Last validated against literature: 2026-06-05
#' See: .claude/skills/scientific-validation-workspace/codebase-audit/MASTER-REPORT.md
#'
#' @param from_type Source node type
#' @param to_type Target node type
#' @return Logical indicating if transition is valid
is_valid_dapsirwrm_transition <- function(from_type, to_type) {
  # Normalize types to lowercase for comparison
  from <- tolower(trimws(as.character(from_type)))
  to <- tolower(trimws(as.character(to_type)))

  # Type synonym groups (reusable across transitions)
  drivers <- c("driver", "drivers")
  activities <- c("activity", "activities")
  pressures <- c("pressure", "pressures", "enmp")
  states <- c("state", "states", "state change", "marine_process", "marine_processes", "mpf")
  impacts <- c("impact", "impacts", "ecosystem_service", "ecosystem_services", "es")
  welfare <- c("welfare", "goods_benefit", "goods_benefits", "gb", "wellbeing")
  responses <- c("response", "responses")
  measures <- c("measure", "measures")

  # Define valid transitions (Rules 1-18 + ExUP from DAPSIWRM_FRAMEWORK_RULES.md)
  valid_transitions <- list(
    # Forward chain (Rules 1-5)
    list(from = drivers, to = activities),         # Rule 1: D → A
    list(from = activities, to = pressures),        # Rule 2: A → P
    list(from = pressures, to = states),            # Rule 3: P → C/S
    list(from = states, to = impacts),              # Rule 4: C/S → ES
    list(from = impacts, to = welfare),             # Rule 5: ES → GB

    # Welfare to responses/measures (Rule 8: GB/W → R/M)
    list(from = welfare, to = responses),           # Rule 8: GB/W → R
    list(from = welfare, to = measures),            # Rule 8: GB/W → M

    # Welfare feedback to drivers (collapsed Rules 6+7: GB→HW→D)
    list(from = welfare, to = drivers),             # Rules 6+7 collapsed

    # Response/Measure interventions (Rules 9-12)
    list(from = responses, to = drivers),           # Rule 9: R → D
    list(from = responses, to = activities),        # Rule 10: R → A
    list(from = responses, to = pressures),         # Rule 11: R → P
    list(from = responses, to = states),            # Rule 12: R → C/S
    list(from = measures, to = drivers),            # Rule 9: M → D
    list(from = measures, to = activities),         # Rule 10: M → A
    list(from = measures, to = pressures),          # Rule 11: M → P
    list(from = measures, to = states),             # Rule 12: M → C/S

    # Measure-Response linkage (Rule 13)
    list(from = measures, to = responses),          # Rule 13: M → R

    # Response-Response interactions (Rule 14)
    list(from = responses, to = responses),         # Rule 14: R → R

    # Same-type interactions (Rules 16-17)
    list(from = states, to = states),               # Rule 16: C/S → C/S
    list(from = pressures, to = pressures),         # Rule 17: P → P

    # Activity interactions (Rule 18)
    list(from = activities, to = activities),       # Rule 18: A → A

    # Documented exception: Exogenic Unmanaged Pressures (Elliott 2011)
    list(from = drivers, to = pressures)            # D → P (ExUP)
  )

  # Check if this transition matches any valid pattern
  for (transition in valid_transitions) {
    if (from %in% transition$from && to %in% transition$to) {
      return(TRUE)
    }
  }

  return(FALSE)
}

#' Validate that all edges in a loop follow DAPSIRWRM framework
#'
#' @param loop_node_ids Vector of node IDs in the loop
#' @param nodes Nodes dataframe with id and type/group columns
#' @return List with is_valid (logical) and invalid_edges (character vector)
validate_loop_dapsirwrm <- function(loop_node_ids, nodes) {
  invalid_edges <- character(0)

  # Helper function to derive type from group or use type directly
  get_node_type <- function(node_data) {
    if ("type" %in% names(node_data) && !is.null(node_data$type)) {
      return(node_data$type)
    } else if ("group" %in% names(node_data) && !is.null(node_data$group)) {
      # Map group names to type names
      group <- node_data$group
      type_mapping <- c(
        "Drivers" = "driver",
        "Activities" = "activity",
        "Pressures" = "pressure",
        "Marine Processes & Functioning" = "state",
        "Ecosystem Services" = "impact",
        "Goods & Benefits" = "welfare",
        "Responses" = "response"
      )
      return(type_mapping[group])
    }
    return(NA_character_)
  }

  # Create fast lookup for node types - handle both type and group columns
  if ("type" %in% names(nodes)) {
    node_type_lookup <- setNames(nodes$type, nodes$id)
  } else if ("group" %in% names(nodes)) {
    # Derive type from group
    type_mapping <- c(
      "Drivers" = "driver",
      "Activities" = "activity",
      "Pressures" = "pressure",
      "Marine Processes & Functioning" = "state",
      "Ecosystem Services" = "impact",
      "Goods & Benefits" = "welfare",
      "Responses" = "response"
    )
    node_types <- type_mapping[nodes$group]
    node_type_lookup <- setNames(node_types, nodes$id)
  } else {
    stop("nodes dataframe must have either 'type' or 'group' column")
  }

  # Check each edge in the loop
  for (i in seq_along(loop_node_ids)) {
    from_id <- loop_node_ids[i]
    to_id <- loop_node_ids[(i %% length(loop_node_ids)) + 1]

    from_type <- node_type_lookup[from_id]
    to_type <- node_type_lookup[to_id]

    # Validate this transition
    if (!is_valid_dapsirwrm_transition(from_type, to_type)) {
      invalid_edge <- sprintf("%s (%s) → %s (%s)",
                              from_id, from_type, to_id, to_type)
      invalid_edges <- c(invalid_edges, invalid_edge)
    }
  }

  list(
    is_valid = length(invalid_edges) == 0,
    invalid_edges = invalid_edges
  )
}

# ============================================================================
# LOOP DETECTION FUNCTIONS
# ============================================================================

#' Find all simple cycles in the network
#'
#' Enumerates simple cycles in the directed graph defined by `nodes` and
#' `edges`. Cycles are searched per strongly connected component (SCC):
#' the graph is partitioned first, then cycle enumeration runs inside
#' each SCC independently. This avoids a global cartesian walk and keeps
#' the complexity tractable on sparse social-ecological networks.
#'
#' The function is time-bounded. If `timeout_seconds` elapses before all
#' cycles are enumerated, the function stops and throws an error whose
#' message contains "timeout". No cycles are returned on timeout — the
#' caller must handle the error. `max_cycles` is a second hard cap that
#' truncates the result list and returns normally.
#'
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param max_length Maximum cycle length to detect
#' @param max_cycles Maximum number of cycles to find (default 1000).
#'   Reaching this cap returns the cycles found so far, no error.
#' @param timeout_seconds Maximum time allowed for detection (default from
#'   `LOOP_ANALYSIS_TIMEOUT_SECONDS` in constants.R). Exceeding this
#'   throws an error; the in-progress result is discarded.
#' @return List of cycles (vectors of node IDs), possibly truncated by
#'   `max_cycles`. Empty list if `edges` is NULL or empty. When the density
#'   guard left a strongly connected component out, the list carries the
#'   attribute "skipped_components" (their number): the search is incomplete
#'   and an empty list does not mean "no loops".
#' @throws Error with message containing "timeout" if time limit exceeded
find_all_cycles <- function(nodes, edges, max_length = 10, max_cycles = 1000,
                            timeout_seconds = LOOP_ANALYSIS_TIMEOUT_SECONDS) {

  if (is.null(edges) || nrow(edges) == 0) {
    debug_log("find_all_cycles: no edges provided, returning empty list", "NETWORK")
    return(list())
  }

  # Capture start time for timeout tracking across all components

  start_time <- Sys.time()

  # Create igraph object
  g <- create_igraph_from_data(nodes, edges)

  # Get all strongly connected components
  scc <- components(g, mode = "strong")

  cycles <- list()
  # Components left out by the density guard below. The caller must be able
  # to tell "searched, no loops" from "not searched".
  skipped_components <- 0L

  # Warn about large components
  comp_sizes <- table(scc$membership)
  max_comp_size <- max(comp_sizes)

  if (max_comp_size > 50) {
    debug_log(sprintf(
      "Large strongly connected component detected (%d nodes). This may cause slow performance or timeout. Consider simplifying the network.",
      max_comp_size
    ), "NETWORK_ANALYSIS")
  }

  # Process each component
  for (comp_id in unique(scc$membership)) {
    # Stop if we've reached the cycle limit
    if (length(cycles) >= max_cycles) break

    # Check timeout before processing each component
    elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
    if (elapsed > timeout_seconds) {
      debug_log(sprintf("Loop detection timed out after %.1f seconds while processing components", elapsed),
                "NETWORK_ANALYSIS")
      stop(sprintf("Loop detection timeout: exceeded %d seconds. Try reducing max loop length or max cycles.",
                   timeout_seconds))
    }

    comp_nodes <- which(scc$membership == comp_id)
    comp_size <- length(comp_nodes)

    if (comp_size > 1) {
      # Extract subgraph once
      subg <- induced_subgraph(g, comp_nodes)

      # Skip very large components that will cause exponential explosion
      # Use reasonable limits for large components
      # DAPSIR frameworks with feedback loops typically have 2-5% density
      if (comp_size > 30) {
        edge_count <- ecount(subg)
        edge_density <- edge_count / (comp_size * (comp_size - 1))

        # Adjusted limits to allow typical DAPSIR feedback structures
        # Components with >10% density are truly problematic
        max_density <- if (comp_size > 100) 0.05 else if (comp_size > 70) 0.08 else if (comp_size > 50) 0.10 else 0.15

        if (edge_density > max_density) {
          debug_log(sprintf(
            "Skipping large dense component (%d nodes, %d edges, %.1f%% density) to prevent hanging. Reduce network complexity or use simplification tools.",
            comp_size, edge_count, edge_density * 100
          ), "NETWORK_ANALYSIS")
          skipped_components <- skipped_components + 1L
          next
        }
      }

      # Calculate remaining cycle budget and time budget
      remaining_cycles <- max_cycles - length(cycles)
      remaining_time <- timeout_seconds - as.numeric(difftime(Sys.time(), start_time, units = "secs"))

      # Find cycles in this component with timeout
      comp_cycles <- find_cycles_dfs(subg, max_length,
                                      max_cycles = remaining_cycles,
                                      timeout_seconds = remaining_time,
                                      start_time = Sys.time())

      # CRITICAL: Remap subgraph indices to original graph indices
      # comp_cycles contains indices in the subgraph, we need to map them to the original graph
      if (length(comp_cycles) > 0) {
        comp_cycles <- lapply(comp_cycles, function(cycle) {
          comp_nodes[cycle]  # Map subgraph indices to original graph indices
        })
      }

      cycles <- c(cycles, comp_cycles)
    }
  }

  # Log total time
  total_time <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
  debug_log(sprintf("find_all_cycles completed: %d cycles in %.2f seconds",
                    length(cycles), total_time), "NETWORK_ANALYSIS")

  # Only set when something was left out, so a complete search returns the
  # plain list it always did
  if (skipped_components > 0L) attr(cycles, "skipped_components") <- skipped_components

  return(cycles)
}

#' Find cycles using depth-first search
#'
#' Optimized DFS implementation using index-based stack to avoid
#' O(n) vector append/remove operations. Uses pre-allocated arrays
#' for O(1) push/pop operations.
#'
#' Includes robust timeout checking that works even during C-level igraph calls
#' by checking elapsed time periodically within the R-level DFS loop.
#'
#' @param graph igraph object
#' @param max_length Maximum cycle length
#' @param max_cycles Maximum number of cycles to find (default 1000)
#' @param timeout_seconds Maximum time allowed for detection (default 30)
#' @param start_time POSIXct start time (default: current time)
#' @return List of cycles
#' @throws Error with message containing "timeout" if time limit exceeded
find_cycles_dfs <- function(graph, max_length, max_cycles = 1000,
                            timeout_seconds = LOOP_ANALYSIS_TIMEOUT_SECONDS,
                            start_time = Sys.time()) {

  n_vertices <- vcount(graph)
  cycles <- list()
  visited <- rep(FALSE, n_vertices)
  in_stack <- rep(FALSE, n_vertices)  # Fast O(1) stack membership lookup

  # Pre-allocated stack with index pointer (avoids O(n) vector operations)
  stack <- integer(max_length + 1)
  stack_ptr <- 0L  # Stack pointer (0 = empty)

  # Use a hash environment for O(1) signature lookup
  cycle_signatures <- new.env(hash = TRUE, parent = emptyenv())

  # Timeout tracking - check every N visits to avoid excessive time checks
  visit_count <- 0L
  timeout_check_interval <- 100L  # Check timeout every 100 DFS visits
  timed_out <- FALSE

  # Helper: check timeout (called periodically)
  check_timeout <- function() {
    elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
    if (elapsed > timeout_seconds) {
      timed_out <<- TRUE
      stop(sprintf("Loop detection timeout: exceeded %d seconds. Try reducing max loop length or max cycles.",
                   timeout_seconds))
    }
  }

  # Helper: push to stack (O(1))
  stack_push <- function(v) {
    stack_ptr <<- stack_ptr + 1L
    stack[stack_ptr] <<- v
  }

  # Helper: pop from stack (O(1))
  stack_pop <- function() {
    stack_ptr <<- stack_ptr - 1L
  }

  # Helper: get current stack contents
  get_stack <- function() {
    if (stack_ptr > 0L) stack[1:stack_ptr] else integer(0)
  }

  # DFS visit function
  dfs_visit <- function(v, depth = 1L) {
    # Stop if we've found enough cycles or timed out
    if (length(cycles) >= max_cycles || timed_out) return()

    # Periodic timeout check (every N visits)
    visit_count <<- visit_count + 1L
    if (visit_count %% timeout_check_interval == 0L) {
      check_timeout()
    }

    if (depth > max_length) return()

    visited[v] <<- TRUE
    stack_push(v)
    in_stack[v] <<- TRUE  # Mark node as in current path

    # Get neighbors
    neighbor_list <- neighbors(graph, v, mode = "out")

    for (neighbor in neighbor_list) {
      # Stop if we've found enough cycles or timed out
      if (length(cycles) >= max_cycles || timed_out) break

      neighbor_idx <- as.integer(neighbor)

      # Check if we've completed a cycle (O(1) lookup)
      if (in_stack[neighbor_idx]) {
        # Found a cycle - extract from stack
        current_stack <- get_stack()
        cycle_start <- which(current_stack == neighbor_idx)
        cycle <- current_stack[cycle_start:length(current_stack)]

        # Fast duplicate check using hash environment (O(1) lookup)
        normalized <- normalize_cycle(cycle)
        signature <- paste(normalized, collapse = "-")

        if (!exists(signature, envir = cycle_signatures, inherits = FALSE)) {
          cycles <<- c(cycles, list(cycle))
          assign(signature, TRUE, envir = cycle_signatures)
        }
      } else if (!visited[neighbor_idx]) {
        # Continue DFS only if we haven't exceeded depth
        if (depth < max_length) {
          dfs_visit(neighbor_idx, depth + 1L)
        }
      }
    }

    # Backtrack (O(1) operations)
    stack_pop()
    in_stack[v] <<- FALSE  # Remove from current path
    visited[v] <<- FALSE
  }

  # Start DFS from each node
  for (v in 1:n_vertices) {
    # Stop if we've found enough cycles or timed out
    if (length(cycles) >= max_cycles || timed_out) break

    dfs_visit(v)
  }

  # Log completion status
  if (timed_out) {
    debug_log(sprintf("Cycle detection timed out after %d seconds (%d cycles found, %d visits)",
                      timeout_seconds, length(cycles), visit_count), "NETWORK_ANALYSIS")
  } else if (length(cycles) >= max_cycles) {
    debug_log(sprintf("Cycle detection stopped after finding %d cycles (limit reached). Network may contain more cycles.",
                      max_cycles), "NETWORK_ANALYSIS")
  } else {
    debug_log(sprintf("Cycle detection completed: %d cycles found in %d visits",
                      length(cycles), visit_count), "NETWORK_ANALYSIS")
  }

  return(cycles)
}

#' Check if cycle is duplicate (considering rotations)
#' 
#' @param cycle Vector of node indices
#' @param existing_cycles List of existing cycles
#' @return Logical
is_duplicate_cycle <- function(cycle, existing_cycles) {
  if (length(existing_cycles) == 0) return(FALSE)
  
  # Normalize cycle (start from smallest ID)
  normalized <- normalize_cycle(cycle)
  
  for (existing in existing_cycles) {
    if (identical(normalized, normalize_cycle(existing))) {
      return(TRUE)
    }
  }
  
  return(FALSE)
}

#' Normalize cycle to start from smallest node ID
#' 
#' @param cycle Vector of node indices
#' @return Normalized cycle
normalize_cycle <- function(cycle) {
  min_idx <- which.min(cycle)
  if (min_idx == 1) return(cycle)
  c(cycle[min_idx:length(cycle)], cycle[1:(min_idx - 1)])
}

#' Classify loop type (reinforcing or balancing)
#'
#' @param loop_nodes Vector of node IDs in loop OR list with path and edge_types
#' @param edges Edges dataframe OR edge lookup table (optional if loop_nodes is a list)
#' @param edge_lookup Optional: pre-computed edge lookup table for performance
#' @return "Reinforcing" or "Balancing" (capitalized, consistent format)
classify_loop_type <- function(loop_nodes, edges = NULL, edge_lookup = NULL) {

  # Handle different input types
  if (is.list(loop_nodes) && !is.null(loop_nodes$edge_types)) {
    # New interface: list with path and edge_types
    edge_types <- loop_nodes$edge_types
    n_negative <- sum(edge_types == "-")

    # Even number of negatives = Reinforcing
    # Odd number of negatives = Balancing
    return(ifelse(n_negative %% 2 == 0, "Reinforcing", "Balancing"))
  }

  # Old interface: vector of node IDs and edges dataframe
  if (is.null(edges) && is.null(edge_lookup)) {
    stop("edges or edge_lookup parameter is required when loop_nodes is a vector")
  }

  # Create edge lookup if not provided (for backwards compatibility)
  if (is.null(edge_lookup) && !is.null(edges)) {
    edge_lookup <- create_edge_lookup_table(edges)
  }

  # Count negative edges in the loop using fast lookup
  n_negative <- 0

  for (i in 1:length(loop_nodes)) {
    from_id <- loop_nodes[i]
    to_id <- loop_nodes[(i %% length(loop_nodes)) + 1]

    edge_key <- paste(from_id, to_id, sep = "->")

    if (!is.null(edge_lookup[[edge_key]]) && edge_lookup[[edge_key]] == "-") {
      n_negative <- n_negative + 1
    }
  }

  # Even number of negatives = Reinforcing
  # Odd number of negatives = Balancing
  ifelse(n_negative %% 2 == 0, "Reinforcing", "Balancing")
}

#' Context-dependent links of a loop
#'
#' A loop's type (reinforcing/balancing) assumes every sign holds; a link whose
#' sign may reverse with the situation (matrix token ":ctx") makes the type
#' conditional on that situation.
#'
#' @param loop_nodes node IDs of the loop in order (closing link implied)
#' @param edges edges data.frame from create_edges_df() (from, to, and the
#'   context_dependent column; without it no link is flagged)
#' @return data.frame(from, to) of the loop's context-dependent links
loop_context_dependent_links <- function(loop_nodes, edges) {
  none <- data.frame(from = character(0), to = character(0), stringsAsFactors = FALSE)
  n <- length(loop_nodes)
  if (n == 0 || is.null(edges) || !nrow(edges) || !"context_dependent" %in% names(edges)) return(none)
  flagged <- edges[!is.na(edges$context_dependent) & edges$context_dependent, c("from", "to"), drop = FALSE]
  if (!nrow(flagged)) return(none)
  from <- as.character(loop_nodes)
  to <- as.character(loop_nodes[(seq_len(n) %% n) + 1])
  hit <- paste(from, to, sep = "->") %in% paste(flagged$from, flagged$to, sep = "->")
  data.frame(from = from[hit], to = to[hit], stringsAsFactors = FALSE)
}

#' Create edge lookup table for fast edge polarity access
#'
#' @param edges Edges dataframe with from, to, and polarity columns
#' @return Named list for O(1) edge polarity lookup
create_edge_lookup_table <- function(edges) {
  lookup <- list()

  for (i in seq_len(nrow(edges))) {
    key <- paste(edges$from[i], edges$to[i], sep = "->")
    lookup[[key]] <- edges$polarity[i]
  }

  return(lookup)
}

#' Process detected cycles into loops dataframe
#'
#' @param cycles List of cycles (node indices)
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param g igraph object
#' @param validate_dapsirwrm Logical, whether to validate loops against DAPSIRWRM framework (default TRUE)
#' @return Dataframe with loop information
process_cycles_to_loops <- function(cycles, nodes, edges, g, validate_dapsirwrm = TRUE) {

  if (length(cycles) == 0) {
    return(data.frame(
      LoopID = integer(0),
      Name = character(0),
      Type = character(0),
      Length = integer(0),
      Elements = character(0),
      NodeIDs = character(0),
      Significance = character(0),
      Story = character(0)
    ))
  }

  # Create lookup tables for performance (O(1) access instead of O(n) filtering)
  # Handle NA labels by using id as fallback
  safe_labels <- ifelse(is.na(nodes$label) | !nzchar(as.character(nodes$label)),
                        nodes$id,
                        nodes$label)
  node_label_lookup <- setNames(safe_labels, nodes$id)
  edge_lookup <- create_edge_lookup_table(edges)

  # Process cycles in batches for progress monitoring on large datasets
  batch_size <- 100
  n_cycles <- length(cycles)
  n_batches <- ceiling(n_cycles / batch_size)

  if (n_cycles > batch_size) {
    debug_log(sprintf("Processing %d loops in %d batches", n_cycles, n_batches), "NETWORK_ANALYSIS")
  }

  # Track invalid loops for reporting
  invalid_loops <- list()

  loops_list <- lapply(seq_along(cycles), function(i) {
    # Progress monitoring for large datasets
    if (i %% batch_size == 0 && n_cycles > batch_size) {
      debug_log(sprintf("Processed %d/%d loops (%.1f%%)",
                  i, n_cycles, (i/n_cycles)*100), "NETWORK_ANALYSIS")
    }

    cycle <- cycles[[i]]

    # Get node IDs and labels using fast lookup
    node_ids <- V(g)[cycle]$name
    node_labels <- node_label_lookup[node_ids]

    # Validate loop against DAPSIRWRM framework if requested
    if (validate_dapsirwrm) {
      validation <- validate_loop_dapsirwrm(node_ids, nodes)

      if (!validation$is_valid) {
        # Store invalid loop info for reporting
        invalid_loops[[length(invalid_loops) + 1]] <<- list(
          loop_id = i,
          elements = paste(node_labels, collapse = " → "),
          invalid_edges = validation$invalid_edges
        )
        return(NULL)  # Skip this loop
      }
    }

    # Determine loop type using pre-computed edge lookup
    loop_type <- classify_loop_type(node_ids, edge_lookup = edge_lookup)

    data.frame(
      LoopID = i,
      Name = paste0("Loop_", i),
      Type = loop_type,
      Length = length(node_ids),
      Elements = paste(node_labels, collapse = " → "),
      NodeIDs = paste(node_ids, collapse = ","),
      Significance = NA_character_,
      Story = NA_character_
    )
  })

  # Filter out NULL entries (invalid loops)
  loops_list <- Filter(Negate(is.null), loops_list)

  # Report on filtered loops
  if (validate_dapsirwrm && length(invalid_loops) > 0) {
    debug_log(sprintf("Filtered out %d invalid loops that violate framework constraints:",
                length(invalid_loops)), "NETWORK_ANALYSIS")

    # Show first few examples
    n_examples <- min(3, length(invalid_loops))
    for (i in 1:n_examples) {
      invalid <- invalid_loops[[i]]
      debug_log(sprintf("Loop %d: %s", invalid$loop_id, invalid$elements), "NETWORK_ANALYSIS")
      debug_log(sprintf("Invalid transitions: %s",
                  paste(invalid$invalid_edges, collapse="; ")), "NETWORK_ANALYSIS")
    }

    if (length(invalid_loops) > n_examples) {
      debug_log(sprintf("... and %d more invalid loops",
                  length(invalid_loops) - n_examples), "NETWORK_ANALYSIS")
    }

    debug_log("Valid DAPSIRWRM transitions:", "NETWORK_ANALYSIS")
    debug_log("Forward: D->A->P->MPF->ES->GB->R", "NETWORK_ANALYSIS")
    debug_log("Feedback: R->D, R->A, R->P", "NETWORK_ANALYSIS")
  }

  # Re-number loop IDs to be sequential
  if (length(loops_list) > 0) {
    result <- bind_rows(loops_list)
    result$LoopID <- seq_len(nrow(result))
    result$Name <- paste0("Loop_", result$LoopID)
  } else {
    result <- data.frame(
      LoopID = integer(0),
      Name = character(0),
      Type = character(0),
      Length = integer(0),
      Elements = character(0),
      NodeIDs = character(0),
      Significance = character(0),
      Story = character(0)
    )
  }

  # Attach filtering metadata for UI transparency
  attr(result, "n_total") <- length(cycles)
  attr(result, "n_filtered") <- length(invalid_loops)

  return(result)
}

# ============================================================================
# SIMPLIFICATION FUNCTIONS
# ============================================================================

#' Identify exogenous variables (endogenization)
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @return Vector of node IDs that are exogenous
identify_exogenous_variables <- function(nodes, edges) {
  
  # Exogenous: outdegree > 0, indegree = 0
  outdegree <- edges %>%
    group_by(from) %>%
    summarize(out = n(), .groups = "drop")
  
  indegree <- edges %>%
    group_by(to) %>%
    summarize(in_deg = n(), .groups = "drop")
  
  exogenous <- nodes$id[
    nodes$id %in% outdegree$from & 
    !nodes$id %in% indegree$to
  ]
  
  return(exogenous)
}

#' Identify SISO variables (encapsulation)
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @return Dataframe with SISO node info
identify_siso_variables <- function(nodes, edges) {
  
  # Count degrees
  outdegree <- edges %>%
    group_by(from) %>%
    summarize(out = n(), .groups = "drop")
  
  indegree <- edges %>%
    group_by(to) %>%
    summarize(in_deg = n(), .groups = "drop")
  
  # SISO: indegree = 1 AND outdegree = 1
  siso_nodes <- nodes %>%
    left_join(indegree, by = c("id" = "to")) %>%
    left_join(outdegree, by = c("id" = "from")) %>%
    filter(in_deg == 1, out == 1)
  
  if (nrow(siso_nodes) == 0) return(data.frame())
  
  # Get input and output for each SISO
  siso_info <- siso_nodes %>%
    rowwise() %>%
    mutate(
      input_id = edges %>% filter(to == id) %>% pull(from),
      output_id = edges %>% filter(from == id) %>% pull(to)
    ) %>%
    ungroup()
  
  return(siso_info)
}

#' Remove exogenous variables
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param exogenous_ids Vector of node IDs to remove
#' @return List with updated nodes and edges
remove_exogenous_variables <- function(nodes, edges, exogenous_ids) {
  
  nodes_updated <- nodes %>% filter(!id %in% exogenous_ids)
  edges_updated <- edges %>% filter(!from %in% exogenous_ids)
  
  list(nodes = nodes_updated, edges = edges_updated)
}

#' Encapsulate SISO variables
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param siso_info Dataframe with SISO information
#' @return List with updated nodes and edges
encapsulate_siso_variables <- function(nodes, edges, siso_info) {
  
  if (nrow(siso_info) == 0) {
    return(list(nodes = nodes, edges = edges))
  }
  
  # Remove SISO nodes
  siso_ids <- siso_info$id
  nodes_updated <- nodes %>% filter(!id %in% siso_ids)
  
  # Create bridge edges
  bridge_edges <- siso_info %>%
    select(from = input_id, to = output_id) %>%
    left_join(
      edges %>% filter(from %in% siso_info$input_id) %>% 
        select(from, polarity_in = polarity),
      by = "from"
    ) %>%
    left_join(
      edges %>% filter(to %in% siso_info$output_id) %>% 
        select(to, polarity_out = polarity),
      by = "to"
    ) %>%
    mutate(
      # Calculate new polarity based on number of negatives
      n_negative = (polarity_in == "-") + (polarity_out == "-"),
      polarity = ifelse(n_negative %% 2 == 0, "+", "-"),
      strength = "medium",  # Default for bridge edges
      confidence = CONFIDENCE_DEFAULT,  # Default confidence for BOT edges
      arrows = "to",
      # Apply opacity based on confidence
      opacity = CONFIDENCE_OPACITY[as.character(CONFIDENCE_DEFAULT)],
      color = adjustcolor(
        ifelse(polarity == "+", EDGE_COLORS$reinforcing, EDGE_COLORS$opposing),
        alpha.f = CONFIDENCE_OPACITY[as.character(CONFIDENCE_DEFAULT)]
      ),
      width = 2.5,
      title = "Encapsulated connection",
      label = polarity,
      font.size = 10
    ) %>%
    select(from, to, arrows, color, width, opacity, title, polarity, strength, confidence, label, font.size)
  
  # Remove old edges and add bridge edges
  edges_updated <- edges %>%
    filter(!from %in% siso_ids, !to %in% siso_ids) %>%
    bind_rows(bridge_edges)
  
  list(nodes = nodes_updated, edges = edges_updated)
}

# ============================================================================
# COMMUNITY DETECTION
# ============================================================================

#' Detect communities in network
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param method Community detection algorithm
#' @return Nodes dataframe with cluster assignment
detect_communities <- function(nodes, edges, method = "louvain") {
  
  g <- create_igraph_from_data(nodes, edges)
  
  # Apply community detection
  communities <- switch(
    method,
    "louvain" = cluster_louvain(g),
    "walktrap" = cluster_walktrap(g),
    "edge_betweenness" = cluster_edge_betweenness(g),
    "fast_greedy" = cluster_fast_greedy(as.undirected(g)),
    cluster_louvain(g)  # default
  )
  
  # Add cluster membership to nodes
  nodes$cluster <- membership(communities)
  
  return(nodes)
}

# ============================================================================
# PATH ANALYSIS
# ============================================================================

#' Find shortest path between two nodes
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param from_id Source node ID
#' @param to_id Target node ID
#' @return Vector of node IDs in path
find_shortest_path <- function(nodes, edges, from_id, to_id) {
  
  g <- create_igraph_from_data(nodes, edges)
  
  path <- shortest_paths(
    g,
    from = from_id,
    to = to_id,
    mode = "out"
  )$vpath[[1]]
  
  if (length(path) == 0) return(NULL)
  
  V(g)[path]$name
}

#' Find all paths between two nodes up to maximum length
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param from_id Source node ID
#' @param to_id Target node ID
#' @param max_length Maximum path length
#' @return List of paths (vectors of node IDs)
find_all_paths <- function(nodes, edges, from_id, to_id, max_length = 10) {
  
  g <- create_igraph_from_data(nodes, edges)
  
  paths <- all_simple_paths(
    g,
    from = from_id,
    to = to_id,
    mode = "out",
    cutoff = max_length
  )
  
  lapply(paths, function(p) V(g)[p]$name)
}

# ============================================================================
# NEIGHBORHOOD ANALYSIS
# ============================================================================

#' Get neighborhood of a node
#' 
#' @param nodes Nodes dataframe
#' @param edges Edges dataframe
#' @param node_id Node ID
#' @param degree Neighborhood degree (1 = direct neighbors)
#' @return Vector of neighbor node IDs
get_neighborhood <- function(nodes, edges, node_id, degree = 1) {

  g <- create_igraph_from_data(nodes, edges)

  neighbors <- ego(g, order = degree, nodes = node_id, mode = "all")[[1]]

  V(g)[neighbors]$name
}

# ============================================================================
# LEVERAGE POINT ANALYSIS
# ============================================================================

#' Safe Scale Helper Function
#'
#' Safely scales a numeric vector, handling cases with zero variance
#'
#' @param x Numeric vector to scale
#' @return Scaled vector (or original if sd is 0)
safe_scale <- function(x) {
  # Single definition (review 2026-10-07 N65: a second copy in utils.R shadowed
  # this one, crashed on all-NA input and let NAs reach Composite_Score).
  # Length-0/1, all-NA and zero-variance input all give zeros; NAs become 0.
  x <- suppressWarnings(as.numeric(x))
  x_clean <- x[is.finite(x)]
  if (length(x_clean) < 2 || stats::sd(x_clean) == 0) {
    return(rep(0, length(x)))
  }
  result <- (x - mean(x_clean)) / stats::sd(x_clean)
  result[!is.finite(result)] <- 0
  result
}

#' Calculate All Centrality Metrics for Nodes
#'
#' Computes multiple centrality measures for each node in the network
#'
#' @param g An igraph object
#' @return A data frame with centrality metrics
calculate_all_centralities <- function(g) {

  n <- vcount(g)

  if (n == 0) {
    return(data.frame(
      Node = integer(0),
      Name = character(0),
      Degree = numeric(0),
      In_Degree = numeric(0),
      Out_Degree = numeric(0),
      Betweenness = numeric(0),
      Closeness = numeric(0),
      Eigenvector = numeric(0),
      PageRank = numeric(0)
    ))
  }

  # For graphs with no edges, centrality metrics are trivially zero
  # (avoids igraph hanging on disconnected/edgeless graphs)
  if (ecount(g) == 0) {
    return(data.frame(
      Node = 1:n,
      Name = if (!is.null(V(g)$label)) V(g)$label else if (!is.null(V(g)$name)) V(g)$name else paste("Node", 1:n),
      Degree = rep(0L, n),
      In_Degree = rep(0L, n),
      Out_Degree = rep(0L, n),
      Betweenness = rep(0, n),
      Closeness = rep(0, n),
      Eigenvector = rep(0, n),
      PageRank = rep(1/n, n)
    ))
  }

  # Safe centrality calculation with fallbacks
  safe_betweenness <- tryCatch(
    betweenness(g, directed = TRUE),
    error = function(e) rep(0, n)
  )

  safe_closeness <- tryCatch({
    cl <- closeness(g, mode = "all")
    cl[is.nan(cl) | is.infinite(cl)] <- 0
    cl
  }, error = function(e) rep(0, n))

  # eigen_centrality can hang on disconnected graphs — only run on connected component
  safe_eigenvector <- safe_eigen_centrality(g)

  safe_pagerank <- tryCatch(
    page_rank(g)$vector,
    error = function(e) rep(0, n)
  )

  data.frame(
    Node = 1:vcount(g),
    Name = if (!is.null(V(g)$label)) V(g)$label else if (!is.null(V(g)$name)) V(g)$name else paste("Node", 1:vcount(g)),
    Degree = degree(g),
    In_Degree = degree(g, mode = "in"),
    Out_Degree = degree(g, mode = "out"),
    Betweenness = safe_betweenness,
    Closeness = safe_closeness,
    Eigenvector = safe_eigenvector,
    PageRank = safe_pagerank
  )
}

#' Identify Leverage Points in Network
#'
#' Identifies the most influential nodes that could serve as intervention points
#' based on a composite score of betweenness, eigenvector, and PageRank centrality.
#'
#' @param nodes Nodes dataframe OR igraph object
#' @param edges Edges dataframe (optional if nodes is an igraph object)
#' @param top_n Number of top leverage points to return (default: 10)
#'
#' @return A data frame of top N nodes sorted by composite_score (descending),
#'   including all centrality metrics
#'
#' @details
#' The composite score is calculated as the sum of scaled betweenness, eigenvector
#' centrality, and PageRank. Higher scores indicate nodes that are critical for
#' information flow, have high influence, and connect important parts of the network.
#'
#' @export
identify_leverage_points <- function(nodes, edges = NULL, top_n = 10) {

  # Handle different input types
  if (inherits(nodes, "igraph")) {
    # If nodes is actually an igraph object
    g <- nodes
  } else {
    # Create igraph object from data
    g <- create_igraph_from_data(nodes, edges)
  }

  if (vcount(g) == 0) {
    return(data.frame(
      Node = integer(0),
      Name = character(0),
      Degree = numeric(0),
      In_Degree = numeric(0),
      Out_Degree = numeric(0),
      Betweenness = numeric(0),
      Closeness = numeric(0),
      Eigenvector = numeric(0),
      PageRank = numeric(0),
      Composite_Score = numeric(0)
    ))
  }

  # Calculate centralities
  centralities <- calculate_all_centralities(g)

  # Calculate composite score for leverage points
  centralities$Composite_Score <- safe_scale(centralities$Betweenness) +
                                   safe_scale(centralities$Eigenvector) +
                                   safe_scale(centralities$PageRank)

  # Sort by composite score and return top N
  leverage_points <- centralities[order(-centralities$Composite_Score), ]
  return(head(leverage_points, min(top_n, nrow(leverage_points))))
}

# ============================================================================
# INCREMENTAL NETWORK UPDATE HELPERS
# ============================================================================

#' Add a node to an existing visNetwork via proxy (no full re-render)
#'
#' @param proxy_id The visNetwork output ID
#' @param session The Shiny session
#' @param node_data A list or data.frame with node properties (id, label, group, etc.)
#' @return The visNetworkProxy object (for chaining)
add_node_incremental <- function(proxy_id, session, node_data) {
  if (is.null(node_data) || length(node_data) == 0) return(invisible(NULL))

  proxy <- visNetworkProxy(proxy_id, session = session)

  if (is.data.frame(node_data)) {
    visUpdateNodes(proxy, node_data)
  } else {
    # Convert list to single-row data.frame
    node_df <- as.data.frame(node_data)
    visUpdateNodes(proxy, node_df)
  }

  invisible(proxy)
}

#' Remove a node from an existing visNetwork via proxy
#'
#' @param proxy_id The visNetwork output ID
#' @param session The Shiny session
#' @param node_id The ID of the node to remove
#' @return The visNetworkProxy object (for chaining)
remove_node_incremental <- function(proxy_id, session, node_id) {
  if (is.null(node_id)) return(invisible(NULL))

  proxy <- visNetworkProxy(proxy_id, session = session)
  visRemoveNodes(proxy, id = node_id)

  invisible(proxy)
}

#' Add an edge to an existing visNetwork via proxy
#'
#' @param proxy_id The visNetwork output ID
#' @param session The Shiny session
#' @param edge_data A list or data.frame with edge properties (from, to, etc.)
#' @return The visNetworkProxy object (for chaining)
add_edge_incremental <- function(proxy_id, session, edge_data) {
  if (is.null(edge_data) || length(edge_data) == 0) return(invisible(NULL))

  proxy <- visNetworkProxy(proxy_id, session = session)

  if (is.data.frame(edge_data)) {
    visUpdateEdges(proxy, edge_data)
  } else {
    edge_df <- as.data.frame(edge_data)
    visUpdateEdges(proxy, edge_df)
  }

  invisible(proxy)
}

#' Remove an edge from an existing visNetwork via proxy
#'
#' @param proxy_id The visNetwork output ID
#' @param session The Shiny session
#' @param edge_id The ID of the edge to remove
#' @return The visNetworkProxy object (for chaining)
remove_edge_incremental <- function(proxy_id, session, edge_id) {
  if (is.null(edge_id)) return(invisible(NULL))

  proxy <- visNetworkProxy(proxy_id, session = session)
  visRemoveEdges(proxy, id = edge_id)

  invisible(proxy)
}

# ============================================================================
# SAFE WRAPPER FUNCTIONS
# (Consolidated from network_analysis_enhanced.R)
# These add input validation and error handling around the core analysis functions.
# ============================================================================

#' Validate nodes data frame (basic check for safe wrappers)
validate_nodes <- function(nodes) {
  if (is.null(nodes)) stop("nodes is NULL")
  if (!is.data.frame(nodes)) stop("nodes must be dataframe")
  missing <- setdiff(c("id", "name"), names(nodes))
  if (length(missing) > 0) stop(sprintf("Missing required columns: %s", paste(missing, collapse = ", ")))
  TRUE
}

#' Validate edges data frame
validate_edges <- function(edges, required = c("from", "to")) {
  if (is.null(edges)) stop("edges is NULL")
  if (!is.data.frame(edges)) stop("edges must be dataframe")
  missing <- setdiff(required, names(edges))
  if (length(missing) > 0) stop(sprintf("Missing required columns: %s", paste(missing, collapse = ", ")))
  TRUE
}

create_igraph_from_data_safe <- function(nodes, edges) {
  log_fn <- if (exists("debug_log", mode = "function")) debug_log else function(...) invisible(NULL)

  if (is.null(nodes) || is.null(edges)) {
    log_fn("create_igraph_from_data_safe: nodes or edges is NULL", "NETWORK")
    return(NULL)
  }
  if (!is.data.frame(nodes) || !is.data.frame(edges)) {
    log_fn(sprintf("create_igraph_from_data_safe: invalid types - nodes(%s), edges(%s)",
                   class(nodes)[1], class(edges)[1]), "NETWORK")
    return(NULL)
  }
  if (!all(c("id", "name") %in% names(nodes))) {
    log_fn(sprintf("create_igraph_from_data_safe: nodes missing required columns. Has: %s",
                   paste(names(nodes), collapse = ", ")), "NETWORK")
    return(NULL)
  }
  if (!all(c("from", "to") %in% names(edges))) {
    log_fn(sprintf("create_igraph_from_data_safe: edges missing required columns. Has: %s",
                   paste(names(edges), collapse = ", ")), "NETWORK")
    return(NULL)
  }

  valid_nodes <- nodes$id
  valid_edges <- edges[edges$from %in% valid_nodes & edges$to %in% valid_nodes, , drop = FALSE]

  if (nrow(nodes) == 0 || nrow(valid_edges) == 0) {
    log_fn(sprintf("create_igraph_from_data_safe: empty data - nodes(%d), valid_edges(%d)",
                   nrow(nodes), nrow(valid_edges)), "NETWORK")
    return(NULL)
  }

  tryCatch({
    g <- igraph::graph_from_data_frame(d = valid_edges, vertices = nodes, directed = TRUE)
    return(g)
  }, error = function(e) {
    log_fn(sprintf("create_igraph_from_data_safe: igraph creation failed - %s", e$message), "NETWORK")
    return(NULL)
  })
}

calculate_network_metrics_safe <- function(nodes, edges = NULL) {
  if (inherits(nodes, "igraph")) {
    g <- nodes
    if (!inherits(g, "igraph")) return(NULL)
  } else {
    if (is.null(nodes) || !is.data.frame(nodes)) return(NULL)
    if (is.null(edges) || !is.data.frame(edges)) return(NULL)
    if (!all(c("id", "name") %in% names(nodes))) return(NULL)
    if (nrow(nodes) == 0) return(NULL)
    if (nrow(edges) == 0) {
      return(list(
        density = 0,
        avg_degree = 0,
        num_nodes = nrow(nodes),
        num_edges = 0,
        components = nrow(nodes)
      ))
    }
    if (!all(c("from", "to") %in% names(edges))) return(NULL)
    g <- create_igraph_from_data_safe(nodes, edges)
    if (is.null(g)) return(NULL)
  }

  tryCatch({
    raw <- calculate_network_metrics(g)
    list(
      density = raw$density,
      avg_degree = mean(raw$degree, na.rm = TRUE),
      num_nodes = vcount(g),
      num_edges = ecount(g),
      components = igraph::components(g)$no,
      degree = raw$degree
    )
  }, error = function(e) {
    debug_log(sprintf("calculate_network_metrics_safe failed: %s", e$message), "NETWORK")
    NULL
  })
}

calculate_micmac_safe <- function(nodes, edges) {
  if (is.null(nodes) || is.null(edges)) return(NULL)
  if (!is.data.frame(nodes) || !is.data.frame(edges)) return(NULL)
  if (!all(c("id") %in% names(nodes))) return(NULL)
  if (!all(c("from", "to") %in% names(edges))) return(NULL)

  tryCatch({
    res <- calculate_micmac(nodes, edges)
    if ("node_id" %in% names(res)) names(res)[names(res) == "node_id"] <- "id"
    if ("exposure" %in% names(res)) names(res)[names(res) == "exposure"] <- "dependence"
    return(res)
  }, error = function(e) {
    debug_log(sprintf("calculate_micmac_safe failed: %s", e$message), "NETWORK")
    NULL
  })
}

create_numeric_adjacency_matrix_safe <- function(nodes, edges) {
  if (is.null(nodes) || is.null(edges)) return(NULL)
  if (!is.data.frame(nodes) || !is.data.frame(edges)) return(NULL)
  if (!all(c("id") %in% names(nodes))) return(NULL)
  if (!all(c("from", "to") %in% names(edges))) return(NULL)

  tryCatch({
    n <- nrow(nodes)
    adj <- matrix(0, nrow = n, ncol = n)
    rownames(adj) <- nodes$id
    colnames(adj) <- nodes$id
    for (i in seq_len(nrow(edges))) {
      row <- edges[i, ]
      from_idx <- which(nodes$id == row$from)
      to_idx <- which(nodes$id == row$to)
      if (length(from_idx) == 0 || length(to_idx) == 0) next
      val <- ifelse(!is.null(row$strength) && nzchar(as.character(row$strength)), as.numeric(row$strength), 1)
      adj[from_idx, to_idx] <- val
    }
    adj
  }, error = function(e) {
    debug_log(sprintf("create_numeric_adjacency_matrix_safe failed: %s", e$message), "NETWORK")
    NULL
  })
}

find_all_cycles_safe <- function(nodes, edges, max_length = 10, max_cycles = 1000) {
  if (is.null(nodes) || is.null(edges)) return(list())
  if (!is.data.frame(nodes) || !is.data.frame(edges)) return(list())

  g <- create_igraph_from_data_safe(nodes, edges)
  if (is.null(g)) return(list())

  tryCatch({
    cycles <- find_all_cycles(nodes, edges, max_length = max_length, max_cycles = max_cycles)
    lapply(cycles, function(cycle_idx) {
      node_ids <- igraph::V(g)$name[cycle_idx]
      pols <- c()
      for (i in seq_along(node_ids)) {
        from <- node_ids[i]
        to <- node_ids[(i %% length(node_ids)) + 1]
        row <- edges[edges$from == from & edges$to == to, , drop = FALSE]
        pols <- c(pols, if (nrow(row) > 0) as.character(row$polarity[1]) else NA)
      }
      list(nodes = node_ids, polarities = pols)
    })
  }, error = function(e) {
    debug_log(sprintf("find_all_cycles_safe failed: %s", e$message), "NETWORK")
    list()
  })
}

classify_loop_type_safe <- function(loop, edges = NULL) {

  # Returns "Reinforcing" or "Balancing" (consistent with classify_loop_type)
  # Even number of negative polarities = Reinforcing
  # Odd number of negative polarities = Balancing

  if (is.null(loop)) return(NULL)
  if (!is.list(loop)) return(NULL)
  if (!is.null(loop$polarities)) {
    neg <- sum(loop$polarities == "-", na.rm = TRUE)
    return(ifelse(neg %% 2 == 1, "Balancing", "Reinforcing"))
  }
  if (!is.null(edges) && is.data.frame(edges) && !is.null(loop$nodes)) {
    pals <- c()
    for (i in seq_along(loop$nodes)) {
      from <- loop$nodes[i]
      to <- loop$nodes[(i %% length(loop$nodes)) + 1]
      row <- edges[edges$from == from & edges$to == to, , drop = FALSE]
      if (nrow(row) == 0) return(NULL)
      pals <- c(pals, row$polarity[1])
    }
    neg <- sum(pals == "-", na.rm = TRUE)
    return(ifelse(neg %% 2 == 1, "Balancing", "Reinforcing"))
  }
  NULL
}

# ============================================================================
# CONFIDENCE FILTERING
# ============================================================================

#' Filter edges by minimum confidence level
#'
#' Filters an edges dataframe to include only edges with confidence >= min_confidence.
#' If the edges dataframe doesn't have a confidence column, returns all edges unchanged.
#'
#' @param edges Dataframe with edge data (must have from, to columns; confidence optional)
#' @param min_confidence Integer from 1-5, minimum confidence level to include
#' @return Filtered edges dataframe
#' @export
filter_by_confidence <- function(edges, min_confidence = 1) {
  # Input validation
 if (is.null(edges) || !is.data.frame(edges)) {
    return(edges)
  }

  # If no confidence column, return all edges unchanged
  if (!"confidence" %in% names(edges)) {
    return(edges)
  }

  # Validate min_confidence
  min_confidence <- as.integer(min_confidence)
  if (is.na(min_confidence) || min_confidence < 1) {
    min_confidence <- 1
  }
  if (min_confidence > 5) {
    min_confidence <- 5
  }

  # Filter edges by confidence
  filtered <- edges[!is.na(edges$confidence) & edges$confidence >= min_confidence, , drop = FALSE]

  return(filtered)
}

#' Build a plain igraph object for a static (PNG/SVG/PDF) CLD export
#'
#' CLD nodes and edges are made for visNetwork: nodes carry vis.js shape names
#' (triangle, dot, diamond, hexagon, image, triangleDown) that igraph's plot()
#' rejects ("Bad vertex shapes", feedback #68), plus tooltip HTML, image paths
#' and list columns. This keeps only what a static plot needs: id, label,
#' colour and an igraph shape (square for vis square/box, circle otherwise; the
#' colour still tells the element types apart).
#'
#' @param nodes CLD nodes data frame (needs `id`; uses `label`, `color`, `shape`)
#' @param edges CLD edges data frame (needs `from`, `to`; uses `color`, `polarity`)
#' @return an igraph object with vertex attributes label/color/shape and edge
#'   attribute color; edges whose ends are not among the nodes are dropped
build_cld_static_graph <- function(nodes, edges) {
  ids <- as.character(nodes$id)
  keep <- !is.na(ids) & !duplicated(ids)
  nodes <- nodes[keep, , drop = FALSE]
  ids <- ids[keep]

  col_text <- function(x) {
    # vis colours may be strings or list(background = ..., border = ...)
    if (!is.list(x)) return(as.character(x))
    vapply(x, function(cell) {
      if (is.list(cell) && !is.null(cell$background)) as.character(cell$background)[1]
      else if (length(cell) > 0) as.character(unlist(cell))[1]
      else NA_character_
    }, character(1), USE.NAMES = FALSE)
  }

  label <- if ("label" %in% names(nodes)) as.character(nodes$label) else ids
  label[is.na(label)] <- ids[is.na(label)]
  vcol <- if ("color" %in% names(nodes)) col_text(nodes$color) else rep(NA_character_, length(ids))
  vcol[is.na(vcol) | !nzchar(vcol)] <- "#CCCCCC"
  vis_shape <- if ("shape" %in% names(nodes)) as.character(nodes$shape) else rep("dot", length(ids))
  shape <- ifelse(vis_shape %in% c("square", "box"), "square", "circle")

  vertices <- data.frame(name = ids, label = label, color = vcol, shape = shape,
                         stringsAsFactors = FALSE)

  if (is.null(edges) || !is.data.frame(edges) || nrow(edges) == 0 ||
      !all(c("from", "to") %in% names(edges))) {
    edge_df <- data.frame(from = character(0), to = character(0), color = character(0),
                          stringsAsFactors = FALSE)
  } else {
    from <- as.character(edges$from)
    to <- as.character(edges$to)
    ok <- from %in% ids & to %in% ids
    pos_col <- if (exists("EDGE_COLORS")) EDGE_COLORS$reinforcing else "#80b8d7"
    neg_col <- if (exists("EDGE_COLORS")) EDGE_COLORS$opposing else "#dc131e"
    ecol <- if ("color" %in% names(edges)) col_text(edges$color) else rep(NA_character_, length(from))
    if ("polarity" %in% names(edges)) {
      pol <- as.character(edges$polarity)
      by_sign <- ifelse(pol %in% "+", pos_col, ifelse(pol %in% "-", neg_col, NA_character_))
      ecol[is.na(ecol) | !nzchar(ecol)] <- by_sign[is.na(ecol) | !nzchar(ecol)]
    }
    ecol[is.na(ecol) | !nzchar(ecol)] <- "#999999"
    edge_df <- data.frame(from = from[ok], to = to[ok], color = ecol[ok],
                          stringsAsFactors = FALSE)
  }

  igraph::graph_from_data_frame(edge_df, vertices = vertices, directed = TRUE)
}
