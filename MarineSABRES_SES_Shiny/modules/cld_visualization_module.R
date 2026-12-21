# modules/cld_visualization_module.R
# Main CLD visualization module using visNetwork

# ============================================================================
# UI FUNCTION
# ============================================================================

#' CLD Visualization Module UI
#'
#' Creates the user interface for the Causal Loop Diagram visualization module.
#' Includes a collapsible sidebar with controls for layout, filtering, search,
#' focus mode, and node sizing, along with a main panel for the network visualization.
#'
#' @param id Character string. Module namespace ID.
#' @param i18n Translator object for internationalization.
#'
#' @return A Shiny UI element containing the CLD visualization interface.
#'
#' @details
#' The UI features:
#' \itemize{
#'   \item Collapsible left sidebar with smooth CSS transitions
#'   \item Layout controls (hierarchical, physics-based, circular)
#'   \item Filters for element types, polarity, strength, and confidence
#'   \item Search and highlight functionality
#'   \item Focus mode to isolate nodes and their neighbors
#'   \item Node sizing based on centrality metrics
#'   \item Floating toggle button for sidebar visibility
#'   \item Frameless visNetwork canvas with legend
#' }
#'
#' @examples
#' \dontrun{
#' ui <- fluidPage(
#'   cld_viz_ui("cld_module", i18n)
#' )
#' }
#'
#' @export
cld_viz_ui <- function(id, i18n) {
  ns <- NS(id)

  tagList(
    tags$style(HTML("
      /* Remove all frames from visNetwork elements */
      .cld-network-container .vis-network {
        border: none !important;
        box-shadow: none !important;
        background: transparent !important;
      }
      .cld-network-container canvas {
        border: none !important;
        box-shadow: none !important;
      }
      /* Remove frame from legend and position it lower */
      .cld-network-container .vis-legend {
        border: none !important;
        box-shadow: none !important;
        background: transparent !important;
        padding: 0 !important;
        top: 40px !important;
        position: relative !important;
      }
      .cld-network-container .vis-legend-text {
        border: none !important;
        background: transparent !important;
      }
      /* Move legend wrapper down */
      .cld-network-container div.vis-network div.vis-legend {
        margin-top: 35px !important;
      }
      /* Auto-fit legend to window height so user doesn't manually
         resize when it overflows vertically with many DAPSIWRM groups.
         bottom:20px keeps clearance from the canvas border; overflow-y
         scrolls if still too tall (e.g., small laptop screens). */
      .cld-network-container .vis-legend,
      .cld-network-container div.vis-network div.vis-legend {
        max-height: calc(100vh - 150px) !important;
        overflow-y: auto !important;
        overflow-x: hidden !important;
      }
      /* In fullscreen mode the legend has more room */
      .network-fullscreen-container.is-fullscreen .vis-legend {
        max-height: calc(100vh - 80px) !important;
      }
      /* Scrollbar styling — subtle so it doesn't draw attention */
      .cld-network-container .vis-legend::-webkit-scrollbar {
        width: 6px;
      }
      .cld-network-container .vis-legend::-webkit-scrollbar-thumb {
        background: rgba(0, 0, 0, 0.2);
        border-radius: 3px;
      }
      .cld-network-container .vis-legend::-webkit-scrollbar-track {
        background: transparent;
      }
      /* Style control sections inside box */
      .cld-controls-box h5 {
        font-weight: 600;
        color: #333;
        margin-bottom: 10px;
        margin-top: 5px;
      }
      .cld-controls-box hr {
        margin-top: 20px;
        margin-bottom: 15px;
        border-top: 1px solid #e0e0e0;
      }
      .cld-controls-box .form-group {
        margin-bottom: 15px;
      }
      /* Compact card header */
      .compact-card .card-header {
        padding: 8px 12px !important;
        min-height: auto !important;
      }
      .compact-card .card-header .card-title {
        font-size: 13px !important;
        font-weight: 500 !important;
        margin: 0 !important;
      }
      .compact-card .card-body {
        padding: 10px !important;
      }
      /* Fullscreen toggle button */
      .fullscreen-toggle-btn {
        display: flex;
        align-items: center;
        gap: 5px;
        padding: 6px 12px;
        background: rgba(255, 255, 255, 0.9);
        border: 1px solid #dee2e6;
        border-radius: 4px;
        transition: all 0.2s ease;
      }
      .fullscreen-toggle-btn:hover {
        background: #f8f9fa;
        border-color: #007bff;
        color: #007bff;
      }
      .fullscreen-toggle-btn .fullscreen-label {
        font-size: 0.85rem;
      }
      /* Fullscreen mode styles */
      .network-fullscreen-container.is-fullscreen {
        position: fixed !important;
        top: 0 !important;
        left: 0 !important;
        right: 0 !important;
        bottom: 0 !important;
        width: 100vw !important;
        height: 100vh !important;
        z-index: 9999 !important;
        background: white !important;
        padding: 20px !important;
        margin: 0 !important;
      }
      .network-fullscreen-container.is-fullscreen .vis-network {
        height: calc(100vh - 40px) !important;
      }
      /* Exit fullscreen button (shown in fullscreen mode) */
      .fullscreen-exit-btn {
        position: fixed;
        top: 15px;
        right: 15px;
        z-index: 10000;
        display: none;
        padding: 8px 16px;
        background: #dc3545;
        color: white;
        border: none;
        border-radius: 4px;
        cursor: pointer;
        font-size: 0.9rem;
      }
      .fullscreen-exit-btn:hover {
        background: #c82333;
      }
      .network-fullscreen-container.is-fullscreen + .fullscreen-exit-btn,
      .is-fullscreen .fullscreen-exit-btn {
        display: flex;
        align-items: center;
        gap: 5px;
      }
    ")),

    # Compact inline popup for adding new nodes (similar to visNetwork native style)
    tags$style(HTML(sprintf("
      #%s {
        position: fixed;
        top: 50%%;
        left: 50%%;
        transform: translate(-50%%, -50%%);
        z-index: 10000;
        background: white;
        border: 1px solid #ccc;
        border-radius: 4px;
        box-shadow: 0 2px 10px rgba(0,0,0,0.2);
        padding: 10px;
        width: 280px;
        font-size: 12px;
      }
      #%s .form-group {
        margin-bottom: 8px;
      }
      #%s label {
        font-size: 11px;
        margin-bottom: 2px;
        font-weight: 500;
      }
      #%s .form-control {
        font-size: 12px;
        padding: 4px 8px;
        height: auto;
      }
      #%s .popup-header {
        font-weight: 600;
        font-size: 13px;
        margin-bottom: 10px;
        padding-bottom: 6px;
        border-bottom: 1px solid #eee;
      }
      #%s .popup-buttons {
        display: flex;
        gap: 6px;
        justify-content: flex-end;
        margin-top: 10px;
        padding-top: 8px;
        border-top: 1px solid #eee;
      }
      #%s .popup-buttons .btn {
        font-size: 11px;
        padding: 4px 12px;
      }
    ", ns("add_node_modal_container"), ns("add_node_modal_container"),
       ns("add_node_modal_container"), ns("add_node_modal_container"),
       ns("add_node_modal_container"), ns("add_node_modal_container"),
       ns("add_node_modal_container")))),

    shinyjs::hidden(
      div(
        id = ns("add_node_modal_container"),
        div(class = "popup-header", i18n$t("modules.cld.visualization.add_new_element")),
        selectInput(
          ns("new_node_type"),
          i18n$t("modules.cld.visualization.element_type"),
          choices = setNames(DAPSIWRM_ELEMENTS, DAPSIWRM_ELEMENTS),
          selected = "Activities",
          width = "100%"
        ),
        textInput(
          ns("new_node_label"),
          i18n$t("modules.cld.visualization.element_name"),
          placeholder = i18n$t("modules.cld.visualization.enter_element_name"),
          width = "100%"
        ),
        div(
          class = "popup-buttons",
          tags$button(
            type = "button",
            class = "btn btn-outline-secondary btn-sm",
            onclick = sprintf("Shiny.setInputValue('%s', {cancel: true, nonce: Math.random()});", ns("add_node_response")),
            i18n$t("common.buttons.cancel")
          ),
          tags$button(
            type = "button",
            class = "btn btn-primary btn-sm",
            onclick = sprintf("Shiny.setInputValue('%s', {confirm: true, nonce: Math.random()});", ns("add_node_response")),
            i18n$t("common.buttons.add")
          )
        )
      )
    ),

    # Edit Edge Modal - for editing edge properties
    tags$style(HTML(sprintf("
      #%s {
        position: fixed;
        top: 50%%;
        left: 50%%;
        transform: translate(-50%%, -50%%);
        z-index: 10000;
        background: white;
        border: 1px solid #ccc;
        border-radius: 4px;
        box-shadow: 0 2px 10px rgba(0,0,0,0.2);
        padding: 10px;
        width: 300px;
        font-size: 12px;
      }
      #%s .form-group {
        margin-bottom: 8px;
      }
      #%s label {
        font-size: 11px;
        margin-bottom: 2px;
        font-weight: 500;
      }
      #%s .form-control {
        font-size: 12px;
        padding: 4px 8px;
        height: auto;
      }
      #%s .popup-header {
        font-weight: 600;
        font-size: 13px;
        margin-bottom: 10px;
        padding-bottom: 6px;
        border-bottom: 1px solid #eee;
      }
      #%s .popup-buttons {
        display: flex;
        gap: 6px;
        justify-content: flex-end;
        margin-top: 10px;
        padding-top: 8px;
        border-top: 1px solid #eee;
      }
      #%s .popup-buttons .btn {
        font-size: 11px;
        padding: 4px 12px;
      }
      #%s .edge-info {
        background: #f8f9fa;
        padding: 8px;
        border-radius: 4px;
        margin-bottom: 10px;
        font-size: 11px;
      }
      #%s .edge-info strong {
        color: #495057;
      }
    ", ns("edit_edge_modal_container"), ns("edit_edge_modal_container"),
       ns("edit_edge_modal_container"), ns("edit_edge_modal_container"),
       ns("edit_edge_modal_container"), ns("edit_edge_modal_container"),
       ns("edit_edge_modal_container"), ns("edit_edge_modal_container"),
       ns("edit_edge_modal_container")))),

    shinyjs::hidden(
      div(
        id = ns("edit_edge_modal_container"),
        div(class = "popup-header", i18n$t("modules.cld.visualization.edit_connection")),
        div(
          class = "edge-info",
          id = ns("edit_edge_info"),
          tags$strong(i18n$t("modules.cld.visualization.connection")), ": ",
          span(id = ns("edit_edge_from_to"), "")
        ),
        # Sign picker: rendered per opening under a fresh id (unset for a
        # newly drawn edge, the edge's sign when editing)
        div(
          class = "form-group shiny-input-container",
          style = "width: 100%;",
          tags$label(class = "control-label", i18n$t("modules.cld.visualization.polarity")),
          uiOutput(ns("edit_edge_polarity_ui"))
        ),
        selectInput(
          ns("edit_edge_strength"),
          i18n$t("modules.cld.visualization.strength"),
          choices = setNames(c("weak", "medium", "strong"),
            c(i18n$t("common.labels.weak"),
              i18n$t("common.labels.medium"),
              i18n$t("common.labels.strong"))),
          selected = "medium",
          width = "100%"
        ),
        selectInput(
          ns("edit_edge_confidence"),
          i18n$t("modules.cld.visualization.confidence"),
          choices = setNames(1:5,
            c(i18n$t("common.choices.confidence_1"),
              i18n$t("common.choices.confidence_2"),
              i18n$t("common.choices.confidence_3"),
              i18n$t("common.choices.confidence_4"),
              i18n$t("common.choices.confidence_5"))),
          selected = 3,
          width = "100%"
        ),
        # Context-dependent link: the sign may reverse with the situation
        # (feedback 2026-12-14). The chosen sign is kept for analyses.
        checkboxInput(
          ns("edit_edge_context_dependent"),
          i18n$t("modules.cld.visualization.context_dependent"),
          value = FALSE,
          width = "100%"
        ),
        tags$small(class = "form-text text-muted",
                   i18n$t("modules.cld.visualization.context_dependent_help")),
        div(
          class = "popup-buttons",
          tags$button(
            type = "button",
            class = "btn btn-outline-secondary btn-sm",
            onclick = sprintf("Shiny.setInputValue('%s', {cancel: true, nonce: Math.random()});", ns("edit_edge_response")),
            i18n$t("common.buttons.cancel")
          ),
          # enabled only once a sign is chosen (rendered server-side)
          uiOutput(ns("edit_edge_confirm_ui"), inline = TRUE)
        )
      )
    ),

    # Single-screen layout: controls sidebar + full network canvas (no bs4Card wrappers)
    div(
      style = "display: flex; gap: 10px; height: calc(100vh - 120px); min-height: 600px;",

      # Left sidebar - controls panel (no card wrapper)
      div(
        style = "width: 240px; min-width: 240px; overflow-y: auto; padding: 12px; background: var(--foam-white, #f8fbfd); border-right: 1px solid var(--mist-light, #e8f1f8); border-radius: 8px 0 0 8px; font-size: 13px;",

        # Layout Controls
        h5(icon("cogs"), " ", i18n$t("modules.cld.visualization.layout"), style = "font-size: 14px; margin-bottom: 10px;"),
        selectInput(
          ns("layout_type"),
          NULL,
          choices = setNames(c("hierarchical", "physics"),
            c(i18n$t("common.choices.layout_hierarchical"),
              i18n$t("common.choices.layout_physics"))),
          selected = "hierarchical"
        ),

        conditionalPanel(
          condition = sprintf("input['%s'] == 'hierarchical'", ns("layout_type")),
          ns = ns,
          selectInput(
            ns("hierarchy_direction"),
            i18n$t("modules.cld.visualization.direction"),
            choices = setNames(c("DU", "UD", "LR", "RL"),
            c(i18n$t("common.choices.direction_du"),
              i18n$t("common.choices.direction_ud"),
              i18n$t("common.choices.direction_lr"),
              i18n$t("common.choices.direction_rl"))),
            selected = "DU"
          ),
          sliderInput(
            ns("level_separation"),
            i18n$t("modules.cld.visualization.spacing"),
            min = 50, max = 300, value = 150, step = 10
          )
        ),

        # Edit Mode Controls (hidden per user level: show_advanced_cld_controls)
        div(
        id = ns("advanced_edit_controls"),
        hr(style = "margin: 8px 0;"),
        h5(icon("edit"), " ", i18n$t("modules.cld.visualization.edit_mode"), style = "font-size: 14px; margin-bottom: 8px;"),
        div(
          style = "padding: 4px 0;",
          shinyWidgets::materialSwitch(
            inputId = ns("enable_manipulation"),
            label = i18n$t("modules.cld.visualization.enable_editing"),
            value = FALSE, status = "primary", right = TRUE
          ),
          tags$small(class = "text-muted", style = "display: block; margin-top: 4px;",
            i18n$t("modules.cld.visualization.edit_mode_hint"))
        ),
        # Merge selected elements (edit mode only). Shift-click in the
        # network selects multiple nodes; this button opens a confirm
        # dialog that picks which label to keep after merging.
        conditionalPanel(
          condition = sprintf("input['%s'] === true", ns("enable_manipulation")),
          div(
            style = "padding: 4px 0;",
            actionButton(
              inputId = ns("merge_selected"),
              label = tagList(icon("compress-arrows-alt"),
                              i18n$t("modules.cld.visualization.merge_selected")),
              class = "btn btn-sm btn-outline-primary",
              style = "width: 100%;"
            ),
            tags$small(class = "text-muted", style = "display: block; margin-top: 4px;",
              i18n$t("modules.cld.visualization.merge_selected_hint"))
          )
        )
        ),

        # Highlight Controls
        hr(style = "margin: 8px 0;"),
        h5(icon("lightbulb"), " ", i18n$t("modules.cld.visualization.highlight"), style = "font-size: 14px; margin-bottom: 8px;"),
        div(
          style = "padding: 4px 0;",
          shinyWidgets::materialSwitch(
            inputId = ns("highlight_leverage"),
            label = i18n$t("modules.isa.data_entry.common.leverage_points"),
            value = FALSE, status = "success", right = TRUE
          )
        ),
        div(
          style = "padding: 4px 0;",
          selectInput(
            inputId = ns("selected_loop"),
            label = i18n$t("modules.cld.visualization.highlight_loop"),
            choices = setNames("none", i18n$t("common.choices.none")), selected = "none", width = "100%"
          ),
          htmlOutput(ns("loop_tooltip"))
        )
      ),

      # Network canvas - fills remaining space, no card wrapper
      div(
        id = ns("network_fullscreen_container"),
        class = "cld-network-container network-fullscreen-container",
        style = "flex: 1; position: relative; background: white; border-radius: 0 8px 8px 0; border: 1px solid var(--mist-light, #e8f1f8);",

        # Fullscreen toggle
        tags$button(
          id = ns("fullscreen_toggle"),
          class = "btn btn-outline-secondary btn-sm fullscreen-toggle-btn",
          style = "position: absolute; top: 5px; right: 5px; z-index: 1000; padding: 3px 6px; font-size: 10px;",
          title = i18n$t("common.misc.toggle_fullscreen"),
          onclick = sprintf("toggleVisualizationFullscreen('%s')", ns("network_fullscreen_container")),
          icon("expand"),
          span(class = "fullscreen-label", i18n$t("common.buttons.fullscreen"))
        ),
        visNetworkOutput(ns("network"), height = "100%")
      )
    )
  )  # Close tagList
}

# ============================================================================
# SERVER FUNCTION
# ============================================================================

#' CLD Visualization Module Server
#'
#' Server logic for the Causal Loop Diagram visualization module.
#' Handles network generation, filtering, layout, search, focus mode,
#' and interactive updates based on user controls.
#'
#' @param id Character string. Module namespace ID (must match UI function).
#' @param project_data_reactive Reactive expression returning project data structure
#'   containing ISA data. Expected structure:
#'   \code{list(data = list(isa_data = list(...)))}
#'
#' @return Server module (no return value, side effects only).
#'
#' @details
#' The server implements:
#' \itemize{
#'   \item CLD generation from ISA data with error handling
#'   \item Efficient network caching using ISA data signatures
#'   \item Real-time filtering by element type, polarity, strength, confidence
#'   \item Layout algorithms: hierarchical, physics-based, circular
#'   \item Node search and highlight functionality
#'   \item Focus mode to show node neighborhoods
#'   \item Dynamic node sizing based on centrality metrics
#'   \item Interactive network updates via visNetworkProxy
#' }
#'
#' Performance optimizations:
#' \itemize{
#'   \item Network only rebuilt when ISA data changes (signature-based caching)
#'   \item Metrics cached and invalidated only when network changes
#'   \item Proxy updates for filtering to avoid full re-renders
#' }
#'
#' @examples
#' \dontrun{
#' server <- function(input, output, session) {
#'   project_data <- reactiveVal(init_session_data())
#'   cld_viz_server("cld_module", project_data)
#' }
#' }
#'
#' @export
cld_viz_server <- function(id, project_data_reactive, i18n, event_bus = NULL,
                           user_level_reactive = NULL) {
  moduleServer(id, function(input, output, session) {

    # === REACTIVE VALUES ===
    rv <- reactiveValues(
      edit_controls_visible = TRUE,
      nodes = NULL,
      edges = NULL,
      network_proxy = NULL,
      selected_node = NULL,
      selected_edge = NULL,
      loops = NULL,
      metrics = NULL,
      isa_hash = NULL,  # Cache hash to track ISA data changes
      render_key = NULL,  # Changes only when the network must be re-rendered (not on CLD edits)
      render_gen = 0L,    # Bumped on every real reload: render_key never repeats
      layout_render_trigger = 0  # Trigger to force re-render on layout changes
    )

    # === USER LEVEL: show/hide edit-mode controls (show_advanced_cld_controls) ===
    observe({
      show <- if (is.null(user_level_reactive)) TRUE else
        isTRUE(get_level_config(user_level_reactive())$show_advanced_cld_controls)
      rv$edit_controls_visible <- show
      shinyjs::toggle("advanced_edit_controls", condition = show)
      if (!show && isTRUE(isolate(input$enable_manipulation))) {
        shinyWidgets::updateMaterialSwitch(session, "enable_manipulation", value = FALSE)
      }
    })

    # === HELPER: Create network data signature ===
    # Uses digest for proper content-based hashing (not just row counts)
    create_network_signature <- function(isa_data, cld_data = NULL) {
      if (is.null(isa_data) || length(isa_data) == 0) {
        return(NULL)
      }
      tryCatch({
        sig_data <- list(
          # ISA element data (all columns, not just counts)
          drivers = isa_data$drivers,
          activities = isa_data$activities,
          pressures = isa_data$pressures,
          marine_processes = isa_data$marine_processes,
          ecosystem_services = isa_data$ecosystem_services,
          goods_benefits = isa_data$goods_benefits,
          # (Responses were missing: a renamed or added Response did not
          # reload the diagram)
          responses = isa_data$responses,
          # Connection data (adjacency matrices)
          adjacency_matrices = isa_data$adjacency_matrices,
          # CLD analysis state (leverage scores, etc.)
          cld_leverage = if (!is.null(cld_data$nodes) && "leverage_score" %in% names(cld_data$nodes)) {
            cld_data$nodes$leverage_score
          } else NULL
        )
        digest::digest(sig_data, algo = "xxhash64")
      }, error = function(e) {
        debug_log(sprintf("Failed to create network signature: %s", e$message), "CLD VIZ")
        NULL
      })
    }

    # === GENERATE CLD FROM ISA DATA ===
    # NOTE: Manual CLD generation removed - CLD is now automatically generated
    # when ISA data changes (see automatic observer below)

    # === CREATE NODES AND EDGES (WITH SMART CACHING) ===
    # Uses digest-based signature for proper content change detection
    # Only reloads when ISA data or CLD analysis results actually change
    observe({
      req(project_data_reactive())

      project_data <- project_data_reactive()
      isa_data <- project_data$data$isa_data

      if (!is.null(isa_data) && length(isa_data) > 0) {
        # Create proper content-based signature using digest
        full_signature <- create_network_signature(isa_data, project_data$data$cld)

        if (is.null(full_signature)) {
          debug_log("Failed to create signature, skipping cache check", "CLD VIZ")
          return()
        }

        debug_log(paste("Current signature:", substr(full_signature, 1, 16)), "CLD VIZ")
        debug_log(paste("Cached signature:", substr(rv$isa_hash %||% "NULL", 1, 16)), "CLD VIZ")

        # Only reload if signature changed
        if (!identical(rv$isa_hash, full_signature)) {
          debug_log("Signature changed - reloading CLD data", "CLD VIZ")

          # (an autosave-recovered CLD can carry its nodes as a plain list:
          # coerce it, keeping its positions and leverage scores). Stored
          # nodes are reused only when they describe exactly the loaded
          # elements, or are a saved simplification of them: a template or
          # project load can leave an edited diagram's nodes behind (browser
          # recheck B7; re-review 5, I-r10).
          cld_nodes <- as_cld_node_table(project_data$data$cld$nodes)
          if (!is.null(cld_nodes) && nrow(cld_nodes) > 0 &&
              !cld_nodes_reusable(cld_nodes, project_data$data$cld, isa_data)) {
            debug_log("Stored CLD nodes do not match the ISA elements - rebuilding the CLD", "CLD VIZ")
            cld_nodes <- NULL
          }
          if (!is.null(cld_nodes) && nrow(cld_nodes) > 0) {
            # Use existing CLD nodes (preserves leverage scores and other analysis results)
            debug_log("Using existing CLD nodes with analysis results", "CLD VIZ")
            # ... with the elements' current names: a node is matched to its
            # element by id, so one renamed in ISA Data Entry kept its old
            # name here (user feedback 2026-12-21)
            rv$nodes <- refresh_cld_node_names(cld_nodes, isa_data)
            # Store original colors for JavaScript-based highlighting
            if (!"originalColor" %in% names(rv$nodes)) {
              rv$nodes$originalColor <- rv$nodes$color
            }
            # Always rebuild edges from adjacency matrices (they are the source
            # of truth), with endpoints mapped onto these nodes' ids (B5)
            rv$edges <- build_cld_edges(isa_data, rv$nodes)
            debug_log(sprintf("Rebuilt edges from adjacency matrices: %d edges", nrow(rv$edges)), "CLD VIZ")
          } else {
            # No CLD exists yet - build from ISA data
            debug_log("Building new CLD from ISA data", "CLD VIZ")
            rv$nodes <- create_nodes_df(isa_data)
            # Store original colors for JavaScript-based highlighting
            rv$nodes$originalColor <- rv$nodes$color
            rv$edges <- build_cld_edges(isa_data, rv$nodes)

            # Save initial CLD to project_data (use isolate to prevent infinite loop)
            isolate({
              pd <- project_data_reactive()
              pd$data$cld$nodes <- rv$nodes
              pd$data$cld$edges <- rv$edges
              # a simplification of another diagram no longer applies
              for (f in CLD_SIMPLIFICATION_FIELDS) pd$data$cld[[f]] <- NULL
              pd$last_modified <- Sys.time()
              project_data_reactive(pd)
              debug_log("Saved initial CLD to project_data", "CLD VIZ")
            })
            # the signature of what was just written, so that write does not
            # trigger a second reload
            full_signature <- create_network_signature(isa_data, list(nodes = rv$nodes)) %||% full_signature
          }

          rv$isa_hash <- full_signature
          # A reload back to the last rendered signature must still re-render
          # (the canvas may hold absorbed edits): the key carries a counter
          # bumped on every reload (re-review 2, P2)
          gen <- isolate(rv$render_gen) + 1L
          rv$render_gen <- gen
          rv$render_key <- paste(full_signature, gen)
          rv$metrics <- NULL

          debug_log(paste("Loaded nodes:", nrow(rv$nodes)), "CLD VIZ")
          debug_log(paste("Loaded edges:", nrow(rv$edges)), "CLD VIZ")
          if ("leverage_score" %in% names(rv$nodes)) {
            debug_log(paste("rv$nodes has leverage scores >0:", sum(!is.na(rv$nodes$leverage_score) & rv$nodes$leverage_score > 0)), "CLD VIZ")

            # Update tooltips to include leverage scores
            rv$nodes <- rv$nodes %>%
              mutate(
                title = if_else(
                  !is.na(leverage_score),
                  paste0(
                    title,
                    sprintf("<br/><strong>Leverage Score:</strong> %.2f", leverage_score)
                  ),
                  title
                )
              )
            debug_log("Updated tooltips with leverage scores", "CLD VIZ")
          }

          # Update focus node choices
          if (!is.null(rv$nodes) && nrow(rv$nodes) > 0) {
            # Handle NA labels by using id as fallback
            node_labels <- ifelse(is.na(rv$nodes$label) | !nzchar(rv$nodes$label),
                                  rv$nodes$id,
                                  rv$nodes$label)
            updateSelectInput(
              session,
              "focus_node",
              choices = setNames(rv$nodes$id, node_labels)
            )
          }
        } else {
          debug_log("Signature unchanged - skipping reload", "CLD VIZ")
        }
      }
    })
    
    # === MAIN NETWORK VISUALIZATION ===
    # NOTE: Layout inputs are isolated to prevent re-renders on layout changes.
    # Layout updates are handled via proxy observers below for better performance.
    # Not cached: re-rendered when rv$render_key or the layout trigger changes.
    output$network <- renderVisNetwork({
      # Re-rendered only when rv$render_key (or the layout trigger) changes.
      # Edits made in the CLD editor are already in the browser's network and
      # leave the key alone: a re-render replaced the network, reshuffled its
      # layout and dropped the edit-mode toolbar (re-review N3).
      req(rv$render_key)
      rv$layout_render_trigger   # layout changes that need a full re-render
      nodes <- isolate(rv$nodes)
      edges <- isolate(rv$edges)
      req(nodes, edges)

      debug_log(sprintf("renderVisNetwork: %d nodes, %d edges", nrow(nodes), nrow(edges)),
                "CLD VIZ PERF")

      # Create visNetwork with standard styling
      vis <- visNetwork(nodes, edges, height = "100%", width = "100%") %>%
        apply_standard_styling()

      # If the user previously dragged nodes and saved the project, honor
      # those positions: physics off so the layout engine does not overwrite
      # them. Only when EVERY node has one (a drag stores all positions since
      # 1.36.3); with some missing, those nodes would scatter, so the
      # selected layout runs instead.
      has_saved_positions <- cld_has_complete_positions(nodes)

      # Apply INITIAL layout using isolate() to prevent re-render on layout changes
      # Subsequent layout changes are handled by proxy observers below
      layout_type <- isolate(input$layout_type)
      if (has_saved_positions) {
        # Saved positions win over layout algorithms - user's manual
        # arrangement is more authoritative than an auto-layout.
        vis <- vis %>% visPhysics(enabled = FALSE)
        debug_log(sprintf("Using %d saved node position(s), physics disabled",
                          sum(!is.na(nodes$x))), "CLD VIZ")
      } else if (layout_type == "hierarchical") {
        vis <- apply_hierarchical_layout(
          vis,
          isolate(input$hierarchy_direction),
          isolate(input$level_separation)
        )
      } else if (layout_type == "physics") {
        vis <- apply_physics_layout(vis)
      } else if (layout_type == "circular") {
        vis <- apply_circular_layout(vis)
      }

      # Add event handlers.
      # IMPORTANT: split into two visEvents() calls because `type = "once"`
      # applies to EVERY handler in a call — registering dragEnd and select
      # alongside stabilizationIterationsDone in a single `type = "once"`
      # call would deregister dragEnd after the first drag. Continuous
      # handlers (select, dragEnd) live in the persistent call; one-shot
      # handlers (stabilization) live in the `type = "once"` call.
      vis <- vis %>%
        visEvents(
          select = sprintf(
            "function(nodes) {
              Shiny.setInputValue('%s', nodes.nodes);
              Shiny.setInputValue('%s', nodes.edges);
            }",
            session$ns("node_selected"),
            session$ns("edge_selected")
          ),
          # Capture positions after a drag so they persist when the project
          # is saved: every node's, so the saved layout is complete (the
          # render only honors complete positions). NOT type='once'.
          dragEnd = sprintf(
            "function(params) {
              if (params.nodes && params.nodes.length > 0) {
                var positions = this.getPositions();
                Shiny.setInputValue('%s', positions, {priority: 'event'});
              }
            }",
            session$ns("node_positions_dragged")
          )
        ) %>%
        visEvents(
          type = "once",
          # fires whatever the physics setting: with physics off (saved
          # positions, circular layout) neither stabilization event fires
          afterDrawing = sprintf("function() { %s }", generate_network_stored_js(id)),
          stabilizationIterationsDone = sprintf(
            "function() {
              this.setOptions({physics: false});
              %s
              console.log('[CLD VIZ] Network stabilized and stored');
            }",
            generate_network_stored_js(id)
          ),
          stabilized = sprintf(
            "function() {
              %s
              console.log('[CLD VIZ] Network stabilized and stored in window.network_%s');
            }",
            generate_network_stored_js(id), id
          )
        )

      return(vis)
    })
    # No bindCache on this output (re-review 2, P3): the widget holds the
    # session's absorbed edits, so an app-wide cache could serve them to
    # another user, and with a key that never repeats a cache would never hit.

    # Store network proxy (IMPORTANT: Use session namespace in module)
    observe({
      rv$network_proxy <- visNetworkProxy(session$ns("network"))
    })

    # === PROXY-BASED LAYOUT UPDATES ===
    # These observers update layout without full re-render (50-80% faster)

    # Handle layout type changes
    # For hierarchical: trigger full re-render (proxy-based updates don't work due to vis.js limitations)
    # For physics: use proxy for fast update
    observeEvent(input$layout_type, {
      req(rv$nodes)
      debug_log(paste("Layout type changed to:", input$layout_type), "CLD VIZ")

      if (input$layout_type == "hierarchical") {
        # Trigger full re-render for hierarchical layout
        # This is necessary because vis.js proxy-based hierarchical updates fail
        # due to edge placeholder nodes lacking level properties
        debug_log("Triggering re-render for hierarchical layout", "CLD VIZ")
        rv$layout_render_trigger <- rv$layout_render_trigger + 1
      } else if (input$layout_type == "physics") {
        # Physics can be applied via proxy (fast update)
        visNetworkProxy(session$ns("network")) %>%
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
        # The proxy update leaves manipulation disabled on the same network
        # (no re-render, so afterDrawing does not run): re-apply edit mode
        # (browser recheck B3)
        if (isTRUE(input$enable_manipulation)) {
          runjs(generate_reenable_manipulation_js(id, "layout change"))
        }
      }
    }, ignoreInit = TRUE)  # Don't run on initial load (already handled in render)

    # Handle hierarchy direction changes - trigger re-render
    observeEvent(input$hierarchy_direction, {
      req(rv$nodes, input$layout_type == "hierarchical")
      debug_log(paste("Hierarchy direction changed to:", input$hierarchy_direction), "CLD VIZ")
      # Trigger re-render for proper hierarchical layout
      rv$layout_render_trigger <- rv$layout_render_trigger + 1
    }, ignoreInit = TRUE)

    # Handle level separation changes - trigger re-render
    observeEvent(input$level_separation, {
      req(rv$nodes, input$layout_type == "hierarchical")
      debug_log(paste("Level separation changed to:", input$level_separation), "CLD VIZ")
      # Trigger re-render for proper hierarchical layout
      rv$layout_render_trigger <- rv$layout_render_trigger + 1
    }, ignoreInit = TRUE)

    # === EDIT MODE (MANIPULATION) ===
    # Reactive value to store pending node position from visNetwork
    rv$pending_node_position <- NULL

    # Toggle manipulation mode when switch changes
    observeEvent(input$enable_manipulation, {
      req(rv$nodes)
      debug_log(paste("Edit mode toggled:", input$enable_manipulation), "CLD VIZ")

      if (input$enable_manipulation) {
        # Enable manipulation mode with custom handlers
        runjs(generate_manipulation_enable_js(id, session$ns))

        showNotification(
          i18n$t("modules.cld.visualization.edit_mode_enabled"),
          type = "message",
          duration = 3
        )
      } else {
        # A drawn edge still awaiting its sign (or an open edit) is dropped
        discard_pending_edge(reenable = FALSE)
        # Disable manipulation mode
        runjs(generate_manipulation_disable_js(id))

        showNotification(
          i18n$t("modules.cld.visualization.edit_mode_disabled"),
          type = "message",
          duration = 3
        )
      }
    }, ignoreInit = TRUE)

    # Show modal when add node is triggered
    observeEvent(input$add_node_triggered, {
      req(input$add_node_triggered)
      debug_log("Add node triggered, showing type selection modal", "CLD VIZ")

      # Store the position
      rv$pending_node_position <- list(
        x = input$add_node_triggered$x,
        y = input$add_node_triggered$y
      )

      # Clear previous input
      updateTextInput(session, "new_node_label", value = "")

      # Show the modal
      shinyjs::show("add_node_modal_container")
    })

    # Handle modal response (confirm or cancel)
    observeEvent(input$add_node_response, {
      req(input$add_node_response)

      if (isTRUE(input$add_node_response$confirm)) {
        # User confirmed - add the node
        req(input$new_node_type, input$new_node_label)

        node_type <- input$new_node_type
        node_label <- trimws(input$new_node_label)

        if (nchar(node_label) == 0) {
          showNotification(
            i18n$t("modules.cld.visualization.enter_element_name"),
            type = "warning"
          )
          return()
        }

        # Use helper to create node data
        node_info <- create_new_node_data(
          node_type, node_label, rv$nodes$id, rv$pending_node_position
        )

        debug_log(sprintf("Adding node: id=%s, type=%s, label=%s",
                          node_info$new_id, node_type, node_label), "CLD VIZ")

        # Use the stored callback to properly add the node via visNetwork
        runjs(generate_add_node_js(
          id, node_info$new_id, node_label, node_type,
          node_info$node_color, node_info$node_shape,
          node_info$level, node_info$tooltip_html
        ))

        # Update internal state
        rv$nodes <- bind_rows(rv$nodes, node_info$node_df)

        # Sync to project_data for persistence + propagate to isa_data so
        # Loop detection / Leverage points see the change (the analyses read
        # project_data$data$isa_data, not $data$cld).
        isolate({
          pd <- project_data_reactive()
          pd$data$cld$nodes <- rv$nodes
          tryCatch({
            pd <- sync_cld_to_isa_data(pd)
            project_data_reactive(pd)
            if (!is.null(event_bus) && is.function(event_bus$emit_isa_change)) {
              notify_cld_edit(event_bus, "cld_edit_add_node")
            }
            debug_log(sprintf("Node '%s' added and synced to isa_data", node_label), "CLD VIZ")
          }, error = function(e) {
            debug_log(paste("sync_cld_to_isa_data failed on add_node:", e$message), "ERROR")
            showNotification(
              format_user_error(e, i18n = i18n, context_key = "common.messages.context_syncing_cld_edit"),
              type = "error",
              duration = 8
            )
          })
        })

        showNotification(
          paste(i18n$t("modules.cld.visualization.element_added"), node_label),
          type = "message",
          duration = 3
        )
      } else {
        # User cancelled - call callback with null to cancel the operation
        runjs(generate_cancel_add_node_js(id))
      }

      # Hide modal
      shinyjs::hide("add_node_modal_container")
      rv$pending_node_position <- NULL
    })

    # Handle "Merge selected" button: merge 2+ same-group nodes.
    # Workflow: user shift-selects multiple nodes on the network (select
    # input is wired via visEvents above), clicks the button, gets a
    # modal to pick the label to keep, then confirms.
    observeEvent(input$merge_selected, {
      selected_ids <- input$node_selected
      if (is.null(selected_ids) || length(selected_ids) < 2) {
        showNotification(
          i18n$t("modules.cld.visualization.merge_need_two"),
          type = "warning", duration = 4
        )
        return()
      }

      # Check same-group (we could call merge_cld_nodes just to get its
      # error but a pre-flight check is cleaner)
      groups <- unique(rv$nodes$group[rv$nodes$id %in% selected_ids])
      if (length(groups) > 1) {
        showNotification(
          i18n$t("modules.cld.visualization.merge_cross_type"),
          type = "error", duration = 5
        )
        return()
      }

      # Build label options for the modal - user picks which one to keep
      selected_rows <- rv$nodes[rv$nodes$id %in% selected_ids, , drop = FALSE]
      label_choices <- setNames(selected_rows$id, selected_rows$label)

      showModal(modalDialog(
        title = i18n$t("modules.cld.visualization.merge_title"),
        p(i18n$t("modules.cld.visualization.merge_description")),
        radioButtons(
          inputId = session$ns("merge_primary"),
          label = i18n$t("modules.cld.visualization.merge_keep_label"),
          choices = label_choices,
          selected = selected_rows$id[1]
        ),
        footer = tagList(
          modalButton(i18n$t("common.buttons.cancel")),
          actionButton(session$ns("merge_confirm"), i18n$t("common.buttons.confirm"),
                       class = "btn-primary")
        ),
        easyClose = TRUE
      ))
    })

    # Confirm merge: apply merge_cld_nodes() and sync
    observeEvent(input$merge_confirm, {
      removeModal()
      selected_ids <- input$node_selected
      primary_id <- input$merge_primary
      req(length(selected_ids) >= 2, primary_id)

      result <- merge_cld_nodes(rv$nodes, rv$edges, selected_ids, primary_id)
      # The following 4 keys are looked up dynamically via paste0(...) below,
      # so the static audit scan can't see them. Declare them explicitly here:
      # i18n-ref: modules.cld.visualization.merge_need_two
      # i18n-ref: modules.cld.visualization.merge_primary_not_in_selection
      # i18n-ref: modules.cld.visualization.merge_unknown_ids
      # i18n-ref: modules.cld.visualization.merge_cross_type
      if (!is.null(result$error_key)) {
        msg <- i18n$t(paste0("modules.cld.visualization.", result$error_key))
        # If the key carries a detail list, format it in via sprintf (%s in the
        # translated string). Translations that don't use %s just show the msg.
        if (!is.null(result$error_detail) && grepl("%s", msg, fixed = TRUE)) {
          msg <- sprintf(msg, paste(result$error_detail, collapse = ", "))
        }
        showNotification(msg, type = "error", duration = 5)
        return()
      }

      # Apply to reactive state
      rv$nodes <- result$nodes
      rv$edges <- result$edges

      # Force a full re-render rather than proxy-patching the canvas. Proxy
      # updates can't reliably reconcile with merge_cld_nodes()'s edge ID
      # renumbering (seq_len after dedupe): visUpdateEdges only inserts/updates
      # by id and never removes, so any old vis.js edge whose id is higher than
      # the new max becomes a stale duplicate / phantom edge that visually
      # disconnects parts of the graph. A re-render rebuilds from rv$nodes /
      # rv$edges, which are the source of truth.
      rv$layout_render_trigger <- rv$layout_render_trigger + 1

      # Sync + propagate to isa_data for analyses
      isolate({
        pd <- project_data_reactive()
        pd$data$cld$nodes <- rv$nodes
        pd$data$cld$edges <- rv$edges
        tryCatch({
          pd <- sync_cld_to_isa_data(pd)
          project_data_reactive(pd)
          if (!is.null(event_bus) && is.function(event_bus$emit_isa_change)) {
            notify_cld_edit(event_bus, "cld_edit_merge_nodes")
          }
        }, error = function(e) {
          debug_log(paste("sync_cld_to_isa_data failed on merge_nodes:", e$message), "ERROR")
          showNotification(
            format_user_error(e, i18n = i18n, context_key = "common.messages.context_syncing_cld_edit"),
            type = "error",
            duration = 8
          )
        })
      })

      showNotification(
        sprintf("%s (%d -> 1)",
                i18n$t("modules.cld.visualization.merge_success"),
                length(selected_ids)),
        type = "message", duration = 3
      )
      debug_log(sprintf("Merged %d nodes into %s",
                        length(selected_ids), primary_id), "CLD VIZ")
    })

    # Persist node positions after user drags.
    # visEvents$dragEnd captures getPositions() for the dragged node(s) and
    # sends them here. We store x/y into rv$nodes and sync to project_data
    # (and the CLD half of it) so the layout survives save/load. We DO NOT
    # emit emit_isa_change here - position is a pure-layout concern and does
    # not affect Loop/Leverage/analysis results.
    observeEvent(input$node_positions_dragged, {
      positions <- input$node_positions_dragged
      if (is.null(positions) || length(positions) == 0) return()
      req(rv$nodes)

      # Ensure x, y columns exist on rv$nodes
      if (!"x" %in% names(rv$nodes)) rv$nodes$x <- NA_real_
      if (!"y" %in% names(rv$nodes)) rv$nodes$y <- NA_real_

      # positions is a named list: id -> { x, y }.
      # as.character() on the comparison handles the case where rv$nodes$id
      # is a factor (e.g., from older bind_rows paths) — factor == char
      # returns NA silently which would make this observer no-op.
      ids_char <- as.character(rv$nodes$id)
      for (node_id in names(positions)) {
        pos <- positions[[node_id]]
        idx <- which(ids_char == node_id)
        if (length(idx) > 0 && !is.null(pos$x) && !is.null(pos$y)) {
          rv$nodes$x[idx] <- as.numeric(pos$x)
          rv$nodes$y[idx] <- as.numeric(pos$y)
        }
      }

      # Persist positions to project_data (no isa_data sync - layout only)
      isolate({
        pd <- project_data_reactive()
        pd$data$cld$nodes <- rv$nodes
        pd$last_modified <- Sys.time()
        project_data_reactive(pd)
      })
      debug_log(sprintf("Saved positions for %d node(s)", length(positions)), "CLD VIZ")
    })

    # Handle edge addition.
    # Evidenced polarity: a drawn edge is only pending. It opens the edge
    # dialog with no sign selected; the edge is created on confirm and the
    # client-side copy vis-network drew is removed on cancel.
    observeEvent(input$edge_added, {
      req(input$edge_added)
      ea <- input$edge_added
      debug_log(sprintf("Edge drawn: %s -> %s (awaiting sign)", ea$from, ea$to), "CLD VIZ")
      # a pending dialog left open is dropped (and its drawn edge removed)
      discard_pending_edge()
      client_id <- if (is.null(ea$id)) NA_character_ else as.character(ea$id)
      open_edge_dialog(list(
        is_new = TRUE, id = NA, from = ea$from, to = ea$to, client_id = client_id,
        polarity = NA_character_, strength = "medium", confidence = 3L
      ))
    })

    # Handle node label edit
    observeEvent(input$node_edited, {
      req(input$node_edited)
      node_id <- input$node_edited$id
      new_label <- input$node_edited$label
      debug_log(sprintf("Node edited: id=%s, new label=%s", node_id, new_label), "CLD VIZ")

      # Update rv$nodes
      node_idx <- which(rv$nodes$id == node_id)
      if (length(node_idx) > 0) {
        rv$nodes$label[node_idx] <- new_label
        rv$nodes$title[node_idx] <- paste0("<b>", htmltools::htmlEscape(new_label), "</b><br><i>", htmltools::htmlEscape(rv$nodes$group[node_idx]), "</i>")

        # Sync to project_data + propagate to isa_data so analyses refresh.
        isolate({
          pd <- project_data_reactive()
          pd$data$cld$nodes <- rv$nodes
          tryCatch({
            pd <- sync_cld_to_isa_data(pd)
            project_data_reactive(pd)
            if (!is.null(event_bus) && is.function(event_bus$emit_isa_change)) {
              notify_cld_edit(event_bus, "cld_edit_rename_node")
            }
            debug_log(sprintf("Node '%s' label updated and synced to isa_data", new_label), "CLD VIZ")
          }, error = function(e) {
            debug_log(paste("sync_cld_to_isa_data failed on rename_node:", e$message), "ERROR")
            showNotification(
              format_user_error(e, i18n = i18n, context_key = "common.messages.context_syncing_cld_edit"),
              type = "error",
              duration = 8
            )
          })
        })

        showNotification(
          paste("Element renamed to:", new_label),
          type = "message",
          duration = 3
        )
      }

      # Re-enable manipulation mode after a short delay
      runjs(generate_reenable_manipulation_js(id, "node edit"))
    })

    # === EDGE DIALOG (sign of a drawn edge / edit an edge) ===
    # rv$pending_edge_edit holds the open dialog: is_new (a drawn edge awaiting
    # its sign), the edge id / client id, from, to, the edge's current sign,
    # strength and confidence, and picker_id. The picker gets a fresh id per
    # opening so an earlier pick is never inherited.
    rv$pending_edge_edit <- NULL
    rv$edge_dialog_seq <- 0L

    edge_node_label <- function(node_id) {
      lab <- rv$nodes$label[rv$nodes$id == node_id]
      if (length(lab) == 0 || is.na(lab[1]) || !nzchar(lab[1])) node_id else lab[1]
    }

    # Remove a pending (unconfirmed) edge vis-network drew in the browser
    remove_client_edge <- function(client_id) {
      if (is.null(client_id) || length(client_id) != 1L || is.na(client_id) ||
          !nzchar(client_id)) return(invisible(FALSE))
      visNetworkProxy(session$ns("network")) %>% visRemoveEdges(id = client_id)
      invisible(TRUE)
    }

    # Drop the open dialog without applying it.
    #   reenable  = FALSE when edit mode is being switched off (pending edit)
    #   edge_gone = TRUE when the browser already removed the edge (its node
    #               was deleted): a pending edit callback is cleared, not called
    discard_pending_edge <- function(reenable = TRUE, edge_gone = FALSE) {
      pend <- isolate(rv$pending_edge_edit)
      if (is.null(pend)) return(invisible(FALSE))
      if (isTRUE(pend$is_new)) {
        # removing it lets vis-network restore its toolbar (no re-enable here)
        remove_client_edge(pend$client_id)
      } else if (edge_gone) {
        runjs(generate_edge_edit_clear_js(id))
      } else {
        runjs(generate_edge_edit_callback_js(id, confirm = FALSE, reenable = reenable))
      }
      rv$pending_edge_edit <- NULL
      shinyjs::hide("edit_edge_modal_container")
      invisible(TRUE)
    }

    open_edge_dialog <- function(pend) {
      seq_no <- isolate(rv$edge_dialog_seq) + 1L
      rv$edge_dialog_seq <- seq_no
      pend$picker_id <- paste0("edit_edge_polarity_", seq_no)
      rv$pending_edge_edit <- pend

      # Update the info display (use JSON encoding for safe JS string injection)
      safe_from <- jsonlite::toJSON(as.character(edge_node_label(pend$from)), auto_unbox = TRUE)
      safe_to <- jsonlite::toJSON(as.character(edge_node_label(pend$to)), auto_unbox = TRUE)
      runjs(sprintf(
        "document.getElementById('%s').textContent = %s + ' \u2192 ' + %s;",
        session$ns("edit_edge_from_to"), safe_from, safe_to
      ))
      updateSelectInput(session, "edit_edge_strength", selected = pend$strength)
      updateSelectInput(session, "edit_edge_confidence", selected = as.character(pend$confidence))
      updateCheckboxInput(session, "edit_edge_context_dependent",
                          value = isTRUE(pend$context_dependent))
      shinyjs::show("edit_edge_modal_container")
    }

    # The dialog's sign: the picker's value, or the preselected sign until the
    # browser has reported the picker (a shown sign is a chosen sign)
    current_edge_pick <- function(pend) {
      v <- input[[pend$picker_id]]
      if (is.null(v)) read_polarity_pick(pend$polarity) else read_polarity_pick(v)
    }

    output$edit_edge_polarity_ui <- renderUI({
      pend <- rv$pending_edge_edit
      req(pend)
      polarity_picker_input(session$ns(pend$picker_id), i18n, selected = pend$polarity)
    })

    output$edit_edge_confirm_ui <- renderUI({
      pend <- rv$pending_edge_edit
      ready <- !is.null(pend) && !is.na(current_edge_pick(pend))
      btn <- tags$button(
        type = "button",
        id = session$ns("edit_edge_confirm"),
        class = "btn btn-primary btn-sm",
        onclick = sprintf("Shiny.setInputValue('%s', {confirm: true, nonce: Math.random()});",
                          session$ns("edit_edge_response")),
        i18n$t("common.buttons.save")
      )
      if (!ready) btn <- tagAppendAttributes(btn, disabled = "disabled")
      btn
    })
    # the dialog lives in a hidden container: render before it is shown
    outputOptions(output, "edit_edge_polarity_ui", suspendWhenHidden = FALSE)
    outputOptions(output, "edit_edge_confirm_ui", suspendWhenHidden = FALSE)

    # Write rv$edges to project_data and propagate to isa_data so analyses refresh
    # An edit made in the CLD editor is already in the browser's network: mark
    # the synced data as loaded, so the load observer does not rebuild the
    # nodes/edges and re-render the network (re-review N3)
    absorb_cld_edit <- function(pd) {
      sig <- create_network_signature(pd$data$isa_data, pd$data$cld)
      if (!is.null(sig)) rv$isa_hash <- sig
      rv$metrics <- NULL
      invisible(sig)
    }

    # After an edit synced into the matrices: rebuild rv$edges from them,
    # exactly as a full render would (styling, tooltip, ids 1..n for the
    # leverage highlight proxies), and replace the browser's edges with them
    # through the proxy (browser recheck B1: in-place rows kept the drawn
    # styling, and an edited sign was undone by vis's edit callback).
    #   old_ids:  the browser ids of the edges it still shows
    #   drawn_id: the id of a drawn (pending) client edge to remove as well
    refresh_client_edges <- function(pd, old_ids, drawn_id = NULL) {
      # take the browser's ids now, before rv$edges is replaced (re-review 2, P1)
      old_ids <- force(old_ids)
      rv$edges <- build_cld_edges(pd$data$isa_data, pd$data$cld$nodes)
      prx <- visNetworkProxy(session$ns("network"))
      if (length(old_ids) > 0) prx <- prx %>% visRemoveEdges(id = old_ids)
      if (length(drawn_id) == 1L && !is.na(drawn_id) && nzchar(drawn_id)) {
        prx <- prx %>% visRemoveEdges(id = drawn_id)
      }
      if (nrow(rv$edges) > 0) prx %>% visUpdateEdges(rv$edges)
      invisible(TRUE)
    }

    sync_edges_to_isa <- function(event_name, what, old_ids = NULL, drawn_id = NULL) {
      old_ids <- force(old_ids)
      isolate({
        pd <- project_data_reactive()
        pd$data$cld$edges <- rv$edges
        tryCatch({
          pd <- sync_cld_to_isa_data(pd)
          absorb_cld_edit(pd)
          project_data_reactive(pd)
          refresh_client_edges(pd, old_ids, drawn_id)
          if (!is.null(event_bus) && is.function(event_bus$emit_isa_change)) {
            notify_cld_edit(event_bus, event_name)
          }
          debug_log(sprintf("Edge %s synced to isa_data", what), "CLD VIZ")
        }, error = function(e) {
          debug_log(paste0("sync_cld_to_isa_data failed on ", what, ": ", e$message), "ERROR")
          showNotification(
            format_user_error(e, i18n = i18n, context_key = "common.messages.context_syncing_cld_edit"),
            type = "error",
            duration = 8
          )
        })
      })
    }

    observeEvent(input$edit_edge_triggered, {
      req(input$edit_edge_triggered)
      et <- input$edit_edge_triggered
      debug_log(sprintf("Edit edge triggered: id=%s", et$id), "CLD VIZ")

      # An edit request while a drawn edge awaits its sign drops that edge.
      # (A pending edit is not answered here: the browser already replaced
      # its callback with this request's.)
      pend_old <- isolate(rv$pending_edge_edit)
      if (!is.null(pend_old) && isTRUE(pend_old$is_new)) {
        if (identical(as.character(et$id), as.character(pend_old$client_id))) {
          # "Edit edge" on the drawn edge itself: its sign dialog is already
          # open, so keep it and answer vis-network's edit callback with null
          runjs(generate_edge_edit_callback_js(id, confirm = FALSE))
          return()
        }
        discard_pending_edge()
      }

      # Find the edge in rv$edges (by id, else by from/to)
      edge_row <- rv$edges[!is.na(rv$edges$id) & rv$edges$id == et$id, , drop = FALSE]
      if (nrow(edge_row) == 0) {
        edge_row <- rv$edges[rv$edges$from == et$from & rv$edges$to == et$to, , drop = FALSE]
      }
      has_row <- nrow(edge_row) > 0

      open_edge_dialog(list(
        is_new = FALSE, id = et$id, from = et$from, to = et$to, client_id = NA_character_,
        # the edge's own sign is preselected; an unknown edge starts unset
        polarity = if (has_row) read_polarity_pick(edge_row$polarity[1]) else NA_character_,
        strength = if (has_row && !is.na(edge_row$strength[1])) edge_row$strength[1] else "medium",
        confidence = if (has_row && !is.na(edge_row$confidence[1])) edge_row$confidence[1] else 3L,
        context_dependent = has_row && "context_dependent" %in% names(edge_row) &&
          isTRUE(edge_row$context_dependent[1])
      ))
    })

    # Handle edge dialog response (confirm or cancel)
    observeEvent(input$edit_edge_response, {
      req(input$edit_edge_response)
      pend <- rv$pending_edge_edit

      if (isTRUE(input$edit_edge_response$confirm) && !is.null(pend)) {
        new_polarity <- current_edge_pick(pend)
        if (is.na(new_polarity)) {
          # server-side guard for the disabled button: keep the dialog open
          showNotification(i18n$t("common.polarity.approve_blocked"), type = "warning", duration = 4)
          return()
        }
        new_strength <- input$edit_edge_strength %||% pend$strength
        new_confidence <- suppressWarnings(as.integer(input$edit_edge_confidence %||% pend$confidence))
        if (length(new_confidence) != 1L || is.na(new_confidence)) new_confidence <- 3L
        new_context <- isTRUE(input$edit_edge_context_dependent)

        debug_log(sprintf("Edge dialog confirmed (%s): polarity=%s, strength=%s, confidence=%d",
                          if (isTRUE(pend$is_new)) "new" else as.character(pend$id),
                          new_polarity, new_strength, new_confidence), "CLD VIZ")

        # Compute new visual properties using helper (sign validated above)
        edge_props <- compute_edge_properties(new_polarity, new_strength, new_confidence)

        if (isTRUE(pend$is_new)) {
          # Allocate from the maximum existing id (not count) so the new id
          # stays unique even when the edge set is sparse after deletes.
          new_edge <- create_new_edge_data(
            pend$from, pend$to,
            max(c(0, suppressWarnings(as.numeric(rv$edges$id))), na.rm = TRUE),
            polarity = new_polarity
          )
          new_edge$strength <- new_strength
          new_edge$confidence <- new_confidence
          new_edge$context_dependent <- new_context
          new_edge$width <- edge_props$width
          new_edge$originalWidth <- edge_props$width
          old_ids <- rv$edges$id
          rv$edges <- bind_rows(rv$edges, new_edge)

          # The browser's edges, including the drawn one, are replaced by the
          # synced, styled rows (the network is not re-rendered: see
          # absorb_cld_edit and refresh_client_edges)
          sync_edges_to_isa("cld_edit_add_edge",
                            sprintf("%s -> %s added", pend$from, pend$to),
                            old_ids = old_ids, drawn_id = pend$client_id)
          runjs(generate_reenable_manipulation_js(id, "edge add"))
        } else {
          # Update rv$edges
          edge_idx <- which(!is.na(rv$edges$id) & rv$edges$id == pend$id)
          if (length(edge_idx) == 0) {
            # Try to find by from/to
            edge_idx <- which(rv$edges$from == pend$from & rv$edges$to == pend$to)
          }

          old_ids <- rv$edges$id
          if (length(edge_idx) > 0) {
            rv$edges$polarity[edge_idx] <- new_polarity
            rv$edges$strength[edge_idx] <- new_strength
            rv$edges$confidence[edge_idx] <- new_confidence
            # NA elsewhere: those edges' cells keep their own token
            if (!"context_dependent" %in% names(rv$edges)) rv$edges$context_dependent <- NA
            rv$edges$context_dependent[edge_idx] <- new_context
            rv$edges$color[edge_idx] <- edge_props$color
            rv$edges$width[edge_idx] <- edge_props$width
            rv$edges$label[edge_idx] <- new_polarity
            rv$edges$originalColor[edge_idx] <- edge_props$color
            rv$edges$originalWidth[edge_idx] <- edge_props$width
          }

          # Answer vis's edit callback first: it re-applies the edge data it
          # captured when the edit began (the old sign). The styled rows sent
          # by the sync below come after it, so the canvas ends with the new
          # sign (browser recheck B1). It also re-enables manipulation.
          runjs(generate_edge_edit_callback_js(id, confirm = TRUE))

          if (length(edge_idx) > 0) {
            sync_edges_to_isa("cld_edit_edge_polarity", "edit_edge_polarity", old_ids = old_ids)

            showNotification(
              i18n$t("modules.cld.visualization.connection_updated"),
              type = "message",
              duration = 3
            )
          }
        }

      } else if (!is.null(pend) && isTRUE(pend$is_new)) {
        # Cancelled a drawn edge: nothing is created; remove the browser's copy
        remove_client_edge(pend$client_id)
        runjs(generate_reenable_manipulation_js(id, "cancel"))
      } else {
        # User cancelled - call callback with null, then re-enable manipulation mode
        runjs(generate_edge_edit_callback_js(id, confirm = FALSE))
      }

      # Hide modal
      shinyjs::hide("edit_edge_modal_container")
      rv$pending_edge_edit <- NULL
    })

    # Handle node deletion
    observeEvent(input$nodes_deleted, {
      req(input$nodes_deleted$nodes)
      deleted_ids <- input$nodes_deleted$nodes
      debug_log(sprintf("Nodes deleted: %s", paste(deleted_ids, collapse = ", ")), "CLD VIZ")

      # The open edge dialog's edge went with its node (vis removes it)
      pend <- isolate(rv$pending_edge_edit)
      if (!is.null(pend) && any(c(pend$from, pend$to) %in% unlist(deleted_ids))) {
        discard_pending_edge(reenable = FALSE, edge_gone = TRUE)
      }

      rv$nodes <- rv$nodes %>% filter(!(id %in% deleted_ids))
      rv$edges <- rv$edges %>% filter(!(from %in% deleted_ids | to %in% deleted_ids))
      # vis already removed the node and its edges; the rest are replaced
      # after the sync (refresh_client_edges)
      old_ids <- rv$edges$id

      # Sync to project_data + propagate to isa_data so analyses refresh.
      isolate({
        pd <- project_data_reactive()
        pd$data$cld$nodes <- rv$nodes
        pd$data$cld$edges <- rv$edges
        tryCatch({
          pd <- sync_cld_to_isa_data(pd)
          absorb_cld_edit(pd)
          project_data_reactive(pd)
          refresh_client_edges(pd, old_ids)
          if (!is.null(event_bus) && is.function(event_bus$emit_isa_change)) {
            notify_cld_edit(event_bus, "cld_edit_delete_nodes")
          }
          debug_log("Deleted nodes synced to isa_data", "CLD VIZ")
        }, error = function(e) {
          debug_log(paste("sync_cld_to_isa_data failed on delete_nodes:", e$message), "ERROR")
          showNotification(
            format_user_error(e, i18n = i18n, context_key = "common.messages.context_syncing_cld_edit"),
            type = "error",
            duration = 8
          )
        })
      })

      # Re-enable manipulation mode after a short delay
      runjs(generate_reenable_manipulation_js(id, "node delete"))
    })

    # Handle edge deletion
    observeEvent(input$edges_deleted, {
      req(input$edges_deleted$edges)
      deleted_ids <- as.numeric(input$edges_deleted$edges)
      debug_log(sprintf("Edges deleted: %s", paste(deleted_ids, collapse = ", ")), "CLD VIZ")

      rv$edges <- rv$edges %>% filter(!(id %in% deleted_ids))
      # Reindex edge ids to keep them contiguous (1..n) after deletion.
      # build_leverage_highlight_data / build_leverage_reset_data use
      # seq_len(nrow(edges)) for vis.js proxy updates, so sparse ids would
      # silently mismatch the wrong edges in the network canvas. The rebuilt
      # edges replace the browser's after the sync (refresh_client_edges).
      old_ids <- rv$edges$id

      # Sync to project_data + propagate to isa_data so analyses refresh.
      isolate({
        pd <- project_data_reactive()
        pd$data$cld$edges <- rv$edges
        tryCatch({
          pd <- sync_cld_to_isa_data(pd)
          absorb_cld_edit(pd)
          project_data_reactive(pd)
          refresh_client_edges(pd, old_ids)
          if (!is.null(event_bus) && is.function(event_bus$emit_isa_change)) {
            notify_cld_edit(event_bus, "cld_edit_delete_edges")
          }
          debug_log("Deleted edges synced to isa_data", "CLD VIZ")
        }, error = function(e) {
          debug_log(paste("sync_cld_to_isa_data failed on delete_edges:", e$message), "ERROR")
          showNotification(
            format_user_error(e, i18n = i18n, context_key = "common.messages.context_syncing_cld_edit"),
            type = "error",
            duration = 8
          )
        })
      })

      # Re-enable manipulation mode after a short delay
      runjs(generate_reenable_manipulation_js(id, "edge delete"))
    })

    # === HIGHLIGHT LEVERAGE POINTS ===
    observeEvent(input$highlight_leverage, {
      req(rv$network_proxy, rv$nodes)

      debug_log(paste("Highlight leverage switch triggered:", input$highlight_leverage), "CLD VIZ")
      debug_log(paste("rv$nodes count:", nrow(rv$nodes)), "CLD VIZ")
      debug_log(paste("Has leverage_score column:", "leverage_score" %in% names(rv$nodes)), "CLD VIZ")
      if ("leverage_score" %in% names(rv$nodes)) {
        debug_log(paste("Nodes with non-NA leverage scores:", sum(!is.na(rv$nodes$leverage_score))), "CLD VIZ")
        debug_log(paste("Nodes with leverage scores >0:", sum(!is.na(rv$nodes$leverage_score) & rv$nodes$leverage_score > 0)), "CLD VIZ")
      }

      if (input$highlight_leverage) {
        # Use helper to build highlight data
        highlight_data <- build_leverage_highlight_data(rv$nodes, rv$edges, top_n = 10)

        if (!is.null(highlight_data)) {
          debug_log(paste("Highlighting top", length(highlight_data$top_leverage), "leverage points"), "CLD VIZ")
          debug_log(paste("Top leverage nodes:", paste(highlight_data$top_leverage, collapse=", ")), "CLD VIZ")

          # IMPORTANT: Use session namespace for proxy in module context
          visNetworkProxy(session$ns("network")) %>%
            visUpdateNodes(highlight_data$highlighted_nodes) %>%
            visUpdateEdges(highlight_data$highlighted_edges) %>%
            visFit()

          showNotification(
            paste("Showing top", length(highlight_data$top_leverage), "leverage points only"),
            type = "message",
            duration = 3
          )
        } else {
          showNotification(
            "No leverage scores found. Run Leverage Point Analysis first.",
            type = "warning"
          )
          # Reset switch
          updateMaterialSwitch(session, "highlight_leverage", value = FALSE)
        }
      } else {
        # Reset highlighting - show all nodes/edges using helper
        reset_data <- build_leverage_reset_data(rv$nodes, rv$edges)
        debug_log("Resetting leverage highlighting - showing all nodes", "CLD VIZ")

        visNetworkProxy(session$ns("network")) %>%
          visUpdateNodes(reset_data$reset_nodes) %>%
          visUpdateEdges(reset_data$reset_edges) %>%
          visUnselectAll()
      }
    })

    # === UPDATE LOOP SELECTOR DROPDOWN ===
    observe({
      project_data <- project_data_reactive()

      if (!is.null(project_data$data$analysis$loops) &&
          !is.null(project_data$data$analysis$loops$loop_info)) {
        loop_info <- project_data$data$analysis$loops$loop_info

        if (nrow(loop_info) > 0) {
          # Create choices: Loop 1, Loop 2, etc.
          choices <- c(setNames("none", i18n$t("common.choices.none")),
                       setNames(1:nrow(loop_info), sprintf(i18n$t("common.choices.loop_n"), 1:nrow(loop_info))))
          updateSelectInput(session, "selected_loop", choices = choices)

          debug_log(paste("Updated loop selector with", nrow(loop_info), "loops"), "CLD VIZ")
        }
      }
    })

    # === DISPLAY LOOP TOOLTIP ===
    output$loop_tooltip <- renderUI({
      req(input$selected_loop)

      if (input$selected_loop == "none") {
        return(NULL)
      }

      project_data <- project_data_reactive()
      if (!is.null(project_data$data$analysis$loops$loop_info)) {
        loop_info <- project_data$data$analysis$loops$loop_info
        loop_idx <- as.integer(input$selected_loop)

        if (loop_idx > 0 && loop_idx <= nrow(loop_info)) {
          loop_row <- loop_info[loop_idx, ]

          div(
            style = "background-color: #f0f8ff; padding: 10px; margin-top: 5px; border-radius: 4px; border-left: 4px solid #2196F3; font-size: 12px;",
            tags$strong(paste0(loop_row$Type, " Loop")),
            tags$br(),
            tags$small(
              style = CSS_TEXT_MUTED,
              paste0("Length: ", loop_row$Length, " elements"),
              tags$br(),
              loop_row$Elements
            )
          )
        }
      }
    })

    # === HIGHLIGHT SELECTED LOOP ===
    observeEvent(input$selected_loop, {
      req(rv$edges, rv$nodes)

      debug_log(paste("Loop selector changed to:", input$selected_loop), "CLD VIZ")

      if (input$selected_loop != "none") {
        project_data <- project_data_reactive()

        if (!is.null(project_data$data$analysis$loops)) {
          loop_info <- project_data$data$analysis$loops$loop_info
          all_loops <- project_data$data$analysis$loops$all_loops
          loop_idx <- as.integer(input$selected_loop)

          if (loop_idx > 0 && loop_idx <= length(all_loops)) {
            selected_loop <- all_loops[[loop_idx]]

            # IMPORTANT: selected_loop contains node INDICES (1, 2, 3, ...), not IDs
            # Need to convert to actual node IDs (ES_1, P_1, MPF_2, etc.)
            loop_node_indices <- as.integer(selected_loop)

            # Resolve by node ID (review 2026-10-07 N32): the analysis indexes
            # nodes in create_nodes_df order, which diverges from rv$nodes after
            # any CLD edit. Fall back to positions only for old saves.
            loop_node_ids <- loop_highlight_node_ids(loop_info, loop_idx, loop_node_indices, rv$nodes$id)

            debug_log(paste("Loop indices from analysis:", paste(loop_node_indices, collapse=", ")), "CLD VIZ")
            debug_log(paste("Converted to node IDs:", paste(loop_node_ids, collapse=", ")), "CLD VIZ")
            debug_log(paste("Highlighting loop", loop_idx, "with", length(loop_node_ids), "nodes"), "CLD VIZ")

            # Use JavaScript to highlight loop
            runjs(generate_loop_highlight_js(id, loop_node_ids))
          }
        }
      } else {
        # Clear highlighting when no loop is selected
        debug_log("Resetting loop highlighting", "CLD VIZ")

        runjs(generate_loop_reset_js(id))
      }
    })

    # === HELP MODAL ===
    create_help_observer(
      input, "help_cld", "Causal Loop Diagram Guide",
      tagList(
        h4(i18n$t("modules.cld.visualization.what_is_a_causal_loop_diagram")),
        p(i18n$t("modules.cld.a_causal_loop_diagram_cld_is_a_visual_representati")),
        p(i18n$t("modules.cld.it_helps_you_understand_feedback_loops_leverage_po")),
        hr(),
        h4(i18n$t("modules.cld.visualization.how_to_read_the_diagram")),
        tags$ul(
          tags$li(strong(i18n$t("modules.cld.visualization.nodes")), i18n$t("modules.cld.represent_elements_in_your_system_drivers_activiti")),
          tags$li(strong(i18n$t("modules.cld.visualization.edges")), i18n$t("modules.cld.show_causal_connections_between_elements_arrow_dir")),
          tags$li(i18n$t("modules.cld.polarity_means_the_elements_change_in_the_same_dir"))
        ),
        hr(),
        h4(i18n$t("modules.cld.visualization.visualization_controls")),
        tags$ul(
          tags$li(strong(i18n$t("modules.cld.visualization.layout")), i18n$t("modules.cld.choose_between_hierarchical_physics_based_or_circu")),
          tags$li(strong(i18n$t("modules.cld.visualization.highlight_leverage_points")), i18n$t("modules.cld.toggle_to_highlight_the_most_influential_nodes_whe")),
          tags$li(strong(i18n$t("modules.cld.visualization.highlight_loop")), i18n$t("modules.cld.select_a_feedback_loop_to_visualize_circular_patte"))
        )
      ),
      i18n
    )

  })
}
