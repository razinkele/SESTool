# ISA Data Entry Module
# Implements the Integrated Systems Analysis (ISA) framework
# Based on MarineSABRES Simple SES DRAFT Guidance
# Follows the DAPSI(W)R(M) framework for marine ecosystem analysis

# Module UI ----
isa_data_entry_ui <- function(id, i18n) {
  ns <- NS(id)

  tagList(

    fluidRow(
      column(12,
        uiOutput(ns("isa_header")),
        uiOutput(ns("indicator_drift_bar"))   # WS-4: shown while registry drift is unresolved
      )
    ),

    # Navigation: Breadcrumb and Progress Bar
    fluidRow(
      column(12,
        uiOutput(ns("navigation_ui"))
      )
    ),

    fluidRow(
      column(12,
        uiOutput(ns("isa_tabs_ui"))
      )
    ),

    # Navigation: Previous/Next Buttons
    fluidRow(
      column(12,
        uiOutput(ns("nav_buttons_ui"))
      )
    )
  )
}

# ── M12: user_edited_matrices persistence helpers ──────────────────────────────
#
# Pure (non-reactive) function exported at module-file scope so it is testable
# without instantiating a Shiny session.
#
# Restores user_edited_matrices from a previously-saved project into the
# shape of the current (post-reconcile) adjacency_matrices.  For each key:
#   - If saved_ue has the key AND dimnames have common rows/cols, TRUE cells
#     are projected into the new (possibly larger/smaller) matrix.
#   - If saved_ue is NULL / empty / missing a key, falls back to all-FALSE
#     (safe default for old saves that pre-date M12).
#
# @param saved_ue   Named list of logical matrices from saved project
#                   (project$data$isa_data$user_edited_matrices), or NULL.
# @param adj_matrices Named list of character matrices (adjacency_matrices),
#                   used to determine the required dims/dimnames for each key.
# @return Named list of logical matrices aligned to adj_matrices.
restore_user_edited_matrices <- function(saved_ue, adj_matrices) {
  result <- list()
  if (!is.list(adj_matrices) || length(adj_matrices) == 0) return(result)

  for (mk in names(adj_matrices)) {
    adj <- adj_matrices[[mk]]
    if (!is.matrix(adj)) {
      next
    }
    nr <- nrow(adj); nc <- ncol(adj)
    rn <- rownames(adj); cn <- colnames(adj)

    # Default: all-FALSE matrix with correct dims
    out_ue <- matrix(FALSE, nrow = nr, ncol = nc, dimnames = list(rn, cn))

    # Overlay from saved_ue where dimnames overlap (safe for size changes)
    if (is.list(saved_ue) && !is.null(saved_ue[[mk]]) &&
        is.matrix(saved_ue[[mk]]) && is.logical(saved_ue[[mk]])) {
      s <- saved_ue[[mk]]
      common_rows <- intersect(rownames(s), rn)
      common_cols <- intersect(colnames(s), cn)
      if (length(common_rows) > 0 && length(common_cols) > 0) {
        out_ue[common_rows, common_cols] <- s[common_rows, common_cols]
      }
    }

    result[[mk]] <- out_ue
  }
  result
}
# ──────────────────────────────────────────────────────────────────────────────

# Module Server ----
# Standardized signature: (id, project_data_reactive, i18n, event_bus)
isa_data_entry_server <- function(id, project_data_reactive, i18n, event_bus = NULL, parent_session = NULL) {
  # Legacy alias for backwards compatibility within module
  global_data <- project_data_reactive
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Note: Module validation helpers are loaded in global.R

    # Reactive values to store all ISA data ----
    isa_data <- reactiveValues(
      # Exercise 0
      case_info = list(),

      # Exercise 1: Goods & Benefits
      goods_benefits = data.frame(
        ID = character(),
        Name = character(),
        Type = character(),
        Description = character(),
        Stakeholder = character(),
        Importance = character(),
        Trend = character()
        
      ),
      gb_counter = 0,

      # Exercise 2a: Ecosystem Services
      ecosystem_services = data.frame(
        ID = character(),
        Name = character(),
        Type = character(),
        Description = character(),
        LinkedGB = character(),
        Mechanism = character(),
        Confidence = character()
        
      ),
      es_counter = 0,

      # Exercise 2b: Marine Processes
      marine_processes = data.frame(
        ID = character(),
        Name = character(),
        Type = character(),
        Description = character(),
        LinkedES = character(),
        Mechanism = character(),
        Spatial = character()
        
      ),
      mpf_counter = 0,

      # Exercise 3: Pressures
      pressures = data.frame(
        ID = character(),
        Name = character(),
        Type = character(),
        Description = character(),
        LinkedMPF = character(),
        Intensity = character(),
        Spatial = character(),
        Temporal = character()
        
      ),
      p_counter = 0,

      # Exercise 4: Activities
      activities = data.frame(
        ID = character(),
        Name = character(),
        Sector = character(),
        Description = character(),
        LinkedP = character(),
        Scale = character(),
        Frequency = character()
        
      ),
      a_counter = 0,

      # Exercise 5: Drivers
      drivers = data.frame(
        ID = character(),
        Name = character(),
        Type = character(),
        Description = character(),
        LinkedA = character(),
        Trend = character(),
        Controllability = character()
        
      ),
      d_counter = 0,

      # Ordered stable-ID trackers (single source of truth for collection).
      # A row's ID is allocated once at panel creation and never renumbered,
      # so removing/reordering panels does not invalidate LinkedX refs or
      # ID-keyed matrices (fixes feedback #2/#3/#4).
      gb_panel_ids  = character(0),
      es_panel_ids  = character(0),
      mpf_panel_ids = character(0),
      p_panel_ids   = character(0),
      a_panel_ids   = character(0),
      d_panel_ids   = character(0),
      r_panel_ids   = character(0),
      r_counter     = 0,
      responses     = data.frame(
        ID = character(), Name = character(), Type = character(),
        Description = character(), Stakeholder = character(),
        Importance = character(), Trend = character(),
        LinkedGB = character(), LinkedD = character(),
        LinkedA = character(), LinkedP = character(),
        LinkedMPF = character(), LinkedR = character(),
        stringsAsFactors = FALSE
      ),

      # Exercise 6: Loop closure
      loop_connections = data.frame(
        DriverID = character(),
        GBID = character(),
        Effect = character(),
        Strength = character(),
        Confidence = integer(),
        Mechanism = character()
        
      ),

      # BOT data
      bot_data = data.frame(
        ElementType = character(),
        ElementID = character(),
        Year = numeric(),
        Value = numeric(),
        Unit = character()
        
      ),

      # Exercises 10-12
      clarification = list(),
      validation = list(),

      # ID-keyed connection matrices, rebuilt from the LinkedX columns on each
      # save_ex* (the N:M reconciler). user_edited_matrices marks cells the user
      # hand-edited so a rebuild preserves them.
      adjacency_matrices = list(),
      user_edited_matrices = list()
    )

    # Per-session stable-ID counter store. Isolated per moduleServer instance so
    # concurrent users never share an id sequence (the load path re-seeds it).
    id_store <- new_stable_id_store()

    # Initialize ISA data from project_data_reactive if it exists (e.g., from AI Assistant) ----
    # This observer loads saved data when the module starts or when project_data_reactive changes
    data_initialized <- reactiveVal(FALSE)

    # Navigation state ----
    # Define tab structure for navigation. Each entry is the tab's i18n key and
    # also its tabPanel `value`, so navigation never depends on the translated
    # title (English names here used to break Back/Next in other languages).
    tab_names <- c(
      "modules.isa.data_entry.ex0.exercise_0_complexity",
      "modules.isa.data_entry.ex1.exercise_1_goods_benefits",
      "modules.isa.data_entry.ex2a.exercise_2a_ecosystem_services",
      "modules.isa.data_entry.ex2b.exercise_2b_marine_processes",
      "modules.isa.data_entry.ex3.exercise_3_pressures",
      "modules.isa.data_entry.ex4.exercise_4_activities",
      "modules.isa.data_entry.ex1.exercise_5_drivers",
      "modules.isa.data_entry.ex6.exercise_6_closing_loop",
      "modules.isa.data_entry.responses.tab_title",
      "modules.isa.data_entry.common.exercises_7_9_cld",
      "modules.isa.data_entry.common.exercises_10_12_analysis",
      "modules.isa.data_entry.common.bot_graphs",
      "modules.isa.data_entry.common.data_management"
    )

    # Track current exercise (1-indexed, 1 = Exercise 0)
    current_exercise <- reactiveVal(1)

    # Persist module state back into project_data_reactive. Called after every
    # save_exN observer and after each per-panel remove so ISA edits survive
    # session restarts and reach the project save file. Mirrors the v1.12.0
    # pims_stakeholder / response_module persistence pattern.
    last_synced_isa <- NULL   # isa_data as this module last wrote it (see the load observer)
    sync_to_project_data <- function() {
      pd <- project_data_reactive()
      if (is.null(pd)) return(invisible(NULL))
      if (is.null(pd$data)) pd$data <- list()
      if (is.null(pd$data$isa_data)) pd$data$isa_data <- list()

      pd$data$isa_data$goods_benefits     <- isa_data$goods_benefits
      pd$data$isa_data$ecosystem_services <- isa_data$ecosystem_services
      pd$data$isa_data$marine_processes   <- isa_data$marine_processes
      pd$data$isa_data$pressures          <- isa_data$pressures
      pd$data$isa_data$activities         <- isa_data$activities
      pd$data$isa_data$drivers            <- isa_data$drivers
      pd$data$isa_data$responses          <- isa_data$responses

      if (!is.null(isa_data$adjacency_matrices)) {
        pd$data$isa_data$adjacency_matrices <- isa_data$adjacency_matrices
        # M12: persist user-edited-cell flags so they survive a save/reload cycle
        pd$data$isa_data$user_edited_matrices <- isa_data$user_edited_matrices
      }
      if (!is.null(isa_data$loop_connections)) {
        pd$data$isa_data$loop_connections <- isa_data$loop_connections
      }
      if (length(isa_data$case_info) > 0) {
        pd$data$isa_data$case_info <- isa_data$case_info
      }

      # WS-0/WS-4: a project holding a registry snapshot needs an app that keeps
      # Registry_Id/Registry_Version (older apps drop unknown element columns).
      if (project_has_registry_snapshot(pd$data$isa_data)) {
        pd <- stamp_min_app_version(pd, WP5_INDICATOR_MIN_APP_VERSION)
      }

      # WS-9a: Policy_Target is a new element column older apps drop
      if (project_has_policy_target(pd$data$isa_data)) {
        pd <- stamp_min_app_version(pd, WP5_GOVERNANCE_MIN_APP_VERSION)
      }

      last_synced_isa <<- pd$data$isa_data
      project_data_reactive(pd)

      # Announce the change. With the event bus present, auto-save saves only
      # on isa_change after its first save, so without this every exercise
      # after Exercise 1 was missing from the autosave (feedback P46/P38).
      if (!is.null(event_bus) && is.function(event_bus$emit_isa_change)) {
        event_bus$emit_isa_change("isa_data_entry")
      }
    }

    # "Choose the sign for new connections" dialog (evidenced polarity). Links
    # declared in LinkedX without a sign are never written with an invented
    # one: saves and loads collect them and ask here.
    sign_choice <- sign_choice_server("sign_choice", i18n)
    # Links (and after-answer callbacks) of the dialog currently asked for, or
    # NULL. Plain values, not reactive. A save always (re)opens the dialog,
    # merging in whatever was still pending, so a dialog that another modal
    # replaced (its answer never came) can never stop later saves from asking.
    # Only the project-load observer, which re-runs on every project write,
    # skips re-asking the exact link set that is already pending.
    sign_pending <- NULL

    sign_link_keys <- function(links) paste(links$matrix_key, links$src_id, links$tgt_id, sep = "|")

    # id -> Name across every element category, for the dialog rows
    element_labels <- function() {
      keys <- c("goods_benefits", "ecosystem_services", "marine_processes",
                "pressures", "activities", "drivers", "responses")
      out <- character(0)
      for (k in keys) {
        df <- isa_data[[k]]
        if (is.data.frame(df) && nrow(df) > 0 && all(c("ID", "Name") %in% names(df))) {
          out <- c(out, setNames(as.character(df$Name), as.character(df$ID)))
        }
      }
      out
    }

    # Cancel: leave the links out and remove their ticks, both in isa_data and
    # in the live LinkedX selects, so the form matches the saved data. One
    # select can carry several declined targets: they are removed together and
    # the select gets ONE update (per-link updates would each restore the
    # others, since the input value does not change inside this callback).
    untick_unsigned <- function(links) {
      declined <- list()   # live select id -> declined target ids
      for (k in seq_len(nrow(links))) {
        spec <- SIGN_LINK_SPECS[[links$matrix_key[k]]]
        if (is.null(spec)) next
        src <- links$src_id[k]; tgt <- links$tgt_id[k]
        isa_data[[spec$src]] <- untick_linked(isa_data[[spec$src]], src, spec$col, tgt,
                                              target_df = isa_data[[spec$tgt]])
        input_id <- paste0(spec$prefix, "_", spec$field, "_", src)
        declined[[input_id]] <- c(declined[[input_id]], tgt)
      }
      for (input_id in names(declined)) {
        cur <- input[[input_id]]
        if (is.null(cur)) next
        vals <- unlist(lapply(as.character(cur), parse_linked), use.names = FALSE)
        rest <- vals[!(trimws(sub(":.*$", "", vals)) %in% declined[[input_id]])]
        updateSelectInput(session, input_id, selected = if (length(rest) > 0) rest else "")
      }
    }

    # Ask for the signs of `links`; Confirm writes them (and unticks the ones
    # ticked "remove"), Cancel unticks them all.
    # Then every pending `after_done()` runs, the module syncs to project data,
    # and every pending `after_sync()` runs. `from_load = TRUE` (the load
    # observer) skips a link set that is already being asked. Returns FALSE
    # when nothing was asked.
    ask_signs <- function(links, after_done = NULL, after_sync = NULL, from_load = FALSE) {
      if (!is.data.frame(links) || nrow(links) == 0) return(invisible(FALSE))
      if (!is.null(sign_pending)) {
        if (from_load && setequal(sign_link_keys(links), sign_link_keys(sign_pending$links))) {
          return(invisible(FALSE))
        }
        # merge what was still pending (e.g. a dialog another modal replaced)
        links <- rbind(sign_pending$links, links, make.row.names = FALSE)
        links <- links[!duplicated(sign_link_keys(links)), , drop = FALSE]
        rownames(links) <- NULL
      }
      afters <- c(if (!is.null(sign_pending)) sign_pending$afters,
                  if (is.function(after_done)) list(after_done))
      syncs <- c(if (!is.null(sign_pending)) sign_pending$syncs,
                 if (is.function(after_sync)) list(after_sync))
      sign_pending <<- list(links = links, afters = afters, syncs = syncs)
      sign_choice$open(links, element_labels(), function(signs) {
        sign_pending <<- NULL
        tryCatch({
          if (is.null(signs)) {
            untick_unsigned(links)
          } else {
            parts <- split_removed_links(links, signs)
            if (nrow(parts$removed) > 0) untick_unsigned(parts$removed)
            isa_data$adjacency_matrices <- apply_chosen_signs(isa_data$adjacency_matrices,
                                                              parts$signed, parts$signs)
          }
          for (f in afters) f()
          sync_to_project_data()
          for (f in syncs) f()
        }, error = function(e) {
          debug_log(paste("Sign choice apply failed:", e$message), "ERROR")
          showNotification(format_user_error(e, i18n = i18n,
                           context_key = "common.messages.context_matrix_rebuild"),
                           type = "error", session = session)
        })
      })
      invisible(TRUE)
    }

    # End of a save: sync now, or — when the save declared links without a
    # sign — once the user has answered the dialog (syncing first would let
    # the project-load observer re-detect the same links). `on_saved()` (the
    # "saved" toast) runs after the sync, so it never announces a save that
    # is still waiting for its signs.
    finish_save <- function(links, on_saved = NULL) {
      if (isTRUE(ask_signs(links, after_sync = on_saved))) return(invisible(TRUE))
      sync_to_project_data()
      if (is.function(on_saved)) on_saved()
      invisible(FALSE)
    }

    # Rebuild one source->target connection matrix from an element's LinkedX
    # column, preserving user-edited cells and surfacing stale/dropped edges.
    # Completes the N:M wiring for es_gb / mpf_es / p_mpf / a_p / d_a (gb_d keeps
    # its own closing-loop builder). Fixes the "no diagram" symptom (#4) where
    # only gb_d was ever built. Returns the unsigned-link record (new links with
    # no sign yet; empty on error) for finish_save().
    rebuild_transition <- function(element_df, linked_col, target_ids, matrix_key) {
      tryCatch({
        rebuilt <- rebuild_matrix_from_linked(
          element_df = element_df, linked_col = linked_col,
          source_ids = element_df$ID, target_ids = target_ids,
          element_confidence_col = "Confidence",
          existing_matrix    = isa_data$adjacency_matrices[[matrix_key]],
          user_edited_matrix = isa_data$user_edited_matrices[[matrix_key]])
        isa_data$adjacency_matrices[[matrix_key]]   <- rebuilt$matrix
        isa_data$user_edited_matrices[[matrix_key]] <- rebuilt$user_edited
        if (length(rebuilt$stale_linked_ids) > 0) {
          showNotification(paste(i18n$t("modules.isa.data_entry.common.stale_linked_ids_skipped"),
                           paste(rebuilt$stale_linked_ids, collapse = ", ")),
                           type = "warning", duration = 6, session = session)
        }
        if (length(rebuilt$dropped_user_edits) > 0) {
          showNotification(paste(i18n$t("modules.isa.data_entry.common.dropped_user_edits"),
                           length(rebuilt$dropped_user_edits)),
                           type = "warning", duration = 8, session = session)
        }
        tag_unsigned_links(rebuilt$unsigned_links, matrix_key)
      }, error = function(e) {
        debug_log(paste(matrix_key, "rebuild failed:", e$message), "ERROR")
        showNotification(format_user_error(e, i18n = i18n,
                         context_key = "common.messages.context_matrix_rebuild"),
                         type = "error", session = session)
        new_unsigned_links()
      })
    }

    # Merge the rows a collector gathered from LIVE panels with the rows this
    # category already holds, so a Save after a project load / import keeps the
    # loaded elements (they have panel ids but no form panels, so collectors
    # cannot see them — review 2026-10-07 N1). Optionally re-derives a blank
    # LinkedX of carried-over rows from the stored matrix so rebuild_transition()
    # does not clear their edges.
    merge_saved <- function(key, prefix, collected, col_names,
                            linked_col = NULL, matrix_key = NULL) {
      pids <- isa_data[[paste0(prefix, "_panel_ids")]]
      live <- live_panel_ids(input, prefix, pids)
      # WS-4: only the six element categories carry indicator fields; Responses
      # (prefix "r") keep their original column set (plan rulings 3 and 9).
      is_el <- prefix %in% names(ISA_PREFIX_ELEMENT_KEY)
      cols <- if (is_el) c(col_names, ISA_INDICATOR_COLUMNS) else col_names
      # Indicator fields come from the third panel row for live rows; loaded
      # rows carry theirs over by ID inside merge_collected_with_existing().
      if (is_el && is.data.frame(collected) && nrow(collected) > 0 && "ID" %in% names(collected)) {
        ind <- collect_indicator_inputs(input, prefix, collected$ID)
        collected <- cbind(collected[, setdiff(names(collected), ISA_INDICATOR_COLUMNS), drop = FALSE],
                           ind[match(collected$ID, ind$ID), setdiff(names(ind), "ID"), drop = FALSE])
      }
      previous <- isa_data[[key]]
      df <- merge_collected_with_existing(previous, collected, pids, live, cols)
      if (is_el) df <- apply_registry_snapshot(df, previous)
      if (!is.null(linked_col) && !is.null(matrix_key)) {
        df <- fill_linked_from_matrix(df, linked_col,
                                      isa_data$adjacency_matrices[[matrix_key]], live)
      }
      df
    }

    # Apply a saved/imported isa_data list into this module's reactiveValues.
    # = load_isa_elements_from_saved (copies element dfs, adjacency_matrices,
    #   loop_connections, case_info) + the L6-hardened id reconcile loop that
    #   canonicalizes IDs and sets *_panel_ids. Shared by the project-load
    #   observer and the Excel import handler. Caller sets data_initialized().
    # `from_load = TRUE` for the project-load observer (it re-runs on every
    # project write, so it does not re-ask a link set already being asked);
    # `after_signs()` runs once the sign dialog is answered and synced.
    apply_saved_isa <- function(saved_isa, from_load = FALSE, after_signs = NULL) {
      # Copies counters, loop_connections, case_info, bot_data, and the saved
      # matrices into the module reactiveValues (element dfs get lowercased here
      # for the table view, then overwritten below with the reconciled versions).
      load_isa_elements_from_saved(isa_data, saved_isa)

      # Reconcile element IDs (repairing legacy duplicates) and rebuild empty
      # forward matrices from label-form LinkedX (resolved BY NAME) via the
      # shared pure pipeline — the SAME recovery the sidebar Import Data menu
      # uses, so both import doors behave identically.
      # NB: recover_isa_data reconciles the RAW saved df (uppercase ID), NOT the
      # lowercased copy load_isa_elements_from_saved just wrote — keying on
      # lowercase 'id' was the L6 'no elements' bug.
      rec <- recover_isa_data(saved_isa, id_store)
      # A category the saved data holds as an empty table is copied too: a CLD
      # delete that emptied it must not leave the old rows here, or the next
      # save writes them back into the project (v1.36.1). A category the saved
      # data does not mention at all is left as it is.
      for (k in names(rec$elements)) {
        if (nrow(rec$elements[[k]]) > 0 || is.data.frame(saved_isa[[k]])) {
          isa_data[[k]] <- rec$elements[[k]]
        }
      }
      for (p in names(rec$panel_ids)) isa_data[[p]] <- rec$panel_ids[[p]]
      isa_data$adjacency_matrices <- rec$adjacency_matrices
      # M12: restore saved user-edited flags (fall back to all-FALSE for old saves).
      # restore_user_edited_matrices() aligns dims to the post-reconcile adjacency_matrices,
      # then overlays saved TRUE cells by dimname intersection — safe for size changes.
      # rec$user_edited_matrices only holds all-FALSE entries for fell-back matrices;
      # the SAVED flags (from project$data$isa_data$user_edited_matrices, written by the
      # fixed sync_to_project_data) are the authoritative source for user edits.
      isa_data$user_edited_matrices <- restore_user_edited_matrices(
        saved_ue     = saved_isa$user_edited_matrices,
        adj_matrices = isa_data$adjacency_matrices
      )
      # Re-derive LinkedGB/D/A/P columns for responses from the imported matrices.
      # recover_isa_data reconciles response rows but does NOT populate Linked*
      # columns — those edges live only in the Matrix_* sheets. Without this, a
      # re-save of the Responses tab would rebuild matrices from empty Linked*
      # and wipe the imported edges.
      rederive_response_links()
      any_repaired      <- rec$repaired
      any_rows_in       <- rec$any_rows_in
      any_panel_ids_out <- rec$any_panel_ids_out

      if (any_repaired) {
        showNotification(i18n$t("modules.isa.data_entry.common.ids_repaired_on_load"),
                         type = "warning", duration = 8, session = session)
      }
      if (any_rows_in && !any_panel_ids_out) {
        showNotification(i18n$t("modules.isa.data_entry.common.no_elements_loaded"),
                         type = "warning", duration = 10, session = session)
      }
      # Links that exist only in LinkedX columns have no sign in the file:
      # ask for them (Confirm writes the signs, Cancel unticks them), then
      # re-derive the responses' Linked* from the signed matrices and sync.
      asked <- ask_signs(rec$unsigned_links, after_done = rederive_response_links,
                         after_sync = after_signs, from_load = from_load)
      invisible(list(signs_pending = isTRUE(asked)))
    }

    # Responses' Linked* columns re-derived from the R-arm matrices. Works on a
    # LOCAL copy and reassigns once to avoid per-cell assignment into a
    # reactiveValues slot.
    rederive_response_links <- function() {
      r <- isa_data$responses
      if (!is.data.frame(r) || nrow(r) == 0) return(invisible(NULL))
      am <- isa_data$adjacency_matrices
      r$LinkedGB <- ""; r$LinkedD <- ""; r$LinkedA <- ""; r$LinkedP <- ""
      r$LinkedMPF <- ""; r$LinkedR <- ""
      for (i in seq_len(nrow(r))) {
        rid <- as.character(r$ID[i])
        r$LinkedGB[i] <- rederive_linked_from_matrix(am$gb_r, rid, "col")
        r$LinkedD[i]  <- rederive_linked_from_matrix(am$r_d,  rid, "row")
        r$LinkedA[i]  <- rederive_linked_from_matrix(am$r_a,  rid, "row")
        r$LinkedP[i]  <- rederive_linked_from_matrix(am$r_p,  rid, "row")
        r$LinkedMPF[i] <- rederive_linked_from_matrix(am$r_mpf, rid, "row")
        r$LinkedR[i]   <- rederive_linked_from_matrix(am$r_r,   rid, "row")
      }
      isa_data$responses <- r
      invisible(NULL)
    }

    # Load saved ISA data when a project becomes active.
    # NB: observeEvent() never compares values — this handler re-runs on EVERY
    # write to project_data_reactive (module saves, CLD edits, imports), not only
    # when project_id changes (review 2026-10-07 N21). So we track the last-seen
    # project_id ourselves: on a REAL project change (New Project / load another
    # project) the module state is cleared first, otherwise apply_saved_isa()
    # only overwrites non-empty categories and the previous project's elements
    # leak into the new one (review 2026-10-07 N2).
    # Warn (never repair) when matrices do not line up with the element lists:
    # the CLD reads cells by position, so links would attach to the wrong
    # nodes. This observer fires on every project write, so only warn when the
    # set of findings changes.
    alignment_state <- new.env(parent = emptyenv())
    alignment_state$last <- character(0)
    warn_if_matrices_misaligned <- function() {
      findings <- validate_matrix_alignment(isolate(reactiveValuesToList(isa_data)))
      changed <- !identical(findings, alignment_state$last)
      alignment_state$last <- findings
      if (length(findings) > 0 && changed) {
        debug_log(paste("Matrix alignment:", paste(findings, collapse = "; ")), "ISA LOAD WARN")
        fmt <- i18n$t("modules.isa.data_entry.common.matrices_misaligned_on_load")
        msg <- if (grepl("%d", fmt, fixed = TRUE)) sprintf(fmt, length(findings)) else fmt
        showNotification(msg, type = "warning", duration = 12, session = session)
      }
    }

    # WS-3b model check: warn (never fix). L1 (element named like an instrument/
    # measure) lists names as a warning; L2 (Response without feedback) is a
    # count-only message. Keys are stable element IDs, sorted; only NEW findings
    # notify, so equivalent re-saves, unrelated edits and fixes stay silent.
    # Reset on project change (see the project observer below).
    typing_state <- new.env(parent = emptyenv())
    typing_state$last <- character(0)
    typing_state$notified <- 0L
    warn_if_mistyped <- function() {
      if (!exists("typing_lint_from_isa", mode = "function")) return(invisible(NULL))
      f <- typing_lint_from_isa(isolate(reactiveValuesToList(isa_data)))
      keys <- sort(if (nrow(f) > 0) paste0(f$rule, ":", f$node_id) else character(0))
      new_keys <- setdiff(keys, typing_state$last)
      typing_state$last <- keys
      if (length(new_keys) == 0) return(invisible(NULL))
      debug_log(paste("Model check:", paste(keys, collapse = "; ")), "ISA LINT")
      typing_state$notified <- typing_state$notified + 1L
      l1 <- f[f$rule == "L1", , drop = FALSE]
      if (any(startsWith(new_keys, "L1:")) && nrow(l1) > 0) {
        shown <- paste(head(paste0("“", l1$name, "”"), 5), collapse = ", ")
        if (nrow(l1) > 5) shown <- paste0(shown, ", …")
        fmt <- i18n$t("modules.isa.data_entry.common.typing_lint_found")
        msg <- if (grepl("%1$d", fmt, fixed = TRUE)) tryCatch(sprintf(fmt, nrow(l1), shown), error = function(e) fmt) else fmt
        showNotification(msg, type = "warning", duration = 15, session = session)
      }
      n2 <- sum(f$rule == "L2")
      if (any(startsWith(new_keys, "L2:")) && n2 > 0) {
        fmt2 <- i18n$t("modules.isa.data_entry.common.typing_lint_l2_count")
        msg2 <- if (grepl("%1$d", fmt2, fixed = TRUE)) tryCatch(sprintf(fmt2, n2), error = function(e) fmt2) else fmt2
        showNotification(msg2, type = "message", duration = 10, session = session)
      }
    }

    # WS-4 registry drift: warn (never rewrite). Same dedup/reset pattern as the
    # typing lint (only NEW findings toast; reset on project change). A sticky
    # toast plus a persistent link under the header open the review modal, so
    # dismissing the toast never loses access (plan ruling 5).
    drift_state <- new.env(parent = emptyenv())
    drift_state$last <- character(0)
    drift_state$notified <- 0L
    drift_state$findings <- NULL
    drift_rv <- reactiveVal(NULL)            # drives output$indicator_drift_bar

    refresh_drift_findings <- function() {
      d <- indicator_drift(isolate(reactiveValuesToList(isa_data)))
      drift_state$findings <- d
      drift_rv(d)
      d
    }

    drift_count_msg <- function(key, n) {
      fmt <- i18n$t(key)
      if (grepl("%1$d", fmt, fixed = TRUE)) tryCatch(sprintf(fmt, n), error = function(e) fmt) else fmt
    }

    warn_if_indicator_drift <- function() {
      d <- refresh_drift_findings()
      keys <- indicator_drift_keys(d)
      new_keys <- setdiff(keys, drift_state$last)
      drift_state$last <- keys
      if (length(new_keys) == 0) return(invisible(NULL))
      drift_state$notified <- drift_state$notified + 1L
      n_upd <- sum(d$status == "updated")
      n_mis <- sum(d$status == "missing")
      msg <- paste(c(
        if (n_upd > 0) drift_count_msg("modules.indicator_registry.drift_found", n_upd),
        if (n_mis > 0) drift_count_msg("modules.indicator_registry.drift_found_missing", n_mis)
      ), collapse = " ")
      showNotification(msg, id = ns("indicator_drift"), type = "warning", duration = NULL, session = session,
                       action = actionLink(ns("indicator_drift_open_toast"),
                                           i18n$t("modules.indicator_registry.drift_review")))
    }

    output$indicator_drift_bar <- renderUI({
      d <- drift_rv()
      if (!is.data.frame(d) || nrow(d) == 0) return(NULL)
      div(class = "alert alert-warning py-1 px-2 mb-2",
          actionLink(ns("indicator_drift_open"),
                     paste0(i18n$t("modules.indicator_registry.drift_link"), " (", nrow(d), ")")))
    })

    drift_diff_table <- function(row) {
      tags$table(class = "table table-sm mb-2",
        tags$thead(tags$tr(tags$th(i18n$t("modules.indicator_registry.drift_col_field")),
                           tags$th(i18n$t("modules.indicator_registry.drift_col_element")),
                           tags$th(i18n$t("modules.indicator_registry.drift_col_registry")))),
        tags$tbody(
          tags$tr(tags$td(i18n$t("modules.indicator_registry.field_indicator")),
                  tags$td(row$element_indicator), tags$td(row$registry_indicator)),
          tags$tr(tags$td(i18n$t("modules.indicator_registry.field_unit")),
                  tags$td(row$element_unit), tags$td(row$registry_unit)),
          tags$tr(tags$td(i18n$t("modules.indicator_registry.field_data_source")),
                  tags$td(row$element_source), tags$td(row$registry_source))))
    }

    show_drift_modal <- function() {
      d <- drift_state$findings
      if (!is.data.frame(d) || nrow(d) == 0) return(invisible(NULL))
      upd <- d[d$status == "updated", , drop = FALSE]
      mis <- d[d$status == "missing", , drop = FALSE]
      showModal(modalDialog(
        title = i18n$t("modules.indicator_registry.drift_title"),
        if (nrow(upd) > 0) tagList(
          h5(i18n$t("modules.indicator_registry.drift_status_updated")),
          p(i18n$t("modules.indicator_registry.drift_explain")),
          checkboxGroupInput(ns("indicator_drift_ids"), NULL,
            choiceNames = lapply(seq_len(nrow(upd)), function(i) tagList(
              strong(paste0(upd$element_name[i], " (", upd$registry_id[i], ": ",
                            upd$snapshot_revision[i], " → ", upd$current_revision[i], ")")),
              drift_diff_table(upd[i, , drop = FALSE]))),
            choiceValues = paste0(upd$element_key, ":", upd$element_id))),
        if (nrow(mis) > 0) tagList(
          h5(i18n$t("modules.indicator_registry.drift_status_missing")),
          p(class = "text-muted", i18n$t("modules.indicator_registry.drift_missing_explain")),
          tags$ul(lapply(seq_len(nrow(mis)), function(i)
            tags$li(paste0(mis$element_name[i], " (", mis$registry_id[i], ")"))))),
        footer = if (nrow(upd) > 0) {
          tagList(modalButton(i18n$t("common.buttons.cancel")),
                  actionButton(ns("indicator_drift_apply"), i18n$t("modules.indicator_registry.drift_apply"),
                               class = "btn-primary"))
        } else {
          modalButton(i18n$t("common.buttons.close"))
        }))
    }
    observeEvent(input$indicator_drift_open, show_drift_modal())
    observeEvent(input$indicator_drift_open_toast, show_drift_modal())

    observeEvent(input$indicator_drift_apply, {
      d <- drift_state$findings
      valid <- if (is.data.frame(d) && nrow(d) > 0) {
        paste0(d$element_key, ":", d$element_id)[d$status == "updated"]
      } else character(0)
      picks <- intersect(as.character(input$indicator_drift_ids), valid)   # drops bogus and missing picks
      for (key in unique(sub(":.*$", "", picks))) {
        ids <- sub("^[^:]+:", "", picks[startsWith(picks, paste0(key, ":"))])
        isa_data[[key]] <- apply_registry_resnapshot(isa_data[[key]], ids)
      }
      removeModal()
      d <- refresh_drift_findings()
      drift_state$last <- indicator_drift_keys(d)
      if (nrow(d) == 0) removeNotification(ns("indicator_drift"), session = session)
      if (length(picks) > 0) sync_to_project_data()
    })

    last_loaded_project_id <- NULL
    ex0_project <- reactiveVal(NULL)   # Exercise 0 form follows the active project
    observeEvent(project_data_reactive()$project_id, {
      project <- project_data_reactive()
      pid <- project$project_id
      # A write that carries exactly this module's last sync (e.g. the
      # pipeline adding a regenerated CLD) has nothing to load, and loading
      # it would drop rows still waiting for the sign dialog.
      if (identical(pid, last_loaded_project_id) && !is.null(last_synced_isa) &&
          identical(project$data$isa_data, last_synced_isa)) {
        return()
      }
      if (!identical(pid, last_loaded_project_id)) {
        if (!is.null(last_loaded_project_id)) {
          debug_log("Project changed - clearing ISA module state", "ISA Module")
          .reset_isa_state()
          isa_data$case_info <- list()   # Exercise 0 belongs to the old project too
          typing_state$last <- character(0)   # WS-3b: a new project is linted afresh
          drift_state$last <- character(0)     # WS-4: a new project is checked afresh
          drift_state$findings <- NULL
          drift_rv(NULL)
          removeNotification(ns("indicator_drift"), session = session)
        }
        last_loaded_project_id <<- pid
        ex0_project(pid)
      }
      if (!is.null(project) && !is.null(project$data) && !is.null(project$data$isa_data)) {
        debug_log("Loading saved ISA data on project change", "ISA Module")
        apply_saved_isa(project$data$isa_data, from_load = TRUE)
        data_initialized(TRUE)
        warn_if_matrices_misaligned()
        warn_if_mistyped()
        warn_if_indicator_drift()
      } else {
        debug_log("No saved ISA data found - starting fresh", "ISA Module")
      }
    }, ignoreNULL = FALSE)

    # Render ISA header ----
    output$isa_header <- renderUI({
      create_module_header(
        ns = ns,
        title_key = "modules.isa.data_entry.title",
        subtitle_key = "modules.isa.data_entry.subtitle",
        help_id = "help_main",
        i18n = i18n
      )
    })

    # Render tab panel UI with translated titles ----
    output$isa_tabs_ui <- renderUI({
      tabsetPanel(id = ns("isa_tabs"),
        tabPanel(i18n$t("modules.isa.data_entry.ex0.exercise_0_complexity"), value = "modules.isa.data_entry.ex0.exercise_0_complexity",
          uiOutput(ns("exercise_0_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.ex1.exercise_1_goods_benefits"), value = "modules.isa.data_entry.ex1.exercise_1_goods_benefits",
          uiOutput(ns("exercise_1_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.ex2a.exercise_2a_ecosystem_services"), value = "modules.isa.data_entry.ex2a.exercise_2a_ecosystem_services",
          uiOutput(ns("exercise_2a_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.ex2b.exercise_2b_marine_processes"), value = "modules.isa.data_entry.ex2b.exercise_2b_marine_processes",
          uiOutput(ns("exercise_2b_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.ex3.exercise_3_pressures"), value = "modules.isa.data_entry.ex3.exercise_3_pressures",
          uiOutput(ns("exercise_3_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.ex4.exercise_4_activities"), value = "modules.isa.data_entry.ex4.exercise_4_activities",
          uiOutput(ns("exercise_4_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.ex1.exercise_5_drivers"), value = "modules.isa.data_entry.ex1.exercise_5_drivers",
          uiOutput(ns("exercise_5_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.ex6.exercise_6_closing_loop"), value = "modules.isa.data_entry.ex6.exercise_6_closing_loop",
          uiOutput(ns("exercise_6_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.responses.tab_title"), value = "modules.isa.data_entry.responses.tab_title",
          uiOutput(ns("responses_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.common.exercises_7_9_cld"), value = "modules.isa.data_entry.common.exercises_7_9_cld",
          uiOutput(ns("exercise_789_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.common.exercises_10_12_analysis"), value = "modules.isa.data_entry.common.exercises_10_12_analysis",
          uiOutput(ns("exercise_101112_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.common.bot_graphs"), value = "modules.isa.data_entry.common.bot_graphs",
          uiOutput(ns("bot_graphs_content"))
        ),
        tabPanel(i18n$t("modules.isa.data_entry.common.data_management"), value = "modules.isa.data_entry.common.data_management",
          uiOutput(ns("data_management_content"))
        )
      )
    })

    # Render Navigation UI (breadcrumb + progress bar) ----
    output$navigation_ui <- renderUI({
      current <- current_exercise()
      total <- length(tab_names)

      tagList(
        # Breadcrumb
        create_breadcrumb(
          items = list(
            list(label = i18n$t("common.labels.home"), icon = "home"),
            list(label = i18n$t("modules.isa.data_entry.title"), icon = "clipboard"),
            list(label = tab_names[current])
          ),
          i18n = i18n
        ),

        # Progress Bar
        create_progress_bar(
          current = current,
          total = total,
          title = i18n$t("modules.isa.data_entry.exercise_progress"),
          i18n = i18n
        )
      )
    })

    # Render Navigation Buttons ----
    output$nav_buttons_ui <- renderUI({
      current <- current_exercise()
      total <- length(tab_names)

      create_nav_buttons(
        ns = ns,
        show_back = current > 1,
        show_next = current < total,
        back_enabled = current > 1,
        next_enabled = current < total,
        next_label = if (current == total - 1) "common.buttons.finish" else "common.buttons.next",
        i18n = i18n
      )
    })

    # Navigation Observers ----
    # Handle Back button click
    observeEvent(input$nav_back, {
      current <- current_exercise()
      if (current > 1) {
        new_index <- current - 1
        current_exercise(new_index)

        # Update tabsetPanel to show previous tab
        updateTabsetPanel(
          session = session,
          inputId = "isa_tabs",
          selected = tab_names[new_index]
        )
      }
    })

    # Handle Next button click
    observeEvent(input$nav_next, {
      current <- current_exercise()
      total <- length(tab_names)
      if (current < total) {
        new_index <- current + 1
        current_exercise(new_index)

        # Update tabsetPanel to show next tab
        updateTabsetPanel(
          session = session,
          inputId = "isa_tabs",
          selected = tab_names[new_index]
        )
      }
    })

    # Sync current_exercise when user manually clicks tabs
    observe({
      tab <- input$isa_tabs
      if (!is.null(tab)) {
        index <- which(tab_names == tab)

        if (length(index) > 0) {
          current_exercise(index[1])
        }
      }
    })

    # Render Exercise 0 content ----
    output$exercise_0_content <- renderUI({
      # Show what the project already holds (feedback 2026-12-14 "No data"):
      # the saved case info, else the project's own metadata. Re-renders when
      # case_info changes (load / Save Exercise 0); metadata is read isolated
      # so an unrelated project write does not wipe what the user is typing.
      ex0_project()   # re-render on a real project change, even when case_info stays empty
      pd0 <- isolate(project_data_reactive())
      md <- if (is.list(pd0$data$metadata)) pd0$data$metadata else list()
      # The project name lives at the project root; skip the untouched default
      if (is.null(md$project_name) && !identical(pd0$project_name, "New Project")) {
        md$project_name <- pd0$project_name
      }
      ex0 <- exercise0_values(isa_data$case_info, md)
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.ex4.unfolding_complexity_and_impacts_on_welfare")),
          actionButton(ns("help_ex0"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        # P31: the name follows the ISA handbook; say what the step is for.
        p(class = "text-muted", i18n$t("modules.isa.data_entry.ex0.sets_context")),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.understand_the_complexity_of_your_case_study_and_i")),
          p(i18n$t("modules.isa.this_preliminary_exercise_helps_you_explore_the_fu"))
        ),

        fluidRow(
          column(6,
            h5(i18n$t("modules.isa.data_entry.common.case_study_context")),
            textInput(ns("case_name"), i18n$t("common.labels.case_study_name"), value = ex0$name, placeholder = i18n$t("modules.isa.data_entry.common.eg_baltic_sea_fisheries")),
            textAreaInput(ns("case_description"), i18n$t("common.labels.brief_description"), value = ex0$description,
                         placeholder = i18n$t("modules.isa.data_entry.common.describe_your_marine_case_study_context"),
                         rows = 4),
            textInput(ns("geographic_scope"), i18n$t("modules.isa.data_entry.common.geographic_scope"), value = ex0$geographic_scope, placeholder = i18n$t("modules.isa.data_entry.common.eg_baltic_sea_north_atlantic")),
            textInput(ns("temporal_scope"), i18n$t("modules.isa.data_entry.common.temporal_scope"), value = ex0$temporal_scope, placeholder = i18n$t("modules.isa.data_entry.common.eg_2000_2024"))
          ),
          column(6,
            h5(i18n$t("modules.isa.data_entry.common.initial_complexity_mapping")),
            textAreaInput(ns("welfare_impacts"), i18n$t("modules.isa.data_entry.ex4.identified_welfare_impacts"), value = ex0$welfare_impacts,
                         placeholder = i18n$t("modules.isa.data_entry.welfare_impacts_prompt"),
                         rows = 4),
            textAreaInput(ns("key_stakeholders"), i18n$t("modules.isa.data_entry.common.key_stakeholders"), value = ex0$key_stakeholders,
                         placeholder = i18n$t("modules.isa.data_entry.common.who_is_affected_who_makes_decisions"),
                         rows = 4)
          )
        ),

        actionButton(ns("save_ex0"), i18n$t("modules.isa.data_entry.ex0.save_exercise_0"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercise 1 content ----
    output$exercise_1_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.ex789.specifying_goods_and_benefits_gb")),
          actionButton(ns("help_ex1"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.identify_and_classify_the_goods_and_benefits_deriv")),
          p(i18n$t("modules.isa.data_entry.instructions.ex1"))
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex789.add_goods_and_benefits")),
            uiOutput(ns("gb_entries")),
            actionButton(ns("add_gb"), i18n$t("modules.isa.data_entry.ex789.add_goodbenefit"), icon = icon("plus"), class = "btn-success"),
            hr()
          )
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex789.current_goods_and_benefits")),
            DTOutput(ns("gb_table")),
            element_table_tools_ui(ns, "gb", i18n)
          )
        ),

        actionButton(ns("save_ex1"), i18n$t("modules.isa.data_entry.ex1.save_exercise_1"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercise 2a content ----
    output$exercise_2a_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.ex789.ecosystem_services_es_affecting_goods_and_benefits")),
          actionButton(ns("help_ex2a"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.identify_ecosystem_services_that_contribute_to_eac")),
          p(i18n$t("modules.isa.data_entry.instructions.ex2a"))
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex789.add_ecosystem_services")),
            uiOutput(ns("es_entries")),
            actionButton(ns("add_es"), i18n$t("modules.isa.data_entry.ex789.add_ecosystem_service"), icon = icon("plus"), class = "btn-success"),
            hr()
          )
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex789.current_ecosystem_services")),
            DTOutput(ns("es_table")),
            element_table_tools_ui(ns, "es", i18n)
          )
        ),

        actionButton(ns("save_ex2a"), i18n$t("modules.isa.data_entry.ex2a.save_exercise_2a"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercise 2b content ----
    output$exercise_2b_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.common.marine_processes_and_functioning_mpf")),
          actionButton(ns("help_ex2b"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.identify_marine_processes_that_support_ecosystem_s")),
          p(i18n$t("modules.isa.data_entry.instructions.ex2b"))
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.common.add_marine_processes_and_functioning")),
            uiOutput(ns("mpf_entries")),
            actionButton(ns("add_mpf"), i18n$t("modules.isa.data_entry.common.add_marine_process"), icon = icon("plus"), class = "btn-success"),
            hr()
          )
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.common.current_marine_processes")),
            DTOutput(ns("mpf_table")),
            element_table_tools_ui(ns, "mpf", i18n)
          )
        ),

        actionButton(ns("save_ex2b"), i18n$t("modules.isa.data_entry.ex2b.save_exercise_2b"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercise 3 content ----
    output$exercise_3_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.ex3.specifying_pressures_on_state_changes")),
          actionButton(ns("help_ex3"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.identify_pressures_that_affect_marine_processes_an")),
          p(i18n$t("modules.isa.data_entry.instructions.ex3"))
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.common.add_pressures")),
            uiOutput(ns("p_entries")),
            actionButton(ns("add_p"), i18n$t("modules.isa.data_entry.common.add_pressure"), icon = icon("plus"), class = "btn-success"),
            hr()
          )
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.common.current_pressures")),
            DTOutput(ns("p_table")),
            element_table_tools_ui(ns, "p", i18n)
          )
        ),

        actionButton(ns("save_ex3"), i18n$t("modules.isa.data_entry.ex3.save_exercise_3"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercise 4 content ----
    output$exercise_4_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.common.specifying_activities_affecting_pressures")),
          actionButton(ns("help_ex4"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.identify_human_activities_that_generate_pressures_")),
          p(i18n$t("modules.isa.data_entry.instructions.ex4"))
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.common.add_activities")),
            uiOutput(ns("a_entries")),
            actionButton(ns("add_a"), i18n$t("modules.isa.data_entry.common.add_activity"), icon = icon("plus"), class = "btn-success"),
            hr()
          )
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.common.current_activities")),
            DTOutput(ns("a_table")),
            element_table_tools_ui(ns, "a", i18n)
          )
        ),

        actionButton(ns("save_ex4"), i18n$t("modules.isa.data_entry.ex4.save_exercise_4"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercise 5 content ----
    output$exercise_5_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.ex1.drivers_giving_rise_to_activities")),
          actionButton(ns("help_ex5"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.identify_the_underlying_drivers_that_motivate_huma")),
          p(i18n$t("modules.isa.data_entry.instructions.ex5"))
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex1.add_drivers")),
            uiOutput(ns("d_entries")),
            actionButton(ns("add_d"), i18n$t("modules.isa.data_entry.ex1.add_driver"), icon = icon("plus"), class = "btn-success"),
            hr()
          )
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex1.current_drivers")),
            DTOutput(ns("d_table")),
            element_table_tools_ui(ns, "d", i18n)
          )
        ),

        actionButton(ns("save_ex5"), i18n$t("modules.isa.data_entry.ex5.save_exercise_5"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercise 6 content ----
    output$exercise_6_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.ex1.closing_the_loop_drivers_to_goods_benefits")),
          actionButton(ns("help_ex6"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.complete_the_feedback_loop_by_linking_drivers_back")),
          p(i18n$t("modules.isa.this_creates_the_circular_dapsiwrm_framework_showi"))
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex1.driver_to_goodsbenefits_connections")),
            p(i18n$t("modules.isa.select_drivers_and_the_goodsbenefits_they_influenc")),
            uiOutput(ns("loop_connections"))
          )
        ),

        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.common.loop_closure_summary")),
            plotOutput(ns("loop_diagram"), height = PLOT_HEIGHT_MD)
          )
        ),

        actionButton(ns("save_ex6"), i18n$t("modules.isa.data_entry.ex6.save_exercise_6"), class = "btn-primary"),
        hr()
      )
    })

    # Render Responses & Measures content ----
    output$responses_content <- renderUI({
      tagList(
        wellPanel(
          h4(i18n$t("modules.isa.data_entry.responses.tab_title"),
             actionButton(ns("help_responses"), label = NULL, icon = icon("circle-question"),
                          class = "btn-link", style = "padding:0 .4rem;")),
          p(i18n$t("modules.isa.data_entry.responses.purpose"))
        ),
        tags$div(id = ns("r_entries")),
        actionButton(ns("add_response"), i18n$t("modules.isa.data_entry.responses.add"),
                     class = "btn-primary"),
        actionButton(ns("save_responses"), i18n$t("modules.isa.data_entry.responses.save"),
                     class = "btn-success"),
        DT::DTOutput(ns("r_table")),
            element_table_tools_ui(ns, "r", i18n)
      )
    })

    output$r_table <- DT::renderDT({
      render_element_table(isa_data$responses)
    })

    # Editable element tables (feedback 2026-12-10 "Not possible to edit",
    # 2026-12-14 "No data") ----
    # Loaded/imported elements have no form panels, so the "Current ..." table
    # is where they are corrected: cells edit in place (ID and Linked* stay
    # locked: links go through the forms / connection matrix) and selected
    # rows can be deleted. Elements still open in a form above are edited
    # there, so a later Save of the form cannot overwrite a table edit.
    table_refresh <- reactiveVal(0)
    render_element_table <- function(df) {
      table_refresh()   # bumped to re-draw a refused edit back to its old value
      if (!is.data.frame(df) || ncol(df) == 0) {
        return(DT::datatable(data.frame(), rownames = FALSE, options = list(pageLength = 10)))
      }
      DT::datatable(df, rownames = FALSE, selection = "multiple",
                    options = list(pageLength = 10),
                    editable = list(target = "cell",
                                    disable = list(columns = isa_table_locked_cols(names(df)) - 1L)))
    }
    isa_table_slots <- c(gb = "goods_benefits", es = "ecosystem_services",
                         mpf = "marine_processes", p = "pressures",
                         a = "activities", d = "drivers", r = "responses")
    element_id_col <- function(df) match("id", tolower(names(df)))

    for (slot_prefix in names(isa_table_slots)) local({
      prefix <- slot_prefix
      key <- isa_table_slots[[prefix]]
      tracker <- paste0(prefix, "_panel_ids")
      pending_delete <- reactiveVal(character(0))

      observeEvent(input[[paste0(prefix, "_table_cell_edit")]], {
        info <- input[[paste0(prefix, "_table_cell_edit")]]
        df <- isa_data[[key]]
        refuse <- function(msg_key) {
          showNotification(i18n$t(msg_key), type = "warning")
          table_refresh(table_refresh() + 1)
        }
        if (!is.data.frame(df) || info$row < 1 || info$row > nrow(df)) return(refuse("modules.isa.data_entry.common.cell_not_editable"))
        row_id <- as.character(df[[element_id_col(df)]][info$row])
        if (row_id %in% live_panel_ids(input, prefix, isa_data[[tracker]])) {
          return(refuse("modules.isa.data_entry.common.edit_in_form_above"))
        }
        res <- apply_element_cell_edit(df, info$row, info$col + 1L, info$value)
        if (!isTRUE(res$ok)) return(refuse(res$error_key))
        isa_data[[key]] <- res$df
        if (!is.null(res$renamed)) {
          rn <- rename_element_in_matrices(isa_data$adjacency_matrices, isa_data$user_edited_matrices,
                                           prefix, res$renamed$old, res$renamed$new,
                                           ids = as.character(res$df[[element_id_col(res$df)]]))
          isa_data$adjacency_matrices   <- rn$am
          isa_data$user_edited_matrices <- rn$ue
        }
        sync_to_project_data()
        debug_log(sprintf("Table edit: %s row %d col %d", key, info$row, info$col + 1L), "ISA Module")
        showNotification(i18n$t("modules.isa.data_entry.common.change_saved"), type = "message", duration = 2)
      }, ignoreInit = TRUE)

      observeEvent(input[[paste0(prefix, "_delete_selected")]], {
        df <- isa_data[[key]]
        sel <- input[[paste0(prefix, "_table_rows_selected")]]
        if (!is.data.frame(df) || length(sel) == 0) {
          showNotification(i18n$t("modules.isa.data_entry.common.select_rows_to_delete"), type = "warning")
          return()
        }
        sel <- sel[sel >= 1 & sel <= nrow(df)]
        ids <- as.character(df[[element_id_col(df)]][sel])
        names_sel <- as.character(df[[match("name", tolower(names(df)))]][sel])
        pending_delete(ids)
        showModal(modalDialog(
          title = i18n$t("modules.isa.data_entry.common.delete_selected"),
          p(i18n$t("modules.isa.data_entry.common.confirm_delete_elements")),
          tags$ul(lapply(paste0(ids, ": ", names_sel), tags$li)),
          footer = tagList(
            modalButton(i18n$t("common.buttons.cancel")),
            actionButton(ns(paste0(prefix, "_delete_confirm")), i18n$t("common.buttons.delete"),
                         class = "btn-danger")
          ),
          easyClose = TRUE
        ))
      }, ignoreInit = TRUE)

      observeEvent(input[[paste0(prefix, "_delete_confirm")]], {
        ids <- pending_delete()
        removeModal()
        if (length(ids) == 0) return()
        elements <- lapply(isa_table_slots, function(k) isa_data[[k]])
        names(elements) <- unname(isa_table_slots)
        out <- delete_isa_elements(elements, key, ids,
                                   isa_data$adjacency_matrices, isa_data$user_edited_matrices,
                                   cat = prefix)
        for (k in names(out$elements)) {
          if (!is.null(out$elements[[k]])) isa_data[[k]] <- out$elements[[k]]
        }
        isa_data$adjacency_matrices   <- out$am
        isa_data$user_edited_matrices <- out$ue
        # Exercise 6 loop links point at GB / Drivers by ID
        lc <- isa_data$loop_connections
        if (is.data.frame(lc) && nrow(lc) > 0) {
          drop <- (if ("GBID" %in% names(lc)) lc$GBID %in% out$removed_ids else FALSE) |
                  (if ("DriverID" %in% names(lc)) lc$DriverID %in% out$removed_ids else FALSE)
          isa_data$loop_connections <- lc[!drop, , drop = FALSE]
        }
        for (rid in intersect(out$removed_ids, isa_data[[tracker]])) {
          removeUI(selector = paste0("#", ns(paste0(prefix, "_panel_", rid))))
        }
        isa_data[[tracker]] <- setdiff(isa_data[[tracker]], out$removed_ids)
        # Open Response forms link to other responses (R -> R): drop the
        # deleted ones from their selects, or the next Save brings them back.
        # Other categories' selects are refreshed by the linked_choice_targets
        # observers below.
        if (key == "responses") {
          r_df <- isa_data$responses
          r_ids <- if (is.data.frame(r_df) && nrow(r_df) > 0) as.character(r_df[[element_id_col(r_df)]]) else character(0)
          r_nms <- if (length(r_ids)) as.character(r_df[[match("name", tolower(names(r_df)))]]) else character(0)
          for (pid in live_panel_ids(input, "r", isa_data$r_panel_ids)) {
            keep <- r_ids != pid
            choices <- c("", if (any(keep)) paste0(r_ids[keep], ": ", r_nms[keep]))
            input_id <- paste0("r_linkedr_", pid)
            updateSelectInput(session, input_id, choices = choices,
                              selected = relabel_linked_selection(input[[input_id]], choices))
          }
        }
        pending_delete(character(0))
        sync_to_project_data()
        debug_log(sprintf("Deleted %d %s from the table", length(out$removed_ids), key), "ISA Module")
        showNotification(paste(i18n$t("modules.isa.data_entry.common.elements_deleted"),
                               length(out$removed_ids)), type = "message")
      }, ignoreInit = TRUE)
    })

    # Render Exercises 7-9 content ----
    output$exercise_789_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.common.causal_loop_diagram_creation_and_export")),
          actionButton(ns("help_ex789"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("modules.isa.data_entry.ex789.exercise_7")), " ", i18n$t("modules.isa.data_entry.ex4.creating_impact_based_cld_in_kumu")),
          p(strong(i18n$t("modules.isa.data_entry.ex789.exercise_8")), " ", i18n$t("modules.isa.data_entry.common.moving_from_causal_logic_chains_to_causal_loops")),
          p(strong(i18n$t("modules.isa.data_entry.ex789.exercise_9")), " ", i18n$t("modules.isa.data_entry.common.exporting_cld_for_further_analysis"))
        ),

        fluidRow(
          column(6,
            h5(i18n$t("modules.isa.data_entry.common.adjacency_matrix_review")),
            p(i18n$t("modules.isa.data_entry.ex101112.review_the_connections_between_dapsiwrm_elements")),
            p(tags$small(class = "text-muted", i18n$t("modules.isa.data_entry.matrix.cell_edit_hint"))),
            # Values are the stored SOURCE x TARGET matrix keys (review N38);
            # labels come from i18n (see ISA_MATRIX_REVIEW_CHOICES).
            # i18n-ref: modules.isa.data_entry.matrix.es_gb
            # i18n-ref: modules.isa.data_entry.matrix.mpf_es
            # i18n-ref: modules.isa.data_entry.matrix.p_mpf
            # i18n-ref: modules.isa.data_entry.matrix.a_p
            # i18n-ref: modules.isa.data_entry.matrix.d_a
            # i18n-ref: modules.isa.data_entry.matrix.gb_d
            # i18n-ref: modules.isa.data_entry.matrix.gb_r
            # i18n-ref: modules.isa.data_entry.matrix.r_d
            # i18n-ref: modules.isa.data_entry.matrix.r_a
            # i18n-ref: modules.isa.data_entry.matrix.r_p
            # i18n-ref: modules.isa.data_entry.matrix.r_mpf
            # i18n-ref: modules.isa.data_entry.matrix.r_r
            selectInput(ns("adj_matrix_select"), i18n$t("common.labels.select_matrix_type"),
                       choices = setNames(unname(ISA_MATRIX_REVIEW_CHOICES),
                                          vapply(names(ISA_MATRIX_REVIEW_CHOICES), i18n$t, character(1)))),
            DTOutput(ns("adj_matrix_view"))
          ),
          column(6,
            h5(i18n$t("modules.isa.data_entry.common.kumu_export_options")),
            p(i18n$t("modules.isa.prepare_dat_for_import_into_kumu_visualization_sof")),
            checkboxGroupInput(ns("export_options"), i18n$t("modules.isa.data_entry.common.include_in_export"),
                              choices = setNames(c("elements", "connections", "attributes", "loops"),
                                  c(i18n$t("common.choices.export_elements"),
                                    i18n$t("common.choices.export_connections"),
                                    i18n$t("common.choices.export_attributes"),
                                    i18n$t("common.choices.export_loops"))),
                              selected = c("elements", "connections")),
            br(),
            downloadButton(ns("download_kumu"), i18n$t("modules.isa.data_entry.common.download_kumu_csv_files"), class = "btn-info"),
            br(), br(),
            downloadButton(ns("download_excel"), i18n$t("modules.isa.data_entry.common.download_complete_excel_workbook"), class = "btn-success")
          )
        ),

        actionButton(ns("save_ex789"), i18n$t("modules.isa.data_entry.common.save_exercises_7_9"), class = "btn-primary"),
        hr()
      )
    })

    # Render Exercises 10-12 content ----
    output$exercise_101112_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.common.clarifying_metrics_and_validation")),
          actionButton(ns("help_ex101112"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("modules.isa.data_entry.ex1.exercise_10")), " ", i18n$t("modules.isa.data_entry.common.clarifying_endogenisation_and_encapsulation")),
          p(strong(i18n$t("modules.isa.data_entry.ex1.exercise_11")), " ", i18n$t("modules.isa.data_entry.common.metrics_root_causes_and_leverage_points")),
          p(strong(i18n$t("modules.isa.data_entry.ex1.exercise_12")), " ", i18n$t("modules.isa.data_entry.common.presenting_and_validating_results"))
        ),

        # Exercise 10: Clarifying
        h5(i18n$t("modules.isa.data_entry.ex1.exercise_10_clarifying_the_cld")),
        fluidRow(
          column(6,
            textAreaInput(ns("endogenisation_notes"), i18n$t("common.labels.endogenisation_notes"),
                         placeholder = i18n$t("modules.isa.what_external_factors_should_be_brought_inside_the"),
                         rows = 4)
          ),
          column(6,
            textAreaInput(ns("encapsulation_notes"), i18n$t("common.labels.encapsulation_notes"),
                         placeholder = i18n$t("modules.isa.what_detailed_processes_can_be_simplified_or_group"),
                         rows = 4)
          )
        ),

        hr(),

        # Exercise 11: Metrics and Leverage
        h5(i18n$t("modules.isa.data_entry.ex1.exercise_11_metrics_and_leverage_points")),
        fluidRow(
          column(6,
            h6(i18n$t("modules.isa.data_entry.common.root_causes_identified")),
            uiOutput(ns("root_causes_ui"))
          ),
          column(6,
            h6(i18n$t("modules.isa.data_entry.common.leverage_points")),
            uiOutput(ns("leverage_points_ui"))
          )
        ),

        hr(),

        # Exercise 12: Validation
        h5(i18n$t("modules.isa.data_entry.ex1.exercise_12_presenting_and_validating")),
        fluidRow(
          column(12,
            textAreaInput(ns("validation_notes"), i18n$t("common.labels.validation_notes"),
                         placeholder = i18n$t("modules.isa.record_stakeholder_feedback_validation_workshop_re"),
                         rows = 6),
            checkboxGroupInput(ns("validation_status"), i18n$t("modules.isa.data_entry.common.validation_completed"),
                              choices = setNames(c("internal", "stakeholder", "expert", "final"),
                                  c(i18n$t("common.choices.validation_internal"),
                                    i18n$t("common.choices.validation_stakeholder"),
                                    i18n$t("common.choices.validation_expert"),
                                    i18n$t("common.choices.validation_final"))))
          )
        ),

        actionButton(ns("save_ex101112"), i18n$t("modules.isa.data_entry.common.save_exercises_10_12"), class = "btn-primary"),
        hr()
      )
    })

    # Render BOT Graphs content ----
    output$bot_graphs_content <- renderUI({
      tagList(
        div(style = "display: flex; justify-content: space-between; align-items: center;",
          h4(i18n$t("modules.isa.data_entry.common.behaviour_over_time_bot_graphs")),
          actionButton(ns("help_bot"), i18n$t("ui.header.help"), icon = icon("question-circle"), class = "btn-info btn-sm")
        ),
        wellPanel(
          p(strong(i18n$t("common.labels.purpose")), " ", i18n$t("modules.isa.visualize_how_indicators_change_over_time_to_under"))
        ),

        fluidRow(
          column(4,
            selectInput(ns("bot_element_type"), i18n$t("common.labels.element_type"),
                       choices = setNames(c("gb", "es", "mpf", "p", "a", "d"),
                       c(i18n$t("Goods & Benefits"),
                         i18n$t("Ecosystem Services"),
                         i18n$t("modules.isa.data_entry.common.marine_processes"),
                         i18n$t("modules.isa.data_entry.common.pressures_label"),
                         i18n$t("modules.isa.data_entry.common.activities_label"),
                         i18n$t("Drivers")))),
            uiOutput(ns("bot_element_select")),
            br(),
            h6(i18n$t("modules.isa.data_entry.common.add_time_series_data")),
            numericInput(ns("bot_year"), i18n$t("modules.isa.data_entry.common.year"), value = 2024, min = 1900, max = 2100),
            numericInput(ns("bot_value"), i18n$t("common.labels.value"), value = 0),
            textInput(ns("bot_unit"), i18n$t("modules.isa.data_entry.common.unit"), placeholder = i18n$t("modules.isa.data_entry.common.eg_tonnes_index")),
            actionButton(ns("add_bot_point"), i18n$t("modules.isa.data_entry.common.add_data_point"), icon = icon("plus"))
          ),
          column(8,
            h5(i18n$t("modules.isa.data_entry.common.time_series_plot")),
            plotOutput(ns("bot_plot"), height = PLOT_HEIGHT_MD),
            br(),
            h6(i18n$t("modules.isa.data_entry.common.current_data")),
            DTOutput(ns("bot_data_table"))
          )
        ),

        actionButton(ns("save_bot"), i18n$t("modules.isa.data_entry.common.save_bot_data"), class = "btn-primary"),
        hr()
      )
    })

    # Render Data Management content ----
    output$data_management_content <- renderUI({
      tagList(
        h4(i18n$t("modules.isa.data_entry.common.importexport_and_data_management")),

        fluidRow(
          column(12,
            wellPanel(
              h5(i18n$t("modules.isa.data_entry.common.documentation")),
              p(i18n$t("modules.isa.comprehensive_guides_for_using_the_isa_dat_entry_m")),
              fluidRow(
                column(4,
                  tags$a(
                    class = "btn btn-info btn-block",
                    href = "ISA_User_Guide_en.md",
                    target = "_blank",
                    icon("book"),
                    " ", i18n$t("modules.isa.data_entry.common.open_user_guide")
                  )
                ),
                column(4,
                  downloadButton(ns("download_guidance_pdf"), i18n$t("modules.isa.data_entry.common.isa_guidance_document_pdf"), class = "btn-info btn-block")
                ),
                column(4,
                  tags$a(
                    class = "btn btn-info btn-block",
                    href = "Kumu_Code_Style.txt",
                    target = "_blank",
                    icon("code"),
                    " ", i18n$t("modules.isa.data_entry.common.kumu_styling_code")
                  )
                )
              )
            )
          )
        ),

        hr(),

        fluidRow(
          column(6,
            wellPanel(
              h5(i18n$t("modules.isa.data_entry.common.import_data")),
              p(i18n$t("modules.isa.data_entry.common.load_existing_isa_data_from_excel_workbook")),
              fileInput(ns("import_file"), i18n$t("modules.isa.data_entry.common.choose_excel_file_xlsx"),
                       accept = c(".xlsx")),
              actionButton(ns("import_data"), i18n$t("modules.isa.data_entry.common.import_data"), class = "btn-warning")
            )
          ),
          column(6,
            wellPanel(
              h5(i18n$t("modules.isa.data_entry.common.export_data")),
              p(i18n$t("modules.isa.data_entry.common.save_current_isa_analysis_to_excel_workbook")),
              textInput(ns("export_filename"), i18n$t("modules.isa.data_entry.common.filename"), value = "ISA_Export"),
              downloadButton(ns("export_data"), i18n$t("modules.isa.data_entry.common.export_to_excel"), class = "btn-success")
            )
          )
        ),

        hr(),

        fluidRow(
          column(12,
            wellPanel(
              h5(i18n$t("modules.isa.data_entry.common.reset_data")),
              p(strong(i18n$t("common.messages.warning")), " ", i18n$t("modules.isa.this_will_clear_all_entered_dat_this_action_cannot")),
              actionButton(ns("reset_confirm"), i18n$t("modules.isa.data_entry.common.reset_all_data"), class = "btn-danger")
            )
          )
        )
      )
    })

    # Exercise 0: Save case information ----
    observeEvent(input$save_ex0, {
      # Validate all Exercise 0 inputs
      validations <- list(
        validate_text_input(input$case_name, "Case Study Name",
                           required = TRUE, min_length = 3, max_length = 200,
                           session = session),
        validate_text_input(input$case_description, "Case Description",
                           required = TRUE, min_length = 10, max_length = 1000,
                           session = session),
        validate_text_input(input$geographic_scope, "Geographic Scope",
                           required = TRUE, min_length = 3,
                           session = session),
        validate_text_input(input$temporal_scope, "Temporal Scope",
                           required = TRUE, min_length = 3,
                           session = session),
        validate_text_input(input$welfare_impacts, "Welfare Impacts",
                           required = FALSE, max_length = 2000,
                           session = session),
        validate_text_input(input$key_stakeholders, "Key Stakeholders",
                           required = FALSE, max_length = 1000,
                           session = session)
      )

      # Check all validations
      if (!validate_all(validations, session)) {
        return()  # Stop if validation fails
      }

      # All valid - save data with cleaned values
      isa_data$case_info <- list(
        name = validations[[1]]$value,
        description = validations[[2]]$value,
        geographic_scope = validations[[3]]$value,
        temporal_scope = validations[[4]]$value,
        welfare_impacts = if (!is.null(validations[[5]]$value)) validations[[5]]$value else "",
        key_stakeholders = if (!is.null(validations[[6]]$value)) validations[[6]]$value else ""
      )
      sync_to_project_data()

      showNotification(i18n$t("modules.isa.data_entry.ex0.exercise_0_saved_successfully"), type = "message")
      debug_log("Exercise 0 case information saved", "INFO")
    })

    # Exercise 1: Goods & Benefits ----
    observeEvent(input$add_gb, {
      current_id <- generate_stable_element_id(ELEMENT_ID_PREFIX$welfare, id_store)
      isa_data$gb_panel_ids <- c(isa_data$gb_panel_ids, current_id)
      isa_data$gb_counter <- isa_data$gb_counter + 1

      insertUI(
        selector = paste0("#", ns("gb_entries")),
        where = "beforeEnd",
        ui = build_entry_panel_ui(ns, "gb", current_id, isa_fields_gb(i18n), i18n)
      )

      register_remove_observer(input, ns, "gb", current_id, i18n,
                              isa_data = isa_data, data_key = "goods_benefits",
                              id_prefix = ELEMENT_ID_PREFIX$welfare,
                              on_remove = sync_to_project_data)
      register_indicator_picker_observer(input, output, session, "gb", current_id, i18n)
    })

    output$gb_table <- renderDT({
      render_element_table(isa_data$goods_benefits)
    })

    observeEvent(input$save_ex1, {
      if (length(isa_data$gb_panel_ids) == 0) {
        showNotification(i18n$t("modules.isa.please_add_at_least_one_goodbenefit_entry_before_s"),
                        type = "warning", session = session)
        return()
      }

      result <- validate_and_collect_gb(input, isa_data$gb_panel_ids, session, i18n)

      if (length(result$errors) > 0) {
        show_validation_error_modal(result$errors, i18n)
        return()
      }

      gb_df <- merge_saved("goods_benefits", "gb", result$df,
                           c("Name", "Type", "Description", "Stakeholder", "Importance", "Trend"))
      if (nrow(gb_df) == 0) {
        showNotification(i18n$t("modules.isa.data_entry.ex789.please_add_at_least_one_valid_goodbenefit_entry"),
                        type = "warning", session = session)
        return()
      }

      isa_data$goods_benefits <- gb_df
      sync_to_project_data()
      showNotification(paste(i18n$t("modules.isa.data_entry.ex1.exercise_1_saved"), nrow(gb_df), i18n$t("modules.isa.data_entry.ex789.goods_benefits")),
                      type = "message", session = session)
      debug_log(paste("Exercise 1 saved with", nrow(gb_df), "entries"), "INFO")
    })

    # Exercise 2a: Ecosystem Services ----
    observeEvent(input$add_es, {
      current_id <- generate_stable_element_id(ELEMENT_ID_PREFIX$impacts, id_store)
      isa_data$es_panel_ids <- c(isa_data$es_panel_ids, current_id)
      isa_data$es_counter <- isa_data$es_counter + 1

      linked_choices <- c("", paste0(isa_data$goods_benefits$ID, ": ", isa_data$goods_benefits$Name))
      insertUI(
        selector = paste0("#", ns("es_entries")),
        where = "beforeEnd",
        ui = build_entry_panel_ui(ns, "es", current_id, isa_fields_es(i18n, linked_choices), i18n)
      )

      register_remove_observer(input, ns, "es", current_id, i18n,
                              isa_data = isa_data, data_key = "ecosystem_services",
                              id_prefix = ELEMENT_ID_PREFIX$impacts,
                              on_remove = sync_to_project_data)
      register_indicator_picker_observer(input, output, session, "es", current_id, i18n)
    })

    output$es_table <- renderDT({
      render_element_table(isa_data$ecosystem_services)
    })

    observeEvent(input$save_ex2a, {
      if (length(isa_data$es_panel_ids) == 0) {
        showNotification(i18n$t("modules.isa.please_add_at_least_one_ecosystem_service_entry_be"),
                        type = "warning", session = session)
        return()
      }

      result <- validate_and_collect_es(input, isa_data$es_panel_ids, session, i18n)

      if (length(result$errors) > 0) {
        show_validation_error_modal(result$errors, i18n)
        return()
      }

      es_df <- merge_saved("ecosystem_services", "es", result$df,
                           c("Name", "Type", "Description", "LinkedGB", "Mechanism", "Confidence"),
                           linked_col = "LinkedGB", matrix_key = "es_gb")
      if (nrow(es_df) == 0) {
        showNotification(i18n$t("modules.isa.please_add_at_least_one_valid_ecosystem_service_en"),
                        type = "warning", session = session)
        return()
      }

      isa_data$ecosystem_services <- es_df
      finish_save(rebuild_transition(isa_data$ecosystem_services, "LinkedGB",
                         isa_data$goods_benefits$ID, "es_gb"),
                  on_saved = function() showNotification(paste(i18n$t("modules.isa.data_entry.ex2a.exercise_2a_saved"), nrow(es_df), i18n$t("modules.ses.creation.ecosystem_services")),
                          type = "message", session = session))
      debug_log(paste("Exercise 2a saved with", nrow(es_df), "entries"), "INFO")
    })

    # Exercise 2b: Marine Processes and Functioning ----
    observeEvent(input$add_mpf, {
      current_id <- generate_stable_element_id(ELEMENT_ID_PREFIX$states, id_store)
      isa_data$mpf_panel_ids <- c(isa_data$mpf_panel_ids, current_id)
      isa_data$mpf_counter <- isa_data$mpf_counter + 1

      linked_choices <- c("", paste0(isa_data$ecosystem_services$ID, ": ", isa_data$ecosystem_services$Name))
      insertUI(
        selector = paste0("#", ns("mpf_entries")),
        where = "beforeEnd",
        ui = build_entry_panel_ui(ns, "mpf", current_id, isa_fields_mpf(i18n, linked_choices), i18n)
      )

      register_remove_observer(input, ns, "mpf", current_id, i18n,
                              isa_data = isa_data, data_key = "marine_processes",
                              id_prefix = ELEMENT_ID_PREFIX$states,
                              on_remove = sync_to_project_data)
      register_indicator_picker_observer(input, output, session, "mpf", current_id, i18n)
    })

    output$mpf_table <- renderDT({
      render_element_table(isa_data$marine_processes)
    })

    observeEvent(input$save_ex2b, {
      mpf_df <- collect_element_entries(
        input, "mpf", isa_data$mpf_panel_ids, ELEMENT_ID_PREFIX$states,
        field_ids = c("name", "type", "desc", "linkedes", "mechanism", "spatial"),
        col_names = c("Name", "Type", "Description", "LinkedES", "Mechanism", "Spatial")
      )
      mpf_df <- merge_saved("marine_processes", "mpf", mpf_df,
                            c("Name", "Type", "Description", "LinkedES", "Mechanism", "Spatial"),
                            linked_col = "LinkedES", matrix_key = "mpf_es")
      isa_data$marine_processes <- mpf_df
      finish_save(rebuild_transition(isa_data$marine_processes, "LinkedES",
                         isa_data$ecosystem_services$ID, "mpf_es"),
                  on_saved = function() showNotification(paste(i18n$t("modules.isa.data_entry.ex2b.exercise_2b_saved"), nrow(mpf_df), i18n$t("modules.isa.data_entry.common.marine_processes")), type = "message"))
    })

    # Exercise 3: Pressures ----
    observeEvent(input$add_p, {
      current_id <- generate_stable_element_id(ELEMENT_ID_PREFIX$pressures, id_store)
      isa_data$p_panel_ids <- c(isa_data$p_panel_ids, current_id)
      isa_data$p_counter <- isa_data$p_counter + 1

      linked_choices <- c("", paste0(isa_data$marine_processes$ID, ": ", isa_data$marine_processes$Name))
      insertUI(
        selector = paste0("#", ns("p_entries")),
        where = "beforeEnd",
        ui = build_entry_panel_ui(ns, "p", current_id, isa_fields_p(i18n, linked_choices), i18n)
      )

      register_remove_observer(input, ns, "p", current_id, i18n,
                              isa_data = isa_data, data_key = "pressures",
                              id_prefix = ELEMENT_ID_PREFIX$pressures,
                              on_remove = sync_to_project_data)
      register_indicator_picker_observer(input, output, session, "p", current_id, i18n)
    })

    output$p_table <- renderDT({
      render_element_table(isa_data$pressures)
    })

    observeEvent(input$save_ex3, {
      p_df <- collect_element_entries(
        input, "p", isa_data$p_panel_ids, ELEMENT_ID_PREFIX$pressures,
        field_ids = c("name", "type", "desc", "linkedmpf", "intensity", "spatial", "temporal"),
        col_names = c("Name", "Type", "Description", "LinkedMPF", "Intensity", "Spatial", "Temporal")
      )
      p_df <- merge_saved("pressures", "p", p_df,
                          c("Name", "Type", "Description", "LinkedMPF", "Intensity", "Spatial", "Temporal"),
                          linked_col = "LinkedMPF", matrix_key = "p_mpf")
      isa_data$pressures <- p_df
      finish_save(rebuild_transition(isa_data$pressures, "LinkedMPF",
                         isa_data$marine_processes$ID, "p_mpf"),
                  on_saved = function() showNotification(paste(i18n$t("modules.isa.data_entry.ex3.exercise_3_saved"), nrow(p_df), i18n$t("modules.response.measures.pressures")), type = "message"))
    })

    # Exercise 4: Activities ----
    observeEvent(input$add_a, {
      current_id <- generate_stable_element_id(ELEMENT_ID_PREFIX$activities, id_store)
      isa_data$a_panel_ids <- c(isa_data$a_panel_ids, current_id)
      isa_data$a_counter <- isa_data$a_counter + 1

      linked_choices <- c("", paste0(isa_data$pressures$ID, ": ", isa_data$pressures$Name))
      insertUI(
        selector = paste0("#", ns("a_entries")),
        where = "beforeEnd",
        ui = build_entry_panel_ui(ns, "a", current_id, isa_fields_a(i18n, linked_choices), i18n)
      )

      register_remove_observer(input, ns, "a", current_id, i18n,
                              isa_data = isa_data, data_key = "activities",
                              id_prefix = ELEMENT_ID_PREFIX$activities,
                              on_remove = sync_to_project_data)
      register_indicator_picker_observer(input, output, session, "a", current_id, i18n)
    })

    output$a_table <- renderDT({
      render_element_table(isa_data$activities)
    })

    observeEvent(input$save_ex4, {
      a_df <- collect_element_entries(
        input, "a", isa_data$a_panel_ids, ELEMENT_ID_PREFIX$activities,
        field_ids = c("name", "sector", "desc", "linkedp", "scale", "frequency"),
        col_names = c("Name", "Sector", "Description", "LinkedP", "Scale", "Frequency")
      )
      a_df <- merge_saved("activities", "a", a_df,
                          c("Name", "Sector", "Description", "LinkedP", "Scale", "Frequency"),
                          linked_col = "LinkedP", matrix_key = "a_p")
      isa_data$activities <- a_df
      finish_save(rebuild_transition(isa_data$activities, "LinkedP",
                         isa_data$pressures$ID, "a_p"),
                  on_saved = function() showNotification(paste(i18n$t("modules.isa.data_entry.ex4.exercise_4_saved"), nrow(a_df), i18n$t("modules.response.measures.activities")), type = "message"))
    })

    # Exercise 5: Drivers ----
    observeEvent(input$add_d, {
      current_id <- generate_stable_element_id(ELEMENT_ID_PREFIX$drivers, id_store)
      isa_data$d_panel_ids <- c(isa_data$d_panel_ids, current_id)
      isa_data$d_counter <- isa_data$d_counter + 1

      linked_choices <- c("", paste0(isa_data$activities$ID, ": ", isa_data$activities$Name))
      insertUI(
        selector = paste0("#", ns("d_entries")),
        where = "beforeEnd",
        ui = build_entry_panel_ui(ns, "d", current_id, isa_fields_d(i18n, linked_choices), i18n)
      )

      register_remove_observer(input, ns, "d", current_id, i18n,
                              isa_data = isa_data, data_key = "drivers",
                              id_prefix = ELEMENT_ID_PREFIX$drivers,
                              on_remove = sync_to_project_data)
      register_indicator_picker_observer(input, output, session, "d", current_id, i18n)
    })

    output$d_table <- renderDT({
      render_element_table(isa_data$drivers)
    })

    observeEvent(input$save_ex5, {
      d_df <- collect_element_entries(
        input, "d", isa_data$d_panel_ids, ELEMENT_ID_PREFIX$drivers,
        field_ids = c("name", "type", "desc", "linkeda", "trend", "control"),
        col_names = c("Name", "Type", "Description", "LinkedA", "Trend", "Controllability")
      )
      d_df <- merge_saved("drivers", "d", d_df,
                          c("Name", "Type", "Description", "LinkedA", "Trend", "Controllability"),
                          linked_col = "LinkedA", matrix_key = "d_a")
      isa_data$drivers <- d_df
      finish_save(rebuild_transition(isa_data$drivers, "LinkedA",
                         isa_data$activities$ID, "d_a"),
                  on_saved = function() showNotification(paste(i18n$t("modules.isa.data_entry.ex5.exercise_5_saved"), nrow(d_df), i18n$t("modules.response.measures.drivers")), type = "message"))
    })

    # Responses & Measures ----
    observeEvent(input$add_response, {
      current_id <- generate_stable_element_id(ELEMENT_ID_PREFIX$responses, id_store)
      isa_data$r_panel_ids <- c(isa_data$r_panel_ids, current_id)
      isa_data$r_counter   <- isa_data$r_counter + 1

      gb_choices <- c("", paste0(isa_data$goods_benefits$ID, ": ", isa_data$goods_benefits$Name))
      d_choices  <- c("", paste0(isa_data$drivers$ID,        ": ", isa_data$drivers$Name))
      a_choices  <- c("", paste0(isa_data$activities$ID,     ": ", isa_data$activities$Name))
      p_choices  <- c("", paste0(isa_data$pressures$ID,      ": ", isa_data$pressures$Name))
      mpf_choices <- c("", paste0(isa_data$marine_processes$ID, ": ", isa_data$marine_processes$Name))
      # R -> R (Rule 14): every other saved response; a response never links to itself
      other_r <- isa_data$responses
      other_r <- if (is.data.frame(other_r) && nrow(other_r) > 0 && "ID" %in% names(other_r))
        other_r[as.character(other_r$ID) != current_id, , drop = FALSE] else NULL
      r_choices <- c("", if (!is.null(other_r) && nrow(other_r) > 0)
        paste0(other_r$ID, ": ", other_r$Name %||% ""))

      insertUI(
        selector = paste0("#", ns("r_entries")),
        where = "beforeEnd",
        ui = build_response_panel_ui(
          ns, current_id,
          isa_fields_r(i18n, gb_choices, d_choices, a_choices, p_choices,
                       mpf_choices, r_choices), i18n)
      )

      register_remove_observer(input, ns, "r", current_id, i18n,
                              isa_data = isa_data, data_key = "responses",
                              id_prefix = ELEMENT_ID_PREFIX$responses,
                              on_remove = sync_to_project_data)
    })

    observeEvent(input$save_responses, {
      if (length(isa_data$r_panel_ids) == 0) {
        showNotification(i18n$t("modules.isa.data_entry.responses.none_to_save"),
                         type = "warning")
        return(invisible(NULL))
      }
      # col_names in the SAME order as the reactiveValues schema (ID is prepended
      # by collect_element_entries). field_ids zip 1:1 with col_names.
      r_df <- collect_element_entries(
        input, "r", isa_data$r_panel_ids, ELEMENT_ID_PREFIX$responses,
        field_ids = c("name","type","desc","stakeholder","importance","trend",
                      "linkedgb","linkedd","linkeda","linkedp","linkedmpf","linkedr"),
        col_names = c("Name","Type","Description","Stakeholder","Importance","Trend",
                      "LinkedGB","LinkedD","LinkedA","LinkedP","LinkedMPF","LinkedR")
      )
      # Loaded responses carry Linked* re-derived from the matrices by
      # apply_saved_isa(), so merging by ID is enough to keep their R-arm edges.
      r_df <- merge_saved("responses", "r", r_df,
                          c("Name","Type","Description","Stakeholder","Importance","Trend",
                            "LinkedGB","LinkedD","LinkedA","LinkedP","LinkedMPF","LinkedR"))
      isa_data$responses <- r_df
      built <- build_response_matrices(isa_data)
      isa_data$adjacency_matrices   <- built$adjacency_matrices
      isa_data$user_edited_matrices <- built$user_edited_matrices
      if (nrow(r_df) == 0) {                      # all panels blank -> drop stale R-arm matrices
        for (k in c("r_d","r_a","r_p","r_mpf","r_r","gb_r")) {
          isa_data$adjacency_matrices[[k]]   <- NULL
          isa_data$user_edited_matrices[[k]] <- NULL
        }
      }
      finish_save(if (nrow(r_df) > 0) built$unsigned_links else NULL,
                  on_saved = function() showNotification(
                    paste(i18n$t("modules.isa.data_entry.responses.saved"), nrow(r_df)),
                    type = "message"))
      # R -> R choices are built when a panel is added, so responses saved after
      # it were not offered. Refresh every live panel's list (minus itself),
      # keeping the current selection (review 2026-10-07 N62).
      if (nrow(r_df) > 0) {
        for (pid in live_panel_ids(input, "r", isa_data$r_panel_ids)) {
          others <- r_df[as.character(r_df$ID) != pid, , drop = FALSE]
          updateSelectInput(session, paste0("r_linkedr_", pid),
                            choices = c("", if (nrow(others) > 0) paste0(others$ID, ": ", others$Name)),
                            selected = input[[paste0("r_linkedr_", pid)]])
        }
      }
    })

    # Refresh open "Linked to" selects ----
    # A select gets its choices when its panel is added. Whenever a category
    # changes (save, load, remove), refresh every open select that points at
    # it, keeping the ticks by ID: a renamed element shows its new name
    # (feedback P41) and panels added before the exercise they point at was
    # saved are offered its elements (feedback P37).
    linked_choice_targets <- list(
      goods_benefits     = list(c("es", "linkedgb"), c("r", "linkedgb")),
      ecosystem_services = list(c("mpf", "linkedes")),
      marine_processes   = list(c("p", "linkedmpf"), c("r", "linkedmpf")),
      pressures          = list(c("a", "linkedp"), c("r", "linkedp")),
      activities         = list(c("d", "linkeda"), c("r", "linkeda")),
      drivers            = list(c("r", "linkedd"))
    )
    # Only when the choice list itself changes: the load observer rewrites
    # every category on each project write, and refreshing then would re-send
    # a select's old value over an untick sent in the same flush (sign
    # dialog Cancel). Panels added later are built from the current list.
    linked_choices_sent <- list()
    lapply(names(linked_choice_targets), function(key) {
      observeEvent(isa_data[[key]], {
        df <- isa_data[[key]]
        choices <- c("", if (is.data.frame(df) && nrow(df) > 0 && all(c("ID", "Name") %in% names(df)))
          paste0(df$ID, ": ", df$Name))
        if (identical(choices, linked_choices_sent[[key]])) return()
        linked_choices_sent[[key]] <<- choices
        for (target in linked_choice_targets[[key]]) {
          prefix <- target[1]
          for (pid in live_panel_ids(input, prefix, isa_data[[paste0(prefix, "_panel_ids")]])) {
            input_id <- paste0(prefix, "_", target[2], "_", pid)
            updateSelectInput(session, input_id, choices = choices,
                              selected = relabel_linked_selection(input[[input_id]], choices))
          }
        }
      }, ignoreInit = TRUE)
    })

    # Exercise 6: Loop connections UI ----
    output$loop_connections <- renderUI({
      req(isa_data$drivers, isa_data$goods_benefits)

      if (nrow(isa_data$drivers) == 0 || nrow(isa_data$goods_benefits) == 0) {
        return(p(i18n$t("modules.isa.please_complete_exercises_1_and_5_first_to_create_")))
      }

      driver_choices <- setNames(isa_data$drivers$ID,
                                 paste0(isa_data$drivers$ID, ": ", isa_data$drivers$Name))
      gb_choices <- setNames(isa_data$goods_benefits$ID,
                            paste0(isa_data$goods_benefits$ID, ": ", isa_data$goods_benefits$Name))

      tagList(
        # Goods/Benefit first: the link is saved from the benefit to the driver (gb_d)
        fluidRow(
          column(3,
            selectInput(ns("loop_gb"), i18n$t("modules.isa.data_entry.ex789.goodsbenefit"), choices = gb_choices)
          ),
          column(1,
            div(style = "text-align: center; padding-top: 25px;", "→")
          ),
          column(3,
            selectInput(ns("loop_driver"), i18n$t("modules.isa.data_entry.ex1.driver"), choices = driver_choices)
          ),
          column(2,
            selectInput(ns("loop_effect"), i18n$t("modules.isa.data_entry.common.effect"),
                       choices = setNames(c("", "+", "-"), c(i18n$t("common.polarity.choose_sign"), i18n$t("common.choices.effect_positive"), i18n$t("common.choices.effect_negative"))))
          ),
          column(2,
            selectInput(ns("loop_strength"), i18n$t("modules.isa.data_entry.common.strength"),
                       choices = setNames(c("weak", "medium", "strong"),
                                         c(i18n$t("common.labels.weak"), i18n$t("common.labels.medium"), i18n$t("common.labels.strong"))))
          ),
          column(1,
            br(),
            actionButton(ns("add_loop"), i18n$t("common.buttons.add"), icon = icon("plus"), class = "btn-success btn-sm")
          )
        ),
        fluidRow(
          column(12,
            sliderInput(ns("loop_confidence"), i18n$t("modules.isa.data_entry.common.confidence_level"),
                       min = 1, max = 5, value = 3, step = 1,
                       ticks = TRUE,
                       post = c(" - Very Low", " - Low", " - Medium", " - High", " - Very High")[3])
          )
        ),
        hr(),
        fluidRow(
          column(12,
            h5(i18n$t("modules.isa.data_entry.ex101112.current_loop_connections")),
            DTOutput(ns("loop_connections_table")),
            actionButton(ns("delete_loop"), i18n$t("modules.isa.data_entry.ex6.delete_selected"),
                         icon = icon("trash"), class = "btn-danger btn-sm")
          )
        )
      )
    })

    # Exercise 6: Loop closure visualization ----
    # Draws the links listed in the table above (feedback 2026-12-16: it was a
    # placeholder that never showed them).
    output$loop_diagram <- renderPlot({
      draw_loop_closure_diagram(isa_data$loop_connections, isa_data$drivers,
                                isa_data$goods_benefits, i18n)
    })

    # Add loop connection ----
    observeEvent(input$add_loop, {
      req(input$loop_driver, input$loop_gb, input$loop_strength, input$loop_confidence)
      # The effect starts unset: no invented sign, and say why nothing was added
      if (!isTRUE(input$loop_effect %in% c("+", "-"))) {
        showNotification(i18n$t("common.polarity.approve_blocked"), type = "warning", duration = 4)
        return()
      }

      new_connection <- data.frame(
        DriverID = input$loop_driver,
        GBID = input$loop_gb,
        Effect = input$loop_effect,
        Strength = input$loop_strength,
        Confidence = input$loop_confidence,
        Mechanism = ""
        
      )

      isa_data$loop_connections <- rbind(isa_data$loop_connections, new_connection)
      sync_to_project_data()
      showNotification(i18n$t("modules.isa.data_entry.ex101112.loop_connection_added"), type = "message")
    })

    # Display loop connections table ----
    output$loop_connections_table <- renderDT({
      tab <- format_loop_connections_table(isa_data$loop_connections, isa_data$drivers,
                                           isa_data$goods_benefits, i18n)
      DT::datatable(tab, rownames = FALSE, selection = "multiple",
                    options = list(pageLength = 10, dom = 'tp',
                                   language = list(emptyTable = i18n$t("modules.isa.data_entry.ex6.no_loop_connections"))))
    })

    # Delete selected loop connections (feedback P43) ----
    # Also clears their cells in a gb_d matrix that Save Exercise 6 already
    # wrote; other gb_d cells (e.g. imported ones) are left alone.
    observeEvent(input$delete_loop, {
      sel <- input$loop_connections_table_rows_selected
      lc <- isa_data$loop_connections
      sel <- sel[sel >= 1 & sel <= NROW(lc)]
      if (length(sel) == 0) {
        showNotification(i18n$t("modules.isa.data_entry.ex6.select_loops_to_delete"), type = "warning")
        return()
      }
      gb_d <- isa_data$adjacency_matrices$gb_d
      if (is.matrix(gb_d)) {
        kept <- lc[-sel, , drop = FALSE]
        kept_pairs <- paste(kept$GBID, kept$DriverID)
        for (i in sel) {
          g <- as.character(lc$GBID[i]); d <- as.character(lc$DriverID[i])
          if (paste(g, d) %in% kept_pairs) next   # the same pair is still listed
          if (g %in% rownames(gb_d) && d %in% colnames(gb_d)) gb_d[g, d] <- ""
        }
        isa_data$adjacency_matrices$gb_d <- gb_d
      }
      isa_data$loop_connections <- lc[-sel, , drop = FALSE]
      sync_to_project_data()
      showNotification(paste(length(sel), i18n$t("modules.isa.data_entry.ex6.loop_connections_deleted")),
                       type = "message")
    })

    # Save Exercise 6 ----
    observeEvent(input$save_ex6, {
      # loop_connections already in isa_data (no need to copy from rv)

      # Convert loop_connections to gb_d adjacency matrix (NEW: forward causal flow)
      # GB→D represents how welfare perceptions feed back to drive societal drivers
      if (nrow(isa_data$loop_connections) > 0) {
        n_drivers <- nrow(isa_data$drivers)
        n_gb <- nrow(isa_data$goods_benefits)

        # Initialize empty matrix (SOURCE×TARGET: rows=GB, cols=Drivers)
        gb_d_matrix <- matrix("", nrow = n_gb, ncol = n_drivers)
        rownames(gb_d_matrix) <- isa_data$goods_benefits$ID
        colnames(gb_d_matrix) <- isa_data$drivers$ID

        # Fill matrix with connections
        for (i in seq_len(nrow(isa_data$loop_connections))) {
          conn <- isa_data$loop_connections[i, ]
          gb_idx <- which(isa_data$goods_benefits$ID == conn$GBID)
          d_idx <- which(isa_data$drivers$ID == conn$DriverID)

          # Never write a cell without a sign (legacy rows, workbook Loop sheets)
          if (!isTRUE(as.character(conn$Effect) %in% c("+", "-"))) {
            debug_log(sprintf("Skipping loop connection without a sign: %s -> %s",
                              conn$GBID, conn$DriverID), "ISA_ENTRY")
            next
          }
          if (length(gb_idx) > 0 && length(d_idx) > 0) {
            # Format: "effect+strength:confidence"
            value <- paste0(conn$Effect, conn$Strength, ":", conn$Confidence)
            gb_d_matrix[gb_idx, d_idx] <- value
          }
        }

        # Store in adjacency_matrices
        if (is.null(isa_data$adjacency_matrices)) {
          isa_data$adjacency_matrices <- list()
        }
        isa_data$adjacency_matrices$gb_d <- gb_d_matrix
      }
      sync_to_project_data()

      showNotification(paste(i18n$t("modules.isa.data_entry.ex6.exercise_6_saved"), nrow(isa_data$loop_connections), i18n$t("modules.isa.data_entry.ex101112.loop_connections")),
                      type = "message")
    })

    # BOT Graphs ----
    output$bot_element_select <- renderUI({
      element_type <- input$bot_element_type
      choices <- switch(element_type,
        "gb" = paste0(isa_data$goods_benefits$ID, ": ", isa_data$goods_benefits$Name),
        "es" = paste0(isa_data$ecosystem_services$ID, ": ", isa_data$ecosystem_services$Name),
        "mpf" = paste0(isa_data$marine_processes$ID, ": ", isa_data$marine_processes$Name),
        "p" = paste0(isa_data$pressures$ID, ": ", isa_data$pressures$Name),
        "a" = paste0(isa_data$activities$ID, ": ", isa_data$activities$Name),
        "d" = paste0(isa_data$drivers$ID, ": ", isa_data$drivers$Name),
        character(0)
      )
      selectInput(ns("bot_element"), i18n$t("modules.isa.data_entry.common.select_element"), choices = choices)
    })

    # Exercise 11: Root Causes UI ----
    output$root_causes_ui <- renderUI({
      p(i18n$t("modules.isa.root_causes_anlys_will_be_displayed_here_based_on_"))
    })

    # Exercise 11: Leverage Points UI ----
    output$leverage_points_ui <- renderUI({
      p(i18n$t("modules.isa.leverage_points_anlys_will_be_displayed_here_based"))
    })

    output$bot_plot <- renderPlot({
      if(nrow(isa_data$bot_data) == 0) {
        plot(1, 1, type = "n", main = "No BOT data available", xlab = "Year", ylab = "Value")
        return()
      }
      # Plot BOT data
      plot(1, 1, type = "n", main = "Behaviour Over Time", xlab = "Year", ylab = "Value")
      text(1, 1, "BOT plot will show time series\nof selected element", cex = 1.2)
    })

    output$bot_data_table <- renderDT({
      datatable(isa_data$bot_data, options = list(pageLength = 5), rownames = FALSE)
    })

    # Adjacency matrix viewer (cells are editable; edits persist below) ----
    output$adj_matrix_view <- renderDT({
      key <- input$adj_matrix_select
      # also an empty grid for two categories that have no link yet
      mat <- matrix_for_review(isa_data, isa_data$adjacency_matrices, key)
      if (is.null(mat)) {
        DT::datatable(data.frame(Message = i18n$t("modules.isa.data_entry.matrix.no_matrix_data")),
                      options = list(dom = "t"), rownames = FALSE)
      } else {
        df <- as.data.frame(mat, stringsAsFactors = FALSE)
        DT::datatable(df, options = list(pageLength = 15, scrollX = TRUE), rownames = TRUE,
                      editable = list(target = "cell"))
      }
    })

    # Per-edge cell edits in the matrix viewer: validate, normalise, flag
    # user_edited (so a later rebuild preserves the edit), then persist.
    observeEvent(input$adj_matrix_view_cell_edit, {
      info <- input$adj_matrix_view_cell_edit
      # edit the grid the table shows (see matrix_for_review())
      shown <- matrices_for_review_edit(isa_data, isa_data$adjacency_matrices,
                                        isa_data$user_edited_matrices, input$adj_matrix_select)
      res <- apply_matrix_cell_edit(
        shown$am, shown$ue,
        input$adj_matrix_select, info$row, info$col, info$value)
      if (!is.null(res$error)) {
        showNotification(matrix_cell_error_message(res, i18n), type = "warning")   # translated (N47)
        return(invisible(NULL))    # DT reverts the cell on next render
      }
      isa_data$adjacency_matrices   <- res$am
      isa_data$user_edited_matrices <- res$ue
      # the element table's link column follows the edit
      spec <- SIGN_LINK_SPECS[[input$adj_matrix_select]]
      if (!is.null(spec)) {
        live <- live_panel_ids(input, spec$prefix, isa_data[[paste0(spec$prefix, "_panel_ids")]])
        updated <- linked_column_after_matrix_edit(isa_data[[spec$src]], res$am[[input$adj_matrix_select]],
                                                   input$adj_matrix_select, info$row, info$col, live)
        if (!is.null(updated)) isa_data[[spec$src]] <- updated
      }
      sync_to_project_data()
    })

    # Data export handlers ----
    output$export_data <- downloadHandler(
      filename = function() {
        name <- if (!is.null(input$export_filename) && nchar(input$export_filename) > 0) {
          sanitize_filename(input$export_filename)
        } else {
          "ISA_Export"
        }
        paste0(name, ".xlsx")
      },
      content = function(file) {
        wb <- createWorkbook()
        write_isa_element_sheets(wb, isa_data, include_adjacency = TRUE)
        saveWorkbook(wb, file, overwrite = TRUE)
      }
    )

    output$download_excel <- downloadHandler(
      filename = function() {
        generate_export_filename("ISA_Analysis", ".xlsx")
      },
      content = function(file) {
        wb <- create_isa_analysis_workbook(isa_data)
        saveWorkbook(wb, file, overwrite = TRUE)
      }
    )

    output$download_kumu <- downloadHandler(
      filename = function() {
        generate_export_filename("Kumu_Export", ".zip")
      },
      content = function(file) {
        create_kumu_export_zip(isa_data, file)
      }
    )

   

    # ---- Excel import (Standard Entry round-trip) ----
    # Helper: does the module currently hold any elements?
    .isa_has_elements <- function() {
      any(vapply(list(isa_data$gb_panel_ids, isa_data$es_panel_ids, isa_data$mpf_panel_ids,
                      isa_data$p_panel_ids, isa_data$a_panel_ids, isa_data$d_panel_ids,
                      isa_data$r_panel_ids),
                 function(x) length(x) > 0 && any(nzchar(x)), logical(1)))
    }

    # Clear all editable ISA state so an IMPORT is a true replace — prevents a
    # fallback-style import (no Matrix_* sheets) from inheriting the previously
    # loaded project's matrices/elements (stale edges / orphan IDs).
    .reset_isa_state <- function() {
      # a sign dialog asked for the old state must not write into the new one
      sign_pending <<- NULL
      if (is.function(sign_choice$dismiss)) sign_choice$dismiss()
      for (k in c("goods_benefits","ecosystem_services","marine_processes",
                  "pressures","activities","drivers","responses")) {
        if (is.data.frame(isa_data[[k]])) isa_data[[k]] <- isa_data[[k]][0, , drop = FALSE]
      }
      for (p in c("gb_panel_ids","es_panel_ids","mpf_panel_ids",
                  "p_panel_ids","a_panel_ids","d_panel_ids","r_panel_ids")) {
        isa_data[[p]] <- character(0)
      }
      isa_data$adjacency_matrices   <- list()
      isa_data$user_edited_matrices <- list()
      if (is.data.frame(isa_data$loop_connections)) {
        isa_data$loop_connections <- isa_data$loop_connections[0, , drop = FALSE]
      }
    }

    # Core import: read file -> apply -> guard -> notify/navigate.
    do_import <- function(path) {
      saved <- tryCatch(
        read_standard_entry_workbook(path),
        se_import_not_recognized = function(e) {
          showNotification(i18n$t("modules.isa.data_entry.common.import_not_recognized"),
                           type = "error", duration = 8, session = session)
          NULL
        },
        error = function(e) {
          showNotification(format_user_error(e, i18n = i18n,
                           context_key = "common.messages.context_reading_excel_file"),
                           type = "error", session = session)
          NULL
        })
      if (is.null(saved)) return(invisible(NULL))

      # Reject an empty-but-recognised workbook BEFORE clearing the module
      # (review 2026-10-07 N49): previously the reset ran first and an empty
      # export wiped the loaded project while reporting 'not recognized'.
      if (!saved_isa_has_elements(saved)) {
        showNotification(i18n$t("modules.isa.data_entry.common.import_not_recognized"),
                         type = "error", duration = 8, session = session)
        return(invisible(NULL))
      }

      # Edge count, edgeless guard, success toast and navigation. With links
      # waiting for a sign this runs once the dialog is answered (like the
      # sidebar Import Data menu), so a Cancel that leaves no connection gets
      # the edgeless warning instead of a success toast.
      import_tail <- function() {
        n_edges <- sum(vapply(isa_data$adjacency_matrices,
                              function(m) if (is.matrix(m)) sum(nzchar(m) & !is.na(m)) else 0L,
                              integer(1)))
        if (n_edges == 0L) {
          showNotification(i18n$t("modules.isa.data_entry.common.import_no_connections"),
                           type = "warning", duration = 10, session = session)
          return(invisible(NULL))  # do not auto-navigate to an edgeless diagram
        }
        showNotification(i18n$t("modules.isa.data_entry.common.import_success"),
                         type = "message", duration = 6, session = session)
        if (!is.null(parent_session)) {
          updateTabItems(parent_session, "sidebar_menu", "cld_viz")
        }
        invisible(NULL)
      }

      .reset_isa_state()
      res <- apply_saved_isa(saved, after_signs = import_tail)

      # Same seven categories as saved_isa_has_elements() (incl. responses), so a
      # responses-only workbook is not rejected AFTER the reset (review N49).
      n_elems <- sum(vapply(c("goods_benefits","ecosystem_services","marine_processes",
                              "pressures","activities","drivers","responses"),
                            function(k) if (is.data.frame(isa_data[[k]])) nrow(isa_data[[k]]) else 0L,
                            integer(1)))

      if (n_elems == 0L) {
        showNotification(i18n$t("modules.isa.data_entry.common.import_not_recognized"),
                         type = "error", duration = 8, session = session)
        return(invisible(NULL))
      }

      data_initialized(TRUE)

      if (!isTRUE(res$signs_pending)) import_tail()
      invisible(NULL)
    }

    observeEvent(input$import_data, {
      req(input$import_file)
      path <- input$import_file$datapath
      if (.isa_has_elements()) {
        showModal(modalDialog(
          title = i18n$t("modules.isa.data_entry.common.import_replace_title"),
          i18n$t("modules.isa.data_entry.common.import_replace_warning"),
          footer = tagList(
            modalButton(i18n$t("common.buttons.cancel")),
            actionButton(ns("import_confirm"), i18n$t("modules.isa.data_entry.common.import_data"),
                         class = "btn-warning")
          ),
          easyClose = TRUE
        ))
      } else {
        do_import(path)
      }
    }, ignoreInit = TRUE)

    observeEvent(input$import_confirm, {
      removeModal()
      req(input$import_file)
      do_import(input$import_file$datapath)
    })

    # Download PDF guidance document
    output$download_guidance_pdf <- downloadHandler(
      filename = function() {
        "MarineSABRES_Simple_SES_DRAFT_Guidance.pdf"
      },
      content = function(file) {
        file.copy("Documents/MarineSABRES_Simple_SES_DRAFT_Guidance.pdf", file)
      }
    )

    # Help Modals ----
    create_help_observer(
      input, "help_main", "isa_framework_guide_title",
      tagList(
        h4(i18n$t("modules.isa.data_entry.common.isa_guide_what_is_isa_title")),
        p(i18n$t("modules.isa.data_entry.common.isa_guide_what_is_isa_p1")),
        p(i18n$t("modules.isa.data_entry.common.isa_guide_what_is_isa_p2")),
        hr(),
        h4(i18n$t("modules.isa.data_entry.common.isa_guide_dapsiwr_title")),
        p(i18n$t("modules.isa.data_entry.common.isa_guide_dapsiwr_p1")),
        tags$ul(
          tags$li(strong(i18n$t("modules.isa.data_entry.ex1.drivers_label")), i18n$t("modules.isa.data_entry.ex1.isa_guide_dapsiwr_drivers")),
          tags$li(strong(i18n$t("modules.isa.data_entry.common.activities_label")), i18n$t("modules.isa.data_entry.common.isa_guide_dapsiwr_activities")),
          tags$li(strong(i18n$t("modules.isa.data_entry.common.pressures_label")), i18n$t("modules.isa.data_entry.common.isa_guide_dapsiwr_pressures")),
          tags$li(strong(i18n$t("modules.isa.data_entry.ex3.state_label")), i18n$t("modules.isa.data_entry.ex3.isa_guide_dapsiwr_state")),
          tags$li(strong(i18n$t("modules.isa.data_entry.ex4.impacts_label")), i18n$t("modules.isa.data_entry.ex4.isa_guide_dapsiwr_impacts")),
          tags$li(strong(i18n$t("modules.isa.data_entry.ex6.responses_label")), i18n$t("modules.isa.data_entry.ex6.isa_guide_dapsiwr_responses"))
        ),
        hr(),
        h4(i18n$t("modules.isa.data_entry.common.isa_guide_how_to_use_title")),
        p(i18n$t("modules.isa.data_entry.common.isa_guide_how_to_use_p1"))
      ),
      i18n
    )

    create_help_observer(input, "help_ex0", "ex0_help_title", p(i18n$t("modules.isa.data_entry.common.ex0_help_text")), i18n)
    create_help_observer(input, "help_ex1", "ex1_help_title", p(i18n$t("modules.isa.data_entry.common.ex1_help_text")), i18n)
    create_help_observer(input, "help_ex2a", "ex2a_help_title", p(i18n$t("modules.isa.data_entry.common.ex2a_help_text")), i18n)
    create_help_observer(input, "help_ex2b", "ex2b_help_title", p(i18n$t("modules.isa.data_entry.common.ex2b_help_text")), i18n)
    create_help_observer(input, "help_ex3", "ex3_help_title", p(i18n$t("modules.isa.data_entry.common.ex3_help_text")), i18n)
    create_help_observer(input, "help_ex4", "ex4_help_title", p(i18n$t("modules.isa.data_entry.common.ex4_help_text")), i18n)
    create_help_observer(input, "help_ex5", "ex5_help_title", p(i18n$t("modules.isa.data_entry.common.ex5_help_text")), i18n)
    create_help_observer(input, "help_ex6", "ex6_help_title", p(i18n$t("modules.isa.data_entry.common.ex6_help_text")), i18n)

    observeEvent(input$help_responses, {
      showModal(modalDialog(
        title = i18n$t("modules.isa.data_entry.responses.help_title"),
        i18n$t("modules.isa.data_entry.responses.help_body"),
        easyClose = TRUE
      ))
    })

    create_help_observer(input, "help_ex789", "ex789_help_title", p(i18n$t("modules.isa.data_entry.common.ex789_help_text")), i18n)
    create_help_observer(input, "help_ex101112", "ex101112_help_title", p(i18n$t("modules.isa.data_entry.common.ex101112_help_text")), i18n)
    create_help_observer(input, "help_bot", "bot_help_title", p(i18n$t("modules.isa.data_entry.common.bot_help_text")), i18n)

    # Return reactive data for use by other modules
    return(reactive({ isa_data }))
  })
}
