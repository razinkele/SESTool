# functions/isa_form_builders.R
# Extracted from modules/isa_data_entry_module.R
# Reusable form builders and entry collection helpers for ISA DAPSI(W)R(M) elements

# ============================================================================
# ELEMENT ENTRY FORM PANEL BUILDERS
# ============================================================================

#' Build a dynamic ISA entry panel for insertUI
#'
#' Each element type (GB, ES, MPF, P, A, D) follows the same structure:
#' a styled div with two fluidRows of form inputs and a remove button.
#'
#' @param ns Shiny namespace function
#' @param prefix Short prefix for input IDs (e.g. "gb", "es", "mpf", "p", "a", "d")
#' @param current_id Numeric counter for this entry
#' @param fields List of field definitions. Each is a list with:
#'   \itemize{
#'     \item \code{id} - suffix for the input ID (appended to prefix)
#'     \item \code{type} - "text" or "select"
#'     \item \code{label} - translated label string
#'     \item \code{width} - column width (1-12)
#'     \item \code{choices} - (for select) vector of choices
#'     \item \code{placeholder} - (for text) placeholder string
#'   }
#' @param i18n Translation object (used for remove button label)
#' @return A shiny div tag suitable for insertUI
build_entry_panel_ui <- function(ns, prefix, current_id, fields, i18n) {
  # Split fields into two rows roughly evenly
  # First row: first 3 fields, Second row: remaining fields + remove button
  row1_fields <- fields[seq_len(min(3, length(fields)))]
  row2_fields <- if (length(fields) > 3) fields[4:length(fields)] else list()

  build_field <- function(field) {
    input_id <- ns(paste0(prefix, "_", field$id, "_", current_id))
    if (identical(field$type, "select")) {
      if (isTRUE(field$create)) {
        # WS-9a: picklist that also accepts free text
        return(column(field$width, selectizeInput(input_id, field$label, choices = field$choices,
                                                  options = list(create = TRUE, placeholder = ""))))
      }
      if (isTRUE(field$multiple)) {
        # Multi-select forward link (N:M): an element can pick many targets in
        # one panel. Drop the leading "" placeholder — an empty selection (no
        # picks) already means "no link", so a blank option is meaningless here.
        choices <- field$choices[nzchar(field$choices)]
        column(field$width,
               selectInput(input_id, field$label, choices = choices, multiple = TRUE))
      } else {
        column(field$width, selectInput(input_id, field$label, choices = field$choices))
      }
    } else {
      column(field$width, textInput(input_id, field$label,
                                     placeholder = if (!is.null(field$placeholder)) field$placeholder else ""))
    }
  }

  row1_cols <- lapply(row1_fields, build_field)
  row2_cols <- lapply(row2_fields, build_field)

  # Calculate remaining width for remove button in row 2
  used_width <- sum(sapply(row2_fields, function(f) f$width))
  remove_width <- max(1, 12 - used_width)

  row2_cols[[length(row2_cols) + 1]] <- column(
    remove_width,
    actionButton(
      ns(paste0(prefix, "_remove_", current_id)),
      i18n$t("common.buttons.remove"),
      class = "btn-danger btn-sm"
    )
  )

  # WS-4: indicator row for the six element prefixes only (not Responses).
  element_key <- if (exists("ISA_PREFIX_ELEMENT_KEY")) unname(ISA_PREFIX_ELEMENT_KEY[prefix]) else NA_character_
  row3 <- NULL
  if (length(element_key) == 1 && !is.na(element_key)) {
    row3 <- tagList(
      do.call(fluidRow, lapply(isa_indicator_fields(i18n, element_key), build_field)),
      fluidRow(column(12,
        uiOutput(ns(paste0(prefix, "_regbadge_", current_id))),
        tags$small(class = "text-muted", i18n$t("modules.indicator_registry.picker_help")),
        tags$br(), tags$small(class = "text-muted", i18n$t("modules.indicator_registry.policy_target_help"))
      ))
    )
  }

  div(
    id = ns(paste0(prefix, "_panel_", current_id)),
    class = "isa-entry-panel",
    style = "background-color: #ffffff !important; border: 1px solid #dee2e6 !important; border-radius: 8px; padding: 20px; margin-bottom: 15px;",
    do.call(fluidRow, row1_cols),
    do.call(fluidRow, row2_cols),
    row3
  )
}

#' Indicator fields shown as the third row of every element entry panel (WS-4)
isa_indicator_fields <- function(i18n, element_key) {
  list(
    list(id = "registry", type = "select", width = 3,
         label = i18n$t("modules.indicator_registry.picker_label"),
         choices = indicator_picker_choices(element_key, i18n)),
    list(id = "indicator", type = "text", width = 3, label = i18n$t("modules.indicator_registry.field_indicator")),
    list(id = "indunit", type = "text", width = 2, label = i18n$t("modules.indicator_registry.field_unit")),
    list(id = "datasource", type = "text", width = 2, label = i18n$t("modules.indicator_registry.field_data_source")),
    # i18n-ref: modules.indicator_registry.policy_target.kmgbf_30x30
    # i18n-ref: modules.indicator_registry.policy_target.eu_nrr
    # i18n-ref: modules.indicator_registry.policy_target.msfd_ges_d1
    # i18n-ref: modules.indicator_registry.policy_target.msfd_ges_d6
    # i18n-ref: modules.indicator_registry.policy_target.national_mpa_pct
    list(id = "policytarget", type = "select", create = TRUE, width = 2,
         label = i18n$t("modules.indicator_registry.field_policy_target"),
         choices = c(stats::setNames("", ""), stats::setNames(WP5_POLICY_TARGETS, vapply(WP5_POLICY_TARGETS,
           function(t) i18n$t(paste0("modules.indicator_registry.policy_target.", t)), character(1)))))
  )
}

#' Register a remove-button observer for an ISA entry panel
#'
#' Removes the DOM panel and, if `isa_data` + `data_key` + `id_prefix` are
#' supplied, also deletes the matching row from the stored data.frame and
#' invokes the optional `on_remove` callback (e.g. for sync-to-project_data).
#' Without those arguments the function falls back to DOM-only removal
#' for backward compatibility with callers that don't yet persist.
#'
#' @param input Shiny input object
#' @param ns Shiny namespace function
#' @param prefix Element prefix (e.g. "gb", "es")
#' @param current_id Entry ID (numeric, matches the panel suffix)
#' @param i18n Translation object
#' @param isa_data Optional reactiveValues containing the stored data.frame
#' @param data_key Optional character — slot name in `isa_data` (e.g. "goods_benefits")
#' @param id_prefix Optional character — ELEMENT_ID_PREFIX value (e.g. "GB")
#' @param on_remove Optional function — called after row deletion (e.g. sync_to_project_data)
register_remove_observer <- function(input, ns, prefix, current_id, i18n,
                                     isa_data = NULL, data_key = NULL,
                                     id_prefix = NULL, on_remove = NULL) {
  observeEvent(input[[paste0(prefix, "_remove_", current_id)]], {
    removeUI(selector = paste0("#", ns(paste0(prefix, "_panel_", current_id))))

    # Drop the stable id from the ordered panel-id tracker (the single source of
    # truth for collection) so the survivor set no longer references it. Keeps
    # survivors' IDs stable — no positional renumber (fixes #2/#3/#4).
    if (!is.null(isa_data)) {
      tracker <- paste0(prefix, "_panel_ids")
      isa_data[[tracker]] <- setdiff(isa_data[[tracker]], current_id)
    }

    # If the row was already committed via Save Exercise, delete it from the
    # stored data.frame so the row doesn't ghost back on next render. current_id
    # is already the stable element ID (e.g. "ES001"), so match on it directly.
    if (!is.null(isa_data) && !is.null(data_key) && !is.null(id_prefix)) {
      df <- isa_data[[data_key]]
      if (is.data.frame(df) && nrow(df) > 0) {
        id_col <- if ("ID" %in% names(df)) "ID" else if ("id" %in% names(df)) "id" else NULL
        if (!is.null(id_col)) {
          isa_data[[data_key]] <- df[df[[id_col]] != current_id, , drop = FALSE]
        }
      }
    }

    # Drop the element's row/column from every adjacency + user_edited matrix
    # (review 2026-10-07 N5): the CLD builder maps matrix positions onto the
    # element frame by index, so a frame one row shorter than its matrix
    # re-wires surviving edges to the wrong neighbours.
    if (!is.null(isa_data)) {
      pr <- prune_element_from_matrices(isa_data$adjacency_matrices,
                                        isa_data$user_edited_matrices, current_id)
      isa_data$adjacency_matrices   <- pr$am
      isa_data$user_edited_matrices <- pr$ue
    }

    if (is.function(on_remove)) on_remove()

    showNotification(i18n$t("modules.isa.data_entry.common.entry_removed"), type = "message", duration = 2)
  }, ignoreInit = TRUE, once = TRUE)
}

# ============================================================================
# FIELD DEFINITIONS PER ELEMENT TYPE
# ============================================================================

#' Get field definitions for Goods & Benefits entry form
#' @param i18n Translation object
#' @return List of field definitions
isa_fields_gb <- function(i18n) {
  list(
    list(id = "name", type = "text", label = i18n$t("common.labels.name"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.eg_fish_catch")),
    list(id = "type", type = "select", label = i18n$t("common.labels.type"),
         width = 3, choices = c("Provisioning", "Regulating", "Cultural", "Supporting")),
    list(id = "desc", type = "text", label = i18n$t("common.labels.description"),
         width = 6),
    list(id = "stakeholder", type = "text", label = i18n$t("modules.isa.data_entry.common.stakeholder"),
         width = 3),
    list(id = "importance", type = "select", label = i18n$t("modules.isa.data_entry.common.importance"),
         width = 3, choices = c("High", "Medium", "Low")),
    list(id = "trend", type = "select", label = i18n$t("modules.isa.data_entry.common.trend"),
         width = 3, choices = c("Increasing", "Stable", "Decreasing", "Unknown"))
  )
}

#' Get field definitions for Ecosystem Services entry form
#' @param i18n Translation object
#' @param linked_choices Character vector of linked GB choices
#' @return List of field definitions
isa_fields_es <- function(i18n, linked_choices) {
  list(
    list(id = "name", type = "text", label = i18n$t("common.labels.name"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.eg_fish_production")),
    list(id = "type", type = "select", label = i18n$t("common.labels.es_type"),
         width = 3, choices = c("Provisioning", "Regulating", "Cultural", "Supporting")),
    list(id = "desc", type = "text", label = i18n$t("common.labels.description"),
         width = 6),
    list(id = "linkedgb", type = "select", label = i18n$t("modules.isa.data_entry.common.linked_to_gb"),
         width = 3, choices = linked_choices, multiple = TRUE),
    list(id = "mechanism", type = "text", label = i18n$t("modules.isa.data_entry.common.mechanism"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.mechanism_hint_es")),
    list(id = "confidence", type = "select", label = i18n$t("modules.isa.data_entry.common.confidence"),
         width = 4, choices = c("High", "Medium", "Low"))
  )
}

#' Get field definitions for Marine Processes entry form
#' @param i18n Translation object
#' @param linked_choices Character vector of linked ES choices
#' @return List of field definitions
isa_fields_mpf <- function(i18n, linked_choices) {
  list(
    list(id = "name", type = "text", label = i18n$t("common.labels.name"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.eg_primary_production")),
    list(id = "type", type = "select", label = i18n$t("common.labels.process_type"),
         width = 3, choices = c("Biological", "Chemical", "Physical", "Ecological")),
    list(id = "desc", type = "text", label = i18n$t("common.labels.description"),
         width = 6),
    list(id = "linkedes", type = "select", label = i18n$t("modules.isa.data_entry.common.linked_to_es"),
         width = 3, choices = linked_choices, multiple = TRUE),
    list(id = "mechanism", type = "text", label = i18n$t("modules.isa.data_entry.common.mechanism"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.mechanism_hint_mpf")),
    list(id = "spatial", type = "text", label = i18n$t("modules.isa.data_entry.common.spatial_scale"),
         width = 4)
  )
}

#' Get field definitions for Pressures entry form
#' @param i18n Translation object
#' @param linked_choices Character vector of linked MPF choices
#' @return List of field definitions
isa_fields_p <- function(i18n, linked_choices) {
  list(
    list(id = "name", type = "text", label = i18n$t("common.labels.name"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.eg_nutrient_enrichment")),
    list(id = "type", type = "select", label = i18n$t("common.labels.pressure_type"),
         width = 3, choices = c("Physical", "Chemical", "Biological", "Multiple")),
    list(id = "desc", type = "text", label = i18n$t("common.labels.description"),
         width = 6),
    list(id = "linkedmpf", type = "select", label = i18n$t("modules.isa.data_entry.common.linked_to_mpf"),
         width = 3, choices = linked_choices, multiple = TRUE),
    list(id = "intensity", type = "select", label = i18n$t("modules.isa.data_entry.common.intensity"),
         width = 3, choices = c("High", "Medium", "Low", "Unknown")),
    list(id = "spatial", type = "text", label = i18n$t("modules.isa.data_entry.common.spatial"),
         width = 2),
    list(id = "temporal", type = "text", label = i18n$t("modules.isa.data_entry.common.temporal"),
         width = 2)
  )
}

#' Get field definitions for Activities entry form
#' @param i18n Translation object
#' @param linked_choices Character vector of linked Pressure choices
#' @return List of field definitions
isa_fields_a <- function(i18n, linked_choices) {
  list(
    list(id = "name", type = "text", label = i18n$t("common.labels.name"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.eg_commercial_fishing")),
    list(id = "sector", type = "select", label = i18n$t("modules.isa.data_entry.common.sector"),
         width = 3, choices = c("Fisheries", "Aquaculture", "Tourism", "Shipping", "Energy", "Mining", "Other")),
    list(id = "desc", type = "text", label = i18n$t("common.labels.description"),
         width = 6),
    list(id = "linkedp", type = "select", label = i18n$t("modules.isa.data_entry.common.linked_to_pressure"),
         width = 3, choices = linked_choices, multiple = TRUE),
    list(id = "scale", type = "select", label = i18n$t("modules.isa.data_entry.common.scale"),
         width = 3, choices = c("Local", "Regional", "National", "International")),
    list(id = "frequency", type = "select", label = i18n$t("modules.isa.data_entry.common.frequency"),
         width = 4, choices = c("Continuous", "Seasonal", "Occasional", "One-time"))
  )
}

#' Get field definitions for Drivers entry form
#' @param i18n Translation object
#' @param linked_choices Character vector of linked Activity choices
#' @return List of field definitions
isa_fields_d <- function(i18n, linked_choices) {
  list(
    list(id = "name", type = "text", label = i18n$t("common.labels.name"),
         width = 3, placeholder = i18n$t("modules.isa.data_entry.common.eg_economic_growth")),
    list(id = "type", type = "select", label = i18n$t("common.labels.driver_type"),
         width = 3, choices = c("Economic", "Social", "Technological", "Political", "Environmental", "Demographic")),
    list(id = "desc", type = "text", label = i18n$t("common.labels.description"),
         width = 6),
    list(id = "linkeda", type = "select", label = i18n$t("modules.isa.data_entry.common.linked_to_activity"),
         width = 3, choices = linked_choices, multiple = TRUE),
    list(id = "trend", type = "select", label = i18n$t("modules.isa.data_entry.common.trend"),
         width = 3, choices = c("Increasing", "Stable", "Decreasing", "Cyclical", "Uncertain")),
    list(id = "control", type = "select", label = i18n$t("modules.isa.data_entry.common.controllability"),
         width = 4, choices = c("High", "Medium", "Low", "None"))
  )
}

# ============================================================================
# DATA LOADING HELPERS
# ============================================================================

#' Load saved ISA data from a project into module reactive values
#'
#' Transfers element data frames and counters from a saved project structure
#' into the module's reactiveValues, logging each step.
#'
#' @param isa_data Module reactiveValues to populate
#' @param isa_saved Saved ISA data list from project$data$isa_data
#' @return Invisible NULL; modifies isa_data by side effect
load_isa_elements_from_saved <- function(isa_data, isa_saved) {
  # Map of element key -> (counter field, display label)
  element_map <- list(
    drivers            = list(counter = "d_counter",   label = "drivers"),
    activities         = list(counter = "a_counter",   label = "activities"),
    pressures          = list(counter = "p_counter",   label = "pressures"),
    marine_processes   = list(counter = "mpf_counter", label = "marine processes"),
    ecosystem_services = list(counter = "es_counter",  label = "ecosystem services"),
    goods_benefits     = list(counter = "gb_counter",  label = "goods/benefits")
  )

  for (key in names(element_map)) {
    saved_df <- isa_saved[[key]]
    if (is.data.frame(saved_df) && nrow(saved_df) > 0) {
      # Normalize column names to lowercase for consistency
      names(saved_df) <- tolower(names(saved_df))
      debug_log(sprintf("Loading %d %s", nrow(saved_df), element_map[[key]]$label), "ISA Module")
      isa_data[[key]] <- saved_df
      isa_data[[element_map[[key]]$counter]] <- nrow(saved_df)
    }
  }

  # Load adjacency matrices if they exist
  if (!is.null(isa_saved$adjacency_matrices)) {
    debug_log("Loading adjacency matrices", "ISA Module")
    isa_data$adjacency_matrices <- isa_saved$adjacency_matrices

    n_connections <- 0
    for (matrix_name in names(isa_saved$adjacency_matrices)) {
      mat <- isa_saved$adjacency_matrices[[matrix_name]]
      if (!is.null(mat) && is.matrix(mat)) {
        n_connections <- n_connections + sum(mat != "", na.rm = TRUE)
      }
    }
    debug_log(sprintf("Loaded %d connections from adjacency matrices", n_connections), "ISA Module")
  }

  # Load loop connections (Exercise 6) if they exist — added in v1.13.0 alongside
  # the project_data round-trip fix.
  if (is.data.frame(isa_saved$loop_connections) && nrow(isa_saved$loop_connections) > 0) {
    debug_log(sprintf("Loading %d loop connections", nrow(isa_saved$loop_connections)), "ISA Module")
    isa_data$loop_connections <- isa_saved$loop_connections
  }

  # Load case_info (Exercise 0) if present
  if (!is.null(isa_saved$case_info) && length(isa_saved$case_info) > 0) {
    debug_log("Loading Exercise 0 case info", "ISA Module")
    isa_data$case_info <- isa_saved$case_info
  }

  invisible(NULL)
}

# ============================================================================
# ENTRY COLLECTION HELPERS
# ============================================================================

#' Panel ids that have a live form panel in this session
#'
#' A panel id is "live" when its name input exists (non-NULL). Elements adopted
#' from a project load / import have panel ids but NO form panels (apply_saved_isa
#' never inserts UI for them), so their name input is NULL. Collectors skip
#' those ids; the save handlers must therefore carry the loaded rows over by ID
#' instead of replacing the whole category (review 2026-10-07 N1).
#'
#' @param input Shiny input object
#' @param prefix Element prefix (e.g. "gb", "es", "mpf", "p", "a", "d", "r")
#' @param panel_ids Ordered character vector of stable element IDs
#' @return Character vector: the subset of panel_ids whose name input is non-NULL
live_panel_ids <- function(input, prefix, panel_ids) {
  if (length(panel_ids) == 0) return(character(0))
  is_live <- vapply(panel_ids, function(sid) {
    !is.null(input[[paste0(prefix, "_name_", sid)]])
  }, logical(1))
  as.character(panel_ids[is_live])
}

#' Merge the rows collected from live panels with the rows loaded for this
#' category, so a Save after a project load keeps the loaded elements
#'
#' Pure. Row for each id in \code{panel_ids}, in that order:
#' \itemize{
#'   \item id is live (has a rendered panel): the row comes from \code{collected}
#'     if present; a live panel whose name was blanked is absent from
#'     \code{collected} and is therefore dropped (user cleared it).
#'   \item id is not live (loaded, never rendered): the row is carried over from
#'     \code{existing} by ID, with its columns aligned case-insensitively to the
#'     canonical schema \code{c("ID", col_names)} (loaded frames may arrive
#'     lowercased); missing columns are filled with "".
#' }
#'
#' @param existing data.frame currently held for the category (may be NULL / 0-row,
#'   may have lowercase column names and an \code{id} column)
#' @param collected data.frame returned by a collector (canonical TitleCase
#'   columns, or a 0-column \code{data.frame()} when nothing was collected)
#' @param panel_ids Ordered character vector of stable element IDs (the tracker)
#' @param live_ids Subset of panel_ids with live panels (see live_panel_ids)
#' @param col_names Canonical non-ID column names for this category, in order
#' @return data.frame with columns \code{c("ID", col_names)}, possibly 0 rows
merge_collected_with_existing <- function(existing, collected, panel_ids, live_ids, col_names) {
  canonical <- c("ID", col_names)

  align <- function(df) {
    if (!is.data.frame(df) || nrow(df) == 0) {
      return(as.data.frame(setNames(replicate(length(canonical), character(0), simplify = FALSE),
                                    canonical), stringsAsFactors = FALSE))
    }
    lower_names <- tolower(names(df))
    out <- lapply(canonical, function(cn) {
      hit <- which(lower_names == tolower(cn))
      if (length(hit) == 0) return(rep("", nrow(df)))
      v <- df[[hit[1]]]
      v <- as.character(v)
      v[is.na(v)] <- ""
      v
    })
    names(out) <- canonical
    as.data.frame(out, stringsAsFactors = FALSE)
  }

  ex  <- align(existing)
  col <- align(collected)
  live_ids <- as.character(live_ids)

  rows <- list()
  for (pid in as.character(panel_ids)) {
    src <- if (pid %in% live_ids) col else ex
    hit <- which(src$ID == pid)
    if (length(hit) == 0) next           # live-but-blanked, or loaded id with no row
    row <- src[hit[1], , drop = FALSE]
    # a loaded row may list its links as labels ("A001: Name"); the matrix
    # rebuild compares bare IDs, so a label would count as an unknown ID and
    # its link would be cleared on save
    if (!(pid %in% live_ids)) {
      for (cn in grep("^Linked", canonical, value = TRUE)) row[[cn]] <- linked_select_to_ids(row[[cn]])
    }
    rows[[length(rows) + 1]] <- row
  }
  if (length(rows) == 0) return(ex[0, , drop = FALSE])
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

#' Fill a blank LinkedX cell of carried-over rows from the stored matrix
#'
#' Carried-over (loaded, unrendered) rows may have an empty LinkedX column even
#' though the stored adjacency matrix holds their edges (edges imported from
#' Matrix_* sheets, or a legacy save). rebuild_matrix_from_linked() clears any
#' non-user-edited cell the row does not declare, so re-derive the declaration
#' from the matrix row before rebuilding. Live rows are left untouched: their
#' LinkedX comes from the form and is authoritative.
#'
#' @param df merged element data.frame (canonical columns)
#' @param linked_col e.g. "LinkedA"
#' @param mat the existing SOURCE x TARGET matrix for this transition (or NULL)
#' @param live_ids ids whose LinkedX must not be overridden
#' @return df with blank LinkedX cells of non-live rows filled from the matrix
fill_linked_from_matrix <- function(df, linked_col, mat, live_ids) {
  if (!is.data.frame(df) || nrow(df) == 0 || !is.matrix(mat)) return(df)
  if (!(linked_col %in% names(df))) df[[linked_col]] <- ""
  for (i in seq_len(nrow(df))) {
    pid <- as.character(df$ID[i])
    if (pid %in% live_ids) next
    cur <- df[[linked_col]][i]
    if (!is.null(cur) && !is.na(cur) && nzchar(cur)) next
    df[[linked_col]][i] <- rederive_linked_from_matrix(mat, pid, "row")
  }
  df
}

#' Collect entries from dynamic form inputs for a given element type
#'
#' Reads all dynamically-created inputs for a given prefix/counter and
#' builds a data.frame. Skips removed entries (NULL name) and empty names.
#'
#' @param input Shiny input object
#' @param prefix Element prefix (e.g. "gb", "es", "mpf", "p", "a", "d")
#' @param panel_ids Ordered character vector of stable element IDs (the survivor
#'   set, e.g. isa_data$mpf_panel_ids). Field inputs are suffixed with these IDs
#'   and each row's ID is the panel id itself — never positional.
#' @param id_prefix Element ID prefix from ELEMENT_ID_PREFIX (retained for
#'   signature compatibility; no longer used to synthesize IDs).
#' @param field_ids Character vector of field ID suffixes to collect (e.g. c("name", "type", "desc"))
#' @param col_names Character vector of column names for the resulting data.frame (same order as field_ids)
#' @return A data.frame with an ID column plus columns for each field, or an empty data.frame
collect_element_entries <- function(input, prefix, panel_ids, id_prefix, field_ids, col_names) {
  if (length(panel_ids) == 0) return(data.frame())

  rows <- list()
  for (sid in panel_ids) {
    name_val <- input[[paste0(prefix, "_name_", sid)]]

    # Skip removed entries (NULL) and blank names
    if (is.null(name_val) || name_val == "") next

    # Collect all field values; the row ID is the stable panel id.
    vals <- list()
    vals[["ID"]] <- sid
    for (j in seq_along(field_ids)) {
      raw <- input[[paste0(prefix, "_", field_ids[j], "_", sid)]]
      val <- if (!is.null(raw)) raw else ""
      # LinkedX columns store bare element IDs for the reconciler; the select
      # value may be the legacy label form ("ES001: Fish") — normalize it.
      if (startsWith(col_names[j], "Linked")) val <- linked_select_to_ids(val)
      vals[[col_names[j]]] <- val
    }
    rows[[length(rows) + 1]] <- as.data.frame(vals, stringsAsFactors = FALSE)
  }

  if (length(rows) == 0) return(data.frame())
  do.call(rbind, rows)
}

#' Show validation error modal for ISA entry save
#'
#' @param validation_errors Character vector of error messages
#' @param i18n Translation object
show_validation_error_modal <- function(validation_errors, i18n) {
  showModal(modalDialog(
    title = tags$div(icon("exclamation-triangle"), i18n$t("modules.isa.data_entry.common.validation_errors")),
    tags$div(
      tags$p(strong(i18n$t("modules.isa.data_entry.common.please_fix_the_following_issues_before_saving"))),
      tags$ul(
        lapply(validation_errors, function(err) tags$li(err))
      )
    ),
    easyClose = TRUE,
    footer = modalButton(i18n$t("common.buttons.ok"))
  ))
}

#' Validate and collect Goods & Benefits entries with full validation
#'
#' @param input Shiny input object
#' @param panel_ids Ordered character vector of stable element IDs (the survivor
#'   set tracked in isa_data$gb_panel_ids). Field inputs are suffixed with these
#'   IDs, and each collected row's ID is the panel id itself — never positional.
#' @param session Shiny session (for notifications)
#' @param i18n Translation object
#' @return List with \code{df} (data.frame or NULL on error) and \code{errors} (character vector)
validate_and_collect_gb <- function(input, panel_ids, session, i18n) {
  gb_rows <- list()
  validation_errors <- c()

  for (sid in panel_ids) {
    name_val <- input[[paste0("gb_name_", sid)]]
    type_val <- input[[paste0("gb_type_", sid)]]
    desc_val <- input[[paste0("gb_desc_", sid)]]
    stakeholder_val <- input[[paste0("gb_stakeholder_", sid)]]
    importance_val <- input[[paste0("gb_importance_", sid)]]
    trend_val <- input[[paste0("gb_trend_", sid)]]

    if (is.null(name_val)) next
    if (name_val == "") next

    entry_validations <- list(
      validate_text_input(name_val, paste0("G&B ", sid, " Name"),
                         required = TRUE, min_length = 2, max_length = 200,
                         session = NULL),
      validate_select_input(type_val, paste0("G&B ", sid, " Type"),
                           required = TRUE,
                           valid_choices = c("Provisioning", "Regulating", "Cultural", "Supporting"),
                           session = NULL),
      validate_text_input(desc_val, paste0("G&B ", sid, " Description"),
                         required = FALSE, max_length = 500,
                         session = NULL),
      validate_text_input(stakeholder_val, paste0("G&B ", sid, " Stakeholder"),
                         required = FALSE, max_length = 200,
                         session = NULL)
    )

    for (v in entry_validations) {
      if (!v$valid) {
        validation_errors <- c(validation_errors, v$message)
      }
    }

    if (all(sapply(entry_validations, function(v) v$valid))) {
      gb_rows[[length(gb_rows) + 1]] <- data.frame(
        ID = sid,
        Name = entry_validations[[1]]$value,
        Type = entry_validations[[2]]$value,
        Description = if (!is.null(entry_validations[[3]]$value)) entry_validations[[3]]$value else "",
        Stakeholder = if (!is.null(entry_validations[[4]]$value)) entry_validations[[4]]$value else "",
        Importance = importance_val,
        Trend = trend_val,
        stringsAsFactors = FALSE
      )
    }
  }

  df <- if (length(gb_rows) > 0) do.call(rbind, gb_rows) else data.frame()
  list(df = df, errors = validation_errors, n_rows = length(gb_rows))
}

#' Validate and collect Ecosystem Services entries with full validation
#'
#' @param input Shiny input object
#' @param panel_ids Ordered character vector of stable element IDs
#'   (isa_data$es_panel_ids); each row's ID is the panel id, never positional.
#' @param session Shiny session
#' @param i18n Translation object
#' @return List with \code{df}, \code{errors}, \code{n_rows}
validate_and_collect_es <- function(input, panel_ids, session, i18n) {
  es_rows <- list()
  validation_errors <- c()

  for (sid in panel_ids) {
    name_val <- input[[paste0("es_name_", sid)]]
    type_val <- input[[paste0("es_type_", sid)]]
    desc_val <- input[[paste0("es_desc_", sid)]]
    linkedgb_val <- input[[paste0("es_linkedgb_", sid)]]
    mechanism_val <- input[[paste0("es_mechanism_", sid)]]
    confidence_val <- input[[paste0("es_confidence_", sid)]]

    if (is.null(name_val)) next
    if (name_val == "") next

    entry_validations <- list(
      validate_text_input(name_val, paste0("ES ", sid, " Name"),
                         required = TRUE, min_length = 2, max_length = 200,
                         session = NULL),
      validate_select_input(type_val, paste0("ES ", sid, " Type"),
                           required = TRUE,
                           valid_choices = c("Provisioning", "Regulating", "Cultural", "Supporting"),
                           session = NULL),
      validate_text_input(desc_val, paste0("ES ", sid, " Description"),
                         required = FALSE, max_length = 500,
                         session = NULL),
      validate_text_input(mechanism_val, paste0("ES ", sid, " Mechanism"),
                         required = FALSE, max_length = 300,
                         session = NULL)
    )

    for (v in entry_validations) {
      if (!v$valid) {
        validation_errors <- c(validation_errors, v$message)
      }
    }

    if (all(sapply(entry_validations, function(v) v$valid))) {
      es_rows[[length(es_rows) + 1]] <- data.frame(
        ID = sid,
        Name = entry_validations[[1]]$value,
        Type = entry_validations[[2]]$value,
        Description = if (!is.null(entry_validations[[3]]$value)) entry_validations[[3]]$value else "",
        LinkedGB = linked_select_to_ids(linkedgb_val),
        Mechanism = if (!is.null(entry_validations[[4]]$value)) entry_validations[[4]]$value else "",
        Confidence = confidence_val,
        stringsAsFactors = FALSE
      )
    }
  }

  df <- if (length(es_rows) > 0) do.call(rbind, es_rows) else data.frame()
  list(df = df, errors = validation_errors, n_rows = length(es_rows))
}

#' Responses-arm matrices built from the responses rows' Linked* columns:
#' matrix key -> (Linked column, target element category). gb_r is handled
#' separately (stored GB x R). R x MPF (Rule 12) and R x R (Rule 14) are
#' editable from the Responses form (review 2026-10-07 N62).
RESPONSE_OUT_LINKS <- list(
  r_d   = list(col = "LinkedD",   tgt = "drivers"),
  r_a   = list(col = "LinkedA",   tgt = "activities"),
  r_p   = list(col = "LinkedP",   tgt = "pressures"),
  r_mpf = list(col = "LinkedMPF", tgt = "marine_processes"),
  r_r   = list(col = "LinkedR",   tgt = "responses")
)

#' Build the Responses-arm adjacency matrices from the responses element
#' rows' Linked* columns. Pure: no Shiny/reactives. Mirrors the forward-chain
#' rebuild but (a) builds every R-arm matrix (r_d / r_a / r_p / r_mpf / r_r /
#' gb_r), (b) writes lowercase/integer cells, keeping existing signs and
#' leaving new links unsigned (evidenced polarity: no rule-table seeding),
#' (c) transposes gb_r to GB x R on store and on read so user edits survive
#' re-save.
#' See docs/superpowers/specs/2026-06-06-responses-entry-design.md.
#'
#' @param isa list/reactiveValues with $responses (cols ID, LinkedGB/D/A/P/MPF/R),
#'   $goods_benefits, $drivers, $activities, $pressures, $marine_processes,
#'   $adjacency_matrices, $user_edited_matrices.
#' @return list(adjacency_matrices, user_edited_matrices, unsigned_links)
#'   updated copies. `unsigned_links` (see new_unsigned_links()) carries
#'   matrix_key; gb_r rows have transposed = TRUE. The caller asks for their
#'   signs and writes them with apply_chosen_signs().
#' @note Errors propagate to the caller by design (the Shiny save observer is
#'   the error boundary); we do not tryCatch here. stale_linked_ids /
#'   dropped_user_edits from rebuild_matrix_from_linked are not surfaced here —
#'   the save observer may report them if desired.
build_response_matrices <- function(isa) {
  am <- if (is.null(isa$adjacency_matrices)) list() else isa$adjacency_matrices
  ue <- if (is.null(isa$user_edited_matrices)) list() else isa$user_edited_matrices
  unsigned <- list()
  resp <- isa$responses
  # Need a data frame with rows AND an ID column to source edges from.
  if (!is.data.frame(resp) || nrow(resp) == 0 || !("ID" %in% names(resp))) {
    return(list(adjacency_matrices = am, user_edited_matrices = ue,
                unsigned_links = new_unsigned_links()))
  }
  rid <- as.character(resp$ID)

  # Outgoing R -> target: r_d, r_a, r_p, r_mpf, r_r
  for (key in names(RESPONSE_OUT_LINKS)) {
    s <- RESPONSE_OUT_LINKS[[key]]
    tgt <- isa[[s$tgt]]
    tgt_ids <- if (is.data.frame(tgt) && "ID" %in% names(tgt)) as.character(tgt$ID) else character()
    if (length(tgt_ids) == 0 || !(s$col %in% names(resp))) next
    res <- rebuild_matrix_from_linked(
      element_df = resp, linked_col = s$col,
      source_ids = rid, target_ids = tgt_ids,
      # lowercase strength + integer confidence: required to key DYNAMICS_WEIGHT_MAP
      default_strength = "medium", default_confidence = "3",
      existing_matrix    = am[[key]],
      user_edited_matrix = ue[[key]])
    am[[key]] <- res$matrix
    ue[[key]] <- res$user_edited
    unsigned[[key]] <- tag_unsigned_links(res$unsigned_links, key)
  }

  # Incoming GB -> R. Built R x GB, then transposed to GB x R for storage;
  # existing/user_edited transposed on the way IN so projection aligns.
  gb_ids <- if (is.data.frame(isa$goods_benefits)) as.character(isa$goods_benefits$ID) else character()
  if (length(gb_ids) > 0 && "LinkedGB" %in% names(resp)) {
    res <- rebuild_matrix_from_linked(
      element_df = resp, linked_col = "LinkedGB",
      source_ids = rid, target_ids = gb_ids,
      # lowercase strength + integer confidence: required to key DYNAMICS_WEIGHT_MAP
      default_strength = "medium", default_confidence = "3",
      existing_matrix    = if (!is.null(am$gb_r)) t(am$gb_r) else NULL,
      user_edited_matrix = if (!is.null(ue$gb_r)) t(ue$gb_r) else NULL)
    am$gb_r <- t(res$matrix)
    ue$gb_r <- t(res$user_edited)
    unsigned$gb_r <- tag_unsigned_links(res$unsigned_links, "gb_r", transposed = TRUE)
  }

  ul <- if (length(unsigned) > 0) do.call(rbind, c(unname(unsigned), list(make.row.names = FALSE))) else NULL
  if (is.null(ul) || nrow(ul) == 0) ul <- new_unsigned_links()
  list(adjacency_matrices = am, user_edited_matrices = ue, unsigned_links = ul)
}

#' Field definitions for the Responses/Measures entry form. Display order:
#' name/type/desc, the prominent linkedgb (loop-closer), stakeholder/importance/
#' trend, then linkedd/linkeda/linkedp/linkedmpf/linkedr (rendered in the
#' Advanced group by build_response_panel_ui). linkedmpf -> r_mpf (Rule 12),
#' linkedr -> r_r (Rule 14); callers should leave the panel's own response out
#' of r_choices.
isa_fields_r <- function(i18n, gb_choices, d_choices, a_choices, p_choices,
                         mpf_choices = "", r_choices = "") {
  list(
    list(id = "name", type = "text",  label = i18n$t("common.labels.name"), width = 4),
    list(id = "type", type = "select", label = i18n$t("common.labels.type"), width = 4,
         choices = c("Policy","Regulation","Economic","Spatial","Technical","Other")),
    list(id = "desc", type = "text",  label = i18n$t("common.labels.description"), width = 4),
    list(id = "linkedgb", type = "select", multiple = TRUE, width = 6,
         label = i18n$t("modules.isa.data_entry.responses.linked_gb"), choices = gb_choices),
    list(id = "stakeholder", type = "text", label = i18n$t("modules.isa.data_entry.common.stakeholder"), width = 2),
    list(id = "importance",  type = "select", width = 2,
         label = i18n$t("modules.isa.data_entry.common.importance"),
         choices = c("","High","Medium","Low")),
    list(id = "trend", type = "select", width = 2,
         label = i18n$t("modules.isa.data_entry.common.trend"),
         choices = c("","Increasing","Stable","Decreasing")),
    list(id = "linkedd", type = "select", multiple = TRUE, width = 4, advanced = TRUE,
         label = i18n$t("modules.isa.data_entry.responses.linked_d"), choices = d_choices),
    list(id = "linkeda", type = "select", multiple = TRUE, width = 4, advanced = TRUE,
         label = i18n$t("modules.isa.data_entry.responses.linked_a"), choices = a_choices),
    list(id = "linkedp", type = "select", multiple = TRUE, width = 4, advanced = TRUE,
         label = i18n$t("modules.isa.data_entry.responses.linked_p"), choices = p_choices),
    list(id = "linkedmpf", type = "select", multiple = TRUE, width = 6, advanced = TRUE,
         label = i18n$t("modules.isa.data_entry.responses.linked_mpf"), choices = mpf_choices),
    list(id = "linkedr", type = "select", multiple = TRUE, width = 6, advanced = TRUE,
         label = i18n$t("modules.isa.data_entry.responses.linked_r"), choices = r_choices)
  )
}

#' Render one Response entry panel. Non-advanced fields render in two rows; the
#' three advanced link fields render inside a collapsible <details> block.
build_response_panel_ui <- function(ns, current_id, fields, i18n) {
  render_field <- function(f) {
    input_id <- ns(paste0("r_", f$id, "_", current_id))
    ctl <- if (identical(f$type, "select")) {
      selectInput(input_id, f$label, choices = f$choices,
                  multiple = isTRUE(f$multiple), selectize = TRUE)
    } else {
      textInput(input_id, f$label)
    }
    column(width = if (is.null(f$width)) 4 else f$width, ctl)
  }
  main <- Filter(function(f) !isTRUE(f$advanced), fields)
  adv  <- Filter(function(f)  isTRUE(f$advanced), fields)
  n_row1 <- min(3L, length(main))
  row1 <- main[seq_len(n_row1)]
  row2 <- if (length(main) > n_row1) main[(n_row1 + 1L):length(main)] else list()
  wellPanel(
    id = ns(paste0("r_panel_", current_id)),
    fluidRow(lapply(row1, render_field)),
    if (length(row2)) fluidRow(lapply(row2, render_field)),
    tags$details(
      tags$summary(i18n$t("modules.isa.data_entry.responses.advanced_links")),
      fluidRow(lapply(adv, render_field))
    ),
    actionButton(ns(paste0("r_remove_", current_id)),
                 i18n$t("common.buttons.remove"),   # existing key (isa_form_builders.R:64)
                 class = "btn-danger btn-sm")
  )
}

#' Apply a single user edit to an adjacency-matrix cell, with validation and
#' user_edited flagging. Pure: no Shiny/reactives. Used by the in-module
#' "Adjacency Matrix Review" editable table so per-edge strength edits persist
#' and survive a later matrix rebuild (build_response_matrices honours user_edited).
#'
#' @param am adjacency_matrices list. @param ue user_edited_matrices list.
#' @param key matrix name (e.g. "r_d", "d_a"). @param i,j 1-based row/col.
#' @param value raw typed string: "" clears the edge; otherwise must be a valid
#'   "+/-<strength>:<confidence>" cell (strength in strong/medium/weak).
#' @return list(am, ue, error, error_key, error_value) — error is NULL on
#'   success, else an English message for logs; error_key is the i18n key to
#'   show users (review 2026-10-07 N47) and error_value the offending input.
#'   am/ue are returned unchanged on error.
apply_matrix_cell_edit <- function(am, ue, key, i, j, value) {
  err <- function(msg, error_key, error_value = NULL) {
    list(am = am, ue = ue, error = msg, error_key = error_key, error_value = error_value)
  }
  if (is.null(key) || !(key %in% names(am)) || !is.matrix(am[[key]])) {
    return(err("Unknown matrix", "modules.isa.data_entry.matrix.cell_unknown_matrix"))
  }
  mat <- am[[key]]
  i <- suppressWarnings(as.integer(i)); j <- suppressWarnings(as.integer(j))
  if (is.na(i) || is.na(j) || i < 1L || j < 1L || i > nrow(mat) || j > ncol(mat)) {
    return(err("Cell out of range", "modules.isa.data_entry.matrix.cell_out_of_range"))
  }
  value <- if (is.null(value)) "" else trimws(as.character(value))
  normalized <- ""
  if (nzchar(value)) {
    conn <- parse_connection_value(value)
    if (is.null(conn) || !(conn$polarity %in% c("+", "-")) ||
        !(tolower(conn$strength) %in% c("strong", "medium", "weak"))) {
      return(err(paste0("Invalid cell '", value,
                        "': expected e.g. +strong:4, -medium:3, or empty to clear"),
                 "modules.isa.data_entry.matrix.cell_invalid", value))
    }
    normalized <- paste0(conn$polarity, tolower(conn$strength), ":", conn$confidence)
    # a typed ":ctx" (context-dependent link) is kept
    normalized <- set_connection_context_flag(normalized, isTRUE(conn$context_dependent))
  }
  mat[i, j] <- normalized
  am[[key]] <- mat
  uem <- ue[[key]]
  if (!is.matrix(uem) || !identical(dim(uem), dim(mat))) {
    uem <- matrix(FALSE, nrow(mat), ncol(mat), dimnames = dimnames(mat))
  }
  uem[i, j] <- TRUE          # deliberate edit (incl. clearing) — never re-seeded by rebuild
  ue[[key]] <- uem
  list(am = am, ue = ue, error = NULL)
}

#' User-facing (translated) message for a failed apply_matrix_cell_edit() (N47)
#' @param res result of apply_matrix_cell_edit()
#' @param i18n translator
matrix_cell_error_message <- function(res, i18n) {
  if (is.null(res$error)) return(NULL)
  key <- res$error_key
  if (is.null(key) || is.null(i18n) || !is.function(i18n$t)) return(res$error)
  msg <- as.character(i18n$t(key))
  if (!is.null(res$error_value) && grepl("%s", msg, fixed = TRUE)) {
    pos <- regexpr("%s", msg, fixed = TRUE)   # splice by position: no escaping of the user value
    msg <- paste0(substr(msg, 1, pos - 1), as.character(res$error_value),
                  substr(msg, pos + 2, nchar(msg)))
  }
  msg
}

#' The matrix the review table shows for a matrix key
#'
#' Two categories that never had a link may have no stored matrix (a loaded
#' or a new project), and a stored one may lack elements added since. The
#' review table is where links of elements without a form are entered
#' (feedback 2026-12-21), so it offers a cell for every pair of existing
#' elements. Stored rows, columns and cells are all kept. Rows and columns
#' follow the order of the elements, as the diagram reads a matrix by position
#' (process_adjacency_matrix()); stored rows and columns of elements that are
#' no longer listed come last.
#'
#' @param isa list (or reactiveValues) with the element data frames
#' @param am adjacency matrices
#' @param key matrix key, e.g. "a_p"
#' @return character matrix, or NULL when there is no stored matrix and one
#'   of the two categories has no elements
matrix_for_review <- function(isa, am, key) {
  key <- as.character(key)[1]
  old <- if (is.null(am)) NULL else am[[key]]
  cats <- matrix_key_categories()[[key]]
  if (is.null(cats)) return(old)
  ids <- function(category) {
    df <- isa[[category]]
    if (!is.data.frame(df) || nrow(df) == 0) return(character(0))
    id_col <- match("id", tolower(names(df)))
    if (is.na(id_col)) character(0) else as.character(df[[id_col]])
  }
  src <- ids(cats[1]); tgt <- ids(cats[2])
  has_cells <- is.matrix(old) && nrow(old) > 0 && ncol(old) > 0
  if (!has_cells) {
    if (length(src) == 0 || length(tgt) == 0) return(if (is.matrix(old)) old else NULL)
    return(matrix("", length(src), length(tgt), dimnames = list(src, tgt)))
  }
  # a matrix without names, or with a name twice, cannot be matched to
  # elements: shown as it is
  if (is.null(rownames(old)) || is.null(colnames(old)) ||
      anyDuplicated(rownames(old)) > 0 || anyDuplicated(colnames(old)) > 0 ||
      anyDuplicated(src) > 0 || anyDuplicated(tgt) > 0) return(old)
  # nor can a matrix whose rows or columns name no element ID (older projects
  # and the example project use element names): extending it would put empty
  # ID rows first, and the diagram, which reads by position, would lose links
  if (!any(rownames(old) %in% src) || !any(colnames(old) %in% tgt)) return(old)
  rows <- c(src, setdiff(rownames(old), src))
  cols <- c(tgt, setdiff(colnames(old), tgt))
  if (identical(rows, rownames(old)) && identical(cols, colnames(old))) return(old)
  out <- matrix("", length(rows), length(cols), dimnames = list(rows, cols))
  out[rownames(old), colnames(old)] <- old
  out
}

#' Matrices ready for an edit in the review table
#'
#' Stores what matrix_for_review() shows, with the user-edited flags carried
#' over to the same shape, so apply_matrix_cell_edit() edits the cell the user
#' sees and earlier edits stay protected.
#' @return list(am, ue)
matrices_for_review_edit <- function(isa, am, ue, key) {
  if (is.null(am)) am <- list()
  if (is.null(ue)) ue <- list()
  key <- as.character(key)[1]
  shown <- matrix_for_review(isa, am, key)
  if (!is.matrix(shown) || identical(dimnames(shown), dimnames(am[[key]]))) return(list(am = am, ue = ue))
  flags <- matrix(FALSE, nrow(shown), ncol(shown), dimnames = dimnames(shown))
  old <- ue[[key]]
  if (is.matrix(old) && !is.null(rownames(old)) && !is.null(colnames(old))) {
    r <- intersect(rownames(old), rownames(shown)); cc <- intersect(colnames(old), colnames(shown))
    if (length(r) > 0 && length(cc) > 0) flags[r, cc] <- old[r, cc]
  }
  am[[key]] <- shown
  ue[[key]] <- flags
  list(am = am, ue = ue)
}

#' The element table follows an edit made in the matrix review table
#'
#' Re-derives, from the edited matrix, the LinkedX cell of the element that
#' declares the edited link, so the "Current ..." table shows a link that was
#' added there and drops one that was removed (feedback 2026-12-21 "Can not
#' edit connections": the matrix table is where links of loaded elements are
#' edited). An element still open in a form is left alone: its links come
#' from the form.
#'
#' @param df element data.frame that declares the links (SIGN_LINK_SPECS src)
#' @param mat the matrix after the edit
#' @param key matrix key, e.g. "a_p"
#' @param i,j row and column of the edited cell
#' @param live_ids ids of elements open in a form
#' @return df with that element's LinkedX cell updated, or NULL when there is
#'   nothing to update (gb_d has no LinkedX column; unknown or live element)
linked_column_after_matrix_edit <- function(df, mat, key, i, j, live_ids = character(0)) {
  spec <- SIGN_LINK_SPECS[[as.character(key)[1]]]
  if (is.null(spec) || !is.data.frame(df) || nrow(df) == 0 || !is.matrix(mat)) return(NULL)
  i <- suppressWarnings(as.integer(i)); j <- suppressWarnings(as.integer(j))
  if (is.na(i) || is.na(j) || i < 1L || j < 1L || i > nrow(mat) || j > ncol(mat)) return(NULL)
  # gb_r is stored GB x R but declared on the responses (its columns)
  by_col <- isTRUE(spec$transposed)
  element_id <- if (by_col) colnames(mat)[j] else rownames(mat)[i]
  id_col <- match("id", tolower(names(df)))
  if (is.null(element_id) || is.na(id_col) || element_id %in% live_ids) return(NULL)
  rows <- which(as.character(df[[id_col]]) == element_id)
  if (length(rows) == 0) return(NULL)
  col <- names(df)[match(tolower(spec$col), tolower(names(df)))]
  if (is.na(col)) { col <- spec$col; df[[col]] <- "" }
  df[[col]][rows] <- rederive_linked_from_matrix(mat, element_id, if (by_col) "col" else "row")
  df
}

# ============================================================================
# MATRIX MAINTENANCE HELPERS (review 2026-10-07 N5 / N38 / N49)
# ============================================================================

#' Remove an element's row and column from every matrix in two matrix lists
#'
#' Pure. Matches by dimname; entries that are not matrices pass through
#' untouched. Used by register_remove_observer() so the element frames and the
#' SOURCE x TARGET matrices stay aligned after a panel is removed (N5).
#'
#' @param am named list of adjacency matrices (may be NULL / empty)
#' @param ue named list of logical user_edited matrices (may be NULL / empty)
#' @param element_id the removed element's stable ID
#' @return list(am = , ue = )
prune_element_from_matrices <- function(am, ue, element_id) {
  drop_from <- function(m) {
    if (!is.matrix(m)) return(m)
    rn <- rownames(m); cn <- colnames(m)
    keep_r <- if (is.null(rn)) rep(TRUE, nrow(m)) else rn != element_id
    keep_c <- if (is.null(cn)) rep(TRUE, ncol(m)) else cn != element_id
    if (all(keep_r) && all(keep_c)) return(m)
    m[keep_r, keep_c, drop = FALSE]
  }
  am <- if (is.list(am)) lapply(am, drop_from) else am
  ue <- if (is.list(ue)) lapply(ue, drop_from) else ue
  list(am = am, ue = ue)
}

#' Matrix-review selector choices (SOURCE -> TARGET), values = stored matrix keys
#'
#' The stored matrices are keyed SOURCE x TARGET (es_gb, mpf_es, ...). The old
#' selector used the reversed keys (gb_es, es_mpf, ...) that matched nothing,
#' so six matrices could neither be viewed nor cell-edited (N38). Labels are
#' translated by the caller through i18n$t() on the names.
ISA_MATRIX_REVIEW_CHOICES <- c(
  "modules.isa.data_entry.matrix.es_gb"  = "es_gb",
  "modules.isa.data_entry.matrix.mpf_es" = "mpf_es",
  "modules.isa.data_entry.matrix.p_mpf"  = "p_mpf",
  "modules.isa.data_entry.matrix.a_p"    = "a_p",
  "modules.isa.data_entry.matrix.d_a"    = "d_a",
  "modules.isa.data_entry.matrix.gb_d"   = "gb_d",
  "modules.isa.data_entry.matrix.gb_r"   = "gb_r",
  "modules.isa.data_entry.matrix.r_d"    = "r_d",
  "modules.isa.data_entry.matrix.r_a"    = "r_a",
  "modules.isa.data_entry.matrix.r_p"    = "r_p",
  "modules.isa.data_entry.matrix.r_mpf"  = "r_mpf",
  "modules.isa.data_entry.matrix.r_r"    = "r_r"
)

#' Does a saved / imported isa_data list hold any element rows?
#'
#' Pure. Used by the Excel import so an empty-but-recognised workbook is
#' rejected BEFORE the module state is cleared (N49).
#' @param saved list as produced by read_standard_entry_workbook() / a project file
#' @return logical(1)
saved_isa_has_elements <- function(saved) {
  keys <- c("goods_benefits", "ecosystem_services", "marine_processes",
            "pressures", "activities", "drivers", "responses")
  if (!is.list(saved)) return(FALSE)
  any(vapply(keys, function(k) {
    df <- saved[[k]]
    is.data.frame(df) && nrow(df) > 0
  }, logical(1)))
}

#' Draw the Exercise 6 loop closure diagram (Goods & Benefits -> Drivers)
#'
#' Base-graphics diagram of the closing-loop links listed in the Exercise 6
#' table: Goods & Benefits on the left, Drivers on the right, one arrow per
#' link, blue for a positive effect and red for a negative one, thicker for
#' stronger links. Links whose element no longer exists are skipped. With
#' nothing to draw it shows the table's empty-state text instead.
#' (User feedback 2026-12-16, "No closing loop diagram": it was a placeholder.)
#'
#' @param loops data.frame with DriverID, GBID, Effect, Strength (loop_connections)
#' @param drivers,goods_benefits element data.frames with ID and Name
#' @param i18n translator
#' @return invisibly, list(n_links, gb_ids, driver_ids) of what was drawn
draw_loop_closure_diagram <- function(loops, drivers, goods_benefits, i18n) {
  ids_of <- function(tbl) if (is.data.frame(tbl) && nrow(tbl) > 0 && "ID" %in% names(tbl)) as.character(tbl$ID) else character(0)
  d_ids_all <- ids_of(drivers)
  gb_ids_all <- ids_of(goods_benefits)

  ok <- is.data.frame(loops) && nrow(loops) > 0 && all(c("DriverID", "GBID") %in% names(loops))
  if (ok) {
    loops <- loops[as.character(loops$DriverID) %in% d_ids_all &
                   as.character(loops$GBID) %in% gb_ids_all, , drop = FALSE]
    ok <- nrow(loops) > 0
  }

  old_par <- graphics::par(mar = c(0.5, 0.5, 2.5, 0.5))
  on.exit(graphics::par(old_par), add = TRUE)
  graphics::plot.new()
  graphics::plot.window(xlim = c(0, 1), ylim = c(0, 1))
  graphics::title(main = i18n$t("modules.isa_data_entry.loop_diagram_title"))

  if (!ok) {
    graphics::text(0.5, 0.5, i18n$t("modules.isa.data_entry.ex6.no_loop_connections"),
                   cex = 1.3, col = "grey40")
    return(invisible(list(n_links = 0L, gb_ids = character(0), driver_ids = character(0))))
  }

  gb_ids <- intersect(gb_ids_all, as.character(loops$GBID))
  d_ids <- intersect(d_ids_all, as.character(loops$DriverID))
  label_of <- function(ids, tbl) {
    nm <- if ("Name" %in% names(tbl)) as.character(tbl$Name)[match(ids, as.character(tbl$ID))] else NA_character_
    nm <- ifelse(is.na(nm) | !nzchar(nm), ids, nm)
    ifelse(nchar(nm) > 28, paste0(substr(nm, 1, 27), "\u2026"), nm)
  }
  y_of <- function(n) if (n == 1) 0.45 else seq(0.84, 0.16, length.out = n)
  gb_y <- setNames(y_of(length(gb_ids)), gb_ids)
  d_y <- setNames(y_of(length(d_ids)), d_ids)
  x_gb <- 0.22; x_d <- 0.78; half_w <- 0.2; half_h <- min(0.05, 0.3 / max(length(gb_ids), length(d_ids)))

  cex_lab <- if (max(length(gb_ids), length(d_ids)) > 8) 0.7 else 0.9
  graphics::text(x_gb, 0.95, i18n$t("modules.isa.data_entry.ex789.goods_benefits"), font = 2)
  graphics::text(x_d, 0.95, i18n$t("modules.isa.data_entry.ex1.drivers_label"), font = 2)

  # Arrows first, so the boxes sit on top of their ends
  pos_col <- if (exists("EDGE_COLORS")) EDGE_COLORS$reinforcing else "#80b8d7"
  neg_col <- if (exists("EDGE_COLORS")) EDGE_COLORS$opposing else "#dc131e"
  lwd_of <- c(weak = 1.2, medium = 2.4, strong = 3.8)
  # The Add button allows the same pair more than once (e.g. one + and one -):
  # give each copy its own parallel route so none hides another.
  pair_key <- paste(loops$GBID, loops$DriverID, sep = "\r")
  pair_n <- as.integer(table(pair_key)[pair_key])
  pair_k <- stats::ave(seq_along(pair_key), pair_key, FUN = seq_along)
  route_dy <- (pair_k - (pair_n + 1) / 2) * min(0.04, half_h)
  route_y <- numeric(nrow(loops))
  for (i in seq_len(nrow(loops))) {
    eff <- as.character(loops$Effect[i])
    col <- if (identical(eff, "-")) neg_col else if (identical(eff, "+")) pos_col else "grey60"
    lwd <- lwd_of[as.character(loops$Strength[i])]
    if (is.na(lwd)) lwd <- 2
    y0 <- gb_y[[as.character(loops$GBID[i])]] + route_dy[i]
    y1 <- d_y[[as.character(loops$DriverID[i])]] + route_dy[i]
    route_y[i] <- (y0 + y1) / 2
    graphics::arrows(x_gb + half_w, y0, x_d - half_w, y1, length = 0.12, angle = 22,
                     col = col, lwd = lwd)
    graphics::text((x_gb + x_d) / 2, (y0 + y1) / 2,
                   if (identical(eff, "-")) "\u2212" else if (identical(eff, "+")) "+" else "?",
                   col = col, font = 2, cex = 1.2, pos = 3, offset = 0.2)
  }

  gb_fill <- if (exists("ELEMENT_COLORS")) ELEMENT_COLORS[["Goods & Benefits"]] else "#fff1a2"
  d_fill <- if (exists("ELEMENT_COLORS")) ELEMENT_COLORS[["Drivers"]] else "#776db3"
  graphics::rect(x_gb - half_w, gb_y - half_h, x_gb + half_w, gb_y + half_h, col = gb_fill, border = "grey30")
  graphics::text(x_gb, gb_y, label_of(gb_ids, goods_benefits), cex = cex_lab)
  graphics::rect(x_d - half_w, d_y - half_h, x_d + half_w, d_y + half_h, col = d_fill, border = "grey30")
  graphics::text(x_d, d_y, label_of(d_ids, drivers), cex = cex_lab, col = "white")

  graphics::legend("bottom", horiz = TRUE, bty = "n", cex = 0.85, lwd = 2.4,
                   col = c(pos_col, neg_col),
                   legend = c(i18n$t("common.choices.effect_positive"),
                              i18n$t("common.choices.effect_negative")))

  invisible(list(n_links = nrow(loops), gb_ids = gb_ids, driver_ids = d_ids,
                 route_mid_y = route_y))
}

#' Exercise 6 "Current loop connections" table, for display.
#'
#' Each connection shows both elements as "code: name" (feedback P44: codes
#' alone were hard to read); a code whose element no longer exists is shown on
#' its own. Headers and values are translated.
#' @param loops data.frame with DriverID, GBID, Effect, Strength, Confidence
#' @param drivers,goods_benefits element tables with ID and Name
#' @param i18n translator with $t()
#' @return data.frame, one row per connection, in the same order as `loops`
format_loop_connections_table <- function(loops, drivers, goods_benefits, i18n) {
  label_for <- function(ids, tbl) {
    ids <- as.character(ids)
    nm <- if (is.data.frame(tbl) && nrow(tbl) > 0) {
      as.character(tbl$Name)[match(ids, as.character(tbl$ID))]
    } else {
      rep(NA_character_, length(ids))
    }
    ifelse(is.na(nm) | !nzchar(nm), ids, paste0(ids, ": ", nm))
  }
  n <- if (is.data.frame(loops)) nrow(loops) else 0L
  if (n == 0) {
    loops <- data.frame(DriverID = character(), GBID = character(), Effect = character(),
                        Strength = character(), Confidence = integer(),
                        stringsAsFactors = FALSE)
  }
  tr <- function(keys) vapply(keys, function(k) {
    if (is.na(k)) "" else as.character(i18n$t(k))
  }, character(1), USE.NAMES = FALSE)
  effect_key <- c("+" = "common.choices.effect_positive",
                  "-" = "common.choices.effect_negative")[as.character(loops$Effect)]
  strength_key <- c(weak = "common.labels.weak", medium = "common.labels.medium",
                    strong = "common.labels.strong")[as.character(loops$Strength)]
  conf_key <- c("common.labels.very_low", "common.labels.low", "common.labels.medium",
                "common.labels.high", "common.labels.very_high")[
                  suppressWarnings(as.integer(loops$Confidence))]
  connection <- if (n == 0) character() else
    # the direction the link is saved in: Goods & Benefits -> Driver (matrix gb_d)
    paste0(label_for(loops$GBID, goods_benefits), " \u2192 ", label_for(loops$DriverID, drivers))
  out <- data.frame(
    connection,
    tr(unname(effect_key)),
    ifelse(is.na(strength_key), as.character(loops$Strength), tr(unname(strength_key))),
    tr(conf_key),
    stringsAsFactors = FALSE
  )
  names(out) <- c(i18n$t("modules.cld.visualization.connection"),
                  i18n$t("modules.isa.data_entry.common.effect"),
                  sub("\\s*:\\s*$", "",i18n$t("modules.isa.data_entry.common.strength")),
                  i18n$t("modules.isa.data_entry.common.confidence_level"))
  out
}

# ============================================================================
# EDITABLE ELEMENT TABLES + EXERCISE 0 PRE-FILL
# (user feedback 2026-12-10 "Not possible to edit", 2026-12-14 "No data")
# ============================================================================
# Elements adopted from a project load / import have no form panels, so their
# only on-screen form is the "Current ..." table under each exercise. These
# pure helpers let that table be edited in place and rows be deleted, and let
# Exercise 0 show what the project already holds.

#' Values for the Exercise 0 form: the saved case info, else project metadata
#'
#' @param case_info list saved by Save Exercise 0 (may be NULL / empty)
#' @param metadata project_data$data$metadata (may be NULL)
#' @return named list of six single strings ("" when unknown)
exercise0_values <- function(case_info, metadata = NULL) {
  str1 <- function(x) {
    if (is.null(x) || length(x) == 0 || is.list(x)) return("")
    x <- as.character(x[[1]])
    if (is.na(x)) "" else x
  }
  pick <- function(...) {
    for (v in list(...)) { s <- str1(v); if (nzchar(s)) return(s) }
    ""
  }
  ci <- if (is.list(case_info)) case_info else list()
  md <- if (is.list(metadata)) metadata else list()
  list(
    name             = pick(ci$name, md$project_name),
    description      = pick(ci$description, md$focal_issue, md$main_issue),
    geographic_scope = pick(ci$geographic_scope, md$da_site, md$regional_sea),
    temporal_scope   = pick(ci$temporal_scope),
    welfare_impacts  = pick(ci$welfare_impacts),
    key_stakeholders = pick(ci$key_stakeholders)
  )
}

#' 1-based indices of element-table columns that must not be edited in place
#'
#' ID (the key every matrix and link uses), the Linked* columns (links are
#' edited through the forms / the connection matrix, which keep the matrices
#' in step) and registry provenance columns.
isa_table_locked_cols <- function(col_names) {
  lc <- tolower(col_names)
  which(lc == "id" | startsWith(lc, "linked") | startsWith(lc, "registry_"))
}

#' Apply one DataTables cell edit to an element frame
#'
#' @param df element data.frame (TitleCase or lowercased columns)
#' @param row 1-based row index
#' @param col 1-based column index (DT's 0-based info$col + 1 with rownames = FALSE)
#' @param value the new cell text
#' @return list(ok, df, error_key, renamed) — `renamed` is
#'   list(id, old, new) when the Name changed, else NULL. On refusal `df` is
#'   returned unchanged.
apply_element_cell_edit <- function(df, row, col, value) {
  fail <- function(key) list(ok = FALSE, df = df, error_key = key, renamed = NULL)
  if (!is.data.frame(df) || row < 1 || row > nrow(df) || col < 1 || col > ncol(df)) {
    return(fail("modules.isa.data_entry.common.cell_not_editable"))
  }
  if (col %in% isa_table_locked_cols(names(df))) {
    return(fail("modules.isa.data_entry.common.cell_not_editable"))
  }
  value <- trimws(as.character(value %||% ""))
  lc <- tolower(names(df))
  renamed <- NULL
  if (lc[col] == "name") {
    if (!nzchar(value)) return(fail("modules.isa.data_entry.common.name_required"))
    others <- tolower(trimws(as.character(df[[col]][-row])))
    if (tolower(value) %in% others) return(fail("modules.isa.data_entry.common.name_duplicate"))
    # A name equal to an element ID would be indistinguishable from that ID on
    # a matrix axis (connections are keyed by ID, or by name after an import)
    id_idx <- match("id", lc)
    if (!is.na(id_idx) && tolower(value) %in% tolower(as.character(df[[id_idx]]))) {
      return(fail("modules.isa.data_entry.common.name_is_an_id"))
    }
    old <- as.character(df[[col]][row])
    if (!identical(old, value)) {
      id_col <- match("id", lc)
      renamed <- list(id = if (is.na(id_col)) NA_character_ else as.character(df[[id_col]][row]),
                      old = old, new = value)
    }
  }
  df[[col]][row] <- if (is.numeric(df[[col]])) suppressWarnings(as.numeric(value)) else value
  list(ok = TRUE, df = df, error_key = NULL, renamed = renamed)
}

#' Follow an element rename into NAME-keyed matrices
#'
#' Matrices built by the Standard Entry are keyed by element ID and need no
#' change; matrices from an Excel import can be keyed by name. Only the side
#' of each matrix that belongs to `cat` (the matrix key is SOURCE_TARGET,
#' e.g. "es_gb") is renamed, so a same-named element of another category is
#' never touched.
#'
#' @param cat category token used in matrix keys ("gb","es","mpf","p","a","d","r")
#' @param ids the category's element IDs: a name that equals one of them is
#'   an ID on an ID-keyed axis, so nothing is renamed
rename_element_in_matrices <- function(am, ue, cat, old_name, new_name, ids = character(0)) {
  if (old_name %in% ids || new_name %in% ids) return(list(am = am, ue = ue))
  ren <- function(lst) {
    if (!is.list(lst)) return(lst)
    for (k in names(lst)) {
      m <- lst[[k]]
      if (!is.matrix(m)) next
      parts <- strsplit(k, "_", fixed = TRUE)[[1]]
      if (length(parts) != 2) next
      if (parts[1] == cat && !is.null(rownames(m))) rownames(m)[rownames(m) == old_name] <- new_name
      if (parts[2] == cat && !is.null(colnames(m))) colnames(m)[colnames(m) == old_name] <- new_name
      lst[[k]] <- m
    }
    lst
  }
  list(am = ren(am), ue = ren(ue))
}

#' Delete elements of one category everywhere they are referenced
#'
#' Drops the rows, their row/column in every matrix (by ID, and by name for
#' name-keyed imports) and their ID from every other frame's Linked* columns.
#'
#' @param elements named list of element frames (goods_benefits, ...)
#' @param data_key the category's slot in `elements`
#' @param ids character vector of element IDs to delete
#' @return list(elements, am, ue, removed_ids)
delete_isa_elements <- function(elements, data_key, ids, am, ue, cat = NULL) {
  df <- elements[[data_key]]
  ids <- as.character(ids)
  if (length(ids) == 0 || !is.data.frame(df) || nrow(df) == 0) {
    return(list(elements = elements, am = am, ue = ue, removed_ids = character(0)))
  }
  lc <- tolower(names(df))
  id_col <- match("id", lc); name_col <- match("name", lc)
  hit <- as.character(df[[id_col]]) %in% ids
  removed_ids <- as.character(df[[id_col]][hit])
  removed_names <- if (is.na(name_col)) character(0) else as.character(df[[name_col]][hit])
  elements[[data_key]] <- df[!hit, , drop = FALSE]

  # IDs are unique across categories (prefixed): prune them on any axis
  for (key in removed_ids) {
    pr <- prune_element_from_matrices(am, ue, key)
    am <- pr$am; ue <- pr$ue
  }
  # Names (name-keyed imports) may repeat across categories: prune them only
  # on this category's axis of each matrix
  if (!is.null(cat) && length(removed_names) > 0) {
    drop_names <- function(lst) {
      if (!is.list(lst)) return(lst)
      for (k in names(lst)) {
        m <- lst[[k]]
        if (!is.matrix(m)) next
        parts <- strsplit(k, "_", fixed = TRUE)[[1]]
        if (length(parts) != 2) next
        keep_r <- if (parts[1] == cat && !is.null(rownames(m))) !rownames(m) %in% removed_names else rep(TRUE, nrow(m))
        keep_c <- if (parts[2] == cat && !is.null(colnames(m))) !colnames(m) %in% removed_names else rep(TRUE, ncol(m))
        if (!all(keep_r) || !all(keep_c)) lst[[k]] <- m[keep_r, keep_c, drop = FALSE]
      }
      lst
    }
    am <- drop_names(am); ue <- drop_names(ue)
  }

  for (k in names(elements)) {
    f <- elements[[k]]
    if (!is.data.frame(f) || nrow(f) == 0) next
    for (cn in names(f)[startsWith(tolower(names(f)), "linked")]) {
      f[[cn]] <- vapply(f[[cn]], function(x) {
        segs <- parse_linked(x)
        # Legacy values carry "GB001: Label" segments: compare on the bare ID
        seg_ids <- trimws(sub(":.*$", "", segs))
        if (!any(seg_ids %in% removed_ids)) return(if (is.na(x)) NA_character_ else as.character(x))
        serialize_linked(segs[!seg_ids %in% removed_ids])
      }, character(1), USE.NAMES = FALSE)
    }
    elements[[k]] <- f
  }
  list(elements = elements, am = am, ue = ue, removed_ids = removed_ids)
}

#' Edit hint + "Delete selected" button shown under an element table
element_table_tools_ui <- function(ns, prefix, i18n) {
  div(class = "isa-table-tools", style = "margin: .5rem 0 1rem 0;",
    tags$small(class = "text-muted", i18n$t("modules.isa.data_entry.common.table_edit_hint")),
    actionButton(ns(paste0(prefix, "_delete_selected")),
                 i18n$t("modules.isa.data_entry.common.delete_selected"),
                 icon = icon("trash"), class = "btn-outline-danger btn-sm",
                 style = "margin-left: .5rem;"),
    # where the fixed link columns are edited (feedback 2026-12-21)
    tags$div(class = "isa-table-links-hint",
             tags$small(class = "text-muted", i18n$t("modules.isa.data_entry.common.links_edit_hint")))
  )
}

#' Build the gb_d matrix that Save Exercise 6 stores
#'
#' Starts from the stored gb_d (cells moved onto the current element IDs) and
#' writes each signed loop connection over it, so links made in the matrix
#' table, or imported, are kept when no loop connection names their pair.
#' A signed cell edited in the matrix table (`edited` TRUE) keeps the edit
#' even if a loop connection names the pair (e.g. a strength changed there).
#' An empty cell never blocks a loop connection: the edited flag is never
#' cleared, so a pair cleared in the table and listed again in Exercise 6
#' must still be written.
#' Before this, Save Exercise 6 rebuilt gb_d from the loop table alone.
#' @param loops loop_connections data.frame (DriverID, GBID, Effect, Strength, Confidence)
#' @param gb_ids,d_ids current Goods & Benefits / Driver IDs (rows / columns)
#' @param existing stored gb_d matrix or NULL
#' @param edited stored user-edited flags for gb_d or NULL
#' @return character matrix rows = gb_ids, cols = d_ids
build_gb_d_from_loops <- function(loops, gb_ids, d_ids, existing = NULL, edited = NULL) {
  gb_ids <- as.character(gb_ids); d_ids <- as.character(d_ids)
  out <- matrix("", length(gb_ids), length(d_ids), dimnames = list(gb_ids, d_ids))
  if (is.matrix(existing) && !is.null(rownames(existing)) && !is.null(colnames(existing))) {
    r <- intersect(rownames(existing), gb_ids); cc <- intersect(colnames(existing), d_ids)
    if (length(r) && length(cc)) {
      v <- existing[r, cc, drop = FALSE]; v[is.na(v)] <- ""
      out[r, cc] <- v
    }
  }
  for (i in seq_len(NROW(loops))) {
    g <- as.character(loops$GBID[i]); d <- as.character(loops$DriverID[i])
    # never write a cell without a sign (legacy rows, workbook Loop sheets)
    if (!isTRUE(as.character(loops$Effect[i]) %in% c("+", "-"))) next
    if (!(g %in% gb_ids) || !(d %in% d_ids)) next
    kept_edit <- is.matrix(edited) && g %in% rownames(edited) && d %in% colnames(edited) &&
      isTRUE(edited[g, d]) && grepl("^[+-]", out[g, d])
    if (kept_edit) next
    out[g, d] <- paste0(loops$Effect[i], loops$Strength[i], ":", loops$Confidence[i])
  }
  out
}
