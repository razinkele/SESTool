# modules/import_data_module.R
# Import Data Module
# Purpose: Import Excel files with Elements (nodes) and Connections (edges) sheets

# Libraries loaded in global.R: shiny, shinyjs, readxl

# NOTE: connection_review_tabbed.R is sourced globally in global.R

# ============================================================================
# UI FUNCTION
# ============================================================================

import_data_ui <- function(id, i18n) {
  ns <- NS(id)

  fluidPage(
    # Custom CSS (using constants from constants.R)
    tags$head(
      tags$style(HTML(sprintf("
        .import-container {
          padding: 20px;
          background: white;
          border-radius: 10px;
          box-shadow: 0 2px 4px rgba(0,0,0,0.1);
          margin: 20px 0;
        }
        .import-header {
          background: linear-gradient(135deg, %s 0%%, %s 100%%);
          color: white;
          padding: 20px;
          border-radius: 10px;
          margin-bottom: 20px;
        }
        .import-instructions {
          background: #f0f7ff;
          border-left: 4px solid #2196f3;
          padding: 15px;
          margin: 15px 0;
          border-radius: 5px;
        }
        .file-format-box {
          background: #fff3cd;
          border: 1px solid #ffc107;
          padding: 15px;
          border-radius: 5px;
          margin: 15px 0;
        }
        .preview-box {
          background: #f8f9fa;
          border: 1px solid #dee2e6;
          padding: 15px;
          border-radius: 5px;
          margin-top: 20px;
          max-height: %s;
          overflow-y: auto;
        }
      ", IMPORT_MODULE_COLORS$gradient_start,
         IMPORT_MODULE_COLORS$gradient_end,
         UI_BOX_HEIGHT_DEFAULT)))
    ),

    # Header
    uiOutput(ns("module_header")),

    # Instructions
    div(class = "import-container",
      div(class = "import-instructions",
        h4(icon("info-circle"), " ", i18n$t("common.misc.required_excel_format")),
        tags$ul(
          tags$li(strong(i18n$t("common.misc.two_sheets_required")),
                  tags$ul(
                    tags$li(strong("Elements"), i18n$t("modules.import.data.elements_sheet_desc")),
                    tags$li(strong("Connections"), i18n$t("modules.import.data.connections_sheet_desc"))
                  )),
          tags$li(strong(i18n$t("common.misc.elements_sheet_columns")),
                  tags$ul(
                    tags$li(code("Label"), i18n$t("modules.import.data.elements_label_desc")),
                    tags$li(code("type"), i18n$t("modules.import.data.elements_type_desc"))
                  )),
          tags$li(strong(i18n$t("common.misc.connections_sheet_columns")),
                  tags$ul(
                    tags$li(code("From"), i18n$t("modules.import.data.connections_from_desc")),
                    tags$li(code("To"), i18n$t("modules.import.data.connections_to_desc")),
                    tags$li(code("Label"), i18n$t("modules.import.data.connections_label_desc")),
                    tags$li(code("Strength"), i18n$t("modules.import.data.connections_strength_desc")),
                    tags$li(code("Confidence"), i18n$t("modules.import.data.connections_confidence_desc"))
                  ))
        )
      ),

      # File upload
      fluidRow(
        column(6,
          fileInput(ns("excel_file"),
                    i18n$t("modules.import.data.choose_excel_file"),
                    accept = c(".xlsx", ".xls"),
                    buttonLabel = i18n$t("common.buttons.browse"),
                    placeholder = i18n$t("common.messages.no_file_selected"))
        ),
        column(6,
          br(),
          actionButton(ns("load_sample"),
                      i18n$t("modules.import.data.load_sample"),
                      icon = icon("upload"),
                      class = "btn-info",
                      style = "margin-top: 25px;")
        )
      ),

      # Status messages
      uiOutput(ns("import_status")),

      # Connection review panel (shown after data validation)
      uiOutput(ns("review_panel"))
    )
  )
}

# ============================================================================
# SERVER FUNCTION
# ============================================================================

import_data_server <- function(id, project_data_reactive, i18n, parent_session = NULL, event_bus = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Reactive values
    rv <- reactiveValues(
      elements_data = NULL,
      connections_data = NULL,
      file_loaded = FALSE,
      validation_errors = NULL,
      import_success = FALSE,
      show_review = FALSE,
      parsed_connections = NULL,
      review_signs = list()  # idx (chr) -> sign chosen in review, NA when cleared
    )

    # "Choose the sign for new connections" dialog for Standard Entry workbooks
    # whose links live only in LinkedX columns (no sign in the file).
    sign_choice <- sign_choice_server("sign_choice", i18n)

    # === REACTIVE MODULE HEADER ===
    create_reactive_header(
      output = output,
      ns = session$ns,
      title_key = "modules.import.data.title",
      subtitle_key = "modules.import.data.subtitle",
      help_id = "import_data_help",
      i18n = i18n
    )

    # A new file replaces the rows the open review indexes into: drop that
    # review (its picks, swaps and rejections are by row index), which also
    # sends the review module through NULL so it starts fresh (re-review N1)
    drop_open_review <- function() {
      rv$show_review <- FALSE
      rv$parsed_connections <- NULL
      rv$review_signs <- list()
    }

    # Load sample file
    observeEvent(input$load_sample, {
      sample_file <- "data/TuscanySES.xlsx"
      drop_open_review()

      tryCatch({
        if (file.exists(sample_file)) {
          rv$elements_data <- readxl::read_excel(sample_file, sheet = "Elements")
          rv$connections_data <- readxl::read_excel(sample_file, sheet = "Connections")
          rv$file_loaded <- TRUE
          rv$validation_errors <- validate_import_data(rv$elements_data, rv$connections_data)

          showNotification(
            i18n$t("modules.import.data.sample_loaded"),
            type = "message",
            duration = 3
          )
        } else {
          showNotification(
            paste(i18n$t("modules.import.data.sample_not_found"), sample_file),
            type = "error",
            duration = 5
          )
        }
      }, error = function(e) {
        showNotification(
          format_user_error(e, i18n = i18n, context_key = "common.messages.context_loading_sample_data"),
          type = "error",
          duration = 10
        )
      })
    })

    # Handle file upload
    observeEvent(input$excel_file, {
      req(input$excel_file)

      # Clear previous state before new upload attempt (prevents memory accumulation from retries)
      drop_open_review()
      rv$elements_data <- NULL
      rv$connections_data <- NULL
      rv$file_loaded <- FALSE

      tryCatch({
        file_path <- input$excel_file$datapath
        file_name <- input$excel_file$name
        file_size <- input$excel_file$size

        # === VALIDATION 1: File extension check ===
        if (!grepl("\\.(xlsx|xls)$", tolower(file_name))) {
          showNotification(
            i18n$t("common.messages.invalid_file_type_please_upload_xlsx_or_xls"),
            type = "error",
            duration = 10
          )
          return(NULL)
        }

        # Validate MIME type (prevents renamed files from being processed)
        file_info <- input$excel_file
        expected_mimes <- c(
          "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
          "application/vnd.ms-excel",
          "application/octet-stream"  # Some browsers report this for xlsx
        )
        if (!is.null(file_info$type) && nchar(file_info$type) > 0 &&
            !file_info$type %in% expected_mimes) {
          showNotification(
            sprintf(i18n$t("modules.import.data.invalid_mime_type"), file_info$type),
            type = "error", duration = 8
          )
          return()
        }

        # === VALIDATION 2: File size check ===
        max_size_mb <- MAX_UPLOAD_SIZE_MB
        if (file_size > MAX_UPLOAD_SIZE_BYTES) {
          showNotification(
            paste(i18n$t("common.messages.file_too_large_maximum_size_is"), max_size_mb, "MB"),
            type = "error",
            duration = 10
          )
          return(NULL)
        }

        # === VALIDATION 3: File exists and readable ===
        if (!file.exists(file_path)) {
          showNotification(
            i18n$t("common.messages.uploaded_file_not_found"),
            type = "error",
            duration = 10
          )
          return(NULL)
        }

        # === VALIDATION 4: Check sheets ===
        sheets <- tryCatch({
          readxl::excel_sheets(file_path)
        }, error = function(e) {
          showNotification(
            format_user_error(e, i18n = i18n, context_key = "common.messages.context_reading_excel_file", show_details = TRUE),
            type = "error",
            duration = 10
          )
          return(NULL)
        })

        if (is.null(sheets)) return(NULL)

        # Standard Entry export? (per-category element sheets and/or Matrix_*
        # sheets — a DIFFERENT format from the Elements/Connections importer
        # below). Route it through the Standard Entry reader + the shared
        # recovery pipeline, then import directly, so this menu accepts files
        # exported from the Standard Entry page — not just edge-list workbooks.
        .se_sheets <- c("Goods_Benefits", "Ecosystem_Services", "Marine_Processes",
                        "Pressures", "Activities", "Drivers")
        .is_se_export <- (any(.se_sheets %in% sheets) || any(startsWith(sheets, "Matrix_"))) &&
                         !(("Elements" %in% sheets) && ("Connections" %in% sheets))
        if (.is_se_export) {
          saved <- read_standard_entry_workbook(file_path)   # may signal se_import_not_recognized -> outer catch
          recov <- recover_isa_data(saved)
          n_el <- sum(vapply(recov$elements,
                             function(d) if (is.data.frame(d)) nrow(d) else 0L, integer(1)))
          if (n_el == 0L) {
            showNotification(i18n$t("modules.isa.data_entry.common.import_not_recognized"),
                             type = "error", duration = 8)
            return(NULL)
          }
          finish_se_import <- function(elements, adjacency_matrices) {
            isa_for_import <- elements
            isa_for_import$adjacency_matrices <- adjacency_matrices
            n_ed <- sum(vapply(adjacency_matrices,
                               function(m) if (is.matrix(m)) sum(nzchar(m) & !is.na(m)) else 0L, integer(1)))
            perform_import(isa_for_import, n_el, n_ed)   # sets project_data + CLD, navigates
            if (!is.null(parent_session)) {
              updateTabItems(parent_session, "sidebar_menu", "cld_viz")
            }
          }
          links <- recov$unsigned_links
          if (is.data.frame(links) && nrow(links) > 0) {
            # LinkedX-only links have no sign in the file: ask first, import
            # once answered (Confirm writes the signs, Cancel leaves the links
            # out and unticks them from the elements).
            labels <- do.call(c, unname(lapply(recov$elements, function(d) {
              if (is.data.frame(d) && all(c("ID", "Name") %in% names(d)))
                setNames(as.character(d$Name), as.character(d$ID))
            })))
            sign_choice$open(links, labels, function(signs) {
              # runs from the dialog's observer, outside the upload tryCatch
              tryCatch({
                el <- recov$elements; am <- recov$adjacency_matrices
                # Cancel leaves every link out; "remove" leaves out the ticked ones
                parts <- if (is.null(signs)) {
                  list(removed = links, signed = links[0, , drop = FALSE], signs = character(0))
                } else {
                  split_removed_links(links, signs)
                }
                rl <- parts$removed
                for (k in seq_len(nrow(rl))) {
                  spec <- SIGN_LINK_SPECS[[rl$matrix_key[k]]]
                  if (is.null(spec)) next
                  el[[spec$src]] <- untick_linked(el[[spec$src]], rl$src_id[k], spec$col,
                                                  rl$tgt_id[k], target_df = el[[spec$tgt]])
                }
                am <- apply_chosen_signs(am, parts$signed, parts$signs)
                finish_se_import(el, am)
              }, error = function(e) {
                debug_log(paste("Import after sign choice failed:", e$message), "ERROR")
                showNotification(
                  format_user_error(e, i18n = i18n, context_key = "common.messages.context_importing_file"),
                  type = "error", duration = 10)
              })
            })
            return(NULL)
          }
          finish_se_import(recov$elements, recov$adjacency_matrices)
          return(NULL)
        }

        if (!("Elements" %in% sheets) || !("Connections" %in% sheets)) {
          showNotification(
            i18n$t("modules.import.data.missing_sheets"),
            type = "error",
            duration = 10
          )
          return(NULL)
        }

        # Read sheets
        rv$elements_data <- readxl::read_excel(file_path, sheet = "Elements")
        rv$connections_data <- readxl::read_excel(file_path, sheet = "Connections")
        rv$file_loaded <- TRUE

        # Validate data
        rv$validation_errors <- validate_import_data(rv$elements_data, rv$connections_data)

        showNotification(
          i18n$t("modules.import.data.file_uploaded"),
          type = "message",
          duration = 3
        )

      }, error = function(e) {
        # Clear partial state on error so next attempt starts clean
        rv$elements_data <- NULL
        rv$connections_data <- NULL
        rv$file_loaded <- FALSE
        debug_log(paste("Upload failed:", e$message), "ERROR")
        showNotification(
          format_user_error(e, i18n = i18n, context_key = "common.messages.context_importing_file"),
          type = "error",
          duration = 10
        )
      })
    })

    # Status output
    output$import_status <- renderUI({
      if (!rv$file_loaded) return(NULL)
      if (rv$show_review) return(NULL)  # Hide when showing review panel

      if (!is.null(rv$validation_errors) && length(rv$validation_errors) > 0) {
        tagList(
          div(class = "alert alert-warning",
            icon("exclamation-triangle"), " ", strong(i18n$t("modules.import.data.validation_warnings")),
            tags$ul(
              lapply(rv$validation_errors, function(err) tags$li(err))
            )
          ),
          br(),
          div(align = "center",
            actionButton(ns("review_btn"),
                        i18n$t("modules.import.data.review_connections"),
                        icon = icon("search"),
                        class = "btn-warning btn-lg",
                        style = "font-size: 18px; padding: 15px 30px;")
          )
        )
      } else {
        tagList(
          div(class = "alert alert-success",
            icon("check-circle"), " ",
            strong(i18n$t("modules.import.data.data_validated")),
            br(),
            sprintf(i18n$t("modules.import.data.found_elements_connections"),
                    nrow(rv$elements_data),
                    nrow(rv$connections_data)),
            # rows without a sign must be signed in the review (manual check)
            local({
              n_unsigned <- if ("Label" %in% names(rv$connections_data)) {
                sum(is.na(import_label_polarity(rv$connections_data$Label)))
              } else nrow(rv$connections_data)
              if (n_unsigned > 0) tagList(br(), sprintf(i18n$t("common.polarity.direct_import_blocked"), n_unsigned))
            })
          ),
          br(),
          div(align = "center",
            actionButton(ns("review_btn"),
                        i18n$t("modules.import.data.review_connections"),
                        icon = icon("search"),
                        class = "btn-primary btn-lg",
                        style = "font-size: 18px; padding: 15px 30px; margin-right: 10px;"),
            actionButton(ns("import_direct_btn"),
                        i18n$t("modules.import.data.import_without_review"),
                        icon = icon("fast-forward"),
                        class = "btn-success btn-lg",
                        style = "font-size: 18px; padding: 15px 30px;")
          )
        )
      }
    })

    # Review panel (shown when user clicks review)
    output$review_panel <- renderUI({
      if (!rv$show_review) return(NULL)

      tagList(
        hr(),
        div(class = "import-container",
          h3(icon("check-square"), " ", i18n$t("modules.import.data.review_imported_connections")),
          p(i18n$t("modules.import.data.review_description")),

          connection_review_tabbed_ui(ns("conn_review"), i18n),

          br(),
          div(align = "center",
            actionButton(ns("finalize_import_btn"),
                        i18n$t("modules.import.data.finalize_import"),
                        icon = icon("check-circle"),
                        class = "btn-success btn-lg",
                        style = "font-size: 18px; padding: 15px 30px; margin-right: 10px;"),
            actionButton(ns("cancel_review_btn"),
                        i18n$t("common.buttons.cancel"),
                        icon = icon("times"),
                        class = "btn-secondary btn-lg",
                        style = "font-size: 18px; padding: 15px 30px;")
          )
        )
      )
    })

    # Review button - parse connections and show review panel
    observeEvent(input$review_btn, {
      req(rv$file_loaded)

      tryCatch({
        # Parse connections into review format
        rv$parsed_connections <- parse_connections_for_review(rv$elements_data, rv$connections_data)
        rv$review_signs <- list()
        rv$show_review <- TRUE

      }, error = function(e) {
        showNotification(
          format_user_error(e, i18n = i18n, context_key = "common.messages.context_parsing_connections"),
          type = "error",
          duration = 10
        )
      })
    })

    # Connection review module (tabbed by DAPSI(W)R(M) stages)
    review_status <- connection_review_tabbed_server(
      "conn_review",
      connections_reactive = reactive({ rv$parsed_connections }),
      i18n = i18n,
      on_approve = function(approved_idx, conn = NULL) {
        debug_log(paste("Approved connections:", paste(approved_idx, collapse = ", ")), "IMPORT")
      },
      on_reject = function(rejected_idx, conn = NULL) {
        debug_log(paste("Rejected connections:", paste(rejected_idx, collapse = ", ")), "IMPORT")
      },
      # A sign picked (or cleared) in the review is kept here; finalize writes
      # it back into the Label column before converting.
      on_amend = function(idx, polarity, strength, confidence, delay = NULL, delay_years = NULL) {
        sign <- if (length(polarity) == 1 && !is.na(polarity) && polarity %in% c("+", "-")) polarity else NA_character_
        rv$review_signs[[as.character(idx)]] <- sign
      }
    )

    # Cancel review button
    observeEvent(input$cancel_review_btn, {
      rv$show_review <- FALSE
      rv$parsed_connections <- NULL
      rv$review_signs <- list()
    })

    # Finalize import after review
    observeEvent(input$finalize_import_btn, {
      req(rv$file_loaded, rv$parsed_connections)

      tryCatch({
        # Get review status
        status <- review_status()
        approved <- status$approved
        rejected <- status$rejected
        swapped_indices <- status$swapped

        # Work on a copy of the file rows: a finalize that imports nothing
        # leaves the review open, and applying the swaps to rv itself made
        # the next finalize swap those rows back (final review M2).
        conns <- rv$connections_data

        # Apply swapped directions BEFORE rejection filtering to preserve
        # index alignment. Swap indices correspond to positions in
        # rv$parsed_connections, which align 1:1 with rv$connections_data rows
        # (see parse_connections_for_review). Any future edit to that function
        # that filters or reorders rows will break this invariant.
        if (length(swapped_indices) > 0) {
          for (swap_idx in swapped_indices) {
            if (swap_idx <= nrow(conns)) {
              old_from <- conns[swap_idx, "From"]
              conns[swap_idx, "From"] <- conns[swap_idx, "To"]
              conns[swap_idx, "To"] <- old_from
            }
          }
          debug_log(sprintf("Applied %d connection direction swaps from review",
                      length(swapped_indices)), "IMPORT")
        }

        # Write signs picked in the review back into Label (positions align 1:1
        # with the file rows, as for swaps above)
        if (!"Label" %in% names(conns)) {
          conns$Label <- NA_character_
        }
        conns$Label <- as.character(conns$Label)
        for (key in names(rv$review_signs)) {
          i <- suppressWarnings(as.integer(key))
          sign <- rv$review_signs[[key]]
          if (!is.na(i) && i <= nrow(conns)) {
            conns$Label[i] <- sign
          }
        }

        # Filter connections based on review
        if (length(rejected) > 0) {
          # Create filtered connections dataframe
          connections_to_import <- conns[-rejected, ]
        } else {
          connections_to_import <- conns
        }

        debug_log(sprintf("Importing %d of %d connections (rejected: %d)",
                    nrow(connections_to_import), nrow(conns), length(rejected)), "IMPORT")

        # Verify shared function is available
        if (!exists("convert_excel_to_isa", mode = "function")) {
          showNotification(
            i18n$t("modules.import.data.function_not_available"),
            type = "error",
            duration = 10
          )
          return()
        }

        # Convert to ISA structure (uses connection-first approach from excel_import_helpers.R)
        isa_data <- convert_excel_to_isa(rv$elements_data, connections_to_import)
        n_left_out <- nrow(isa_data$unsigned)
        n_written <- nrow(connections_to_import) - n_left_out
        isa_data$unsigned <- NULL  # report only; never stored in project data
        if (n_left_out > 0) {
          debug_log(sprintf("Leaving out %d unsigned connections", n_left_out), "IMPORT")
          showNotification(
            sprintf(i18n$t("common.polarity.left_out_unsigned"), n_left_out),
            type = "warning", duration = 8
          )
        }
        if (n_written <= 0) {
          # Nothing with a sign: leave the project untouched
          return()
        }

        # Perform import
        perform_import(isa_data, nrow(rv$elements_data), n_written)

      }, error = function(e) {
        showNotification(
          format_user_error(e, i18n = i18n, context_key = "common.messages.context_importing_data"),
          type = "error",
          duration = 10
        )
      })
    })

    # Direct import button (skip review)
    observeEvent(input$import_direct_btn, {
      req(rv$file_loaded)

      # A sign is never invented: files with unsigned rows go through Review
      n_unsigned <- if ("Label" %in% names(rv$connections_data)) {
        sum(is.na(import_label_polarity(rv$connections_data$Label)))
      } else {
        nrow(rv$connections_data)
      }
      if (n_unsigned > 0) {
        showNotification(
          sprintf(i18n$t("common.polarity.direct_import_blocked"), n_unsigned),
          type = "error", duration = 10
        )
        return()
      }

      tryCatch({
        # Verify shared function is available
        if (!exists("convert_excel_to_isa", mode = "function")) {
          showNotification(
            i18n$t("modules.import.data.function_not_available"),
            type = "error",
            duration = 10
          )
          return()
        }

        # Convert to ISA structure (uses connection-first approach from excel_import_helpers.R)
        isa_data <- convert_excel_to_isa(rv$elements_data, rv$connections_data)

        # Perform import
        isa_data$unsigned <- NULL
        perform_import(isa_data, nrow(rv$elements_data), nrow(rv$connections_data))

      }, error = function(e) {
        showNotification(
          format_user_error(e, i18n = i18n, context_key = "common.messages.context_importing_data"),
          type = "error",
          duration = 10
        )
      })
    })

    # Helper function to perform the actual import
    perform_import <- function(isa_data, num_elements, num_connections) {
      # Debug: Print adjacency matrices info
      debug_log("Adjacency matrices created", "IMPORT")
      debug_log(paste("Matrix names:", paste(names(isa_data$adjacency_matrices), collapse = ", ")), "IMPORT")
      total_matrix_connections <- 0
      for (matrix_name in names(isa_data$adjacency_matrices)) {
        mat <- isa_data$adjacency_matrices[[matrix_name]]
        non_empty <- sum(mat != "")
        total_matrix_connections <- total_matrix_connections + non_empty
        debug_log(sprintf("%s: %d connections", matrix_name, non_empty), "IMPORT")
      }
      debug_log(sprintf("Total connections in all matrices: %d", total_matrix_connections), "IMPORT")

      # Get current project data
      project_data <- project_data_reactive()

      # Update ISA data
      project_data$data$isa_data <- isa_data

      # Generate CLD from imported ISA data
      debug_log("Generating CLD from imported data", "IMPORT")
      cld_nodes <- create_nodes_df(isa_data)
      cld_edges <- create_edges_df(isa_data, isa_data$adjacency_matrices)
      debug_log(sprintf("Generated CLD: %d nodes, %d edges", nrow(cld_nodes), nrow(cld_edges)), "IMPORT")

      # Update CLD data
      project_data$data$cld <- list(
        nodes = cld_nodes,
        edges = cld_edges,
        loops = NULL,
        metrics = NULL,
        simplified = FALSE,
        simplification_history = list()
      )

      # Clear analysis data since we're importing new data
      project_data <- clear_analysis_results(project_data)

      # Update metadata
      file_name <- if (!is.null(input$excel_file)) input$excel_file$name else "TuscanySES.xlsx"
      project_data$data$metadata$imported_from <- file_name
      project_data$data$metadata$import_date <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
      project_data$data$metadata$data_source <- "excel_import"  # Flag to prevent AI ISA from overwriting
      project_data$last_modified <- Sys.time()

      # Save back to reactive
      project_data_reactive(project_data)

      # Emit ISA change event (with skip flag since CLD is already generated from connections)
      if (!is.null(event_bus)) {
        event_bus$skip_next_cld_regen(TRUE)  # Skip CLD regen since we built it from connections
        event_bus$emit_isa_change()
        debug_log("Emitted ISA change event with skip_cld_regen flag", "IMPORT")
      }

      showNotification(
        paste("Data imported successfully!",
              num_elements, "elements and",
              num_connections, "connections imported."),
        type = "message",
        duration = 3
      )

      # Reset
      rv$file_loaded <- FALSE
      rv$elements_data <- NULL
      rv$connections_data <- NULL
      rv$show_review <- FALSE
      rv$parsed_connections <- NULL
      rv$review_signs <- list()

      # Navigate to dashboard using parent session if provided
      if (!is.null(parent_session)) {
        updateTabItems(session = parent_session, "sidebar_menu", "dashboard")
      }
    }

    # ========== HELP MODAL ==========
    create_help_observer(
      input,
      "import_data_help",
      "import_data_help_title",
      tagList(p(i18n$t("common.misc.import_data_help_content"))),
      i18n
    )

  })
}

# ============================================================================
# HELPER FUNCTIONS
# ============================================================================

#' Validate imported data
validate_import_data <- function(elements, connections) {
  errors <- character()

  # Check elements
  if (is.null(elements) || nrow(elements) == 0) {
    errors <- c(errors, "Elements sheet is empty")
    return(errors)
  }

  if (!("Label" %in% names(elements))) {
    errors <- c(errors, "Elements sheet must have 'Label' column")
  }

  # Check for type column (might be type...2 due to duplicate names)
  type_col <- NULL
  if ("type...2" %in% names(elements)) {
    type_col <- "type...2"
  } else if ("type" %in% names(elements)) {
    type_col <- "type"
  }

  if (is.null(type_col)) {
    errors <- c(errors, "Elements sheet must have 'type' column")
  }

  # Check connections
  if (is.null(connections) || nrow(connections) == 0) {
    errors <- c(errors, "Connections sheet is empty")
    return(errors)
  }

  required_conn_cols <- c("From", "To", "Label")
  missing_cols <- setdiff(required_conn_cols, names(connections))
  if (length(missing_cols) > 0) {
    errors <- c(errors, paste("Connections sheet missing columns:", paste(missing_cols, collapse = ", ")))
  }

  # Check that connection nodes exist in elements
  if (!is.null(type_col)) {
    element_labels <- elements$Label
    conn_from <- unique(connections$From)
    conn_to <- unique(connections$To)

    missing_from <- setdiff(conn_from, element_labels)
    missing_to <- setdiff(conn_to, element_labels)

    if (length(missing_from) > 0) {
      errors <- c(errors, paste("Connection 'From' nodes not found in Elements:",
                               paste(head(missing_from, 3), collapse = ", "),
                               if(length(missing_from) > 3) "..."))
    }

    if (length(missing_to) > 0) {
      errors <- c(errors, paste("Connection 'To' nodes not found in Elements:",
                               paste(head(missing_to, 3), collapse = ", "),
                               if(length(missing_to) > 3) "..."))
    }
  }

  return(if (length(errors) > 0) errors else NULL)
}

# NOTE: convert_excel_to_isa() and build_adjacency_matrices_from_connections_v2() functions
# are provided by the shared excel_import_helpers.R module.
# The shared functions use a connection-first approach:
# 1. Extract all nodes from connections (From/To values)
# 2. Look up types from elements sheet
# 3. Infer types for unmatched nodes using DAPSIWRM keyword matching
# 4. Build ISA categories from connection-derived nodes
# 5. Build adjacency matrices ensuring all connection edges are preserved
#
# If the shared function is not available, the import will fail with an error message.
# Ensure excel_import_helpers.R is sourced in global.R before this module.

#' Parse connections for review module
parse_connections_for_review <- function(elements, connections) {

  # Get type column name
  type_col <- if ("type...2" %in% names(elements)) "type...2" else "type"

  # Create mapping from label to type
  label_to_type <- setNames(elements[[type_col]], elements$Label)

  # Parse each connection
  parsed <- lapply(1:nrow(connections), function(i) {
    conn <- connections[i, ]

    from_label <- conn$From
    to_label <- conn$To
    polarity <- import_label_polarity(conn$Label)

    # Get strength
    strength <- "medium"
    if ("Strength" %in% names(connections)) {
      strength_val <- tolower(as.character(conn$Strength))
      if (grepl("strong", strength_val)) strength <- "strong"
      else if (grepl("weak", strength_val)) strength <- "weak"
    }

    # Get confidence
    confidence <- 3
    if ("Confidence" %in% names(connections)) {
      conf_val <- conn$Confidence
      if (!is.na(conf_val) && is.numeric(conf_val)) {
        confidence <- as.integer(conf_val)
      }
    }

    # Create rationale
    from_type <- label_to_type[from_label]
    to_type <- label_to_type[to_label]

    rationale <- sprintf("From %s (%s) to %s (%s)",
                        from_label, from_type,
                        to_label, to_type)

    list(
      from_name = from_label,
      to_name = to_label,
      polarity = polarity,
      strength = strength,
      confidence = confidence,
      rationale = rationale
    )
  })

  return(parsed)
}
