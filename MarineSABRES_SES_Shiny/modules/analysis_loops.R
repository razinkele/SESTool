# =============================================================================
# MODULE: Loop Detection Analysis
# File: modules/analysis_loops.R
# =============================================================================
#
# Purpose:
#   Detects and analyzes feedback loops in the Causal Loop Diagram (CLD).
#   Classifies loops as reinforcing or balancing based on polarity.
#
# Dependencies:
#   - igraph (loaded in global.R)
#   - functions/network_analysis.R
#
# Exports:
#   - analysis_loops_ui(id, i18n)
#   - analysis_loops_server(id, project_data_reactive, i18n)
#
# =============================================================================

# =============================================================================
# UI FUNCTION
# =============================================================================

#' Loop Detection Analysis Module UI
#'
#' Creates the user interface for feedback loop detection and analysis in the CLD.
#' Displays detected loops with their types (reinforcing/balancing) and allows
#' filtering and visualization.
#'
#' @param id Character string. Module namespace ID.
#'
#' @return A Shiny UI element for loop detection interface.
#'
#' @details
#' Features:
#' \itemize{
#'   \item Detect all feedback loops in the CLD
#'   \item Classify loops as reinforcing or balancing
#'   \item Display loop details with node sequences
#'   \item Filter loops by type and length
#'   \item Visualize selected loops in the network
#' }
#'
#' @export
analysis_loops_ui <- function(id, i18n) {
  ns <- NS(id)

  tagList(
    uiOutput(ns("module_header")),

    fluidRow(
      column(12,
        tabsetPanel(id = ns("loop_tabs"),

          # Tab 1: Loop Detection ----
          tabPanel(i18n$t("modules.analysis.loops.tab_detect"),
            h4(i18n$t("modules.analysis.loops.automatic_detection")),
            p(i18n$t("modules.analysis.loops.identify_all_desc")),

            wellPanel(
              fluidRow(
                column(4,
                  h5(i18n$t("modules.analysis.loops.detection_parameters")),
                  numericInput(ns("max_loop_length"), i18n$t("modules.analysis.loops.max_loop_length"),
                              value = 8, min = 3, max = 10,
                              step = 1),
                  numericInput(ns("max_cycles"), i18n$t("modules.analysis.loops.max_cycles"),
                              value = 500, min = 50, max = 500,
                              step = 50),
                  checkboxInput(ns("include_self_loops"), i18n$t("modules.analysis.loops.include_self_loops"), value = FALSE),
                  checkboxInput(ns("filter_trivial"), i18n$t("modules.analysis.loops.filter_trivial"), value = TRUE),
                  checkboxInput(ns("show_all_cycles"), i18n$t("modules.analysis.loops.show_all_cycles"), value = FALSE),
                  tags$small(class = "text-muted",
                    i18n$t("modules.analysis.loops.note_lower_values")),
                  br(), br(),
                  actionButton(ns("detect_loops"), i18n$t("modules.analysis.loops.btn_detect"),
                              icon = icon("search"),
                              class = "btn-primary btn-lg btn-block")
                ),
                column(8,
                  h5(i18n$t("modules.analysis.loops.detection_summary")),
                  verbatimTextOutput(ns("detection_summary")),
                  hr(),
                  h5(i18n$t("modules.analysis.loops.processing_status")),
                  textOutput(ns("detection_status")),
                  uiOutput(ns("filter_info"))
                )
              )
            ),

            hr(),

            fluidRow(
              column(12,
                h5(i18n$t("modules.analysis.loops.detected_loops")),
                DTOutput(ns("loops_table"))
              )
            )
          ),

          # Tab 2: Loop Classification ----
          tabPanel(i18n$t("modules.analysis.loops.tab_classification"),
            h4(i18n$t("modules.analysis.loops.reinforcing_vs_balancing")),
            p(i18n$t("modules.analysis.loops.classify_desc")),

            fluidRow(
              column(6,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.reinforcing_loops")),
                  p(i18n$t("modules.analysis.loops.reinforcing_desc")),
                  DTOutput(ns("reinforcing_loops_table")),
                  hr(),
                  plotOutput(ns("reinforcing_dist"), height = PLOT_HEIGHT_XS)
                )
              ),
              column(6,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.balancing_loops")),
                  p(i18n$t("modules.analysis.loops.balancing_desc")),
                  DTOutput(ns("balancing_loops_table")),
                  hr(),
                  plotOutput(ns("balancing_dist"), height = PLOT_HEIGHT_XS)
                )
              )
            ),

            hr(),

            fluidRow(
              column(12,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.type_distribution")),
                  plotOutput(ns("loop_type_plot"), height = PLOT_HEIGHT_SM),
                  downloadButton(ns("download_loop_type_png"), i18n$t("modules.analysis.loops.download_png"),
                                 class = "btn-sm btn-outline-primary")
                )
              )
            )
          ),

          # Tab 3: Loop Details ----
          tabPanel(i18n$t("modules.analysis.loops.tab_details"),
            h4(i18n$t("modules.analysis.loops.detailed_loop_info")),

            fluidRow(
              column(4,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.select_loop")),
                  selectInput(ns("selected_loop"), i18n$t("modules.analysis.loops.loop_id"),
                             choices = NULL),
                  hr(),
                  h5(i18n$t("modules.analysis.loops.loop_properties")),
                  verbatimTextOutput(ns("loop_properties"))
                )
              ),
              column(8,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.loop_visualization")),
                  visNetworkOutput(ns("loop_network"), height = PLOT_HEIGHT_MD)
                ),
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.loop_narrative")),
                  htmlOutput(ns("loop_narrative"))
                )
              )
            )
          ),

          # Tab 4: Dominant Loops ----
          tabPanel(i18n$t("modules.analysis.loops.tab_dominant"),
            h4(i18n$t("modules.analysis.loops.identify_key_drivers")),
            p(i18n$t("modules.analysis.loops.dominant_desc")),

            fluidRow(
              column(12,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.dominance_metrics")),
                  p(i18n$t("modules.analysis.loops.dominance_desc")),
                  DTOutput(ns("dominant_loops_table"))
                )
              )
            ),

            hr(),

            fluidRow(
              column(6,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.strength_analysis")),
                  p(class = "text-muted small", i18n$t("modules.analysis.loops.strength_analysis_desc")),
                  plotOutput(ns("loop_strength_plot"), height = PLOT_HEIGHT_MD),
                  downloadButton(ns("download_loop_strength_png"), i18n$t("modules.analysis.loops.download_png"),
                                 class = "btn-sm btn-outline-primary")
                )
              ),
              column(6,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.element_participation")),
                  p(i18n$t("modules.analysis.loops.element_participation_desc")),
                  plotOutput(ns("element_participation_plot"), height = PLOT_HEIGHT_MD),
                  downloadButton(ns("download_participation_png"), i18n$t("modules.analysis.loops.download_png"),
                                 class = "btn-sm btn-outline-primary")
                )
              )
            )
          ),

          # Tab 5: Export ----
          tabPanel(i18n$t("modules.analysis.loops.tab_export"),
            h4(i18n$t("modules.analysis.loops.export_analysis")),

            fluidRow(
              column(12,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.download_options")),
                  p(i18n$t("modules.analysis.loops.download_desc")),
                  fluidRow(
                    column(4,
                      downloadButton(ns("download_loops_excel"),
                                    i18n$t("modules.analysis.loops.download_excel"),
                                    class = "btn-success btn-block")
                    ),
                    column(4,
                      downloadButton(ns("download_loop_report"),
                                    i18n$t("modules.analysis.loops.download_report_word"),
                                    class = "btn-info btn-block")
                    ),
                    column(4,
                      downloadButton(ns("download_loop_viz"),
                                    i18n$t("modules.analysis.loops.download_zip"),
                                    class = "btn-warning btn-block")
                    )
                  )
                )
              )
            ),

            hr(),

            fluidRow(
              column(12,
                wellPanel(
                  h5(i18n$t("modules.analysis.loops.summary_stats")),
                  verbatimTextOutput(ns("export_summary"))
                )
              )
            )
          )
        )
      )
    ),

    # Next Steps panel — shown after analysis completes
    uiOutput(ns("next_steps_ui"))
  )
}

#' Loop Detection Analysis Module Server
#'
#' Server logic for detecting and analyzing feedback loops in the Causal Loop Diagram.
#' Implements loop detection algorithms, classification, and visualization.
#'
#' @param id Character string. Module namespace ID (must match UI function).
#' @param project_data_reactive Reactive expression returning project data with CLD nodes/edges.
#'
#' @return Server module (no return value, side effects only).
#'
#' @details
#' Implements:
#' \itemize{
#'   \item Feedback loop detection using igraph cycle finding
#'   \item Loop classification (reinforcing vs balancing based on edge polarity)
#'   \item Interactive loop table with details
#'   \item Loop visualization in network
#'   \item Export functionality for loop data
#' }
#'
#' @export
# ---- Loop plots: one drawing function each, shared by the page and the PNG
# downloads. `loops` is loop_data$loops (LoopID, Type, Length, Elements). ----
LOOP_COLORS <- c(Reinforcing = "#06D6A0", Balancing = "#E63946")

.loops_draw_type <- function(loops, i18n) {
  type_counts <- table(loops$Type)
  barplot(type_counts,
          main = i18n$t("modules.analysis.loops.type_distribution"),
          col = LOOP_COLORS[names(type_counts)],
          ylab = i18n$t("modules.analysis.loops.num_loops"),
          las = 1)
  legend("topright",
         legend = c(i18n$t("modules.analysis.loops.legend_reinforcing"), i18n$t("modules.analysis.loops.legend_balancing")),
         fill = LOOP_COLORS[c("Reinforcing", "Balancing")])
}

# Number of loops of one type by length (blank before; never had a renderer)
.loops_draw_length_dist <- function(loops, type, i18n) {
  lens <- loops$Length[loops$Type == type]
  if (!length(lens)) {
    plot.new()
    text(0.5, 0.5, i18n$t("modules.analysis.loops.no_loops_detected"), col = "grey40")
    return(invisible(NULL))
  }
  op <- par(mar = c(4, 4, 1, 1)); on.exit(par(op))
  barplot(table(factor(lens, levels = seq(min(lens), max(lens)))),
          col = LOOP_COLORS[[type]], las = 1,
          xlab = i18n$t("modules.analysis.loops.length_axis"),
          ylab = i18n$t("modules.analysis.loops.num_loops"))
}

# The page's existing loop measure, the dominance score (100 / length, as in
# the Dominant loops table), per loop. The plot was blank before.
# Upper x-axis limit for the horizontal bar charts: the first pretty() tick at
# or above the longest bar. barplot()'s default xlim stops at the data maximum,
# so the axis ended at the tick below it and the longest bars ran past it
# (user feedback 2026-11-12, L28).
.loops_axis_max <- function(values) {
  max(pretty(c(0, values)))
}

# Loops ranked by dominance score (100 / loop length), score shown to one
# decimal (the table showed 33.33333; user feedback 2026-11-12, L28).
.loops_dominance_table <- function(loops) {
  loops$DominanceScore <- 100 / loops$Length
  loops <- loops[order(-loops$DominanceScore), ]
  loops$DominanceScore <- round(loops$DominanceScore, 1)
  loops$Rank <- seq_len(nrow(loops))
  loops[, c("Rank", "LoopID", "Type", "Length", "DominanceScore", "Elements")]
}

.loops_draw_strength <- function(loops, i18n) {
  score <- 100 / loops$Length
  ord <- order(score, decreasing = TRUE)[seq_len(min(15L, nrow(loops)))]
  vals <- rev(score[ord])
  # Top margin holds the legend, so it no longer covers the bottom bar.
  op <- par(mar = c(4.5, 5, 3, 1)); on.exit(par(op))
  mids <- barplot(vals, names.arg = rev(loops$LoopID[ord]), horiz = TRUE, las = 1,
                  col = rev(LOOP_COLORS[loops$Type[ord]]),
                  xlim = c(0, .loops_axis_max(vals)),
                  xlab = i18n$t("modules.analysis.loops.dominance_axis"),
                  ylab = i18n$t("modules.analysis.loops.prop_loop_id"))
  # Score at the end of each bar, inside it, so the value is readable without
  # tracing it to the axis.
  text(vals, mids, labels = format(round(vals, 1), nsmall = 1), pos = 2,
       cex = 0.75, col = "#1a1a1a", xpd = TRUE)  # dark: white is unreadable on the light-teal bars
  legend("top", inset = c(0, -0.12), horiz = TRUE, xpd = TRUE, bty = "n", cex = 0.8,
         legend = c(i18n$t("modules.analysis.loops.legend_reinforcing"), i18n$t("modules.analysis.loops.legend_balancing")),
         fill = LOOP_COLORS[c("Reinforcing", "Balancing")])
}

# Horizontal bars with a left margin sized to the labels: vertical labels in
# a 300px box were cut off (user feedback 2026-10-13).
.loops_draw_participation <- function(loops, i18n) {
  counts <- head(sort(table(unlist(strsplit(loops$Elements, " → "))), decreasing = TRUE), 15)
  labs <- names(counts)
  labs <- ifelse(nchar(labs) > 40, paste0(substr(labs, 1, 39), "…"), labs)
  op <- par(mar = c(4, min(20, max(5, max(nchar(labs)) * 0.45)), 2, 1)); on.exit(par(op))
  barplot(rev(as.numeric(counts)), names.arg = rev(labs), horiz = TRUE, las = 1,
          col = "#457B9D", cex.names = 0.8,
          xlim = c(0, .loops_axis_max(as.numeric(counts))),
          main = i18n$t("modules.analysis.loops.elements_in_most_loops"),
          xlab = i18n$t("modules.analysis.loops.num_loops"))
}

#' Write one loop plot to a PNG file
#' @param which "type", "strength", "participation", "reinforcing" or "balancing"
loops_plot_png <- function(which, loops, i18n, file, width = 1000, height = 700, res = 150) {
  png(file, width = width, height = height, res = res)
  on.exit(dev.off())
  switch(which,
    type          = .loops_draw_type(loops, i18n),
    strength      = .loops_draw_strength(loops, i18n),
    participation = .loops_draw_participation(loops, i18n),
    reinforcing   = .loops_draw_length_dist(loops, "Reinforcing", i18n),
    balancing     = .loops_draw_length_dist(loops, "Balancing", i18n),
    stop("unknown loop plot: ", which)
  )
  invisible(file)
}

#' Loop detection limits from the two numeric inputs
#'
#' numericInput sends NA when its box is emptied, and accepts typed values
#' outside min/max. Use the UI defaults (8, 500) for a missing value and clamp
#' to the UI ranges (3-10, 50-500).
#' @return list(max_length, max_cycles)
loop_detection_limits <- function(max_length, max_cycles) {
  as_num <- function(x) {
    x <- suppressWarnings(as.numeric(x))
    if (length(x) != 1 || is.na(x)) NA_real_ else x
  }
  ml <- as_num(max_length)
  mc <- as_num(max_cycles)
  list(max_length = if (is.na(ml)) 8 else min(max(round(ml), 3), 10),
       max_cycles = if (is.na(mc)) 500 else min(max(round(mc), 50), 500))
}

analysis_loops_server <- function(id, project_data_reactive, i18n, event_bus = NULL,
                                  user_level_reactive = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Reactive values for loop data
    loop_data <- reactiveValues(
      loops = NULL,
      graph = NULL,
      edges = NULL,   # create_edges_df() rows the loops were found in
      nodes = NULL,   # create_nodes_df() rows of that same search
      adjacency = NULL,
      detection_complete = FALSE
    )

    # Listen for ISA changes via event bus to flag stale results
    observe({
      req(!is.null(event_bus))
      event_bus$on_isa_change()
      if (isolate(loop_data$detection_complete)) {
        showNotification(
          i18n$t("modules.analysis.common.data_changed_rerun"),
          type = "warning",
          duration = 5,
          id = ns("stale_data")
        )
      }
    })

    # === REACTIVE MODULE HEADER ===
    create_reactive_header(
      output = output,
      ns = session$ns,
      title_key = "modules.analysis.loops.title",
      subtitle_key = "modules.analysis.loops.subtitle",
      help_id = "help_loops",
      i18n = i18n
    )

    # ============================================================================
    # CACHED REACTIVE: Graph Construction (shared via event bus)
    # ============================================================================
    build_graph_from_isa <- reactive({
      req(project_data_reactive())

      isa_data <- project_data_reactive()$data$isa_data

      if(is.null(isa_data)) return(NULL)

      # Prefer the shared cached igraph from the reactive pipeline, but only
      # when it was built from this ISA data: the cache used to be returned as
      # it was, and after an edit it did not cover (a link added in the CLD
      # editor) the search ran on the old model (user feedback 2026-12-21).
      cached <- get_fresh_isa_igraph(event_bus, isa_data)
      if (!is.null(cached)) return(cached)

      nodes <- create_nodes_df(isa_data)
      edges <- create_edges_df(isa_data, isa_data$adjacency_matrices)

      if(is.null(nodes) || nrow(nodes) == 0 || is.null(edges) || nrow(edges) == 0) {
        return(NULL)
      }

      g <- graph_from_data_frame(
        d = edges %>% select(from, to, polarity),
        directed = TRUE,
        vertices = nodes %>% select(id, label, group)
      )
      E(g)$polarity <- edges$polarity

      return(list(graph = g, edges = edges, nodes = nodes))
    })

    # Detect Loops ----
    observeEvent(input$detect_loops, {

      debug_log("Loop detection button clicked", "LOOP DETECTION")

      output$detection_status <- renderText(i18n$t("modules.analysis.loops.analysis_detecting_loops"))

      graph_data <- build_graph_from_isa()

      if(is.null(graph_data)) {
        output$detection_status <- renderText(i18n$t("modules.analysis.common.analysis_no_graph_data"))
        showNotification(i18n$t("modules.analysis.common.analysis_no_isa_data"), type = "error")
        return()
      }

      g <- graph_data$graph
      nodes <- graph_data$nodes
      edges <- graph_data$edges

      # Log basic graph info for monitoring
      debug_log(sprintf("Graph: %d nodes, %d edges, density %.4f",
                       vcount(g), ecount(g), edge_density(g)), "LOOP DETECTION")

      # Analyze SCC structure
      scc <- components(g, mode = "strong")
      comp_sizes <- table(scc$membership)
      max_comp_size <- max(comp_sizes)

      debug_log(sprintf("SCC: %d components, largest: %d nodes",
                       length(unique(scc$membership)), max_comp_size), "LOOP DETECTION")

      # Check for reasonable graph size to prevent hanging
      if(vcount(g) > 100 || ecount(g) > 500) {
        showNotification(
          paste0(i18n$t("modules.analysis.network.large_network_detected"), " ", vcount(g), " ", i18n$t("modules.analysis.common.nodes"), ", ", ecount(g), " ", i18n$t("modules.analysis.common.edges"), ". ",
                 i18n$t("modules.analysis.loop_detection_may_take_longer_consider_reducing_m")),
          type = "warning",
          duration = 8
        )
      }

      if(vcount(g) > 300 || ecount(g) > 1500) {
        output$detection_status <- renderText(i18n$t("modules.analysis.graph_too_large_for_reliable_loop_detection_please"))
        showNotification(
          i18n$t("common.messages.error_network_too_large_300_nodes_or_1500_edges_lo"),
          type = "error",
          duration = 15
        )
        return()
      }

      # Use optimized loop detection algorithm from network_analysis.R
      withProgress(message = i18n$t("modules.analysis.loops.progress_detecting"), value = 0, {

        incProgress(0.1, detail = i18n$t("modules.analysis.loops.progress_preparing"))
        Sys.sleep(0.1)

        tryCatch({
          # An emptied or out-of-range box falls back to the default / is clamped
          limits <- loop_detection_limits(input$max_loop_length, input$max_cycles)
          max_cycles_limit <- limits$max_cycles
          safe_max_length <- limits$max_length

          incProgress(0.1, detail = i18n$t("modules.analysis.loops.progress_components"))
          Sys.sleep(0.1)

          incProgress(0.1, detail = i18n$t("modules.analysis.loops.progress_finding"))
          Sys.sleep(0.1)

          # Run loop detection with built-in timeout (more reliable than setTimeLimit)
          # The find_all_cycles function now checks timeout internally during DFS
          all_loops <- NULL
          error_occurred <- FALSE
          timeout_occurred <- FALSE

          tryCatch({
            all_loops <- find_all_cycles(
              nodes, edges,
              max_length = safe_max_length,
              max_cycles = max_cycles_limit,
              timeout_seconds = LOOP_ANALYSIS_TIMEOUT_SECONDS
            )

          }, error = function(e) {
            # Check if this was a timeout error (message contains "timeout")
            if (grepl("timeout", e$message, ignore.case = TRUE)) {
              timeout_occurred <<- TRUE
              showNotification(
                paste0(i18n$t("modules.analysis.loop_detection_timed_out_after_30_seconds_try_redu"),
                       " (", LOOP_ANALYSIS_TIMEOUT_SECONDS, "s)"),
                type = "error",
                duration = 10
              )
            } else {
              showNotification(
                format_user_error(e, i18n = i18n, context_key = "common.messages.context_detecting_feedback_loops"),
                type = "error",
                duration = 10
              )
            }
            error_occurred <<- TRUE
            debug_log(sprintf("Loop detection error: %s", e$message), "LOOP DETECTION")
          })

          if (error_occurred || is.null(all_loops)) {
            if (timeout_occurred) {
              output$detection_status <- renderText(
                paste0(i18n$t("modules.analysis.loops.loop_detection_failed_or_timed_out"),
                       " (", LOOP_ANALYSIS_TIMEOUT_SECONDS, "s timeout)")
              )
            } else {
              output$detection_status <- renderText(i18n$t("modules.analysis.loops.loop_detection_failed_or_timed_out"))
            }
            return()
          }

          # A densely linked group the search left out (the filters below
          # drop the attribute): "no loops" would be wrong for it
          search_incomplete <- isTRUE(attr(all_loops, "skipped_components", exact = TRUE) > 0)

          # Apply user's checkbox filters to detected loops
          include_self <- input$include_self_loops
          filter_triv <- input$filter_trivial

          if (!is.null(all_loops) && length(all_loops) > 0) {
            # Filter self-loops (single-node cycles) unless user opted in
            if (!include_self) {
              all_loops <- Filter(function(loop) length(loop) > 1, all_loops)
            }

            # Filter trivial 2-node back-and-forth loops
            if (filter_triv) {
              all_loops <- Filter(function(loop) length(loop) > 2, all_loops)
            }

            debug_log(sprintf("After user filters: %d loops remaining", length(all_loops)), "LOOPS")
          }

          incProgress(0.1, detail = i18n$t("modules.analysis.loops.progress_processing"))
          Sys.sleep(0.1)

          if (length(all_loops) == 0 && search_incomplete) {
            # Not "searched, none found": nothing is saved as a finished
            # search, and the message says what happened
            loop_data$loops <- NULL
            loop_data$all_loops <- NULL
            loop_data$graph <- g
            loop_data$edges <- edges
            loop_data$nodes <- nodes
            output$filter_info <- renderUI({ NULL })
            updateSelectInput(session, "selected_loop",
                              choices = c(i18n$t("modules.analysis.loops.no_loops_detected")))
            loop_data$detection_complete <- FALSE
            incomplete_msg <- i18n$t("modules.analysis.loops.search_incomplete_dense")
            output$detection_status <- renderText(incomplete_msg)
            showNotification(incomplete_msg, type = "warning", duration = 15)
            return()
          }

          if(length(all_loops) == 0) {
            # Save empty result so prerequisite check recognises the analysis was run
            project_data <- project_data_reactive()
            if(is.null(project_data$data$analysis)) {
              project_data$data$analysis <- list()
            }
            project_data$data$analysis$loops <- list(
              loop_info = data.frame(),
              all_loops = list(),
              detection_complete = TRUE
            )
            project_data$last_modified <- Sys.time()
            project_data_reactive(project_data)

            # Drop the previous search's loops, or the table and exports keep showing them
            loop_data$loops <- NULL
            loop_data$all_loops <- NULL
            loop_data$graph <- g
            loop_data$edges <- edges
            loop_data$nodes <- nodes
            output$filter_info <- renderUI({ NULL })
            # The dropdown observer stops on req(NULL), so empty it here
            updateSelectInput(session, "selected_loop",
                              choices = c(i18n$t("modules.analysis.loops.no_loops_detected")))
            loop_data$detection_complete <- TRUE

            # Say which links close a loop: users who linked Responses only to
            # Activities/Pressures read the bare message as an error (feedback 2026-12-16)
            no_loops_hint <- i18n$t("modules.analysis.loops.no_loops_hint")
            output$detection_status <- renderText(paste(
              i18n$t("modules.analysis.loops.analysis_no_loops_detected"), ". ", no_loops_hint, sep = ""))
            showNotification(paste0(i18n$t("modules.analysis.loops.analysis_no_loops_found"), ". ", no_loops_hint),
                             type = "warning", duration = 15)
            return()
          }

          # Loops were found elsewhere, but one group was left out
          if (search_incomplete) {
            showNotification(i18n$t("modules.analysis.loops.search_incomplete_dense"),
                             type = "warning", duration = 15)
          }

          # Limit loops for display
          max_loops_display <- 500
          original_count <- length(all_loops)

          if(length(all_loops) > max_loops_display) {
            showNotification(
              paste0(i18n$t("modules.analysis.common.found"), " ", length(all_loops), " ", i18n$t("modules.analysis.loops.loops_displaying_first"), " ", max_loops_display, " ", i18n$t("modules.analysis.loops.loops")),
              type = "warning",
              duration = 10
            )
            all_loops <- all_loops[1:max_loops_display]
          }

          incProgress(0.1, detail = i18n$t("modules.analysis.loops.progress_details"))
          Sys.sleep(0.1)

          loop_info <- process_cycles_to_loops(all_loops, nodes, edges, g,
                                                validate_dapsirwrm = !isTRUE(input$show_all_cycles))

          incProgress(0.2, detail = i18n$t("modules.analysis.loops.progress_finalizing"))
          Sys.sleep(0.1)

          loop_data$loops <- loop_info
          loop_data$graph <- g
          loop_data$edges <- edges
          loop_data$nodes <- nodes
          loop_data$all_loops <- all_loops
          loop_data$detection_complete <- TRUE

          # Show filter transparency info
          n_total <- attr(loop_info, "n_total") %||% 0
          n_filtered <- attr(loop_info, "n_filtered") %||% 0
          if (n_filtered > 0) {
            output$filter_info <- renderUI({
              tagList(
                div(class = "alert alert-info", style = "margin-top: 10px;",
                  icon("info-circle"),
                  sprintf(i18n$t("modules.analysis.loops.filtered_info"), n_total, n_filtered)
                ),
                if (isTRUE(input$show_all_cycles)) {
                  div(class = "alert alert-warning", style = "margin-top: 5px;",
                    icon("exclamation-triangle"),
                    i18n$t("modules.analysis.loops.show_all_cycles_warning")
                  )
                }
              )
            })
          } else {
            output$filter_info <- renderUI({ NULL })
          }

          # Save loop results to project_data for CLD visualization
          project_data <- project_data_reactive()
          if(is.null(project_data$data$analysis)) {
            project_data$data$analysis <- list()
          }
          project_data$data$analysis$loops <- list(
            loop_info = loop_info,
            all_loops = all_loops
          )
          project_data$last_modified <- Sys.time()
          project_data_reactive(project_data)

          # Emit CLD update (not ISA change — loops modifies CLD metadata, not ISA data)
          if (!is.null(event_bus) && is.function(event_bus$emit_cld_update)) {
            event_bus$emit_cld_update("analysis_loops")
          }

          output$detection_status <- renderText(
            sprintf(i18n$t("modules.analysis.loops.detection_complete_n"), nrow(loop_info))
          )

          showNotification(
            paste(i18n$t("modules.analysis.common.detection_complete_found"), nrow(loop_info), i18n$t("modules.analysis.loops.feedback_loops")),
            type = "message"
          )

          debug_log(sprintf("Loop detection completed: %d loops found", nrow(loop_info)), "LOOP DETECTION")

        }, error = function(e) {
          # Build user-safe detail via format_user_error with show_details=TRUE so
          # the sanitized (file-paths-stripped, truncated) message content flows
          # through. Then prepend the existing translated prefixes so the legacy
          # i18n keys stay in use and the user-visible wording retains context (I3a).
          user_detail <- format_user_error(e, i18n = i18n, context_key = "common.messages.context_loop_detection", show_details = TRUE)
          output$detection_status <- renderText(paste(i18n$t("modules.analysis.loops.error_during_loop_detection"), user_detail))
          showNotification(
            paste(i18n$t("modules.analysis.loops.loop_detection_failed"), user_detail),
            type = "error",
            duration = 10
          )
          debug_log(paste("Loop detection error:", conditionMessage(e)), "LOOP DETECTION")
        })
      })
    })

    # Re-filter cached loops when "show all cycles" checkbox changes
    observeEvent(input$show_all_cycles, {
      req(loop_data$detection_complete)
      req(!is.null(loop_data$all_loops))
      req(!is.null(loop_data$graph))

      all_loops <- loop_data$all_loops

      # Replay user filters (same logic as in detection handler)
      if (!isTRUE(input$include_self_loops)) {
        all_loops <- Filter(function(loop) length(loop) > 1, all_loops)
      }
      if (isTRUE(input$filter_trivial)) {
        all_loops <- Filter(function(loop) length(loop) > 2, all_loops)
      }

      # Apply display cap
      if (length(all_loops) > 500) {
        all_loops <- all_loops[1:500]
      }

      if (length(all_loops) == 0) return()

      # The saved cycles are vertex indices of the graph they were found in:
      # resolve them against that search's own graph, nodes and edges. A graph
      # rebuilt from the project after an edit can number its vertices
      # differently, and the loops would then name other elements.
      g <- isolate(loop_data$graph)
      nodes <- isolate(loop_data$nodes)
      edges <- isolate(loop_data$edges)
      req(!is.null(nodes), !is.null(edges))

      loop_info <- process_cycles_to_loops(all_loops, nodes, edges, g,
                                            validate_dapsirwrm = !isTRUE(input$show_all_cycles))

      loop_data$loops <- loop_info
      loop_data$edges <- edges

      # Update filter info display
      n_total <- attr(loop_info, "n_total") %||% 0
      n_filtered <- attr(loop_info, "n_filtered") %||% 0
      if (n_filtered > 0 || isTRUE(input$show_all_cycles)) {
        output$filter_info <- renderUI({
          tagList(
            if (n_filtered > 0) {
              div(class = "alert alert-info", style = "margin-top: 10px;",
                icon("info-circle"),
                sprintf(i18n$t("modules.analysis.loops.filtered_info"), n_total, n_filtered)
              )
            },
            if (isTRUE(input$show_all_cycles)) {
              div(class = "alert alert-warning", style = "margin-top: 5px;",
                icon("exclamation-triangle"),
                i18n$t("modules.analysis.loops.show_all_cycles_warning")
              )
            }
          )
        })
      } else {
        output$filter_info <- renderUI({ NULL })
      }

      # Update status text
      output$detection_status <- renderText(
        sprintf(i18n$t("modules.analysis.loops.detection_complete_n"), nrow(loop_info))
      )
    }, ignoreInit = TRUE)

    # Detection Summary ----
    output$detection_summary <- renderText({
      if(!loop_data$detection_complete) {
        return(i18n$t("modules.analysis.loops.click_detect"))
      }

      req(loop_data$loops)

      loops <- loop_data$loops

      if (nrow(loops) == 0) {
        return(i18n$t("modules.analysis.loops.analysis_no_loops_found"))
      }

      reinforcing <- sum(loops$Type == "Reinforcing")
      balancing <- sum(loops$Type == "Balancing")

      paste0(
        i18n$t("modules.analysis.loops.summary_total"), ": ", nrow(loops), "\n",
        i18n$t("modules.analysis.loops.summary_reinforcing"), ": ", reinforcing, "\n",
        i18n$t("modules.analysis.loops.summary_balancing"), ": ", balancing, "\n",
        i18n$t("modules.analysis.loops.summary_avg_length"), ": ", round(mean(loops$Length), 1), "\n",
        i18n$t("modules.analysis.loops.summary_shortest"), ": ", min(loops$Length), " ", i18n$t("modules.analysis.loops.elements_label"), "\n",
        i18n$t("modules.analysis.loops.summary_longest"), ": ", max(loops$Length), " ", i18n$t("modules.analysis.loops.elements_label")
      )
    })

    # Loops Table ----
    output$loops_table <- safe_renderDT({
      req(loop_data$loops)
      datatable(loop_data$loops,
               options = list(pageLength = 10, scrollX = TRUE),
               rownames = FALSE)
    })

    # Reinforcing Loops Table ----
    output$reinforcing_loops_table <- safe_renderDT({
      req(loop_data$loops)
      r_loops <- loop_data$loops[loop_data$loops$Type == "Reinforcing", ]
      datatable(r_loops,
               options = list(pageLength = 5, scrollX = TRUE),
               rownames = FALSE)
    })

    # Balancing Loops Table ----
    output$balancing_loops_table <- safe_renderDT({
      req(loop_data$loops)
      b_loops <- loop_data$loops[loop_data$loops$Type == "Balancing", ]
      datatable(b_loops,
               options = list(pageLength = 5, scrollX = TRUE),
               rownames = FALSE)
    })

    # Loop Type Plot ----
    output$loop_type_plot <- safe_renderPlot({
      req(loop_data$loops)
      .loops_draw_type(loop_data$loops, i18n)
    })

    # Length distribution per type, strength (dominance) per loop ----
    output$reinforcing_dist <- safe_renderPlot({
      req(loop_data$loops, nrow(loop_data$loops) > 0)
      .loops_draw_length_dist(loop_data$loops, "Reinforcing", i18n)
    })

    output$balancing_dist <- safe_renderPlot({
      req(loop_data$loops, nrow(loop_data$loops) > 0)
      .loops_draw_length_dist(loop_data$loops, "Balancing", i18n)
    })

    output$loop_strength_plot <- safe_renderPlot({
      req(loop_data$loops, nrow(loop_data$loops) > 0)
      .loops_draw_strength(loop_data$loops, i18n)
    })

    # PNG downloads of the loop plots ----
    loop_png_download <- function(which, name) {
      downloadHandler(
        filename = function() generate_export_filename(name, ".png"),
        content = function(file) {
          req(loop_data$loops, nrow(loop_data$loops) > 0)
          loops_plot_png(which, loop_data$loops, i18n, file)
        }
      )
    }
    output$download_loop_type_png     <- loop_png_download("type", "Loop_Types")
    output$download_loop_strength_png <- loop_png_download("strength", "Loop_Dominance")
    output$download_participation_png <- loop_png_download("participation", "Loop_Element_Participation")

    # Update loop selection dropdown ----
    observe({
      req(loop_data$loops)
      if(nrow(loop_data$loops) > 0) {
        choices <- setNames(loop_data$loops$LoopID,
                           paste0(loop_data$loops$LoopID, ": ", loop_data$loops$Type))
        updateSelectInput(session, "selected_loop", choices = choices)
      } else {
        updateSelectInput(session, "selected_loop", choices = c(i18n$t("modules.analysis.loops.no_loops_detected")))
      }
    })

    # Loop Properties ----
    output$loop_properties <- renderText({
      req(input$selected_loop, loop_data$loops)

      loop_row <- loop_data$loops[loop_data$loops$LoopID == input$selected_loop, ]

      # A context-dependent link makes the loop's type hold only for the
      # situation its sign was chosen for (feedback 2026-12-14)
      ctx_note <- ""
      if (nrow(loop_row) == 1 && !is.na(loop_row$NodeIDs)) {
        ctx <- loop_context_dependent_links(strsplit(loop_row$NodeIDs, ",")[[1]], loop_data$edges)
        if (nrow(ctx) > 0) {
          ctx_note <- paste0(
            "\n\n", i18n$t("modules.analysis.loops.prop_context_dependent"), " (", nrow(ctx), ")"
          )
        }
      }

      paste0(
        i18n$t("modules.analysis.loops.prop_loop_id"), ": ", loop_row$LoopID, "\n",
        i18n$t("modules.analysis.loops.prop_type"), ": ", loop_row$Type, "\n",
        i18n$t("modules.analysis.loops.prop_polarity"), ": ", loop_row$Type, "\n",
        i18n$t("modules.analysis.loops.prop_length"), ": ", loop_row$Length, " ", i18n$t("modules.analysis.loops.elements_label"), "\n",
        "\n", i18n$t("modules.analysis.loops.prop_path"), ":\n", loop_row$Elements,
        ctx_note
      )
    })

    # Loop Network Visualization ----
    output$loop_network <- safe_renderVisNetwork({
      req(input$selected_loop, loop_data$loops, loop_data$graph)

      # Get loop data from the loops dataframe (not from all_loops index)
      loop_row <- loop_data$loops[loop_data$loops$LoopID == as.integer(input$selected_loop), ]
      req(nrow(loop_row) > 0)

      # Parse node IDs from the stored comma-separated string
      node_ids <- strsplit(loop_row$NodeIDs, ",")[[1]]

      # Map node IDs to graph vertex indices
      vertex_indices <- match(node_ids, V(loop_data$graph)$name)
      loop_vertex_labels <- V(loop_data$graph)$label[vertex_indices]

      # Ensure unique nodes
      unique_mask <- !duplicated(node_ids)
      unique_ids <- node_ids[unique_mask]
      unique_labels <- loop_vertex_labels[unique_mask]

      # Prepare nodes with proper descriptive labels
      nodes_df <- data.frame(
        id = unique_ids,
        label = unique_labels,
        color = "#2B7CE9",
        shape = "dot",
        size = 20
      )

      # Prepare edges (including closing the loop)
      edges_list <- list()
      loop_length <- length(node_ids)

      for(i in 1:loop_length) {
        from_name <- node_ids[i]
        to_name <- if(i == loop_length) node_ids[1] else node_ids[i+1]

        from_idx <- vertex_indices[i]
        to_idx <- if(i == loop_length) vertex_indices[1] else vertex_indices[i+1]

        # Get edge polarity
        edge_id <- tryCatch({
          get_edge_ids(loop_data$graph, c(from_idx, to_idx))
        }, error = function(e) 0)

        polarity <- if(edge_id > 0) E(loop_data$graph)$polarity[edge_id] else "+"

        edges_list[[i]] <- data.frame(
          from = from_name,
          to = to_name,
          arrows = "to",
          color = ifelse(polarity == "+", "#06D6A0", "#E63946"),
          label = polarity,
          width = 5
        )
      }

      edges_df <- do.call(rbind, edges_list)

      visNetwork(nodes_df, edges_df) %>%
        visEdges(smooth = list(enabled = TRUE, type = "curvedCW")) %>%
        visOptions(highlightNearest = ses_highlight_nearest(hover = FALSE)) %>%
        visLayout(randomSeed = 123) %>%
        vis_export_png_hd(name = "loop", label = i18n$t("common.buttons.download_png"))
    })

    # Loop Narrative ----
    output$loop_narrative <- safe_renderUI({
      req(input$selected_loop, loop_data$loops)

      loop_row <- loop_data$loops[loop_data$loops$LoopID == input$selected_loop, ]

      narrative <- if(loop_row$Type == "Reinforcing") {
        paste0(
          "<p><strong>", i18n$t("modules.analysis.loops.narrative_reinforcing_title"), "</strong></p>",
          "<p>", i18n$t("modules.analysis.loops.narrative_reinforcing_desc"), "</p>",
          "<p><strong>", i18n$t("modules.analysis.loops.narrative_system_behavior"), ":</strong> ", i18n$t("modules.analysis.loops.narrative_reinforcing_behavior"), "</p>",
          "<p><strong>", i18n$t("modules.analysis.loops.narrative_management"), ":</strong> ", i18n$t("modules.analysis.loops.narrative_reinforcing_mgmt"), "</p>"
        )
      } else {
        paste0(
          "<p><strong>", i18n$t("modules.analysis.loops.narrative_balancing_title"), "</strong></p>",
          "<p>", i18n$t("modules.analysis.loops.narrative_balancing_desc"), "</p>",
          "<p><strong>", i18n$t("modules.analysis.loops.narrative_system_behavior"), ":</strong> ", i18n$t("modules.analysis.loops.narrative_balancing_behavior"), "</p>",
          "<p><strong>", i18n$t("modules.analysis.loops.narrative_management"), ":</strong> ", i18n$t("modules.analysis.loops.narrative_balancing_mgmt"), "</p>"
        )
      }

      HTML(narrative)
    })

    # Dominant Loops Analysis ----
    output$dominant_loops_table <- safe_renderDT({
      req(loop_data$loops)

      datatable(.loops_dominance_table(loop_data$loops),
               options = list(pageLength = 10, scrollX = TRUE),
               rownames = FALSE)
    })

    # Element Participation Plot ----
    output$element_participation_plot <- safe_renderPlot({
      # Count how many loops each element appears in (use Elements column from loops df)
      req(loop_data$loops, nrow(loop_data$loops) > 0)
      .loops_draw_participation(loop_data$loops, i18n)
    })

    # Export Summary ----
    output$export_summary <- renderText({
      req(loop_data$loops)

      loops <- loop_data$loops

      paste0(
        i18n$t("modules.analysis.loops.export_summary_title"), "\n",
        "====================\n\n",
        i18n$t("modules.analysis.loops.summary_total"), ": ", nrow(loops), "\n",
        i18n$t("modules.analysis.loops.summary_reinforcing"), ": ", sum(loops$Type == "Reinforcing"), "\n",
        i18n$t("modules.analysis.loops.summary_balancing"), ": ", sum(loops$Type == "Balancing"), "\n\n",
        i18n$t("modules.analysis.loops.ready_for_export")
      )
    })

    # Download Handlers ----
    output$download_loops_excel <- downloadHandler(
      filename = function() {
        generate_export_filename("Loop_Analysis", ".xlsx")
      },
      content = function(file) {
        req(loop_data$loops)

        wb <- createWorkbook()
        addWorksheet(wb, "All_Loops")
        addWorksheet(wb, "Reinforcing_Loops")
        addWorksheet(wb, "Balancing_Loops")

        writeData(wb, "All_Loops", loop_data$loops)
        writeData(wb, "Reinforcing_Loops",
                 loop_data$loops[loop_data$loops$Type == "Reinforcing", ])
        writeData(wb, "Balancing_Loops",
                 loop_data$loops[loop_data$loops$Type == "Balancing", ])

        saveWorkbook(wb, file, overwrite = TRUE)
      }
    )

    # Download loop report as Word document
    output$download_loop_report <- downloadHandler(
      filename = function() {
        generate_export_filename("Loop_Analysis_Report", ".docx")
      },
      content = function(file) {
        req(loop_data$loops)

        tryCatch({
          build_loop_report_docx(loops = loop_data$loops, i18n = i18n, target = file)
        }, error = function(e) {
          debug_log(paste("Loop report generation failed:", e$message), "EXPORT")
          # M8: do NOT silently write CSV bytes to a .docx file — Word refuses
          # to open the result and the user is left guessing.
          # Surface the error and let the user try a different export.
          showNotification(
            paste0(i18n$t("common.messages.word_export_failed") %||%
                     "Could not generate Word document.",
                   " (", e$message, ")"),
            type = "error", duration = NULL
          )
          stop(e)  # propagates to downloadHandler, which cleans up the temp file
        })
      }
    )

    # Download loop diagrams as ZIP
    output$download_loop_viz <- downloadHandler(
      filename = function() {
        generate_export_filename("Loop_Diagrams", ".zip")
      },
      content = function(file) {
        req(loop_data$loops, loop_data$graph)

        tryCatch({
          loop_dir <- tempfile(pattern = "loop_diagrams_")
          dir.create(loop_dir)

          g <- loop_data$graph
          loops <- loop_data$loops

          # Generate a PNG for each loop (limit to first 50)
          max_export <- min(nrow(loops), 50)
          png_files <- character(0)

          for (i in seq_len(max_export)) {
            loop_row <- loops[i, ]

            # Parse node IDs from the stored comma-separated string
            node_ids <- strsplit(loop_row$NodeIDs, ",")[[1]]
            vertex_indices <- match(node_ids, V(g)$name)
            loop_vertex_labels <- V(g)$label[vertex_indices]

            unique_mask <- !duplicated(node_ids)
            unique_ids <- node_ids[unique_mask]
            unique_labels <- loop_vertex_labels[unique_mask]

            # Build edges for this loop
            edges_list <- list()
            loop_len <- length(node_ids)
            for (j in seq_len(loop_len)) {
              from_name <- node_ids[j]
              to_name <- if (j == loop_len) node_ids[1] else node_ids[j + 1]

              from_idx <- vertex_indices[j]
              to_idx <- if (j == loop_len) vertex_indices[1] else vertex_indices[j + 1]

              edge_id <- tryCatch(get_edge_ids(g, c(from_idx, to_idx)), error = function(e) 0)
              polarity <- if (edge_id > 0) E(g)$polarity[edge_id] else "+"

              edges_list[[j]] <- data.frame(
                from = from_name, to = to_name,
                polarity = polarity
              )
            }
            edges_df <- do.call(rbind, edges_list)

            # Create a subgraph and plot it
            png_file <- file.path(loop_dir, paste0(loop_row$LoopID, "_", loop_row$Type, ".png"))
            png(png_file, width = 800, height = 600, res = 150)

            sub_g <- graph_from_data_frame(
              d = edges_df[, c("from", "to")],
              directed = TRUE,
              vertices = data.frame(name = unique_ids, label = unique_labels)
            )
            E(sub_g)$color <- ifelse(edges_df$polarity == "+", "#06D6A0", "#E63946")
            E(sub_g)$label <- edges_df$polarity
            V(sub_g)$label <- unique_labels

            plot(sub_g,
                 layout = layout_in_circle(sub_g),
                 vertex.size = 25,
                 vertex.color = "#2B7CE9",
                 vertex.label.color = "white",
                 vertex.label.cex = 0.7,
                 edge.arrow.size = 0.6,
                 edge.width = 2,
                 edge.curved = 0.2,
                 main = paste(loop_row$LoopID, "-", loop_row$Type,
                              "(Length:", loop_row$Length, ")"))
            dev.off()

            png_files <- c(png_files, png_file)
          }

          # Create ZIP
          old_wd <- setwd(loop_dir)
          on.exit(setwd(old_wd), add = TRUE)
          utils::zip(file, files = basename(png_files))

        }, error = function(e) {
          debug_log(paste("Loop diagram ZIP failed:", e$message), "EXPORT")
          # Write an empty file so download doesn't hang
          writeLines("Export failed - see application logs", file)
        })
      }
    )

    # Help Modal ----
    create_help_observer(
      input = input,
      input_id = "help_loops",
      title_key = "modules.analysis.loops.help_title",
      content = tagList(
        h4(i18n$t("modules.analysis.loops.what_are_feedback_loops")),
        p(i18n$t("modules.analysis.feedback_loops_are_circular_patterns_in_the_system")),
        hr(),
        h5(i18n$t("modules.analysis.loops.loop_types")),
        tags$ul(
          tags$li(strong(i18n$t("modules.analysis.loops.reinforcing_loops_r")), i18n$t("modules.analysis.common.amplify_change_in_the_system")),
          tags$ul(
            tags$li(i18n$t("modules.analysis.common.rule_even_number_of_negative_connections")),
            tags$li(i18n$t("modules.analysis.behavior_can_create_virtuous_cycles_exponential_gr")),
            tags$li(i18n$t("modules.analysis.example_species_population_reproduction_rate_speci"))
          ),
          tags$li(strong(i18n$t("modules.analysis.loops.balancing_loops_b")), i18n$t("modules.analysis.common.counteract_change_and_seek_equilibrium")),
          tags$ul(
            tags$li(i18n$t("modules.analysis.common.rule_odd_number_of_negative_connections")),
            tags$li(i18n$t("modules.analysis.behavior_produces_resistance_to_change_and_system_")),
            tags$li(i18n$t("modules.analysis.common.example_fishing_fish_biomass_fishing"))
          )
        ),
        hr(),
        h5(i18n$t("modules.analysis.common.how_to_use_this_tool")),
        tags$ol(
          tags$li(strong(i18n$t("modules.analysis.loops.1_detect_loops")), i18n$t("modules.analysis.set_detection_parameters_maximum_length_number_of_")),
          tags$li(strong(i18n$t("modules.analysis.common.2_classification")), i18n$t("modules.analysis.loops.review_reinforcing_and_balancing_loops_found")),
          tags$li(strong(i18n$t("common.labels.3_details")), i18n$t("modules.analysis.loops.examine_individual_loops_and_see_their_complete_path")),
          tags$li(strong(i18n$t("modules.analysis.common.4_visualization")), i18n$t("modules.analysis.loops.see_highlighted_loops_in_the_context_of_your_full_network")),
          tags$li(strong(i18n$t("modules.analysis.common.5_element_participation")), i18n$t("modules.analysis.loops.identify_which_system_elements_participate_in_most_loops")),
          tags$li(strong(i18n$t("modules.analysis.common.6_export")), i18n$t("modules.analysis.save_res_in_excel_or_csv_formats_for_further_anlys"))
        ),
        hr(),
        h5(i18n$t("modules.analysis.common.understanding_the_results")),
        tags$ul(
          tags$li(strong(i18n$t("modules.analysis.loops.loop_length")), i18n$t("modules.analysis.number_of_elements_in_the_loop_shorter_loops_3_5_e")),
          tags$li(strong(i18n$t("modules.analysis.common.dominance_score")), i18n$t("modules.analysis.measures_how_significant_the_loop_is_based_on_the_")),
          tags$li(strong(i18n$t("modules.analysis.common.element_participation")), i18n$t("modules.analysis.elements_appearing_in_multiple_loops_are_potential"))
        ),
        hr(),
        p(em(i18n$t("modules.analysis.understanding_feedback_loops_reinforcing_loops_oft")))
      ),
      i18n = i18n
    )

    # === NEXT STEPS PANEL ===
    output$next_steps_ui <- renderUI({
      req(loop_data$detection_complete)
      build_next_steps_ui("analysis_loops", ns, i18n,
                          available_tabs = next_step_available_tabs(user_level_reactive, i18n))
    })

    # Cross-tool navigation observers
    local({
      recs <- get_next_steps("analysis_loops")
      lapply(seq_along(recs), function(i) {
        observeEvent(input[[paste0("next_step_", i)]], {
          if (!is.null(event_bus) && is.function(event_bus$emit_navigation_request)) {
            event_bus$emit_navigation_request(recs[[i]]$tab_id, "analysis_loops")
          }
        })
      })
    })

    return(reactive({ loop_data }))
  })
}

# =============================================================================
# PURE HELPER — testable outside a Shiny session
# =============================================================================

#' Build Loop Analysis Report Document
#'
#' Constructs an officer Word document from a loop data frame and writes it
#' to \code{target} via \code{writer}. Raises on any failure — the caller's
#' \code{tryCatch} is responsible for user notification.
#'
#' @param loops   data.frame with columns ID, Type, Length, Members
#' @param i18n    i18n object (or list with a \code{t()} function)
#' @param target  File path to write the .docx to
#' @param writer  Function(doc, target) — defaults to \code{print(doc, target=target)}.
#'   Override in tests to inject forced failures without touching the filesystem.
#'
#' @return Invisibly returns the path written to.
#' @export
build_loop_report_docx <- function(
    loops,
    i18n,
    target,
    writer = function(doc, target) print(doc, target = target)
) {
  reinforcing <- sum(loops$Type == "Reinforcing")
  balancing   <- sum(loops$Type == "Balancing")

  doc <- officer::read_docx()
  doc <- officer::body_add_par(doc, i18n$t("modules.analysis.loops.report_title"), style = "heading 1")
  doc <- officer::body_add_par(doc, paste(i18n$t("modules.analysis.loops.report_generated"), Sys.Date()))
  doc <- officer::body_add_par(doc, "")

  # Summary section
  doc <- officer::body_add_par(doc, i18n$t("modules.analysis.loops.report_summary"), style = "heading 2")
  doc <- officer::body_add_par(doc, paste(i18n$t("modules.analysis.loops.report_total_loops"), nrow(loops)))
  doc <- officer::body_add_par(doc, paste(i18n$t("modules.analysis.loops.report_reinforcing_loops"), reinforcing))
  doc <- officer::body_add_par(doc, paste(i18n$t("modules.analysis.loops.report_balancing_loops"), balancing))
  doc <- officer::body_add_par(doc, paste(i18n$t("modules.analysis.loops.report_avg_length"),
    round(mean(as.numeric(loops$Length), na.rm = TRUE), 1)))
  doc <- officer::body_add_par(doc, "")

  # All loops table
  doc <- officer::body_add_par(doc, i18n$t("modules.analysis.loops.report_detected_loops"), style = "heading 2")
  ft  <- flextable::flextable(loops)
  ft  <- flextable::autofit(ft)
  doc <- flextable::body_add_flextable(doc, ft)
  doc <- officer::body_add_par(doc, "")

  # Methodology note
  doc <- officer::body_add_par(doc, i18n$t("modules.analysis.loops.report_methodology"), style = "heading 2")
  doc <- officer::body_add_par(doc, i18n$t("modules.analysis.loops.report_methodology_text"))

  writer(doc, target)
  invisible(target)
}
