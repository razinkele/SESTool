# modules/analysis_intervention.R
# =============================================================================
# Intervention & Measure Simulation Module
#
# Provides:
#   - Design interventions (name, affected nodes, indicators, effect range)
#   - Add intervention node to adjacency matrix
#   - Run simulation on modified matrix
#   - Compare original vs intervention final states
#   - Manage multiple intervention scenarios
#
# Depends on: functions/ses_dynamics.R, functions/cld_validation.R,
#             functions/ui_helpers.R
# =============================================================================

# Field label with an (i) icon that explains the field (WP3 review #22).
# `tip` is already translated: callers write each i18n$t("...tip_...")
# literally so the i18n audit sees the key. Hovering shows the native
# tooltip; clicking, tapping or Enter/Space on the focusable icon shows the
# same text below the label, so it also works on touch screens and with a
# keyboard. Plain inline JS: a renderUI-built form gets no Bootstrap
# tooltip/popover initialisation.
intervention_info_label <- function(label, tip) {
  toggle <- paste0(
    "event.preventDefault(); event.stopPropagation();",
    "var t = this.parentNode.querySelector('.intervention-tip-text');",
    "var open = t.classList.toggle('d-none') === false;",
    "this.setAttribute('aria-expanded', open);")
  tags$span(
    label, " ",
    tags$span(class = "intervention-info text-info", title = tip, `aria-label` = tip,
              role = "button", tabindex = "0", `aria-expanded` = "false",
              style = "cursor: pointer;", onclick = toggle,
              onkeydown = paste0("if (event.key === 'Enter' || event.key === ' ') {", toggle, "}"),
              icon("info-circle")),
    tags$small(class = "intervention-tip-text d-none text-muted font-weight-normal",
               style = "display: block; margin-top: 2px;", tip)
  )
}

# ============================================================================
# UI FUNCTION
# ============================================================================

analysis_intervention_ui <- function(id, i18n) {
  ns <- NS(id)

  tagList(
    uiOutput(ns("module_header")),
    uiOutput(ns("cld_check_ui")),
    tabsetPanel(
      id = ns("mode_tabs"), type = "tabs",
      tabPanel(title = i18n$t("modules.intervention_designer.tab_quick"), value = "quick",
               uiOutput(ns("main_ui"))),
      tabPanel(title = i18n$t("modules.intervention_designer.tab_designer"), value = "designer",
               intervention_designer_ui(ns("designer"), i18n))
    )
  )
}

# ============================================================================
# SERVER FUNCTION
# ============================================================================

analysis_intervention_server <- function(id, project_data_reactive, i18n, event_bus = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # ── Local reactive state ─────────────────────────────────────────────
    rv <- reactiveValues(
      numeric_matrix = NULL,
      interventions = list(),         # List of defined interventions
      comparison_results = list(),    # Comparison results per intervention
      current_intervention = NULL,    # Currently selected intervention name
      analysis_complete = FALSE,
      error_message = NULL,
      failed_runs = character(0),      # names whose last comparison failed or was skipped
      skip_messages = character(0),    # translated notices for skipped interventions
      effect_gen = 0L                  # bumped on a project change: fresh effect inputs
    )

    # A different project (New Project, opened file) starts with no interventions.
    # Loading a template or model keeps them; Run skips those whose elements are gone.
    last_project_id <- NULL
    observeEvent(tryCatch(project_data_reactive()$project_id, error = function(e) NULL), {
      id <- isolate(tryCatch(project_data_reactive()$project_id, error = function(e) NULL))
      if (identical(id, last_project_id)) return()
      first <- is.null(last_project_id)
      last_project_id <<- id
      if (first) return()
      rv$interventions <- list()
      rv$comparison_results <- list()
      rv$failed_runs <- character(0)
      rv$error_message <- NULL
      rv$skip_messages <- character(0)
      rv$analysis_complete <- FALSE
      rv$effect_gen <- isolate(rv$effect_gen) + 1L
      debug_log("Project changed: saved interventions cleared", "INTERVENTION")
    }, ignoreNULL = FALSE)

    # Listen for ISA changes via event bus to flag stale results
    observe({
      req(!is.null(event_bus))
      event_bus$on_isa_change()
      if (isolate(rv$analysis_complete)) {
        showNotification(
          i18n$t("modules.analysis.common.data_changed_rerun"),
          type = "warning",
          duration = 5,
          id = ns("stale_data")
        )
      }
    })

    # ── Standard header + help ───────────────────────────────────────────
    create_reactive_header(
      output = output, ns = ns,
      title_key = "modules.analysis_intervention.title",
      subtitle_key = "modules.analysis_intervention.subtitle",
      help_id = "help_intervention",
      i18n = i18n
    )

    create_help_observer(
      input = input, input_id = "help_intervention",
      title_key = "modules.analysis_intervention.help_title",
      content = tagList(
        h4(i18n$t("modules.analysis_intervention.help_heading")),
        p(i18n$t("modules.analysis_intervention.help_design")),
        p(i18n$t("modules.analysis_intervention.help_compare")),
        p(i18n$t("modules.intervention_designer.help_designer")),
        p(i18n$t("modules.intervention_designer.help_delay"))
      ),
      i18n = i18n
    )

    # ── CLD validation gate ──────────────────────────────────────────────
    setup_cld_gate(output, project_data_reactive, i18n,
      "modules.analysis_intervention.no_cld_data",
      "modules.analysis_intervention.no_cld_data_hint"
    )

    # ── WS-7a Designer tab ───────────────────────────────────────────────
    intervention_designer_server("designer", project_data_reactive, i18n, event_bus = event_bus)

    # ── Main UI ──────────────────────────────────────────────────────────
    # The form depends only on the node list and response measures. Without
    # this, saving the comparison results into the project re-rendered the
    # form and cleared what the user had typed.
    form_spec <- reactiveVal(NULL)
    observe({
      data <- project_data_reactive()
      spec <- if (is.null(data) || !has_valid_cld(data)) NULL else {
        nodes <- data$data$cld$nodes
        node_names <- nodes$label
        if (is.null(node_names)) node_names <- nodes$id
        responses <- data$data$isa_data$responses
        list(
          node_choices = setNames(nodes$id, node_names),
          response_names = if (!is.null(responses) && nrow(responses) > 0) responses$name else character(0)
        )
      }
      if (!identical(spec, isolate(form_spec()))) form_spec(spec)
    })

    output$main_ui <- renderUI({
      spec <- form_spec()
      if (is.null(spec)) return(NULL)
      node_choices <- spec$node_choices
      response_names <- spec$response_names

      tagList(
        fluidRow(
          # ── Intervention design panel ──
          column(4,
            bs4Card(
              title = tagList(icon("magic"), " ",
                              i18n$t("modules.analysis_intervention.design")),
              width = 12, collapsible = FALSE, status = "primary",

              # Pre-populated from responses or manual
              textInput(
                ns("intervention_name"),
                intervention_info_label(i18n$t("modules.analysis_intervention.name"),
                                        i18n$t("modules.analysis_intervention.tip_name")),
                placeholder = i18n$t("modules.analysis_intervention.name_placeholder")
              ),

              # Quick-select from existing response measures
              if (length(response_names) > 0) {
                selectizeInput(
                  ns("from_response"),
                  i18n$t("modules.analysis_intervention.from_responses"),
                  choices = c(setNames("", ""), response_names),
                  options = list(
                    placeholder = i18n$t("modules.analysis_intervention.select_response"))
                )
              },

              selectizeInput(
                ns("affected_nodes"),
                intervention_info_label(i18n$t("modules.analysis_intervention.affected_nodes"),
                                        i18n$t("modules.analysis_intervention.tip_affected")),
                choices = node_choices, multiple = TRUE,
                options = list(
                  placeholder = i18n$t("modules.analysis_intervention.select_affected"))
              ),

              # Direction and strength of the measure on each affected element
              uiOutput(ns("effects_ui")),

              hr(),

              actionButton(
                ns("add_intervention"),
                tagList(icon("plus"), " ", i18n$t("modules.analysis_intervention.add")),
                class = "btn-success btn-block", style = "margin-bottom: 8px;"
              ),

              actionButton(
                ns("run_analysis"),
                tagList(icon("play"), " ", i18n$t("modules.analysis_intervention.run")),
                class = "btn-primary btn-block"
              )
            ),

            # Saved interventions list
            bs4Card(
              title = tagList(icon("list"), " ",
                              i18n$t("modules.analysis_intervention.saved")),
              width = 12, collapsible = TRUE, status = "secondary",
              uiOutput(ns("interventions_list"))
            )
          ),

          # ── Results panel ──
          column(8,
            uiOutput(ns("results_ui"))
          )
        )
      )
    })

    # ── Effect of the measure on each affected element ───────────────────
    # Input IDs must be distinct for distinct node IDs: plain IDs (A_1, D_3) are
    # used as they are; anything else becomes "x_" + its bytes in hex.
    # After a project change the prefix carries a generation number (eff_dir1_),
    # so a node ID reused by the new project does not inherit old choices.
    effect_input_id <- function(prefix, node_id) {
      gen <- isolate(rv$effect_gen)
      if (gen > 0) prefix <- sub("_$", paste0(gen, "_"), prefix)
      plain <- grepl("^[A-Za-z0-9_]+$", node_id) && !startsWith(node_id, "x_")
      paste0(prefix, if (plain) node_id else
        paste0("x_", paste(sprintf("%02x", as.integer(charToRaw(enc2utf8(node_id)))), collapse = "")))
    }
    EFFECT_WEIGHTS <- c(weak = 0.25, medium = 0.5, strong = 1)   # same scale as links

    output$effects_ui <- renderUI({
      rv$effect_gen   # re-render with fresh inputs after a project change
      spec <- form_spec()
      ids <- input$affected_nodes
      if (is.null(spec) || length(ids) == 0) return(NULL)
      labels <- names(spec$node_choices)[match(ids, spec$node_choices)]
      labels[is.na(labels)] <- ids[is.na(labels)]
      dir_choices <- setNames(c("increase", "decrease"),
                              c(i18n$t("modules.analysis_intervention.increase"),
                                i18n$t("modules.analysis_intervention.decrease")))
      str_choices <- setNames(c("weak", "medium", "strong"),
                              c(i18n$t("common.labels.weak"), i18n$t("common.labels.medium"),
                                i18n$t("common.labels.strong")))
      tagList(
        div(class = "font-weight-bold", style = "margin-bottom: 4px;",
            intervention_info_label(i18n$t("modules.analysis_intervention.effects_heading"),
                                    i18n$t("modules.analysis_intervention.tip_effects"))),
        lapply(seq_along(ids), function(k) {
          d_id <- effect_input_id("eff_dir_", ids[k])
          s_id <- effect_input_id("eff_str_", ids[k])
          lab_d <- sub("{element}", labels[k], i18n$t("modules.analysis_intervention.effect_direction_label"), fixed = TRUE)
          lab_s <- sub("{element}", labels[k], i18n$t("modules.analysis_intervention.effect_strength_label"), fixed = TRUE)
          div(class = "intervention-effect-row",
              tags$small(strong(labels[k]), `aria-hidden` = "true"),
              # stacked: the form column is too narrow for two side by side
              selectInput(ns(d_id), tags$span(class = "sr-only", lab_d), dir_choices, width = "100%",
                          selected = isolate(input[[d_id]]) %||% "increase"),
              selectInput(ns(s_id), tags$span(class = "sr-only", lab_s), str_choices, width = "100%",
                          selected = isolate(input[[s_id]]) %||% "medium"))
        })
      )
    })

    # ── Auto-fill from response measures ─────────────────────────────────
    observeEvent(input$from_response, {
      req(input$from_response, input$from_response != "")
      updateTextInput(session, "intervention_name", value = input$from_response)
    })

    # ── Add intervention ─────────────────────────────────────────────────
    observeEvent(input$add_intervention, {
      name <- trimws(input$intervention_name)
      if (name == "") {
        showNotification(i18n$t("modules.analysis_intervention.name_required"),
                         type = "warning")
        return()
      }
      if (is.null(input$affected_nodes) || length(input$affected_nodes) == 0) {
        showNotification(i18n$t("modules.analysis_intervention.affected_required"),
                         type = "warning")
        return()
      }

      data <- project_data_reactive()
      req(data, has_valid_cld(data))

      # Build from the current CLD (N31: never reuse a matrix from before CLD edits)
      rv$numeric_matrix <- cld_to_numeric_matrix(
        data$data$cld$nodes, data$data$cld$edges, use_labels = TRUE
      )

      # Map IDs to labels; signed effect per affected element (no randomness)
      nodes_df <- data$data$cld$nodes
      affected_labels <- nodes_df$label[match(input$affected_nodes, nodes_df$id)]
      affected_labels <- ifelse(is.na(affected_labels),
                                 input$affected_nodes, affected_labels)
      effects <- vapply(input$affected_nodes, function(id) {
        d <- input[[effect_input_id("eff_dir_", id)]] %||% "increase"
        w <- unname(EFFECT_WEIGHTS[input[[effect_input_id("eff_str_", id)]] %||% "medium"])
        if (length(w) != 1 || is.na(w)) w <- EFFECT_WEIGHTS[["medium"]]
        if (identical(d, "decrease")) -w else w
      }, numeric(1), USE.NAMES = FALSE)
      names(effects) <- affected_labels

      tryCatch({
        # Checked now, so an element missing from the model is reported at Add
        ses_press_intervention(rv$numeric_matrix, effects)

        rv$comparison_results[[name]] <- NULL
        rv$failed_runs <- setdiff(rv$failed_runs, name)
        rv$interventions[[name]] <- list(
          name = name,
          affected_nodes = affected_labels,
          effects = effects,
          timestamp = Sys.time()
        )

        showNotification(
          paste(i18n$t("modules.analysis_intervention.added"), name),
          type = "message"
        )

        # Clear inputs
        updateTextInput(session, "intervention_name", value = "")
      }, error = function(e) {
        showNotification(
          format_user_error(e, i18n = i18n, context_key = "common.messages.context_adding_intervention", show_details = TRUE),
          type = "error"
        )
      })
    })

    # Saved interventions without a comparison result yet (WP3 review #23:
    # "Add" only stores an intervention; nothing said Run Comparison computes it)
    run_hint_ui <- function() {
      # failed ones are already listed in the error box
      pending <- setdiff(names(rv$interventions), c(names(rv$comparison_results), rv$failed_runs))
      if (length(pending) == 0) return(NULL)
      div(class = "alert alert-info intervention-run-hint", style = "padding: 6px 10px; margin: 8px 0;",
          icon("play"), " ",
          sub("{run}", i18n$t("modules.analysis_intervention.run"),
              i18n$t("modules.analysis_intervention.run_hint"), fixed = TRUE),
          " ", tags$strong(paste(pending, collapse = ", ")))
    }

    # ── Interventions list ───────────────────────────────────────────────
    output$interventions_list <- renderUI({
      if (length(rv$interventions) == 0) {
        return(p(class = "text-muted",
          i18n$t("modules.analysis_intervention.no_interventions")))
      }

      tagList(
        run_hint_ui(),
        lapply(names(rv$interventions), function(name) {
          int <- rv$interventions[[name]]
          div(
            class = "d-flex justify-content-between align-items-center",
            style = "padding: 5px 0; border-bottom: 1px solid #eee;",
            tags$span(
              icon("syringe"), " ", strong(name),
              tags$br(),
              tags$small(class = "text-muted",
                length(int$affected_nodes), " ",
                i18n$t("modules.analysis_intervention.nodes_affected"))
            ),
            actionButton(
              ns(paste0("remove_", gsub("[^a-zA-Z0-9]", "_", name))),
              icon("trash"), class = "btn-sm btn-outline-danger",
              # one delegated input carries the intervention name (N34: these
              # buttons had no handler at all)
              onclick = sprintf("Shiny.setInputValue('%s', %s, {priority: 'event'})",
                                ns("remove_intervention"),
                                jsonlite::toJSON(name, auto_unbox = TRUE))
            )
          )
        })
      )
    })

    # ── Remove an intervention (N34) ─────────────────────────────────────
    observeEvent(input$remove_intervention, {
      name <- input$remove_intervention
      req(is.character(name), length(name) == 1, name %in% names(rv$interventions))
      rv$interventions[[name]] <- NULL
      rv$comparison_results[[name]] <- NULL
      if (length(rv$interventions) == 0) rv$analysis_complete <- FALSE
    })

    # ── Run analysis ─────────────────────────────────────────────────────
    observeEvent(input$run_analysis, {
      if (length(rv$interventions) == 0) {
        showNotification(i18n$t("modules.analysis_intervention.add_first"),
                         type = "warning")
        return()
      }

      data <- project_data_reactive()
      req(data, has_valid_cld(data))

      rv$analysis_complete <- FALSE
      rv$error_message <- NULL
      rv$failed_runs <- character(0)
      rv$skip_messages <- character(0)

      # Rebuild the baseline from the current CLD and each intervention from
      # its stored specification, so both reflect CLD edits made since they
      # were added (N31).
      rv$numeric_matrix <- cld_to_numeric_matrix(
        data$data$cld$nodes, data$data$cld$edges, use_labels = TRUE
      )

      n_interventions <- length(rv$interventions)

      withProgress(
        message = i18n$t("modules.analysis_intervention.running"),
        value = 0, {

        for (i in seq_along(rv$interventions)) {
          name <- names(rv$interventions)[i]
          int <- rv$interventions[[name]]
          incProgress(1 / n_interventions,
            detail = paste(i, "/", n_interventions, "-", name))

          # Elements no longer in the model (another template or model was loaded)
          missing <- setdiff(names(int$effects), rownames(rv$numeric_matrix))
          if (length(missing) > 0) {
            rv$comparison_results[[name]] <- NULL
            rv$failed_runs <- c(rv$failed_runs, name)
            msg <- i18n$t("modules.analysis_intervention.skipped_missing_elements")
            msg <- sub("{name}", name, msg, fixed = TRUE)
            msg <- sub("{elements}", paste(missing, collapse = ", "), msg, fixed = TRUE)
            rv$skip_messages <- c(rv$skip_messages, msg)
            next
          }
          tryCatch({
            # Lasting measure: long-run change, computed directly (WP3 #23)
            rv$comparison_results[[name]] <- ses_press_intervention(rv$numeric_matrix, int$effects)
          }, error = function(e) {
            rv$comparison_results[[name]] <- NULL
            rv$error_message <- c(rv$error_message, paste0(name, ": ", conditionMessage(e)))
            rv$failed_runs <- c(rv$failed_runs, name)
          })
        }

        rv$analysis_complete <- TRUE

        # Save to project data
        data$data$analysis$dynamics$interventions <- lapply(
          names(rv$comparison_results), function(name) {
            res <- rv$comparison_results[[name]]
            list(
              name = name,
              method = "press",
              comparison = res$comparison,
              scaled = res$scaled,
              scale_factor = res$scale_factor,
              affected_nodes = rv$interventions[[name]]$affected_nodes,
              effects = as.list(rv$interventions[[name]]$effects),  # list keeps names in JSON
              n_uncertain = res$n_uncertain,
              timestamp = Sys.time()
            )
          }
        )
        data$last_modified <- Sys.time()
        project_data_reactive(data)
      })
    })

    # ── Results UI ───────────────────────────────────────────────────────
    output$results_ui <- renderUI({
      # Failed comparisons used to vanish silently (N34)
      err_ui <- tagList(
        if (length(rv$skip_messages) > 0) {
          div(class = "alert alert-info intervention-skipped",
              lapply(rv$skip_messages, function(m) tags$div(m)))
        },
        if (length(rv$error_message) > 0) {
          div(class = "alert alert-warning",
              tags$strong(i18n$t("common.messages.error")), " ",
              lapply(rv$error_message, function(m) tags$div(m)))
        })
      if (length(rv$skip_messages) == 0 && length(rv$error_message) == 0) err_ui <- NULL
      if (!rv$analysis_complete || length(rv$comparison_results) == 0) {
        if (!is.null(err_ui)) return(err_ui)
        return(div(
          style = "text-align: center; padding: 60px; color: #999;",
          icon("syringe", class = "fa-3x"), tags$br(), tags$br(),
          p(i18n$t("modules.analysis_intervention.click_to_start"))
        ))
      }

      tabs <- list()

      # One tab per intervention
      for (name in names(rv$comparison_results)) {
        comp <- rv$comparison_results[[name]]
        if (is.null(comp)) next

        local_name <- name  # capture for closure
        tabs <- c(tabs, list(
          tabPanel(
            title = local_name,
            tags$div(style = "padding: 15px;",
              h5(icon("syringe"), " ", local_name),
              p(class = "text-muted", i18n$t("modules.analysis_intervention.result_explainer")),
              if (isTRUE(comp$scaled)) {
                div(class = "alert alert-secondary intervention-scaled-note", style = "padding: 6px 10px;",
                    icon("info-circle"), " ",
                    sub("{factor}", format(signif(comp$scale_factor, 2)),
                        i18n$t("modules.analysis_intervention.scaled_note"), fixed = TRUE))
              },
              shinycssloaders::withSpinner(
                plotly::plotlyOutput(ns(paste0("comp_plot_", gsub("[^a-zA-Z0-9]", "_", local_name))),
                                     height = PLOT_HEIGHT_MD)
              ),
              hr(),
              DT::DTOutput(ns(paste0("comp_table_", gsub("[^a-zA-Z0-9]", "_", local_name))))
            )
          )
        ))
      }

      # Summary comparison tab
      if (length(rv$comparison_results) > 1) {
        tabs <- c(list(
          tabPanel(
            title = tagList(icon("chart-bar"), " ",
                            i18n$t("modules.analysis_intervention.comparison")),
            tags$div(style = "padding: 15px;",
              shinycssloaders::withSpinner(
                plotly::plotlyOutput(ns("multi_comparison_plot"), height = PLOT_HEIGHT_LG)
              )
            )
          )
        ), tabs)
      }

      tagList(
        err_ui,  # failed interventions stay explained next to successful ones
        run_hint_ui(),
        do.call(tabsetPanel, c(list(id = ns("results_tabs"), type = "pills"), tabs))
      )
    })

    # ── Dynamic comparison plot and table renderers ──────────────────────
    observe({
      for (name in names(rv$comparison_results)) {
        local({
          local_name <- name
          comp <- rv$comparison_results[[local_name]]
          if (is.null(comp)) return()

          safe_id <- gsub("[^a-zA-Z0-9]", "_", local_name)

          output[[paste0("comp_plot_", safe_id)]] <- plotly::renderPlotly({
            df <- comp$comparison
            colours <- unname(c(increase = "#2e86c1", decrease = "#c0392b",
                                uncertain = "#e67e22", none = "#bdc3c7")[df$direction])
            plotly::plot_ly(x = df$node, y = df$change, type = "bar", name = local_name,
                            marker = list(color = colours)) %>%
              plotly::layout(
                title = paste(i18n$t("modules.analysis_intervention.comparison_title"),
                              local_name),
                xaxis = list(title = "", tickangle = -45),
                yaxis = list(title = i18n$t("modules.analysis_intervention.change_axis")),
                showlegend = FALSE
              )
          })

          output[[paste0("comp_table_", safe_id)]] <- DT::renderDT({
            df <- comp$comparison
            dir_labels <- c(increase = i18n$t("modules.analysis_intervention.increase"),
                            decrease = i18n$t("modules.analysis_intervention.decrease"),
                            none = i18n$t("modules.analysis_intervention.no_change"),
                            uncertain = i18n$t("modules.analysis_intervention.depends_on_strengths"))
            out <- data.frame(df$node, signif(df$change, 3), unname(dir_labels[df$direction]),
                              stringsAsFactors = FALSE)
            names(out) <- c(i18n$t("modules.analysis_intervention.col_element"),
                            i18n$t("modules.analysis_intervention.col_change"),
                            i18n$t("modules.analysis_intervention.col_direction"))
            DT::datatable(out, options = list(pageLength = 20, scrollX = TRUE),
                          rownames = FALSE)
          })
        })
      }
    })

    # ── Multi-intervention comparison ────────────────────────────────────
    output$multi_comparison_plot <- plotly::renderPlotly({
      req(length(rv$comparison_results) > 1)

      p <- plotly::plot_ly()

      for (name in names(rv$comparison_results)) {
        comp <- rv$comparison_results[[name]]
        if (is.null(comp)) next
        p <- plotly::add_trace(p, x = comp$comparison$node, y = comp$comparison$change,
                                type = "bar", name = name)
      }

      p %>% plotly::layout(
        title = i18n$t("modules.analysis_intervention.multi_comparison_title"),
        xaxis = list(title = "", tickangle = -45),
        yaxis = list(title = i18n$t("modules.analysis_intervention.change_axis")),
        barmode = "group"
      )
    })

  })
}
