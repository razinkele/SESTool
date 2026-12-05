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
      name = sapply(elements$responses, function(x) x$name),
      description = sapply(elements$responses, function(x) x$description %||% ""),
      indicator = ""
      
    )
  } else {
    data.frame(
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
    # Build matrices from approved connections
    current_data$data$isa_data$adjacency_matrices <- build_adjacency_matrices(
      rv$elements,
      rv$suggested_connections,
      rv$approved_connections,
      CONFIDENCE_DEFAULT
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
