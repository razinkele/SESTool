

# functions/visnetwork_helpers.R
# Helper functions for visNetwork-based CLD visualization

# Required libraries
library(dplyr)
library(magrittr)

# Suppress R CMD check notes for NSE variables used in dplyr pipelines and for styling variables
utils::globalVariables(c(
  ".", "name", "Name", "ID", "label_raw", "indicator", "Indicator", "type", "Type", "scale", "Scale",
  "group", "level", "shape", "image", "color", "size", "font.size", "leverage_score", "x", "id", "label", "title",
  "row_number", "select", "mutate", "bind_rows",
  # Styling and config variables
  "ELEMENT_SHAPES", "ELEMENT_COLORS", "EDGE_COLORS", "CONFIDENCE_OPACITY", "CONFIDENCE_LABELS",
  # Add all variables used in dplyr pipelines to suppress NSE notes
  "from", "to", "arrows", "width", "opacity", "polarity", "strength", "confidence", "font.size", "metric_value"
))

# ============================================================================
# UTILITY FUNCTIONS
# ============================================================================

#' Wrap long text labels for better display
#' 
#' @param text Character string to wrap
#' @param max_width Maximum characters per line (default 20)
#' @return Text with line breaks inserted
wrap_label <- function(text, max_width = LABEL_WRAP_WIDTH) {
  if (is.na(text) || nchar(text) <= max_width) {
    return(text)
  }
  
  # Split on spaces
  words <- strsplit(text, " ")[[1]]
  lines <- c()
  current_line <- ""
  
  for (word in words) {
    if (nchar(current_line) == 0) {
      current_line <- word
    } else if (nchar(paste(current_line, word)) <= max_width) {
      current_line <- paste(current_line, word)
    } else {
      lines <- c(lines, current_line)
      current_line <- word
    }
  }
  
  # Add the last line
  if (nchar(current_line) > 0) {
    lines <- c(lines, current_line)
  }
  
  # Join with newline
  paste(lines, collapse = "\n")
}

# ============================================================================
# NODE CREATION FUNCTIONS
# ============================================================================

#' Create nodes dataframe from ISA data
#'
#' PERFORMANCE OPTIMIZED: Collects all node types in a list and binds once
#' at the end instead of repeated bind_rows calls (5-10x faster for large networks)
#'
#' @param isa_data List containing ISA data elements
#' @return Data frame with node attributes for visNetwork
create_nodes_df <- function(isa_data) {

  # A category that is not a data frame (a recovered project can carry an
  # empty list) is skipped: `!is.null(x) && nrow(x) > 0` was NA for it. A
  # non-empty one is skipped too, but with a warning: its nodes go missing.
  for (cat_name in c("goods_benefits", "ecosystem_services", "marine_processes",
                     "pressures", "activities", "drivers", "responses")) {
    x <- isa_data[[cat_name]]
    if (!is.null(x) && !is.data.frame(x) && length(x) > 0 && exists("log_warning", mode = "function")) {
      log_warning("CLD", sprintf("create_nodes_df: skipping %s, stored as a %s, not a data frame (%d entries)",
                                 cat_name, class(x)[1], length(x)))
    }
  }

  # OPTIMIZATION: Collect all node dataframes in a list, then bind once
  # This avoids repeated memory allocations from multiple bind_rows calls
  node_list <- list()

  # Goods & Benefits (Level 0)
  if (is.data.frame(isa_data$goods_benefits) && nrow(isa_data$goods_benefits) > 0) {
    node_list$gb <- isa_data$goods_benefits %>%
      mutate(
        id = paste0("GB_", row_number()),
        label_raw = if("name" %in% names(.)) name else if("Name" %in% names(.)) Name else ID,
        # Stable ISA element id + unwrapped name travel with the node so the
        # CLD->ISA sync can map nodes back to elements (review 2026-10-07 N3).
        element_id = as.character(if("ID" %in% names(.)) ID else if("id" %in% names(.)) id else NA_character_),
        name_raw = as.character(label_raw),
        label = sapply(label_raw, wrap_label),
        indicator = if("indicator" %in% names(.)) indicator else if("Indicator" %in% names(.)) Indicator else "No indicator",
        title = create_node_tooltip(label_raw, indicator, "Goods & Benefits"),
        group = "Goods & Benefits",
        level = 0,
        shape = ELEMENT_SHAPES[["Goods & Benefits"]],
        image = NA_character_,
        color = ELEMENT_COLORS[["Goods & Benefits"]],
        size = 30,
        font.size = 14,
        leverage_score = NA_real_,
        x = NA_real_
      ) %>%
      select(id, label, title, group, level, shape, image, color, size, font.size, indicator, leverage_score, x, element_id, name_raw)
  }
  
  # Ecosystem Services (Level 1)
  if (is.data.frame(isa_data$ecosystem_services) && nrow(isa_data$ecosystem_services) > 0) {
    node_list$es <- isa_data$ecosystem_services %>%
      mutate(
        id = paste0("ES_", row_number()),
        label_raw = if("name" %in% names(.)) name else if("Name" %in% names(.)) Name else ID,
        # Stable ISA element id + unwrapped name travel with the node so the
        # CLD->ISA sync can map nodes back to elements (review 2026-10-07 N3).
        element_id = as.character(if("ID" %in% names(.)) ID else if("id" %in% names(.)) id else NA_character_),
        name_raw = as.character(label_raw),
        label = sapply(label_raw, wrap_label),
        indicator = if("indicator" %in% names(.)) indicator else if("Indicator" %in% names(.)) Indicator else "No indicator",
        title = create_node_tooltip(label_raw, indicator, "Ecosystem Services"),
        group = "Ecosystem Services",
        level = 1,
        shape = ELEMENT_SHAPES[["Ecosystem Services"]],
        image = NA_character_,
        color = ELEMENT_COLORS[["Ecosystem Services"]],
        size = 25,
        font.size = 12,
        leverage_score = NA_real_,
        x = NA_real_
      ) %>%
      select(id, label, title, group, level, shape, image, color, size, font.size, indicator, leverage_score, x, element_id, name_raw)
  }

  # Marine Processes & Functioning (Level 2)
  if (is.data.frame(isa_data$marine_processes) && nrow(isa_data$marine_processes) > 0) {
    node_list$mpf <- isa_data$marine_processes %>%
      mutate(
        id = paste0("MPF_", row_number()),
        label_raw = if("name" %in% names(.)) name else if("Name" %in% names(.)) Name else ID,
        # Stable ISA element id + unwrapped name travel with the node so the
        # CLD->ISA sync can map nodes back to elements (review 2026-10-07 N3).
        element_id = as.character(if("ID" %in% names(.)) ID else if("id" %in% names(.)) id else NA_character_),
        name_raw = as.character(label_raw),
        label = sapply(label_raw, wrap_label),
        indicator = if("indicator" %in% names(.)) indicator else if("Indicator" %in% names(.)) Indicator else "No indicator",
        title = create_node_tooltip(label_raw, indicator, "Marine Processes & Functioning"),
        group = "Marine Processes & Functioning",
        level = 2,
        shape = ELEMENT_SHAPES[["Marine Processes & Functioning"]],
        image = NA_character_,
        color = ELEMENT_COLORS[["Marine Processes & Functioning"]],
        size = 25,
        font.size = 12,
        leverage_score = NA_real_,
        x = NA_real_
      ) %>%
      select(id, label, title, group, level, shape, image, color, size, font.size, indicator, leverage_score, x, element_id, name_raw)
  }

  # Pressures (Level 3)
  if (is.data.frame(isa_data$pressures) && nrow(isa_data$pressures) > 0) {
    node_list$pressures <- isa_data$pressures %>%
      mutate(
        id = paste0("P_", row_number()),
        label_raw = if("name" %in% names(.)) name else if("Name" %in% names(.)) Name else ID,
        # Stable ISA element id + unwrapped name travel with the node so the
        # CLD->ISA sync can map nodes back to elements (review 2026-10-07 N3).
        element_id = as.character(if("ID" %in% names(.)) ID else if("id" %in% names(.)) id else NA_character_),
        name_raw = as.character(label_raw),
        label = sapply(label_raw, wrap_label),
        indicator = if("indicator" %in% names(.)) indicator else if("Indicator" %in% names(.)) Indicator else "No indicator",
        title = create_node_tooltip(
          label_raw, indicator, "Pressures",
          extra = if("type" %in% names(.)) paste("Type:", type) else if("Type" %in% names(.)) paste("Type:", Type) else NULL
        ),
        group = "Pressures",
        level = 3,
        shape = ELEMENT_SHAPES[["Pressures"]],
        image = NA_character_,
        color = ELEMENT_COLORS[["Pressures"]],
        size = 25,
        font.size = 12,
        leverage_score = NA_real_,
        x = NA_real_
      ) %>%
      select(id, label, title, group, level, shape, image, color, size, font.size, indicator, leverage_score, x, element_id, name_raw)
  }

  # Activities (Level 4)
  if (is.data.frame(isa_data$activities) && nrow(isa_data$activities) > 0) {
    node_list$activities <- isa_data$activities %>%
      mutate(
        id = paste0("A_", row_number()),
        label_raw = if("name" %in% names(.)) name else if("Name" %in% names(.)) Name else ID,
        # Stable ISA element id + unwrapped name travel with the node so the
        # CLD->ISA sync can map nodes back to elements (review 2026-10-07 N3).
        element_id = as.character(if("ID" %in% names(.)) ID else if("id" %in% names(.)) id else NA_character_),
        name_raw = as.character(label_raw),
        label = sapply(label_raw, wrap_label),
        indicator = if("indicator" %in% names(.)) indicator else if("Indicator" %in% names(.)) Indicator else "No indicator",
        title = create_node_tooltip(
          label_raw, indicator, "Activities",
          extra = if("scale" %in% names(.)) paste("Scale:", scale) else if("Scale" %in% names(.)) paste("Scale:", Scale) else NULL
        ),
        group = "Activities",
        level = 4,
        shape = ELEMENT_SHAPES[["Activities"]],
        image = NA_character_,
        color = ELEMENT_COLORS[["Activities"]],
        size = 25,
        font.size = 12,
        leverage_score = NA_real_,
        x = NA_real_
      ) %>%
      select(id, label, title, group, level, shape, image, color, size, font.size, indicator, leverage_score, x, element_id, name_raw)
  }

  # Drivers (Level 5) - Using custom octagon SVG
  if (is.data.frame(isa_data$drivers) && nrow(isa_data$drivers) > 0) {
    node_list$drivers <- isa_data$drivers %>%
      mutate(
        id = paste0("D_", row_number()),
        label_raw = if("name" %in% names(.)) name else if("Name" %in% names(.)) Name else ID,
        # Stable ISA element id + unwrapped name travel with the node so the
        # CLD->ISA sync can map nodes back to elements (review 2026-10-07 N3).
        element_id = as.character(if("ID" %in% names(.)) ID else if("id" %in% names(.)) id else NA_character_),
        name_raw = as.character(label_raw),
        label = sapply(label_raw, wrap_label),
        indicator = if("indicator" %in% names(.)) indicator else if("Indicator" %in% names(.)) Indicator else "No indicator",
        title = create_node_tooltip(label_raw, indicator, "Drivers"),
        group = "Drivers",
        level = 5,
        shape = "image",  # Use image shape for custom octagon
        image = "shapes/octagon.svg",  # Path to octagon SVG
        color = NA_character_,  # Color handled by SVG
        size = 30,
        font.size = 14,
        leverage_score = NA_real_,
        x = NA_real_
      ) %>%
      select(id, label, title, group, level, shape, image, color, size, font.size, indicator, leverage_score, x, element_id, name_raw)
  }

  # Responses (Level 3 - positioned in middle, will be offset to the right)
  # Now includes both original responses and measures merged together
  if (is.data.frame(isa_data$responses) && nrow(isa_data$responses) > 0) {
    node_list$responses <- isa_data$responses %>%
      mutate(
        id = paste0("R_", row_number()),
        label_raw = if("name" %in% names(.)) name else if("Name" %in% names(.)) Name else as.character(row_number()),
        # Stable ISA element id + unwrapped name travel with the node so the
        # CLD->ISA sync can map nodes back to elements (review 2026-10-07 N3).
        element_id = as.character(if("ID" %in% names(.)) ID else if("id" %in% names(.)) id else NA_character_),
        name_raw = as.character(label_raw),
        label = sapply(label_raw, wrap_label),
        indicator = if("indicator" %in% names(.)) indicator else if("Indicator" %in% names(.)) Indicator else "No indicator",
        title = create_node_tooltip(label_raw, indicator, "Responses"),
        group = "Responses",
        level = 3,  # Middle level (same as Pressures)
        shape = ELEMENT_SHAPES[["Responses"]],
        image = NA_character_,
        color = ELEMENT_COLORS[["Responses"]],
        size = 25,
        font.size = 12,
        leverage_score = NA_real_,
        x = 400  # Offset to the right of the main DAPSIWRM flow
      ) %>%
      select(id, label, title, group, level, shape, image, color, size, font.size, indicator, leverage_score, x, element_id, name_raw)
  }

  # OPTIMIZATION: Single bind_rows call instead of 7 repeated calls
  # This reduces memory allocations and is 5-10x faster for large networks
  if (length(node_list) == 0) {
    return(data.frame(
      id = character(), label = character(), title = character(),
      group = character(), level = integer(), shape = character(),
      image = character(), color = character(), size = numeric(),
      font.size = numeric(), indicator = character(),
      leverage_score = numeric(), x = numeric()
      
    ))
  }

  return(bind_rows(node_list))
}

#' Create HTML tooltip for node
#' 
#' @param name Node name
#' @param indicator Indicator description
#' @param group Element type
#' @param extra Additional information
#' @return HTML string for tooltip
create_node_tooltip <- function(name, indicator, group, extra = NULL) {
  # HTML-escape user-supplied values to prevent XSS in visNetwork tooltips
  esc <- htmltools::htmlEscape
  html <- sprintf(
    "<div style='padding: 8px;'>
      <b>%s</b><br>
      <i>%s</i><br>
      <hr style='margin: 5px 0;'>
      Indicator: %s",
    esc(name), esc(group), esc(indicator)
  )

  if (!is.null(extra)) {
    html <- paste0(html, "<br>", esc(extra))
  }

  html <- paste0(html, "</div>")
  return(html)
}

# ============================================================================
# EDGE CREATION FUNCTIONS
# ============================================================================

#' Create edges dataframe from adjacency matrices
#' 
#' @param isa_data List containing ISA data
#' @param adjacency_matrices List of adjacency matrices
#' @return Data frame with edge attributes for visNetwork
create_edges_df <- function(isa_data, adjacency_matrices) {

  debug_log("Starting create_edges_df", "VISNETWORK")

  edges <- data.frame(
    from = character(),
    to = character(),
    arrows = character(),
    color = character(),
    width = numeric(),
    opacity = numeric(),
    title = character(),
    polarity = character(),
    strength = character(),
    confidence = integer(),
    delay = character(),
    delay_years = numeric(),
    context_dependent = logical(),
    label = character(),
    font.size = numeric()

  )

  # Get actual element counts for validation
  n_gb <- if(!is.null(isa_data$goods_benefits)) nrow(isa_data$goods_benefits) else 0
  n_es <- if(!is.null(isa_data$ecosystem_services)) nrow(isa_data$ecosystem_services) else 0
  n_mpf <- if(!is.null(isa_data$marine_processes)) nrow(isa_data$marine_processes) else 0
  n_p <- if(!is.null(isa_data$pressures)) nrow(isa_data$pressures) else 0
  n_a <- if(!is.null(isa_data$activities)) nrow(isa_data$activities) else 0
  n_d <- if(!is.null(isa_data$drivers)) nrow(isa_data$drivers) else 0
  n_r <- if(!is.null(isa_data$responses)) nrow(isa_data$responses) else 0

  debug_log(sprintf("Element counts: GB=%d, ES=%d, MPF=%d, P=%d, A=%d, D=%d, R=%d",
             n_gb, n_es, n_mpf, n_p, n_a, n_d, n_r), "VISNETWORK")

  if (is.null(adjacency_matrices)) {
    debug_log("adjacency_matrices is NULL!", "VISNETWORK")
    return(edges)
  }

  debug_log(sprintf("Matrix names: %s", paste(names(adjacency_matrices), collapse=", ")), "VISNETWORK")

  # Process each adjacency matrix
  # MATRIX CONVENTION: All matrices use SOURCE×TARGET format
  # - Matrix name: source_target (e.g., "d_a" means D→A)
  # - Matrix structure: rows=SOURCE elements, cols=TARGET elements
  # - Cell [i,j]: Connection from SOURCE[i] to TARGET[j]
  # DAPSIWRM FORWARD CAUSAL FLOW: Drivers → Activities → Pressures → Marine Processes → Ecosystem Services → Welfare

  # Reverse-direction names (a_d = A->D, p_a = P->A, ...) are also the legacy
  # aliases of the forward matrices. Classify each one present (see
  # classify_reverse_matrix()):
  #   "genuine" - SOURCE x TARGET in its own direction: drawn by step 13
  #   "alias"   - forward links stored SOURCE x TARGET under the reverse name
  #               (example_isa_data layout): drawn once as the forward matrix
  #   "unknown" - no row/column names to tell: legacy handling, unchanged
  #   "ignored" - forward twin present and the reverse is not genuine
  reverse_pairs <- list(
    list(rev = "a_d",    fwd = "d_a",    from = "A",   to = "D"),
    list(rev = "p_a",    fwd = "a_p",    from = "P",   to = "A"),
    list(rev = "mpf_p",  fwd = "p_mpf",  from = "MPF", to = "P"),
    list(rev = "es_mpf", fwd = "mpf_es", from = "ES",  to = "MPF"),
    list(rev = "gb_es",  fwd = "es_gb",  from = "GB",  to = "ES"),
    list(rev = "d_gb",   fwd = "gb_d",   from = "D",   to = "GB"),
    list(rev = "p_r",    fwd = "r_p",    from = "P",   to = "R")
  )
  prefix_key <- c(D = "drivers", A = "activities", P = "pressures", MPF = "marine_processes",
                  ES = "ecosystem_services", GB = "goods_benefits", R = "responses")
  prefix_n <- c(D = n_d, A = n_a, P = n_p, MPF = n_mpf, ES = n_es, GB = n_gb, R = n_r)
  rev_class <- list()
  for (rp in reverse_pairs) {
    rev_mat <- adjacency_matrices[[rp$rev]]
    if (is.null(rev_mat)) next
    from_names <- isa_category_names(isa_data[[prefix_key[[rp$from]]]])
    to_names <- isa_category_names(isa_data[[prefix_key[[rp$to]]]])
    fwd_mat <- adjacency_matrices[[rp$fwd]]
    rev_class[[rp$rev]] <- if (!is.null(fwd_mat)) {
      if (is_genuine_reverse_matrix(rev_mat, fwd_mat, from_names, to_names)) "genuine" else "ignored"
    } else {
      classify_reverse_matrix(rev_mat, from_names, to_names)
    }
    debug_log(sprintf("Reverse-named matrix '%s': %s", rp$rev, rev_class[[rp$rev]]), "VISNETWORK")
  }
  # Legacy transposed handling applies only when the layout cannot be told
  legacy_transpose <- function(rev) identical(rev_class[[rev]], "unknown")

  # Helper: get matrix by primary or alternate name. A reverse-named alternate
  # stands in for the forward matrix only when it is an alias (or unknown).
  get_matrix <- function(primary, alternate = NULL) {
    if (!is.null(adjacency_matrices[[primary]])) return(adjacency_matrices[[primary]])
    if (!is.null(alternate) && !is.null(adjacency_matrices[[alternate]]) &&
        (is.null(rev_class[[alternate]]) || rev_class[[alternate]] %in% c("alias", "unknown"))) {
      return(adjacency_matrices[[alternate]])
    }
    NULL
  }

  # 1. Drivers → Activities
  mat_d_a <- get_matrix("d_a", "a_d")
  if (!is.null(mat_d_a)) {
    edges_d_a <- process_adjacency_matrix(
      mat_d_a,  # D×A (rows=D, cols=A): D→A connections
      from_prefix = "D",
      to_prefix = "A",
      expected_rows = n_d,
      expected_cols = n_a
    )
    edges <- bind_rows(edges, edges_d_a)
  }

  # 2. Activities → Pressures
  mat_a_p <- get_matrix("a_p", "p_a")
  if (!is.null(mat_a_p)) {
    edges_a_p <- process_adjacency_matrix(
      mat_a_p,
      from_prefix = "A",
      to_prefix = "P",
      expected_rows = n_a,
      expected_cols = n_p
    )
    edges <- bind_rows(edges, edges_a_p)
  }

  # 3. Pressures → Marine Processes & Functions
  mat_p_mpf <- get_matrix("p_mpf", "mpf_p")
  if (is.null(mat_p_mpf)) mat_p_mpf <- get_matrix("p_mp", "mp_p")
  if (!is.null(mat_p_mpf)) {
    edges_p_mpf <- process_adjacency_matrix(
      mat_p_mpf,
      from_prefix = "P",
      to_prefix = "MPF",
      expected_rows = n_p,
      expected_cols = n_mpf
    )
    edges <- bind_rows(edges, edges_p_mpf)
  }

  # 4. Marine Processes → Ecosystem Services
  mat_mpf_es <- get_matrix("mpf_es", "es_mpf")
  if (is.null(mat_mpf_es)) mat_mpf_es <- get_matrix("mp_es", "es_mp")
  if (!is.null(mat_mpf_es)) {
    edges_mpf_es <- process_adjacency_matrix(
      mat_mpf_es,
      from_prefix = "MPF",
      to_prefix = "ES",
      expected_rows = n_mpf,
      expected_cols = n_es
    )
    edges <- bind_rows(edges, edges_mpf_es)
  }

  # 5. Ecosystem Services → Welfare (Goods & Benefits)
  mat_es_gb <- get_matrix("es_gb", "gb_es")
  if (!is.null(mat_es_gb)) {
    edges_es_gb <- process_adjacency_matrix(
      mat_es_gb,
      from_prefix = "ES",
      to_prefix = "GB",
      expected_rows = n_es,
      expected_cols = n_gb
    )
    edges <- bind_rows(edges, edges_es_gb)
  }

  # 6. Welfare → Drivers (feedback loop closure)
  mat_gb_d <- get_matrix("gb_d", "d_gb")
  if (!is.null(mat_gb_d)) {
    edges_gb_d <- process_adjacency_matrix(
      mat_gb_d,
      from_prefix = "GB",
      to_prefix = "D",
      expected_rows = n_gb,
      expected_cols = n_d
    )
    edges <- bind_rows(edges, edges_gb_d)
  }

  # === RESPONSE MEASURES (Management Interventions) ===
  
  # 7. Welfare → Responses (problems drive management responses)
  mat_gb_r <- get_matrix("gb_r", "r_gb")
  if (!is.null(mat_gb_r)) {
    edges_gb_r <- process_adjacency_matrix(
      mat_gb_r,
      from_prefix = "GB",
      to_prefix = "R",
      expected_rows = n_gb,
      expected_cols = n_r
    )
    edges <- bind_rows(edges, edges_gb_r)
  }

  # 8. Responses → Drivers (policy targeting underlying drivers)
  if (!is.null(adjacency_matrices$r_d)) {
    edges_r_d <- process_adjacency_matrix(
      adjacency_matrices$r_d,  # R×D (rows=R, cols=D): R→D connections
      from_prefix = "R",
      to_prefix = "D",
      expected_rows = n_r,
      expected_cols = n_d
    )
    edges <- bind_rows(edges, edges_r_d)
  }

  # 9. Responses → Activities (regulations on activities)
  if (!is.null(adjacency_matrices$r_a)) {
    edges_r_a <- process_adjacency_matrix(
      adjacency_matrices$r_a,  # R×A (rows=R, cols=A): R→A connections
      from_prefix = "R",
      to_prefix = "A",
      expected_rows = n_r,
      expected_cols = n_a
    )
    edges <- bind_rows(edges, edges_r_a)
  }

  # 10. Responses → Pressures (direct pressure mitigation)
  # A lone "p_r" alias (R x P links under the reverse name) stands in for r_p
  mat_r_p <- if (identical(rev_class[["p_r"]], "alias")) adjacency_matrices$p_r else adjacency_matrices$r_p
  if (!is.null(mat_r_p)) {
    edges_r_p <- process_adjacency_matrix(
      mat_r_p,  # R×P (rows=R, cols=P): R→P connections
      from_prefix = "R",
      to_prefix = "P",
      expected_rows = n_r,
      expected_cols = n_p
    )
    edges <- bind_rows(edges, edges_r_p)
  }

  # 11. Responses → Marine Processes (direct restoration/enhancement)
  if (!is.null(adjacency_matrices$r_mpf)) {
    edges_r_mpf <- process_adjacency_matrix(
      adjacency_matrices$r_mpf,  # R×MPF (rows=R, cols=MPF): R→MPF connections
      from_prefix = "R",
      to_prefix = "MPF",
      expected_rows = n_r,
      expected_cols = n_mpf
    )
    edges <- bind_rows(edges, edges_r_mpf)
  }

  # 12. Responses → Responses (measures linking to responses)
  if (!is.null(adjacency_matrices$r_r)) {
    edges_r_r <- process_adjacency_matrix(
      adjacency_matrices$r_r,  # R×R (rows=R, cols=R): R→R connections
      from_prefix = "R",
      to_prefix = "R",
      expected_rows = n_r,
      expected_cols = n_r
    )
    edges <- bind_rows(edges, edges_r_r)
  }

  # 13. Reverse-direction links (A->D, P->A, ...) classified "genuine" above:
  # the Excel importer writes an off-framework link under its SOURCE_TARGET
  # name (e.g. Pollution -> Local fisheries into "p_a"), with or without a
  # forward twin. Drawn in their own direction, untransposed.
  for (rp in reverse_pairs) {
    if (identical(rev_class[[rp$rev]], "genuine")) {
      debug_log(sprintf("Reading '%s' as %s -> %s links", rp$rev, rp$from, rp$to), "VISNETWORK")
      edges <- bind_rows(edges, process_adjacency_matrix(
        adjacency_matrices[[rp$rev]],
        from_prefix = rp$from,
        to_prefix = rp$to,
        expected_rows = prefix_n[[rp$from]],
        expected_cols = prefix_n[[rp$to]]
      ))
    }
  }

  # === LEGACY MEASURE MATRICES ===
  # Support old m_* matrices from before measures were merged into responses
  # These should not appear in new templates, but handle them for backward compatibility

  if (!is.null(adjacency_matrices$m_d)) {
    debug_log("WARNING: Found legacy matrix 'm_d' - measures should now be merged into responses", "VISNETWORK")
  }
  if (!is.null(adjacency_matrices$m_a)) {
    debug_log("WARNING: Found legacy matrix 'm_a' - measures should now be merged into responses", "VISNETWORK")
  }
  if (!is.null(adjacency_matrices$m_p)) {
    debug_log("WARNING: Found legacy matrix 'm_p' - measures should now be merged into responses", "VISNETWORK")
  }
  if (!is.null(adjacency_matrices$m_mpf)) {
    debug_log("WARNING: Found legacy matrix 'm_mpf' - measures should now be merged into responses", "VISNETWORK")
  }
  if (!is.null(adjacency_matrices$m_r)) {
    debug_log("WARNING: Found legacy matrix 'm_r' - measures should now be merged into responses", "VISNETWORK")
  }

  # === LEGACY/BACKWARD COMPATIBILITY ===
  # Support old matrix names for existing projects (will be converted on load)
  
  if (!is.null(adjacency_matrices$gb_es) && is.null(adjacency_matrices$es_gb) && legacy_transpose("gb_es")) {
    debug_log("WARNING: Found legacy matrix 'gb_es' - treating as forward flow 'es_gb'", "VISNETWORK")
    edges_legacy <- process_adjacency_matrix(
      t(adjacency_matrices$gb_es),  # Transpose to convert GB→ES to ES→GB
      from_prefix = "ES",
      to_prefix = "GB",
      expected_rows = n_es,
      expected_cols = n_gb
    )
    edges <- bind_rows(edges, edges_legacy)
  }

  if (!is.null(adjacency_matrices$es_mpf) && is.null(adjacency_matrices$mpf_es) && legacy_transpose("es_mpf")) {
    debug_log("WARNING: Found legacy matrix 'es_mpf' - treating as forward flow 'mpf_es'", "VISNETWORK")
    edges_legacy <- process_adjacency_matrix(
      t(adjacency_matrices$es_mpf),  # Transpose
      from_prefix = "MPF",
      to_prefix = "ES",
      expected_rows = n_mpf,
      expected_cols = n_es
    )
    edges <- bind_rows(edges, edges_legacy)
  }

  if (!is.null(adjacency_matrices$mpf_p) && is.null(adjacency_matrices$p_mpf) && legacy_transpose("mpf_p")) {
    debug_log("WARNING: Found legacy matrix 'mpf_p' - treating as forward flow 'p_mpf'", "VISNETWORK")
    edges_legacy <- process_adjacency_matrix(
      t(adjacency_matrices$mpf_p),  # Transpose
      from_prefix = "P",
      to_prefix = "MPF",
      expected_rows = n_p,
      expected_cols = n_mpf
    )
    edges <- bind_rows(edges, edges_legacy)
  }

  if (!is.null(adjacency_matrices$p_a) && is.null(adjacency_matrices$a_p) && legacy_transpose("p_a")) {
    debug_log("WARNING: Found legacy matrix 'p_a' - treating as forward flow 'a_p'", "VISNETWORK")
    edges_legacy <- process_adjacency_matrix(
      t(adjacency_matrices$p_a),  # Transpose
      from_prefix = "A",
      to_prefix = "P",
      expected_rows = n_a,
      expected_cols = n_p
    )
    edges <- bind_rows(edges, edges_legacy)
  }

  if (!is.null(adjacency_matrices$a_d) && is.null(adjacency_matrices$d_a) && legacy_transpose("a_d")) {
    debug_log("WARNING: Found legacy matrix 'a_d' - treating as forward flow 'd_a'", "VISNETWORK")
    edges_legacy <- process_adjacency_matrix(
      t(adjacency_matrices$a_d),  # Transpose
      from_prefix = "D",
      to_prefix = "A",
      expected_rows = n_d,
      expected_cols = n_a
    )
    edges <- bind_rows(edges, edges_legacy)
  }

  if (!is.null(adjacency_matrices$d_gb) && is.null(adjacency_matrices$gb_d) && legacy_transpose("d_gb")) {
    debug_log("WARNING: Found legacy matrix 'd_gb' - treating as feedback 'gb_d'", "VISNETWORK")
    edges_legacy <- process_adjacency_matrix(
      t(adjacency_matrices$d_gb),  # Transpose
      from_prefix = "GB",
      to_prefix = "D",
      expected_rows = n_gb,
      expected_cols = n_d
    )
    edges <- bind_rows(edges, edges_legacy)
  }

  if (!is.null(adjacency_matrices$p_r) && is.null(adjacency_matrices$r_p) && legacy_transpose("p_r")) {
    debug_log("WARNING: Found legacy matrix 'p_r' - treating as 'r_p'", "VISNETWORK")
    edges_legacy <- process_adjacency_matrix(
      t(adjacency_matrices$p_r),  # Transpose
      from_prefix = "R",
      to_prefix = "P",
      expected_rows = n_r,
      expected_cols = n_p
    )
    edges <- bind_rows(edges, edges_legacy)
  }

  # Handle legacy r_m (responses-to-measures) matrix by converting to r_r (responses-to-responses)
  if (!is.null(adjacency_matrices$r_m) && is.null(adjacency_matrices$r_r)) {
    debug_log("INFO: Found legacy matrix 'r_m' (responses->measures), converting to 'r_r' (responses->responses)", "VISNETWORK")
    edges_r_m <- process_adjacency_matrix(
      adjacency_matrices$r_m,  # R×M (rows=R, cols=M): R→M connections (legacy)
      from_prefix = "R",
      to_prefix = "R"  # Measures are now part of responses
    )
    edges <- bind_rows(edges, edges_r_m)
  }

  # Process any additional non-standard matrices that weren't handled above
  standard_matrices <- c(
    # New DAPSIWRM forward flow
    "d_a", "a_p", "p_mp", "p_mpf", "mp_es", "mpf_es", "es_gb", "gb_d",
    # Response measures
    "gb_r", "r_d", "r_a", "r_p", "r_mpf", "r_r",
    # Legacy measure matrices (no longer used - measures merged into responses)
    "m_d", "m_a", "m_p", "m_mpf", "m_r",
    # Legacy/deprecated flow directions
    "gb_es", "es_mpf", "mpf_p", "p_a", "a_d", "d_gb", "p_r", "r_m"
  )
  additional_matrices <- setdiff(names(adjacency_matrices), standard_matrices)

  if (length(additional_matrices) > 0) {
    debug_log(sprintf("Processing %d additional non-standard matrices: %s",
                length(additional_matrices), paste(additional_matrices, collapse = ", ")), "VISNETWORK")

    # Mapping from abbreviations to prefixes
    abbrev_to_prefix <- c(
      "gb" = "GB", "es" = "ES", "mpf" = "MPF", "p" = "P",
      "a" = "A", "d" = "D", "r" = "R", "m" = "M", "s" = "MPF"
    )

    for (matrix_name in additional_matrices) {
      if (!is.null(adjacency_matrices[[matrix_name]])) {
        # Parse matrix name: SOURCE_TARGET format (e.g., "mpf_mpf" or "mpf_a")
        parts <- strsplit(matrix_name, "_")[[1]]
        if (length(parts) == 2) {
          from_abbrev <- parts[1]
          to_abbrev <- parts[2]

          from_prefix <- abbrev_to_prefix[[from_abbrev]]
          to_prefix <- abbrev_to_prefix[[to_abbrev]]

          if (!is.null(from_prefix) && !is.null(to_prefix)) {
            debug_log(sprintf("Processing additional matrix %s (%s -> %s)",
                        matrix_name, from_prefix, to_prefix), "VISNETWORK")

            edges_additional <- process_adjacency_matrix(
              adjacency_matrices[[matrix_name]],  # No transpose needed - already SOURCE×TARGET
              from_prefix = from_prefix,
              to_prefix = to_prefix
            )

            debug_log(sprintf("%s returned %d edges", matrix_name, nrow(edges_additional)), "VISNETWORK")
            edges <- bind_rows(edges, edges_additional)
          }
        }
      }
    }
  }

  # Deduplicate edges: same from+to pair should appear only once
  # Keep the first occurrence (primary matrix takes precedence over legacy)
  if (nrow(edges) > 0) {
    before_dedup <- nrow(edges)
    edges <- edges %>% dplyr::distinct(from, to, .keep_all = TRUE)
    after_dedup <- nrow(edges)
    if (before_dedup != after_dedup) {
      debug_log(sprintf("Deduplicated edges: %d -> %d (removed %d duplicates)",
                  before_dedup, after_dedup, before_dedup - after_dedup), "VISNETWORK")
    }
  }

  debug_log(sprintf("Total edges: %d", nrow(edges)), "VISNETWORK")
  return(edges)
}

#' Element names of an ISA category frame ("Name" or "name" column)
#' @keywords internal
isa_category_names <- function(df) {
  if (!is.data.frame(df) || !nrow(df)) return(character())
  col <- intersect(c("Name", "name"), names(df))[1]
  if (is.na(col)) character() else as.character(df[[col]])
}

#' Is a reverse-named matrix (e.g. "a_d") a genuine SOURCE x TARGET matrix?
#'
#' True only when the forward twin ("d_a") holds links, the reverse matrix holds
#' links, its row names are all source elements and its column names all target
#' elements, and its links are not just the forward links transposed (the legacy
#' alias layout, see test-visnetwork-helpers.R).
#' @keywords internal
is_genuine_reverse_matrix <- function(rev_mat, fwd_mat, from_names, to_names) {
  filled <- function(m) !is.na(m) & m != ""
  if (!is.matrix(rev_mat) || !is.matrix(fwd_mat)) return(FALSE)
  if (!any(filled(rev_mat)) || !any(filled(fwd_mat))) return(FALSE)
  rn <- rownames(rev_mat); cn <- colnames(rev_mat)
  if (is.null(rn) || is.null(cn) || !length(from_names) || !length(to_names)) return(FALSE)
  if (!all(rn %in% from_names) || !all(cn %in% to_names)) return(FALSE)
  # Mirror check: every reverse link equals the forward link at the transposed cell
  fwd_t <- t(fwd_mat)
  if (identical(dim(fwd_t), dim(rev_mat))) {
    idx <- which(filled(rev_mat), arr.ind = TRUE)
    if (all(filled(fwd_t)[idx] & fwd_t[idx] == rev_mat[idx])) return(FALSE)
  }
  TRUE
}

#' Classify a reverse-named matrix (e.g. "gb_es") that has no forward twin
#'
#' @param rev_mat the matrix stored under the reverse name
#' @param from_names element names of the reverse name's source category (GB)
#' @param to_names element names of its target category (ES)
#' @return "genuine" (rows are source elements: GB -> ES links), "alias" (rows
#'   are target elements: forward ES -> GB links stored SOURCE x TARGET, the
#'   example_isa_data layout) or "unknown" (no names, no evidence, or both
#'   readings fit). One matching axis is enough when the other reading has no
#'   matching axis: example_isa_data's mpf_p names its rows "Physical
#'   Disturbance" while the element is "Physical Disturbance from Anchoring".
#' @keywords internal
classify_reverse_matrix <- function(rev_mat, from_names, to_names) {
  if (!is.matrix(rev_mat)) return("unknown")
  rn <- rownames(rev_mat); cn <- colnames(rev_mat)
  if (is.null(rn) || is.null(cn) || !length(from_names) || !length(to_names)) return("unknown")
  genuine <- (all(rn %in% from_names)) + (all(cn %in% to_names))
  alias <- (all(rn %in% to_names)) + (all(cn %in% from_names))
  if (genuine > 0 && alias == 0) "genuine" else if (alias > 0 && genuine == 0) "alias" else "unknown"
}

#' Process adjacency matrix into edges dataframe
#'
#' @param adj_matrix Matrix with connection values
#' @param from_prefix Prefix for source nodes
#' @param to_prefix Prefix for target nodes
#' @param expected_rows Expected number of rows (optional validation)
#' @param expected_cols Expected number of columns (optional validation)
#' @return Data frame with edge attributes
process_adjacency_matrix <- function(adj_matrix, from_prefix, to_prefix,
                                     expected_rows = NULL, expected_cols = NULL) {

  edges <- data.frame()

  if (is.null(adj_matrix) || !is.matrix(adj_matrix)) {
    return(edges)
  }

  # Validate matrix dimensions against expected counts
  if (!is.null(expected_rows) && nrow(adj_matrix) != expected_rows) {
    log_warning("NETWORK", sprintf(
      "Adjacency matrix dimension mismatch: %s->%s matrix has %d rows but %d %s elements exist. Using min(%d, %d).",
      from_prefix, to_prefix, nrow(adj_matrix), expected_rows, from_prefix, nrow(adj_matrix), expected_rows
    ))
  }

  if (!is.null(expected_cols) && ncol(adj_matrix) != expected_cols) {
    log_warning("NETWORK", sprintf(
      "Adjacency matrix dimension mismatch: %s->%s matrix has %d cols but %d %s elements exist. Using min(%d, %d).",
      from_prefix, to_prefix, ncol(adj_matrix), expected_cols, to_prefix, ncol(adj_matrix), expected_cols
    ))
  }

  # Use minimum of matrix dimensions and expected counts to avoid referencing non-existent nodes
  max_rows <- if (!is.null(expected_rows)) min(nrow(adj_matrix), expected_rows) else nrow(adj_matrix)
  max_cols <- if (!is.null(expected_cols)) min(ncol(adj_matrix), expected_cols) else ncol(adj_matrix)

  # Skip processing if no valid rows or columns
  if (max_rows < 1 || max_cols < 1) {
    return(edges)
  }

  for (i in 1:max_rows) {
    for (j in 1:max_cols) {
      value <- adj_matrix[i, j]
      
      if (!is.na(value) && value != "") {
        # Parse value: e.g., "+strong", "-medium"
        connection <- parse_connection_value(value)
        
        if (!is.null(connection)) {
          # Determine edge properties
          width_map <- c("strong" = 4, "medium" = 2.5, "weak" = 1.5)
          edge_width <- width_map[connection$strength]

          # Color based on polarity
          edge_color <- ifelse(
            connection$polarity == "+",
            EDGE_COLORS$reinforcing,
            EDGE_COLORS$opposing
          )

          # Adjust opacity based on confidence (1=low, 5=high)
          edge_opacity <- CONFIDENCE_OPACITY[as.character(connection$confidence)]

          # Get row/column names with fallback to generic names
          from_name <- if (!is.null(rownames(adj_matrix)) && length(rownames(adj_matrix)) >= i) {
            name <- rownames(adj_matrix)[i]
            # Defensive check: if name is NA or empty, use generic name
            if (is.na(name) || is.null(name) || nchar(trimws(name)) == 0) {
              paste0(from_prefix, "_", i)
            } else {
              name
            }
          } else {
            paste0(from_prefix, "_", i)
          }

          to_name <- if (!is.null(colnames(adj_matrix)) && length(colnames(adj_matrix)) >= j) {
            name <- colnames(adj_matrix)[j]
            # Defensive check: if name is NA or empty, use generic name
            if (is.na(name) || is.null(name) || nchar(trimws(name)) == 0) {
              paste0(to_prefix, "_", j)
            } else {
              name
            }
          } else {
            paste0(to_prefix, "_", j)
          }

          # Apply opacity to edge color using alpha channel
          edge_color_with_opacity <- adjustcolor(edge_color, alpha.f = edge_opacity)

          # Create edge with defensive error handling
          tryCatch({
            edge_delay <- connection$delay %||% NA_character_
            edge_delay_years <- connection$delay_years %||% NA_real_
            edge_ctx <- isTRUE(connection$context_dependent)

            edge <- data.frame(
              from = paste0(from_prefix, "_", i),
              to = paste0(to_prefix, "_", j),
              arrows = "to",
              color = edge_color_with_opacity,
              width = edge_width,
              opacity = edge_opacity,
              title = create_edge_tooltip(
                from_name, to_name,
                connection$polarity, connection$strength,
                connection$confidence,
                edge_delay, edge_delay_years,
                context_dependent = edge_ctx
              ),
              polarity = connection$polarity,
              strength = connection$strength,
              confidence = connection$confidence,
              delay = edge_delay %||% NA_character_,
              delay_years = edge_delay_years %||% NA_real_,
              context_dependent = edge_ctx,
              # "+*" / "-*" marks a context-dependent link (dashes already
              # show the delay); the polarity column keeps the plain sign
              label = paste0(connection$polarity, if (edge_ctx) CONNECTION_CONTEXT_MARK else ""),
              font.size = 10,

              row.names = NULL
            )

            edge$dashes <- I(list(delay_to_dashes(edge_delay)))

            edges <- bind_rows(edges, edge)
          }, error = function(e) {
            log_warning("NETWORK", sprintf(
              "Error creating edge %s_%d -> %s_%d (names: '%s' -> '%s'): %s",
              from_prefix, i, to_prefix, j, from_name, to_name, e$message
            ))
          })
        }
      }
    }
  }
  
  return(edges)
}

#' Create HTML tooltip for edge
#'
#' @param from_name Source node name
#' @param to_name Target node name
#' @param polarity Connection polarity
#' @param strength Connection strength
#' @param confidence Connection confidence (1-5, optional)
#' @return HTML string for tooltip
create_edge_tooltip <- function(from_name, to_name, polarity, strength,
                                confidence = CONFIDENCE_DEFAULT,
                                delay = NA_character_, delay_years = NA_real_,
                                context_dependent = FALSE) {
  polarity_text <- ifelse(polarity == "+", "Reinforcing", "Opposing")
  confidence_text <- CONFIDENCE_LABELS[as.character(confidence)]

  # Delay display
  delay_html <- ""
  if (!is.na(delay)) {
    if (!is.na(delay_years)) {
      delay_text <- paste0(DELAY_LABELS[[delay]], " (~", round(delay_years, 1), " years)")
    } else {
      delay_text <- paste0(DELAY_LABELS[[delay]], " (", DELAY_RANGES[[delay]], ")")
    }
    delay_html <- sprintf("<br>Temporal delay: %s", delay_text)
  }
  if (isTRUE(context_dependent)) {
    delay_html <- paste0(delay_html, "<br>Context-dependent: the sign may reverse with the situation")
  }

  esc <- htmltools::htmlEscape
  sprintf(
    "<div style='padding: 8px;'>
      <b>%s \u2192 %s</b><br>
      Polarity: %s (%s)<br>
      Strength: %s<br>
      Confidence: %s (%d/5)%s
    </div>",
    esc(from_name), esc(to_name), esc(polarity), polarity_text,
    esc(strength), confidence_text, confidence, delay_html
  )
}

# ============================================================================
# NETWORK STYLING FUNCTIONS
# ============================================================================

#' Apply standard visNetwork styling
#' 
#' @param visnet visNetwork object
#' @return Styled visNetwork object
apply_standard_styling <- function(visnet) {
  
  visnet %>%
    # Groups for legend
    visGroups(
      groupname = "Drivers",
      shape = "image",
      image = "shapes/octagon.svg"
    ) %>%
    visGroups(
      groupname = "Activities",
      color = list(background = ELEMENT_COLORS[["Activities"]], 
                  border = darken_color(ELEMENT_COLORS[["Activities"]])),
      shape = ELEMENT_SHAPES[["Activities"]]
    ) %>%
    visGroups(
      groupname = "Pressures",
      color = list(background = ELEMENT_COLORS[["Pressures"]], 
                  border = darken_color(ELEMENT_COLORS[["Pressures"]])),
      shape = ELEMENT_SHAPES[["Pressures"]]
    ) %>%
    visGroups(
      groupname = "Marine Processes & Functioning",
      color = list(background = ELEMENT_COLORS[["Marine Processes & Functioning"]], 
                  border = darken_color(ELEMENT_COLORS[["Marine Processes & Functioning"]])),
      shape = ELEMENT_SHAPES[["Marine Processes & Functioning"]]
    ) %>%
    visGroups(
      groupname = "Ecosystem Services",
      color = list(background = ELEMENT_COLORS[["Ecosystem Services"]], 
                  border = darken_color(ELEMENT_COLORS[["Ecosystem Services"]])),
      shape = ELEMENT_SHAPES[["Ecosystem Services"]]
    ) %>%
    visGroups(
      groupname = "Goods & Benefits",
      color = list(background = ELEMENT_COLORS[["Goods & Benefits"]], 
                  border = darken_color(ELEMENT_COLORS[["Goods & Benefits"]])),
      shape = ELEMENT_SHAPES[["Goods & Benefits"]]
    ) %>%
    visGroups(
      groupname = "Responses",
      color = list(background = ELEMENT_COLORS[["Responses"]], 
                  border = darken_color(ELEMENT_COLORS[["Responses"]])),
      shape = ELEMENT_SHAPES[["Responses"]]
    ) %>%
    # Legend - with main title styled to have top and left margin.
    # zoom = FALSE: visLegend() leaves zoom on, so scrolling over the legend
    # zoomed it with no way back to the fitted size (feedback 2026-12-16 "Legend").
    visLegend(
      width = 0.15,
      position = "right",
      zoom = FALSE,
      main = list(text = "DAPSI(W)R(M)", style = "padding-top: 85px; padding-left: 35px; display: block;")
    ) %>%
    # Interaction options
    visInteraction(
      navigationButtons = FALSE,  # Disabled: causes layout issues in dashboard
      keyboard = TRUE,
      hover = TRUE,
      tooltipDelay = 100,
      zoomView = TRUE,
      dragView = TRUE,
      dragNodes = TRUE,
      multiselect = TRUE
    ) %>%
    # Edge configuration
    visEdges(
      smooth = list(enabled = TRUE, type = "curvedCW", roundness = 0.2),
      shadow = FALSE,
      arrows = list(to = list(enabled = TRUE, scaleFactor = 0.5)),
      font = list(size = FONT_SIZE_SMALL, align = "middle")
    ) %>%
    # Node configuration - labels below shapes with wrapping
    visNodes(
      shadow = list(enabled = TRUE, size = SHADOW_SIZE),
      font = list(
        size = FONT_SIZE_MEDIUM,
        face = "arial",
        vadjust = 25,  # Positive value moves labels below shapes
        multi = "html",  # Enable HTML for line breaks
        bold = list(size = FONT_SIZE_MEDIUM)
      ),
      borderWidth = DEFAULT_BORDER_WIDTH,
      widthConstraint = list(maximum = 150)  # Constrain width to force wrapping
    ) %>%
    # Options
    visOptions(
      highlightNearest = ses_highlight_nearest(),
      selectedBy = "group"
    )
}

#' highlightNearest options shared by every SES network view
#'
#' Hovering (or clicking) an element highlights the elements that affect it
#' and the ones it affects, one step each way, and greys every connection with
#' a greyed end (feedback 2026-12-10 "Highlights on the network"). visNetwork's
#' default "all" algorithm kept arrows from a neighbour to a greyed element
#' coloured, and its labelOnly ring showed labels on elements left grey.
#'
#' @param hover highlight on hover as well as on click
#' @return list for visOptions(highlightNearest = )
ses_highlight_nearest <- function(hover = TRUE) {
  list(enabled = TRUE, hover = hover, algorithm = "hierarchical",
       degree = list(from = 1, to = 1), labelOnly = FALSE)
}

#' Darken a color for borders
#' 
#' @param color Hex color code
#' @param factor Darkening factor (0-1)
#' @return Darkened hex color
darken_color <- function(color, factor = 0.2) {
  # Simple darkening by reducing RGB values
  rgb_vals <- col2rgb(color) / 255
  darkened <- rgb_vals * (1 - factor)
  rgb(darkened[1], darkened[2], darkened[3])
}

# ============================================================================
# LAYOUT FUNCTIONS
# ============================================================================

#' Apply hierarchical layout
#' 
#' @param visnet visNetwork object
#' @param direction Layout direction
#' @param level_separation Space between levels
#' @return visNetwork with hierarchical layout
apply_hierarchical_layout <- function(visnet, direction = "DU", 
                                     level_separation = 150) {
  visnet %>%
    visHierarchicalLayout(
      direction = direction,
      levelSeparation = level_separation,
      nodeSpacing = 250,      # Increased from 200 for more horizontal spacing
      treeSpacing = 250,      # Increased from 200 for more spacing between separate trees
      blockShifting = TRUE,
      edgeMinimization = TRUE,
      parentCentralization = TRUE,
      sortMethod = "directed"
    ) %>%
    # Without this vis.js runs its default hierarchicalRepulsion physics with
    # nodeDistance = 120, which pulls the elements of one level to ~120 apart
    # whatever nodeSpacing says, so their names ran into each other (feedback
    # 2026-12-16 "In visualization text is merging"). 170 keeps a 20-character
    # wrapped label clear of its neighbour at the same zoom, without
    # reshuffling the columns the way 250 did.
    visPhysics(
      solver = "hierarchicalRepulsion",
      hierarchicalRepulsion = list(nodeDistance = 170)
    )
}

#' Apply physics-based layout
#' 
#' @param visnet visNetwork object
#' @return visNetwork with physics layout
apply_physics_layout <- function(visnet) {
  visnet %>%
    visPhysics(
      enabled = TRUE,
      solver = "forceAtlas2Based",
      forceAtlas2Based = list(
        gravitationalConstant = -50,
        centralGravity = 0.01,
        springLength = 100,
        springConstant = 0.08
      ),
      stabilization = list(
        enabled = TRUE,
        iterations = 1000,
        updateInterval = 25
      )
    )
}

#' Apply circular layout
#' 
#' @param visnet visNetwork object
#' @return visNetwork with circular layout
apply_circular_layout <- function(visnet) {
  visnet %>%
    visLayout(randomSeed = 123) %>%
    visIgraphLayout(layout = "layout_in_circle")
}

# ============================================================================
# FILTERING FUNCTIONS
# ============================================================================

# ============================================================================
# GRAPHICAL SES CREATOR FUNCTIONS
# ============================================================================

#' Apply Graphical SES Creator Styling
#'
#' Extended visNetwork styling that supports opacity for ghost nodes
#' Used by the graphical SES creator module to render both permanent
#' and ghost (preview) nodes with different visual treatments.
#'
#' @param visnet visNetwork object
#' @return visNetwork object with graphical SES styling applied
#' @export
apply_graphical_ses_styling <- function(visnet) {

  visnet %>%
    # Apply standard styling first
    visOptions(
      clickToUse = FALSE,
      manipulation = FALSE,  # Disable manual drag-to-connect
      highlightNearest = ses_highlight_nearest(),
      nodesIdSelection = FALSE
    ) %>%
    visInteraction(
      navigationButtons = FALSE,
      keyboard = TRUE,
      hover = TRUE,
      tooltipDelay = 300,
      zoomView = TRUE,
      dragView = TRUE
    ) %>%
    visPhysics(
      enabled = TRUE,
      solver = "hierarchicalRepulsion",
      hierarchicalRepulsion = list(
        nodeDistance = 150,
        centralGravity = 0.2,
        springLength = 150,
        springConstant = 0.01,
        damping = 0.09
      ),
      stabilization = list(
        enabled = TRUE,
        iterations = 100,
        updateInterval = 25
      )
    ) %>%
    visLayout(
      hierarchical = list(
        enabled = TRUE,
        direction = "LR",  # Left to right
        sortMethod = "directed",
        levelSeparation = 200,
        nodeSpacing = 150
      )
    ) %>%
    visNodes(
      font = list(
        size = FONT_SIZE_LARGE,
        color = "#ffffff",
        face = "Arial",
        bold = list(color = "#ffffff", size = FONT_SIZE_LARGE),
        multi = "html"
      )
    ) %>%
    # Ghost node support via custom JS
    visEvents(
      type = "once",
      afterDrawing = htmlwidgets::JS("
        function(params) {
          // Custom handling for ghost nodes can be added here
          console.log('[GRAPHICAL SES] Network rendered');
        }
      ")
    )
}


# Label for a connection whose sign is not set (tooltips)
.unset_sign_label <- function(i18n = NULL) {
  if (!is.null(i18n)) i18n$t("common.polarity.unset") else "unset"
}

#' Create Ghost Node Data
#'
#' Creates a ghost node (preview/suggestion) with semi-transparent styling
#'
#' @param suggestion Suggestion object from suggest_connected_elements
#' @param index Ghost node index
#' @return Single-row dataframe with ghost node data
#' @param i18n Optional translator for tooltip text
#' @export
create_ghost_node_data <- function(suggestion, index, i18n = NULL) {

  ghost_id <- paste0("GHOST_", index)

  # Get styling for this type
  color <- ELEMENT_COLORS[[suggestion$type]]
  shape <- ELEMENT_SHAPES[[suggestion$type]]
  level <- get_dapsiwrm_level(suggestion$type)

  # Create semi-transparent color
  ghost_color <- adjustcolor(color, alpha.f = NODE_OPACITY_GHOST)

  # Create tooltip
  esc <- htmltools::htmlEscape
  tooltip <- paste0(
    "<b>", esc(suggestion$name), "</b><br>",
    "Type: ", esc(suggestion$type), "<br>",
    "Connection: ", esc(if (is.na(suggestion$connection_polarity)) .unset_sign_label(i18n)
                        else suggestion$connection_polarity), " (",
    esc(suggestion$connection_strength), ")<br>",
    "<i>", esc(suggestion$reasoning), "</i><br>",
    "<b>Click to accept</b>"
  )

  data.frame(
    id = ghost_id,
    label = wrap_label(suggestion$name, 15),
    name = suggestion$name,  # Store full name
    type = suggestion$type,
    group = suggestion$type,
    level = level,
    shape = shape,
    color.background = ghost_color,
    color.border = color,
    color.highlight.background = color,
    color.highlight.border = color,
    borderWidth = GHOST_BORDER_WIDTH,
    borderWidthSelected = GHOST_BORDER_WIDTH + 1,
    size = LARGE_NODE_SIZE,
    font.size = FONT_SIZE_LARGE,
    font.color = "#333333",
    is_ghost = TRUE,
    title = tooltip,
    hidden = FALSE,
    physics = TRUE
    
  )
}


#' Create Ghost Edge Data
#'
#' Creates a ghost edge (preview connection) with dashed styling
#'
#' @param suggestion Suggestion object
#' @param ghost_index Index of ghost node
#' @return Single-row dataframe with ghost edge data
#' @export
create_ghost_edge_data <- function(suggestion, ghost_index, i18n = NULL) {

  ghost_id <- paste0("GHOST_", ghost_index)

  # Get edge color based on polarity
  # (an unset sign, NA, is drawn neutral grey)
  edge_color_base <- if (isTRUE(suggestion$connection_polarity == "+")) {
    EDGE_COLORS$reinforcing
  } else if (isTRUE(suggestion$connection_polarity == "-")) {
    EDGE_COLORS$opposing
  } else {
    "#999999"
  }

  # Make semi-transparent
  ghost_edge_color <- adjustcolor(edge_color_base, alpha.f = GHOST_EDGE_OPACITY)

  # Get width based on strength
  width <- switch(suggestion$connection_strength,
    "strong" = 3,
    "medium" = 2,
    "weak" = 1,
    2  # default
  )

  # Create tooltip
  tooltip <- paste0(
    "Polarity: ", htmltools::htmlEscape(
      if (is.na(suggestion$connection_polarity)) .unset_sign_label(i18n) else suggestion$connection_polarity), "<br>",
    "Strength: ", htmltools::htmlEscape(suggestion$connection_strength), "<br>",
    "Confidence: ", htmltools::htmlEscape(suggestion$connection_confidence), "/5"
  )

  data.frame(
    id = paste0("EDGE_GHOST_", ghost_index),
    from = suggestion$from_node,
    to = ghost_id,
    polarity = suggestion$connection_polarity,
    # citation behind an evidenced sign (always present so ghost rows rbind)
    polarity_source = {
      src <- suggestion$connection_polarity_source
      if (length(src) == 1L && !is.na(src)) as.character(src) else NA_character_
    },
    strength = suggestion$connection_strength,
    confidence = suggestion$connection_confidence,
    color = ghost_edge_color,
    width = width,
    dashes = I(list(c(10, 10))),  # Dashed line for ghost
    smooth = list(enabled = TRUE, type = "curvedCW", roundness = 0.2),
    arrows = "to",
    arrowStrikethrough = FALSE,
    is_ghost = TRUE,
    title = tooltip,
    physics = TRUE
    
  )
}


#' Get DAPSIWRM Level for Hierarchical Layout
#'
#' Returns the level (1-7) for hierarchical positioning
#'
#' @param type DAPSIWRM type name
#' @return Integer level (1-7)
#' @export
get_dapsiwrm_level <- function(type) {
  levels <- c(
    setNames(seq_along(DAPSIWRM_ELEMENTS), DAPSIWRM_ELEMENTS),
    "Management" = 8L
  )

  return(levels[type] %||% 4)
}

# ============================================================================
# SHARP PNG EXPORT (feedback P49)
# ============================================================================

#' Add a "Download PNG" button that exports the network at a higher resolution
#'
#' Replaces visNetwork::visExport(), which screenshots the widget with
#' html2canvas 0.5.0 at screen resolution (a ~600 px network gave a ~600 px,
#' blurry PNG). On click, the button re-renders the vis canvas at `scale` times
#' the screen pixel ratio, keeping the view the user sees, copies it onto a
#' white background (the vis canvas is transparent), restores the canvas and
#' downloads the copy. Labels too small to draw on screen (a zoomed-out view)
#' are drawn in the export. `window.sesNetworkPngCanvas(el, scale, max_side)` returns
#' the copy without downloading, for checks in the browser.
#'
#' @param graph A visNetwork htmlwidget.
#' @param name File name without extension.
#' @param label Button label (already translated).
#' @param scale Pixel-ratio multiplier for the export (default 3).
#' @param max_side Largest canvas side in pixels; the scale is lowered to fit.
#' @return The widget with a render hook.
vis_export_png_hd <- function(graph, name = "network", label = "Download PNG",
                              scale = 3, max_side = 8000) {
  stopifnot(is.numeric(scale), length(scale) == 1L, scale > 0,
            is.numeric(max_side), length(max_side) == 1L, max_side > 0)
  htmlwidgets::onRender(graph, VIS_EXPORT_PNG_HD_JS,
                        data = list(name = name, label = label,
                                    scale = scale, max_side = max_side))
}

VIS_EXPORT_PNG_HD_JS <- "
function(el, x, data) {
  window.sesNetworkPngCanvas = function(el, scale, max_side) {
    var widget = HTMLWidgets.find('#' + el.id);
    var net = widget && widget.network;
    if (!net || !net.canvas) return null;
    var vc = net.canvas;
    var w = vc.frame.canvas.clientWidth, h = vc.frame.canvas.clientHeight;
    if (!w || !h) return null;
    var ratio = Math.min(scale * (window.devicePixelRatio || 1), max_side / Math.max(w, h));
    var original = vc._determinePixelRatio;
    // The resize round-trip can shift the view by a fraction of a pixel; put
    // the exact view back afterwards so repeated exports do not drift.
    var view = { position: net.getViewPosition(), scale: net.getScale() };
    // vis skips labels smaller than drawThreshold screen px, so a zoomed-out
    // view has no names; draw every label in the export.
    var nodeLabel = net.nodesHandler.options.scaling.label;
    var edgeLabel = net.edgesHandler.options.scaling.label;
    var nodeThreshold = nodeLabel.drawThreshold, edgeThreshold = edgeLabel.drawThreshold;
    var out = document.createElement('canvas');
    try {
      vc._determinePixelRatio = function() { return ratio; };
      nodeLabel.drawThreshold = 0;
      edgeLabel.drawThreshold = 0;
      net.redraw();
      var src = vc.frame.canvas;
      out.width = src.width;
      out.height = src.height;
      var ctx = out.getContext('2d');
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(0, 0, out.width, out.height);
      ctx.drawImage(src, 0, 0);
    } finally {
      vc._determinePixelRatio = original;
      nodeLabel.drawThreshold = nodeThreshold;
      edgeLabel.drawThreshold = edgeThreshold;
      net.redraw();
      net.moveTo({ position: view.position, scale: view.scale, animation: false });
    }
    return out;
  };
  if (el.querySelector('.ses-png-export')) return;
  var btn = document.createElement('button');
  btn.type = 'button';
  btn.className = 'btn btn-default btn-sm ses-png-export';
  btn.style.cssText = 'position:absolute; top:6px; right:6px; z-index:10;';
  btn.innerHTML = '<i class=\"fas fa-download\"></i> ';
  btn.appendChild(document.createTextNode(data.label));
  btn.addEventListener('click', function() {
    var canvas = window.sesNetworkPngCanvas(el, data.scale, data.max_side);
    if (!canvas) return;
    canvas.toBlob(function(blob) {
      if (!blob) return;
      var a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = data.name + '.png';
      document.body.appendChild(a);
      a.click();
      setTimeout(function() { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
    }, 'image/png');
  });
  if (getComputedStyle(el).position === 'static') el.style.position = 'relative';
  el.appendChild(btn);
}
"
