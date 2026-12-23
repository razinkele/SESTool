# functions/ai_isa_matrices.R
# Adjacency matrices from AI-assistant connections, and the load-time repair
# of projects saved from an AI-assistant template before PR #129.
#
# Moved from modules/ai_isa/data_persistence.R (2026-12-23): app.R sources the
# modules into the app's own environment, a child of the global one, so
# normalize_json_project_data() (functions/data_structure.R, global) never
# found the repair and it never ran in the live app. global.R sources this
# file into the global environment; the assistant still finds these through
# its parent environment.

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
#' Acts only when a legacy template matrix has data, cannot be read as an
#' older Standard Entry matrix (source elements as rows; those are converted
#' by migrate_legacy_matrices()), its forward matrix is empty or missing, and
#' a connection list was saved; anything else is returned unchanged.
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
  # An older Standard Entry matrix under the same name (a_d holding Drivers x
  # Activities links, rows = source elements) is converted on load by
  # migrate_legacy_matrices() and must not be rebuilt from a connection list
  # that later edits may have outdated. The template bug wrote its matrices
  # the other way round (rows = target elements), which cannot be placed.
  placeable <- function(l) {
    cats <- matrix_key_categories()[[AI_ISA_LEGACY_TEMPLATE_MATRIX[[l]]]]
    !is.null(cats) && !is.null(rekey_matrix_to_ids(mats[[l]], .element_key_map(isa, cats[1]),
                                                   .element_key_map(isa, cats[2])))
  }
  legacy <- names(AI_ISA_LEGACY_TEMPLATE_MATRIX)
  hit <- legacy[vapply(legacy, function(l) {
    filled(mats[[l]]) && !filled(mats[[AI_ISA_LEGACY_TEMPLATE_MATRIX[[l]]]]) && !placeable(l)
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
