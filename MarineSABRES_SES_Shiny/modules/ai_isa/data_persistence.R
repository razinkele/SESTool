# modules/ai_isa/data_persistence.R
# AI ISA Assistant - Data Persistence Sub-Module
# Purpose: Handle session save/load and ISA format conversion
#
# This module handles:
# - Session state serialization and restoration
# - localStorage integration for browser-based persistence
# - Conversion of AI ISA data to ISA framework format
# - Adjacency matrix building from approved connections
# - Auto-save functionality with debouncing

# ============================================================================
# SESSION SERIALIZATION
# ============================================================================

#' Get Current Session Data
#'
#' Serializes the current AI ISA assistant session state into a saveable format
#'
#' @param rv Reactive values object containing session state
#'
#' @return List containing all session data with timestamp
get_session_data <- function(rv) {
  list(
    current_step = rv$current_step,
    elements = rv$elements,
    context = rv$context,
    suggested_connections = rv$suggested_connections,
    approved_connections = rv$approved_connections,
    conversation = rv$conversation,
    prefill_applied = rv$prefill_applied,
    prefilled = rv$prefilled,
    timestamp = Sys.time()
  )
}

#' Restore Session Data
#'
#' Restores a saved AI ISA assistant session from serialized data
#'
#' @param rv Reactive values object to restore into
#' @param data Saved session data from get_session_data()
#' @param i18n Optional i18n translator for notification messages
#'
#' @return NULL (modifies rv in place)
restore_session_data <- function(rv, data, i18n = NULL) {
  if (!is.null(data)) {
    rv$current_step <- data$current_step %||% 0
    rv$elements <- data$elements %||% list(
      drivers = list(),
      activities = list(),
      pressures = list(),
      states = list(),
      impacts = list(),
      welfare = list(),
      responses = list()
    )
    rv$context <- data$context %||% list(
      project_name = NULL,
      location = NULL,
      ecosystem_type = NULL,
      main_issue = NULL
    )
    rv$suggested_connections <- data$suggested_connections %||% list()
    rv$approved_connections <- data$approved_connections %||% list()
    rv$conversation <- data$conversation %||% list()
    # Getting Started pre-selection record; a session saved before it existed
    # counts as done, so loading it never adds suggestions the user removed.
    rv$prefill_applied <- as.character(unlist(data$prefill_applied %||%
                                                c("main_issue", "drivers", "activities")))
    # (the session goes through JSON in localStorage: lists come back as lists)
    rv$prefilled <- lapply(data$prefilled %||% list(), function(x) as.character(unlist(x)))

    # Show notification - use translated message or fallback key
    msg <- if (!is.null(i18n)) {
      i18n$t("common.messages.session_restored_successfully")
    } else {
      "common.messages.session_restored_successfully"  # Fallback to key (will be looked up later)
    }
    showNotification(msg, type = "message", duration = 3)
  }
}

# ============================================================================
# ISA FORMAT CONVERSION
# ============================================================================

#' Convert AI ISA Elements to ISA Dataframe Format
#'
#' Converts AI ISA element lists into the ISA framework dataframe structure
#' with proper IDs, types, and metadata fields
#'
#' @param elements List of AI ISA elements (drivers, activities, pressures, etc.)
#' @param element_type Type of elements to convert
#' @param id_prefix Prefix for element IDs (e.g., "D", "A", "P")
#' @param type_label Label for the Type column
#'
#' @return Dataframe in ISA format
convert_to_isa_dataframe <- function(elements, element_type, id_prefix, type_label) {
  if (length(elements[[element_type]]) > 0) {
    data.frame(
      id = generate_element_id(id_prefix, seq_along(elements[[element_type]])),
      name = sapply(elements[[element_type]], function(x) x$name),
      type = type_label,
      description = sapply(elements[[element_type]], function(x) x$description %||% ""),
      stakeholder = "",
      importance = "",
      trend = ""
      
    )
  } else {
    data.frame(
      id = character(),
      name = character(),
      type = character(),
      description = character(),
      stakeholder = character(),
      importance = character(),
      trend = character()
      
    )
  }
}

#' Convert Responses to ISA Format
#'
#' Special converter for responses (different structure - no ID column)
#'
#' @param elements List of AI ISA elements
#'
#' @return Dataframe in ISA responses format
convert_responses_to_isa <- function(elements) {
  if (length(elements$responses) > 0) {
    data.frame(
      # an ID like every other table: without one Standard Entry "repaired"
      # the IDs on every load and a later assistant Save could not merge
      id = generate_element_id(ELEMENT_ID_PREFIX$responses, seq_along(elements$responses)),
      name = sapply(elements$responses, function(x) x$name),
      description = sapply(elements$responses, function(x) x$description %||% ""),
      indicator = ""
      
    )
  } else {
    data.frame(
      id = character(),
      name = character(),
      description = character(),
      indicator = character()
      
    )
  }
}

# ============================================================================
# ADJACENCY MATRIX BUILDING
# ============================================================================

# Forward matrix for each "<from category>_<to category>" pair of AI-assistant
# element categories (the matrices build_adjacency_matrices() creates)
AI_ISA_FORWARD_MATRIX <- c(
  drivers_activities = "d_a", activities_pressures = "a_p", pressures_states = "p_mpf",
  states_impacts = "mpf_es", impacts_welfare = "es_gb", welfare_drivers = "gb_d",
  welfare_responses = "gb_r", responses_drivers = "r_d", responses_activities = "r_a",
  responses_pressures = "r_p"
)

#' Build Adjacency Matrices from Approved Connections
#'
#' Creates DAPSI(W)R(M) adjacency matrices from AI-generated connections
#' Uses forward causal flow format (SOURCE×TARGET)
#'
#' @param elements List of AI ISA elements
#' @param suggested_connections List of all suggested connections
#' @param approved_connections Vector of approved connection indices
#' @param CONFIDENCE_DEFAULT Default confidence value on the 1-5 scale
#'   (matches CONFIDENCE_LEVELS in constants.R: 1=Very Low, 2=Low, 3=Medium, 4=High, 5=Very High).
#'   Matrix cell format: "+strength:confidence" e.g. "+medium:3"
#'
#' @return List of adjacency matrices
build_adjacency_matrices <- function(elements, suggested_connections,
                                     approved_connections, CONFIDENCE_DEFAULT = 3) {

  # Get dimensions
  n_drivers <- length(elements$drivers)
  n_activities <- length(elements$activities)
  n_pressures <- length(elements$pressures)
  n_states <- length(elements$states)
  n_impacts <- length(elements$impacts)
  n_welfare <- length(elements$welfare)
  n_responses <- length(elements$responses)

  debug_log(sprintf("Building matrices: D=%d, A=%d, P=%d, S=%d, I=%d, W=%d, R=%d",
             n_drivers, n_activities, n_pressures, n_states, n_impacts, n_welfare, n_responses), "AI ISA")

  # Initialize matrices with forward causal flow
  matrices <- list(
    d_a = NULL,
    a_p = NULL,
    p_mpf = NULL,
    mpf_es = NULL,
    es_gb = NULL,
    gb_d = NULL,
    gb_r = NULL,
    r_d = NULL,
    r_a = NULL,
    r_p = NULL
  )

  # 1. Drivers → Activities (D→A)
  if (n_drivers > 0 && n_activities > 0) {
    matrices$d_a <- matrix(
      "", nrow = n_drivers, ncol = n_activities,
      dimnames = list(
        sapply(elements$drivers, function(x) x$name),
        sapply(elements$activities, function(x) x$name)
      )
    )
  }

  # 2. Activities → Pressures (A→P)
  if (n_activities > 0 && n_pressures > 0) {
    matrices$a_p <- matrix(
      "", nrow = n_activities, ncol = n_pressures,
      dimnames = list(
        sapply(elements$activities, function(x) x$name),
        sapply(elements$pressures, function(x) x$name)
      )
    )
  }

  # 3. Pressures → Marine Processes (P→MPF)
  if (n_pressures > 0 && n_states > 0) {
    matrices$p_mpf <- matrix(
      "", nrow = n_pressures, ncol = n_states,
      dimnames = list(
        sapply(elements$pressures, function(x) x$name),
        sapply(elements$states, function(x) x$name)
      )
    )
  }

  # 4. Marine Processes → Ecosystem Services (MPF→ES)
  if (n_states > 0 && n_impacts > 0) {
    matrices$mpf_es <- matrix(
      "", nrow = n_states, ncol = n_impacts,
      dimnames = list(
        sapply(elements$states, function(x) x$name),
        sapply(elements$impacts, function(x) x$name)
      )
    )
  }

  # 5. Ecosystem Services → Goods/Benefits (ES→GB)
  if (n_impacts > 0 && n_welfare > 0) {
    matrices$es_gb <- matrix(
      "", nrow = n_impacts, ncol = n_welfare,
      dimnames = list(
        sapply(elements$impacts, function(x) x$name),
        sapply(elements$welfare, function(x) x$name)
      )
    )
  }

  # 6. Goods/Benefits → Drivers feedback (GB→D)
  if (n_welfare > 0 && n_drivers > 0) {
    matrices$gb_d <- matrix(
      "", nrow = n_welfare, ncol = n_drivers,
      dimnames = list(
        sapply(elements$welfare, function(x) x$name),
        sapply(elements$drivers, function(x) x$name)
      )
    )
  }

  # 7. Goods/Benefits → Responses (GB→R)
  if (n_welfare > 0 && n_responses > 0) {
    matrices$gb_r <- matrix(
      "", nrow = n_welfare, ncol = n_responses,
      dimnames = list(
        sapply(elements$welfare, function(x) x$name),
        sapply(elements$responses, function(x) x$name)
      )
    )
  }

  # 8. Responses → Drivers (R→D management)
  if (n_responses > 0 && n_drivers > 0) {
    matrices$r_d <- matrix(
      "", nrow = n_responses, ncol = n_drivers,
      dimnames = list(
        sapply(elements$responses, function(x) x$name),
        sapply(elements$drivers, function(x) x$name)
      )
    )
  }

  # 9. Responses → Activities (R→A management)
  if (n_responses > 0 && n_activities > 0) {
    matrices$r_a <- matrix(
      "", nrow = n_responses, ncol = n_activities,
      dimnames = list(
        sapply(elements$responses, function(x) x$name),
        sapply(elements$activities, function(x) x$name)
      )
    )
  }

  # 10. Responses → Pressures (R→P management)
  if (n_responses > 0 && n_pressures > 0) {
    matrices$r_p <- matrix(
      "", nrow = n_responses, ncol = n_pressures,
      dimnames = list(
        sapply(elements$responses, function(x) x$name),
        sapply(elements$pressures, function(x) x$name)
      )
    )
  }

  # Fill matrices with approved connections
  debug_log(sprintf("Processing %d approved connections...", length(approved_connections)), "AI ISA")

  for (conn_idx in approved_connections) {
    conn <- suggested_connections[[conn_idx]]

    # Saved data never holds a missing sign: a connection whose polarity is not
    # exactly "+" or "-" is refused here (never written as "NA..." or as "+").
    pol <- conn$polarity
    if (!(is.character(pol) && length(pol) == 1 && !is.na(pol) && pol %in% c("+", "-"))) {
      debug_log(sprintf("Refusing to save connection %s -> %s: polarity is missing or invalid ('%s')",
                        as.character(conn$from %||% "?")[1], as.character(conn$to %||% "?")[1],
                        paste(as.character(pol), collapse = "")), "ERROR")
      next
    }

    # Format: "+strength:confidence" or "+strength:confidence:delay_category"
    # or "+strength:confidence:delay_category:delay_years"
    confidence <- conn$confidence %||% CONFIDENCE_DEFAULT

    # Read delay from connection (with backward compat for old `lag` field)
    delay_cat <- conn$delay %||% NA_character_
    delay_yrs <- conn$delay_years %||% NA_real_

    # Backward compat: convert old `lag` field to new delay fields
    if (is.na(delay_cat) && !is.null(conn$lag)) {
      if (is.numeric(conn$lag)) {
        delay_cat <- derive_delay_category(conn$lag)
        delay_yrs <- conn$lag
      } else if (is.character(conn$lag) && conn$lag %in% DELAY_CATEGORIES) {
        delay_cat <- conn$lag
      }
    }

    value <- if (!is.na(delay_cat)) {
      if (!is.na(delay_yrs)) {
        paste0(conn$polarity, conn$strength, ":", confidence, ":", delay_cat, ":", delay_yrs)
      } else {
        paste0(conn$polarity, conn$strength, ":", confidence, ":", delay_cat)
      }
    } else {
      paste0(conn$polarity, conn$strength, ":", confidence)
    }

    # Determine which matrix and fill it (with bounds check). A forward pair of
    # categories always goes to its forward matrix: the templates label their
    # D->A, A->P, ... connections with legacy names (a_d, p_a, ...), which
    # landed in matrices create_edges_df() ignores next to the forward ones,
    # so template projects had no links in the diagram (2026-10-19).
    mat_name <- conn$matrix
    pair_key <- paste(conn$from_category %||% conn$from_type %||% "",
                      conn$to_category %||% conn$to_type %||% "", sep = "_")
    forward_name <- AI_ISA_FORWARD_MATRIX[pair_key]
    if (!is.na(forward_name) && !identical(mat_name, unname(forward_name))) {
      debug_log(sprintf("Connection matrix '%s' stored as '%s' (%s)", mat_name %||% "", forward_name, pair_key), "AI ISA")
      mat_name <- unname(forward_name)
    }
    mat <- matrices[[mat_name]]
    if (is.null(mat) && !is.null(mat_name) && nzchar(mat_name)) {
      # Reverse-direction matrix from a swapped connection — initialize it
      parts <- strsplit(mat_name, "_")[[1]]
      if (length(parts) == 2) {
        forward_name <- paste0(parts[2], "_", parts[1])
        forward_mat <- matrices[[forward_name]]
        if (!is.null(forward_mat)) {
          # "" like the forward matrices: a numeric 0 became "0" in every cell
          # once a value was written, and each "0" counted as a connection
          matrices[[mat_name]] <- matrix("", nrow = ncol(forward_mat), ncol = nrow(forward_mat),
                                          dimnames = list(colnames(forward_mat), rownames(forward_mat)))
          mat <- matrices[[mat_name]]
        }
      }
    }
    if (!is.null(mat) &&
        conn$from_index >= 1 && conn$from_index <= nrow(mat) &&
        conn$to_index >= 1 && conn$to_index <= ncol(mat)) {
      matrices[[mat_name]][conn$from_index, conn$to_index] <- value
    } else if (!is.null(mat)) {
      debug_log(sprintf("Skipping out-of-bounds connection: matrix=%s, from=%d/%d, to=%d/%d",
                 mat_name, conn$from_index, nrow(mat), conn$to_index, ncol(mat)), "AI ISA")
    }
  }

  debug_log("Adjacency matrices built successfully", "AI ISA")
  return(matrices)
}

#' Apply "swap direction" choices from connection review
#'
#' A swapped connection whose reversed category pair is a forward link the
#' assistant stores (AI_ISA_FORWARD_MATRIX) gets every field reversed and that
#' forward matrix. Any other swap is refused: the reverse of every link type
#' the assistant proposes (D->A, A->P, ...) is not a valid DAPSIWRM transition
#' (functions/network_analysis.R), and the old code stored it under a reversed
#' matrix name the diagram reads as the original direction. A refused
#' connection is removed from the approved set.
#'
#' @return list(connections, approved, refused = "from -> to" labels)
apply_connection_swaps <- function(connections, approved, swapped) {
  refused <- character(0)
  flip <- function(c, a, b) { tmp <- c[[a]]; c[a] <- list(c[[b]]); c[b] <- list(tmp); c }
  for (i in intersect(as.integer(swapped), as.integer(approved))) {
    if (i < 1 || i > length(connections)) next
    c0 <- connections[[i]]
    from_cat <- c0$from_category %||% c0$from_type %||% ""
    to_cat   <- c0$to_category %||% c0$to_type %||% ""
    target <- AI_ISA_FORWARD_MATRIX[paste(to_cat, from_cat, sep = "_")]
    if (is.na(target)) {
      refused <- c(refused, paste(c0$from_name %||% c0$from %||% "", "→", c0$to_name %||% c0$to %||% ""))
      approved <- setdiff(approved, i)
      next
    }
    c1 <- c0
    for (p in list(c("from_index", "to_index"), c("from_name", "to_name"), c("from", "to"),
                   c("from_type", "to_type"), c("from_category", "to_category"))) {
      if (!is.null(c1[[p[1]]]) || !is.null(c1[[p[2]]])) c1 <- flip(c1, p[1], p[2])
    }
    c1$matrix <- unname(target)
    connections[[i]] <- c1
  }
  list(connections = connections, approved = approved, refused = refused)
}

# Legacy matrix names the AI-assistant templates used, and their forward matrix
AI_ISA_LEGACY_TEMPLATE_MATRIX <- c(a_d = "d_a", p_a = "a_p", mpf_p = "p_mpf",
                                   es_mpf = "mpf_es", gb_es = "es_gb")

#' Repair a project saved from an AI-assistant template before PR #129
#'
#' Such projects hold their connections in legacy-named matrices next to empty
#' forward matrices (the diagram reads only the forward ones), and the legacy
#' matrices were mis-shaped. The forward matrices are rebuilt from the saved
#' connection list (isa_data$connections), which is exact.
#'
#' Acts only when a legacy template matrix has data, its forward matrix is
#' empty or missing, and a connection list was saved; anything else is
#' returned unchanged.
#'
#' @param isa project$data$isa_data
#' @return isa, repaired; attribute "repaired_matrices" names the rebuilt
#'   forward matrices
repair_template_connection_matrices <- function(isa) {
  mats <- isa$adjacency_matrices
  conns <- isa$connections
  approved <- suppressWarnings(as.integer(unlist(conns$approved)))
  if (!is.list(mats) || !length(conns$suggested) || !length(approved)) return(isa)

  filled <- function(m) is.matrix(m) && any(!is.na(m) & m != "" & m != "0")
  legacy <- names(AI_ISA_LEGACY_TEMPLATE_MATRIX)
  hit <- legacy[vapply(legacy, function(l) {
    filled(mats[[l]]) && !filled(mats[[AI_ISA_LEGACY_TEMPLATE_MATRIX[[l]]]])
  }, logical(1))]
  if (!length(hit)) return(isa)

  # Elements in the assistant's shape; index i is row i of the saved frame
  ai_to_isa <- c(drivers = "drivers", activities = "activities", pressures = "pressures",
                 states = "marine_processes", impacts = "ecosystem_services",
                 welfare = "goods_benefits", responses = "responses")
  elements <- lapply(ai_to_isa, function(k) {
    df <- isa[[k]]
    if (is.data.frame(df) && nrow(df) && "name" %in% names(df)) lapply(df$name, function(n) list(name = n)) else list()
  })
  rebuilt <- build_adjacency_matrices(elements, conns$suggested, approved[!is.na(approved)])

  forward <- unname(AI_ISA_LEGACY_TEMPLATE_MATRIX[hit])
  for (i in seq_along(hit)) {
    if (!is.null(rebuilt[[forward[i]]])) mats[[forward[i]]] <- rebuilt[[forward[i]]]
    mats[[hit[i]]] <- NULL
  }
  isa$adjacency_matrices <- mats
  debug_log(sprintf("Rebuilt template matrices %s from saved connections", paste(forward, collapse = ", ")), "AI ISA")
  attr(isa, "repaired_matrices") <- forward
  isa
}

#' Save AI ISA Data to Project Format
#'
#' Converts AI ISA session data to project ISA format and saves it
#' Handles both new data and Excel import data preservation
#'
#' @param rv Reactive values containing AI ISA data
#' @param current_data Current project data structure
#' @param CONFIDENCE_DEFAULT Default confidence value on the 1-5 scale
#'   (matches CONFIDENCE_LEVELS and CONFIDENCE_DEFAULT in constants.R)
#'
#' @return Updated project data structure
save_to_project_format <- function(rv, current_data, CONFIDENCE_DEFAULT = 3) {

  # A project the assistant loaded gets only what changed in the assistant
  # since then (merge_into_project); Standard Entry's own columns, IDs, rows
  # and links stay. Callers make the saved state the base of the next Save
  # (advance_recovery_base) once the project is written. With no
  # base (a model built in the assistant, or after Start over) or a project
  # that cannot be merged into safely, the tables are rewritten as before.
  base <- shiny::isolate(rv$recovered_snapshot)
  if (!is.null(base) && !is.null(current_data$data$isa_data)) {
    merged <- merge_into_project(rv, current_data, base)
    if (!is.null(merged)) return(merged)
    debug_log("Project cannot be merged into (no IDs, duplicate names or name-keyed matrices): rewriting it", "AI ISA")
  }

  # Initialize data structure if needed
  if (is.null(current_data) || length(current_data) == 0) {
    current_data <- list(data = list(isa_data = list()), last_modified = Sys.time())
  }
  if (is.null(current_data$data)) {
    current_data$data <- list(isa_data = list())
  }
  if (is.null(current_data$data$isa_data)) {
    current_data$data$isa_data <- list()
  }

  # Convert all elements to ISA format using ELEMENT_ID_PREFIX from constants.R
  current_data$data$isa_data$drivers <- convert_to_isa_dataframe(
    rv$elements, "drivers", ELEMENT_ID_PREFIX$drivers, "Driver"
  )

  current_data$data$isa_data$activities <- convert_to_isa_dataframe(
    rv$elements, "activities", ELEMENT_ID_PREFIX$activities, "Activity"
  )

  current_data$data$isa_data$pressures <- convert_to_isa_dataframe(
    rv$elements, "pressures", ELEMENT_ID_PREFIX$pressures, "Pressure"
  )

  current_data$data$isa_data$marine_processes <- convert_to_isa_dataframe(
    rv$elements, "states", ELEMENT_ID_PREFIX$states, "Marine Process/State"
  )

  current_data$data$isa_data$ecosystem_services <- convert_to_isa_dataframe(
    rv$elements, "impacts", ELEMENT_ID_PREFIX$impacts, "Ecosystem Service/Impact"
  )

  current_data$data$isa_data$goods_benefits <- convert_to_isa_dataframe(
    rv$elements, "welfare", ELEMENT_ID_PREFIX$welfare, "Good/Benefit/Welfare"
  )

  current_data$data$isa_data$responses <- convert_responses_to_isa(rv$elements)

  # Save connections metadata (for AI ISA Assistant recovery)
  current_data$data$isa_data$connections <- list(
    suggested = rv$suggested_connections,
    approved = rv$approved_connections
  )

  # Determine data source
  data_source <- if (!is.null(current_data$data$metadata$data_source)) {
    current_data$data$metadata$data_source
  } else {
    "ai_assistant"
  }

  # Build adjacency matrices. Imported models keep their matrices: the
  # assistant's connection list only covers the link types it proposes, so a
  # rebuild drops R->R, R->MPF and off-framework links (the 31-link Martinique
  # SES model came back with 13 after the auto-save, 2026-11-27).
  if (data_source %in% c("excel_import", "ses_models")) {
    debug_log(paste0("Data from ", data_source, " - preserving existing matrices"), "AI ISA")
    # Ensure structure exists but don't overwrite
    if (is.null(current_data$data$isa_data$adjacency_matrices)) {
      current_data$data$isa_data$adjacency_matrices <- list()
    }
  } else {
    # Build matrices from approved connections; context-dependent flags set
    # in the diagram are carried over to the links that are still there
    old_am <- current_data$data$isa_data$adjacency_matrices
    current_data$data$isa_data$adjacency_matrices <- .ai_isa_carry_context_flags(
      old_am,
      build_adjacency_matrices(
        rv$elements,
        rv$suggested_connections,
        rv$approved_connections,
        CONFIDENCE_DEFAULT
      ),
      current_data$data$isa_data
    )
  }

  # Update last modified timestamp
  current_data$last_modified <- Sys.time()

  return(current_data)
}

#' What the AI assistant holds that Save would write: its elements, its
#' connections and its context (project name, region, ecosystem type). Taken when a project is recovered into the assistant, so Save
#' can tell whether anything changed since (an unchanged state is the
#' project itself and is not written back).
#' @param rv the assistant's reactiveValues
recovery_snapshot <- function(rv) {
  shiny::isolate(list(
    elements = rv$elements,
    suggested = rv$suggested_connections,
    approved = rv$approved_connections,
    context = rv$context          # Save also writes project name, region, ecosystem type
  ))
}

# ============================================================================
# SAVE BY MERGE: write only what changed in the assistant since it loaded
# ============================================================================

# Assistant category -> project element table, ID prefix, matrix-key prefix
AI_ISA_PROJECT_TABLES <- list(
  drivers    = list(key = "drivers",            prefix = "d"),
  activities = list(key = "activities",         prefix = "a"),
  pressures  = list(key = "pressures",          prefix = "p"),
  states     = list(key = "marine_processes",   prefix = "mpf"),
  impacts    = list(key = "ecosystem_services", prefix = "es"),
  welfare    = list(key = "goods_benefits",     prefix = "gb"),
  responses  = list(key = "responses",          prefix = "r")
)

# Name -> value lookup of every non-empty cell of the assistant's matrices
# ("<matrix>|<from name>|<to name>" -> "+medium:3")
.ai_isa_connection_cells <- function(elements, suggested, approved) {
  suggested <- reindex_connections(suggested %||% list(), elements)
  found <- function(cn, side) {
    cat <- cn[[paste0(side, "_type")]] %||% cn[[paste0(side, "_category")]]
    nm <- cn[[paste0(side, "_name")]] %||% cn[[side]]
    if (is.null(cat) || is.null(nm) || !(cat %in% names(elements))) return(TRUE)
    as.character(nm)[1] %in% vapply(elements[[cat]], function(x) as.character(x$name %||% "")[1], character(1))
  }
  approved <- Filter(function(i) i >= 1 && i <= length(suggested) &&
                       found(suggested[[i]], "from") && found(suggested[[i]], "to"),
                     approved %||% list())
  m <- build_adjacency_matrices(elements, suggested, approved)
  out <- character(0)
  for (k in names(m)) {
    x <- m[[k]]
    if (!is.matrix(x) || length(x) == 0) next
    idx <- which(!is.na(x) & nzchar(x), arr.ind = TRUE)
    for (i in seq_len(nrow(idx))) {
      out[paste(k, rownames(x)[idx[i, 1]], colnames(x)[idx[i, 2]], sep = "|")] <- x[idx[i, 1], idx[i, 2]]
    }
  }
  out
}

# Re-shape a matrix to exactly `rows` x `cols` (ID dimnames), keeping the cells
# whose row and column are still there. `fill` for new cells.
.ai_isa_align_matrix <- function(m, rows, cols, fill) {
  out <- matrix(fill, nrow = length(rows), ncol = length(cols), dimnames = list(rows, cols))
  if (is.matrix(m) && length(m) > 0) {
    r <- intersect(rownames(m), rows); c <- intersect(colnames(m), cols)
    if (length(r) && length(c)) out[r, c] <- m[r, c, drop = FALSE]
  }
  out
}

#' Cell the assistant writes over a project cell
#'
#' The assistant knows no context-dependent flag (":ctx", set in the diagram):
#' a link it changes keeps the flag the project cell had. A removed link
#' (empty new value) is removed.
#' @param have the project's current cell; @param newv the assistant's cell
#' @return the cell to store
.ai_isa_keep_context_flag <- function(have, newv) {
  if (length(newv) == 1L && !is.na(newv) && nzchar(newv) &&
      length(have) == 1L && !is.na(have) && nzchar(have) &&
      isTRUE(parse_connection_value(have)$context_dependent)) {
    return(set_connection_context_flag(newv, TRUE))
  }
  newv
}

#' Carry context-dependent flags into rebuilt matrices
#'
#' The assistant's full rewrite rebuilds the matrices from its connection
#' list, which has no context-dependent flag. A link flagged in the old
#' matrices (":ctx") that is still present in the rebuilt matrix of the same
#' name gets the flag back. Rows and columns are matched by name; an old
#' matrix keyed by element IDs is matched through the ID and Name columns of
#' the project's element tables.
#' @param old_am adjacency matrices before the rebuild (may be NULL)
#' @param new_am rebuilt adjacency matrices (keyed by element name)
#' @param isa the project's isa_data, for ID -> name lookups
#' @return new_am with the flags carried over
.ai_isa_carry_context_flags <- function(old_am, new_am, isa = NULL) {
  if (!is.list(old_am) || !length(old_am) || !is.list(new_am)) return(new_am)
  id_to_name <- character(0)
  for (tbl in isa) {
    if (is.data.frame(tbl) && all(c("ID", "Name") %in% names(tbl))) {
      id_to_name <- c(id_to_name, stats::setNames(as.character(tbl$Name), as.character(tbl$ID)))
    }
  }
  as_name <- function(x) ifelse(x %in% names(id_to_name), id_to_name[x], x)
  for (k in intersect(names(old_am), names(new_am))) {
    om <- old_am[[k]]; nm <- new_am[[k]]
    if (!is.matrix(om) || !is.matrix(nm) || is.null(dimnames(om)) || is.null(dimnames(nm))) next
    hits <- which(!is.na(om) & grepl(":", om), arr.ind = TRUE)
    for (h in seq_len(nrow(hits))) {
      cell <- om[hits[h, 1], hits[h, 2]]
      if (!isTRUE(parse_connection_value(cell)$context_dependent)) next
      r <- as_name(rownames(om)[hits[h, 1]]); c <- as_name(colnames(om)[hits[h, 2]])
      if (!(r %in% rownames(nm)) || !(c %in% colnames(nm))) next
      v <- nm[r, c]
      if (!is.na(v) && nzchar(v)) nm[r, c] <- set_connection_context_flag(v, TRUE)
    }
    new_am[[k]] <- nm
  }
  new_am
}

#' Merge the assistant's changes since it loaded the project into the project
#'
#' `base` is the assistant's state when it loaded the project
#' (rv$recovered_snapshot). Elements are matched by name within a category:
#' names added since then become new rows with a fresh ID, removed names leave
#' the table (with their matrix rows/columns and Linked-to references), and a
#' changed description updates that cell. Rows the assistant never saw and all
#' columns it does not own (Type, Stakeholder, Importance, Trend, Mechanism,
#' Linked-to, ...) are kept. Connection cells that differ from `base` are
#' written by ID and flagged user-edited so Standard Entry's rebuild from the
#' Linked-to columns keeps them.
#'
#' @return the updated project, or NULL when the project cannot be merged into
#'   safely (no ID/Name columns, duplicate names, name-keyed matrices); the
#'   caller then falls back to the full rewrite.
merge_into_project <- function(rv, current_data, base) {
  isa <- current_data$data$isa_data
  if (is.null(isa)) return(NULL)
  cur <- shiny::isolate(recovery_snapshot(rv))

  col_of <- function(df, cands) { hit <- intersect(cands, names(df)); if (length(hit)) hit[1] else NULL }
  names_of <- function(lst) vapply(lst, function(x) as.character(x$name %||% "")[1], character(1))
  descs_of <- function(lst) vapply(lst, function(x) as.character(x$description %||% "")[1], character(1))

  removed_ids <- character(0)
  tables <- list()
  for (cat in names(AI_ISA_PROJECT_TABLES)) {
    key <- AI_ISA_PROJECT_TABLES[[cat]]$key
    df <- isa[[key]]
    bn <- names_of(base$elements[[cat]]); cn <- names_of(cur$elements[[cat]])
    if (anyDuplicated(bn) || anyDuplicated(cn)) return(NULL)
    if (!is.data.frame(df)) {
      if (!length(cn)) next
      df <- data.frame(ID = character(), Name = character(), Description = character(),
                       stringsAsFactors = FALSE)
    }
    id_col <- col_of(df, c("ID", "id")); nm_col <- col_of(df, c("Name", "name"))
    if (nrow(df) > 0 && is.null(nm_col)) return(NULL)
    if (is.null(id_col)) {
      # a table saved without IDs (older assistant responses): number its rows
      id_col <- if ("name" %in% names(df)) "id" else "ID"
      df[[id_col]] <- if (nrow(df)) paste0(ELEMENT_ID_PREFIX[[cat]], sprintf("%03d", seq_len(nrow(df)))) else character()
      df <- df[, c(id_col, setdiff(names(df), id_col)), drop = FALSE]
    }
    if (is.null(nm_col)) { nm_col <- "Name"; df$Name <- character(nrow(df)) }
    ds_col <- col_of(df, c("Description", "description"))
    rows_nm <- as.character(df[[nm_col]])
    if (anyDuplicated(rows_nm[rows_nm %in% cn])) return(NULL)
    # matrix labels -> ID, for every row the project had (removed ones included)
    orig_ids <- as.character(df[[id_col]])
    label_map <- c(setNames(orig_ids, orig_ids), setNames(orig_ids, rows_nm))

    # removed in the assistant
    gone <- which(rows_nm %in% setdiff(bn, cn))
    if (length(gone)) {
      removed_ids <- c(removed_ids, as.character(df[[id_col]][gone]))
      df <- df[-gone, , drop = FALSE]
      rows_nm <- as.character(df[[nm_col]])
    }
    # description changed in the assistant
    if (!is.null(ds_col)) {
      bd <- setNames(descs_of(base$elements[[cat]]), bn)
      cd <- setNames(descs_of(cur$elements[[cat]]), cn)
      for (n in intersect(bn, cn)) {
        if (!identical(bd[[n]], cd[[n]]) && n %in% rows_nm) df[[ds_col]][rows_nm == n] <- cd[[n]]
      }
    }
    # added in the assistant (a name Standard Entry added meanwhile is kept as is)
    new_nm <- setdiff(setdiff(cn, bn), rows_nm)
    if (length(new_nm)) {
      pre <- ELEMENT_ID_PREFIX[[cat]]
      nums <- suppressWarnings(as.integer(sub(paste0("^", pre), "", as.character(df[[id_col]]))))
      nxt <- max(c(0L, nums[!is.na(nums)]))
      cd <- setNames(descs_of(cur$elements[[cat]]), cn)
      add <- as.data.frame(lapply(df, function(col) rep(if (is.numeric(col)) NA else "", length(new_nm))),
                           stringsAsFactors = FALSE)
      if (ncol(add) == 0) add <- data.frame(row.names = seq_along(new_nm))
      add[[id_col]] <- paste0(pre, sprintf("%03d", nxt + seq_along(new_nm)))
      add[[nm_col]] <- new_nm
      if (!is.null(ds_col)) add[[ds_col]] <- unname(cd[new_nm])
      df <- rbind(df, add[, names(df), drop = FALSE])
    }
    rownames(df) <- NULL
    isa[[key]] <- df
    ids_now <- as.character(df[[id_col]])
    label_map <- c(label_map, setNames(ids_now, as.character(df[[nm_col]])))
    label_map <- label_map[!duplicated(names(label_map))]
    label_map <- c(label_map, setNames(ids_now, ids_now))
    label_map <- label_map[!duplicated(names(label_map))]
    tables[[cat]] <- list(ids = ids_now, names = as.character(df[[nm_col]]), labels = label_map)
  }

  # Linked-to references and loop connections of removed elements
  if (length(removed_ids)) {
    strip <- function(s) {
      seg <- parse_linked(s)
      serialize_linked(seg[!(trimws(sub(":.*$", "", seg)) %in% removed_ids)])
    }
    for (cat in names(AI_ISA_PROJECT_TABLES)) {
      key <- AI_ISA_PROJECT_TABLES[[cat]]$key
      df <- isa[[key]]
      if (!is.data.frame(df) || nrow(df) == 0) next
      for (lc in grep("^Linked", names(df), value = TRUE)) {
        df[[lc]] <- vapply(df[[lc]], strip, character(1), USE.NAMES = FALSE)
      }
      isa[[key]] <- df
    }
    lc <- isa$loop_connections
    if (is.data.frame(lc) && nrow(lc) > 0) {
      bad <- Reduce(`|`, lapply(intersect(c("DriverID", "GBID", "ElementID"), names(lc)),
                                function(col) as.character(lc[[col]]) %in% removed_ids),
                    rep(FALSE, nrow(lc)))
      isa$loop_connections <- lc[!bad, , drop = FALSE]
    }
  }

  # Matrices follow their element tables, row for row, in table order (the
  # diagram reads cells by position).
  pref_cat <- setNames(names(AI_ISA_PROJECT_TABLES),
                       vapply(AI_ISA_PROJECT_TABLES, `[[`, "", "prefix"))
  ids_for <- function(prefix) {
    cat <- pref_cat[[prefix]]
    if (!is.null(tables[[cat]])) return(tables[[cat]]$ids)
    df <- isa[[AI_ISA_PROJECT_TABLES[[cat]]$key]]
    if (!is.data.frame(df) || nrow(df) == 0) return(character(0))
    as.character(df[[col_of(df, c("ID", "id"))]])
  }
  # Matrices keyed by element name (Excel import, some load paths) are
  # re-keyed by ID first; one with labels that match no element is left to the
  # full rewrite.
  to_ids <- function(labels, prefix) {
    t <- tables[[pref_cat[[prefix]]]]
    if (is.null(t)) return(labels)                  # category untouched: labels kept
    hit <- t$labels[labels]
    if (anyNA(hit) || anyDuplicated(hit)) return(NULL)
    unname(hit)
  }
  relabel <- function(m, parts) {
    if (!is.matrix(m) || length(m) == 0) return(m)
    if (is.null(rownames(m)) || is.null(colnames(m))) return(NULL)
    r <- to_ids(rownames(m), parts[1]); c <- to_ids(colnames(m), parts[2])
    if (is.null(r) || is.null(c)) return(NULL)
    dimnames(m) <- list(r, c); m
  }
  am <- isa$adjacency_matrices %||% list()
  ue <- isa$user_edited_matrices %||% list()
  for (k in names(am)) {
    parts <- strsplit(k, "_", fixed = TRUE)[[1]]
    m <- am[[k]]
    if (length(parts) != 2 || !all(parts %in% names(pref_cat)) || !is.matrix(m)) next
    m <- relabel(m, parts)
    if (is.null(m)) return(NULL)
    u <- if (is.matrix(ue[[k]])) relabel(ue[[k]], parts) else NULL
    rows <- ids_for(parts[1]); cols <- ids_for(parts[2])
    am[[k]] <- .ai_isa_align_matrix(m, rows, cols, "")
    ue[[k]] <- .ai_isa_align_matrix(u, rows, cols, FALSE)
  }

  # Connection cells that changed in the assistant
  bcells <- .ai_isa_connection_cells(base$elements, base$suggested, base$approved)
  ccells <- .ai_isa_connection_cells(cur$elements, cur$suggested, cur$approved)
  keys <- union(names(bcells), names(ccells))
  for (key in keys) {
    newv <- if (key %in% names(ccells)) ccells[[key]] else ""
    oldv <- if (key %in% names(bcells)) bcells[[key]] else ""
    if (identical(newv, oldv)) next
    p <- strsplit(key, "|", fixed = TRUE)[[1]]
    mk <- p[1]; parts <- strsplit(mk, "_", fixed = TRUE)[[1]]
    if (length(parts) != 2 || !all(parts %in% names(pref_cat))) next
    tf <- tables[[pref_cat[[parts[1]]]]]; tt <- tables[[pref_cat[[parts[2]]]]]
    sid <- tf$ids[match(p[2], tf$names)]; tid <- tt$ids[match(p[3], tt$names)]
    if (length(sid) != 1 || length(tid) != 1 || is.na(sid) || is.na(tid)) next
    if (!is.matrix(am[[mk]])) {
      am[[mk]] <- .ai_isa_align_matrix(NULL, ids_for(parts[1]), ids_for(parts[2]), "")
      ue[[mk]] <- .ai_isa_align_matrix(NULL, ids_for(parts[1]), ids_for(parts[2]), FALSE)
    }
    # A link new to the assistant does not replace one the project already has
    # (set in Standard Entry after the assistant loaded the project).
    have <- am[[mk]][sid, tid]
    if (!nzchar(oldv) && !is.na(have) && nzchar(have)) next
    am[[mk]][sid, tid] <- .ai_isa_keep_context_flag(have, newv)
    ue[[mk]][sid, tid] <- TRUE
  }
  isa$adjacency_matrices <- am
  isa$user_edited_matrices <- ue
  # A project that keeps the assistant's connection list gets it updated. A
  # Standard Entry project keeps its links in the matrices only, so the next
  # load converts them again and sees links added in Standard Entry.
  if (!is.null(isa$connections)) {
    isa$connections <- list(suggested = cur$suggested, approved = cur$approved)
  }

  current_data$data$isa_data <- isa
  current_data$last_modified <- Sys.time()
  current_data
}

#' Point each connection's from_index/to_index at its element by name
#'
#' Connections store positions into the assistant's element lists. A project
#' reloaded into the assistant lists its elements in table order, which can
#' differ from the order the connections were made in (rows added in Standard
#' Entry, new rows appended by a merge save). Connections whose element is not
#' found keep their indices.
reindex_connections <- function(connections, elements) {
  lapply(connections, function(cn) {
    for (side in c("from", "to")) {
      cat <- cn[[paste0(side, "_type")]] %||% cn[[paste0(side, "_category")]]
      nm <- cn[[paste0(side, "_name")]] %||% cn[[side]]
      if (is.null(cat) || is.null(nm) || !(cat %in% names(elements))) next
      i <- match(as.character(nm)[1], vapply(elements[[cat]], function(x) as.character(x$name %||% "")[1], character(1)))
      if (!is.na(i)) cn[[paste0(side, "_index")]] <- i
    }
    cn
  })
}

#' After a Save is written: the saved state is the base of the next Save
#'
#' Also after the first Save of a model built in the assistant: the project
#' then holds the assistant's model, and a later Save merges into it, keeping
#' what Standard Entry added since (Stakeholder, Importance, new rows, ...).
advance_recovery_base <- function(rv) {
  rv$recovered_snapshot <- recovery_snapshot(rv)
  invisible(NULL)
}

#' Copy the assistant's regional sea and ecosystem type to the project
#' metadata, without blanking a value the assistant does not have
set_project_context_metadata <- function(current_data, context) {
  for (f in c("regional_sea", "ecosystem_type")) {
    v <- context[[f]]
    if (!is.null(v) && length(v) == 1 && !is.na(v) && nzchar(v)) current_data$data$metadata[[f]] <- v
  }
  current_data
}

#' Add suggestions still waiting for review back after a reload
#'
#' A reload of an untouched assistant rebuilds its connections from the
#' project, which holds only approved links. Pending suggestions are added
#' back (unapproved), re-pointed at their elements by name, when both elements
#' are still there and the reloaded list has no connection between them.
carry_pending_suggestions <- function(suggested, pending, elements) {
  nm <- function(cat) vapply(elements[[cat]], function(x) as.character(x$name %||% "")[1], character(1))
  key <- function(cn) paste(cn$from_type %||% "", cn$from_name %||% cn$from %||% "",
                            cn$to_type %||% "", cn$to_name %||% cn$to %||% "", sep = "|")
  have <- vapply(suggested, key, character(1))
  for (cn in reindex_connections(pending, elements)) {
    ft <- cn$from_type %||% ""; tt <- cn$to_type %||% ""
    if (!(ft %in% names(elements)) || !(tt %in% names(elements))) next
    if (!((cn$from_name %||% "") %in% nm(ft)) || !((cn$to_name %||% "") %in% nm(tt))) next
    k <- key(cn)
    if (k %in% have) next
    suggested <- c(suggested, list(cn)); have <- c(have, k)
  }
  suggested
}

#' Does the project already hold exactly what the assistant holds?
#'
#' TRUE when every category has the same element names in the same order and
#' the project's matrices have the same links (by element name, same sign) as
#' the assistant's approved connections. The assistant then skips the reload
#' after its own Save: rebuilding its lists would renumber the rows, and the
#' review panel's approvals and rejections are row numbers. Descriptions,
#' strength and confidence are not compared; a later assistant Save writes only
#' what changed in the assistant, so a newer value in the project is kept.
project_matches_assistant <- function(isa, rv) {
  if (is.null(isa)) return(FALSE)
  elements <- rv$elements
  id2name <- character(0)
  for (cat in names(AI_ISA_PROJECT_TABLES)) {
    df <- isa[[AI_ISA_PROJECT_TABLES[[cat]]$key]]
    proj <- character(0)
    if (is.data.frame(df) && nrow(df)) {
      nm_col <- intersect(c("Name", "name"), names(df))[1]
      id_col <- intersect(c("ID", "id"), names(df))[1]
      if (is.na(nm_col)) return(FALSE)
      proj <- as.character(df[[nm_col]])
      if (!is.na(id_col)) id2name[as.character(df[[id_col]])] <- proj
    }
    mine <- vapply(elements[[cat]] %||% list(), function(x) as.character(x$name %||% "")[1], character(1))
    if (!identical(unname(proj), unname(mine))) return(FALSE)
  }
  sign_of <- function(v) substr(trimws(as.character(v)), 1, 1)
  want <- .ai_isa_connection_cells(elements, rv$suggested_connections, rv$approved_connections)
  want <- setNames(sign_of(want), names(want))
  have <- character(0)
  # only the matrices the assistant builds (not e.g. within-category p_p, s_s)
  own <- names(build_adjacency_matrices(elements, list(), list()))
  for (k in intersect(names(isa$adjacency_matrices %||% list()), own)) {
    x <- isa$adjacency_matrices[[k]]
    if (!is.matrix(x) || length(x) == 0) next
    lab <- function(v) ifelse(v %in% names(id2name), id2name[v], v)
    idx <- which(!is.na(x) & nzchar(trimws(x)), arr.ind = TRUE)
    for (i in seq_len(nrow(idx))) {
      have[paste(k, lab(rownames(x)[idx[i, 1]]), lab(colnames(x)[idx[i, 2]]), sep = "|")] <-
        sign_of(x[idx[i, 1], idx[i, 2]])
    }
  }
  length(want) == length(have) && setequal(names(want), names(have)) &&
    identical(unname(want[sort(names(want))]), unname(have[sort(names(have))]))
}
