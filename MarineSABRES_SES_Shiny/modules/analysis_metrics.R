# =============================================================================
# MODULE: Network Metrics Analysis
# File: modules/analysis_metrics.R
# =============================================================================
#
# Purpose:
#   Calculates and visualizes centrality metrics for CLD networks including
#   degree, betweenness, closeness, eigenvector centrality, and PageRank.
#
# Dependencies:
#   - igraph (loaded in global.R)
#   - functions/network_analysis.R
#
# Exports:
#   - analysis_metrics_ui(id, i18n)
#   - analysis_metrics_server(id, project_data_reactive, i18n, event_bus = NULL)
#
# =============================================================================

# =============================================================================
# UI FUNCTION
# =============================================================================

#' Bars in the metrics table showing each score against the others in the
#' same network: the scores have no fixed "high" cut-off (feedback P47).
#' Columns whose values are all equal (e.g. all 0) get no bar.
metric_color_bars <- function(dt, df,
                              cols = c("Degree", "Betweenness", "Closeness", "Eigenvector", "PageRank")) {
  for (col in intersect(cols, names(df))) {
    v <- suppressWarnings(as.numeric(df[[col]]))
    if (length(v) == 0 || all(is.na(v)) || diff(range(v, na.rm = TRUE)) == 0) next
    dt <- DT::formatStyle(dt, col,
                          background = DT::styleColorBar(v, "lightblue"),
                          backgroundSize = "100% 90%",
                          backgroundRepeat = "no-repeat",
                          backgroundPosition = "center")
  }
  dt
}

#' Interpretation guide tab of the network metrics page: what each metric
#' means and, for each centrality score, its range (feedback P47).
#' @param i18n translator with $t()
metrics_guide_panel <- function(i18n) {
  tabPanel(
    title = tagList(icon("question-circle"), paste(" ", i18n$t("modules.analysis.common.guide"))),
    br(),
    h4(i18n$t("modules.analysis.network.understanding_centrality_metrics")),

    wellPanel(
      h5(icon("info-circle"), paste(" ", i18n$t("modules.analysis.network.network_level_metrics"))),
      tags$dl(
        tags$dt(i18n$t("modules.analysis.network.network_density")),
        tags$dd(i18n$t("modules.analysis.proportion_of_actual_connections_to_possible_conne")),

        tags$dt(i18n$t("modules.analysis.network.network_diameter")),
        tags$dd(i18n$t("modules.analysis.longest_shortest_path_between_any_two_nodes_indica")),

        tags$dt(i18n$t("modules.analysis.common.average_path_length")),
        tags$dd(i18n$t("modules.analysis.average_steps_needed_to_reach_any_node_from_any_ot"))
      )
    ),

    wellPanel(
      h5(icon("users"), paste(" ", i18n$t("modules.analysis.network.node_centrality_metrics"))),
      tags$dl(
        tags$dt(i18n$t("modules.analysis.common.degree_centrality")),
        tags$dd(i18n$t("modules.analysis.number_of_direct_connections_high_degree_well_conn"),
            tags$br(), tags$small(class = "text-muted", i18n$t("modules.analysis.metrics.range_degree"))),

        tags$dt(i18n$t("modules.analysis.common.betweenness_centrality")),
        tags$dd(i18n$t("modules.analysis.how_often_a_node_lies_on_shortest_paths_between_ot"),
            tags$br(), tags$small(class = "text-muted", i18n$t("modules.analysis.metrics.range_betweenness"))),

        tags$dt(i18n$t("modules.analysis.common.closeness_centrality")),
        tags$dd(i18n$t("modules.analysis.how_close_a_node_is_to_all_other_nodes_high_closen"),
            tags$br(), tags$small(class = "text-muted", i18n$t("modules.analysis.metrics.range_closeness"))),

        tags$dt(i18n$t("modules.analysis.common.eigenvector_centrality")),
        tags$dd(i18n$t("modules.analysis.importance_based_on_connections_to_other_important"),
            tags$br(), tags$small(class = "text-muted", i18n$t("modules.analysis.metrics.range_eigenvector"))),

        tags$dt(i18n$t("modules.analysis.common.pagerank")),
        tags$dd(i18n$t("modules.analysis.metrics.pagerank_description"),
            tags$br(), tags$small(class = "text-muted", i18n$t("modules.analysis.metrics.range_pagerank")))
      ),
      p(class = "text-muted", icon("balance-scale"), i18n$t("modules.analysis.metrics.range_relative"))
    ),

    wellPanel(
      h5(icon("lightbulb"), paste(" ", i18n$t("modules.analysis.common.practical_applications"))),
      tags$ul(
        tags$li(strong(i18n$t("modules.analysis.common.high_degree")), paste(" ", i18n$t("modules.analysis.common.target_for_broad_interventions"))),
        tags$li(strong(i18n$t("modules.analysis.common.high_betweenness")), paste(" ", i18n$t("modules.analysis.leverage.leverage_points_for_system_change"))),
        tags$li(strong(i18n$t("modules.analysis.common.high_closeness")), paste(" ", i18n$t("modules.analysis.common.efficient_information_spreaders"))),
        tags$li(strong(i18n$t("modules.analysis.common.high_pagerank")), paste(" ", i18n$t("modules.analysis.common.most_influential_system_components")))
      )
    )
  )
}

#' Network Metrics Analysis UI
#'
#' @param id Character. Module namespace ID
#' @param i18n Translator object for internationalization
#' @return A Shiny UI element
#' @export
analysis_metrics_ui <- function(id, i18n) {
  ns <- NS(id)

  fluidPage(
    uiOutput(ns("module_header")),

    # Check if CLD exists
    uiOutput(ns("cld_check_ui")),

    # Main metrics interface (shown only if CLD exists)
    uiOutput(ns("metrics_main_ui"))
  )
}

analysis_metrics_server <- function(id, project_data_reactive, i18n, event_bus = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Reactive values for metrics
    metrics_rv <- reactiveValues(
      calculated_metrics = NULL,
      node_metrics_df = NULL
    )

    # Listen for ISA changes via event bus to flag stale results
    observe({
      req(!is.null(event_bus))
      event_bus$on_isa_change()
      if (!is.null(isolate(metrics_rv$calculated_metrics))) {
        showNotification(
          i18n$t("modules.analysis.common.data_changed_rerun"),
          type = "warning",
          duration = 5,
          id = ns("stale_data")
        )
      }
    })

    # === REACTIVE MODULE HEADER ===
    output$module_header <- renderUI({
      tagList(
        h2(icon("chart-line"), " ", i18n$t("modules.analysis.network.network_metrics_analysis")),
        p(i18n$t("modules.analysis.calculate_and_visualize_centrality_metrics_to_iden"))
      )
    })

    # Check if CLD data exists
    output$cld_check_ui <- renderUI({
      req(project_data_reactive())

      data <- project_data_reactive()

      if (is.null(data) || !has_valid_cld(data)) {
        div(
          class = "alert alert-warning",
          icon("exclamation-triangle"), " ",
          strong(i18n$t("modules.analysis.common.no_cld_data_found")),
          p(i18n$t("modules.analysis.network.please_generate_a_cld_network_first_using"), style = "margin-top: 10px;"),
          tags$ol(
            tags$li(i18n$t("modules.analysis.metrics.complete_ses_first")),
            tags$li(i18n$t("modules.analysis.metrics.generate_cld_first")),
            tags$li(i18n$t("modules.analysis.network.return_here_to_analyze_network_metrics"))
          )
        )
      } else {
        NULL  # CLD exists, show main UI
      }
    })

    # Main metrics UI
    output$metrics_main_ui <- renderUI({
      req(project_data_reactive())

      data <- project_data_reactive()
      if (is.null(data) || !has_valid_cld(data)) {
        return(NULL)
      }

      tagList(
        fluidRow(
          column(12,
            actionButton(ns("calculate_metrics"),
                        i18n$t("modules.analysis.network.calculate_network_metrics"),
                        icon = icon("calculator"),
                        class = "btn-primary btn-lg")
          )
        ),

        hr(),

        # Results section (shown after calculation)
        uiOutput(ns("metrics_results_ui"))
      )
    })

    # Calculate metrics
    observeEvent(input$calculate_metrics, {
      # Cache reactive value once to avoid race conditions
      data <- project_data_reactive()
      req(data, data$data, data$data$cld, data$data$cld$nodes, data$data$cld$edges)

      tryCatch({
        nodes <- data$data$cld$nodes
        edges <- data$data$cld$edges

        # Calculate metrics
        metrics <- calculate_network_metrics(nodes, edges)

        # Store results
        metrics_rv$calculated_metrics <- metrics

        # Create node-level metrics dataframe
        node_metrics_df <- data.frame(
          ID = nodes$id,
          Label = nodes$label,
          Type = nodes$group,
          Degree = metrics$degree,
          InDegree = metrics$indegree,
          OutDegree = metrics$outdegree,
          Betweenness = round(metrics$betweenness, 2),
          Closeness = round(metrics$closeness, 4),
          Eigenvector = round(metrics$eigenvector, 4),
          PageRank = round(metrics$pagerank, 4)
          
        )

        metrics_rv$node_metrics_df <- node_metrics_df

        showNotification(
          i18n$t("modules.analysis.network.network_metrics_calculated_successfully"),
          type = "message",
          duration = 3
        )

      }, error = function(e) {
        showNotification(
          format_user_error(e, i18n = i18n, context_key = "common.messages.context_calculating_network_metrics"),
          type = "error",
          duration = 10
        )
      })
    })

    # Metrics results UI
    output$metrics_results_ui <- safe_renderUI({
      req(metrics_rv$calculated_metrics)

      metrics <- metrics_rv$calculated_metrics

      tagList(
        # Network-level metrics
        fluidRow(
          column(12,
            h3(icon("network-wired"), paste(" ", i18n$t("modules.analysis.network.network_summary")))
          )
        ),

        fluidRow(
          bs4ValueBox(
            value = metrics$nodes,
            subtitle = i18n$t("modules.analysis.common.total_nodes"),
            icon = icon("circle"),
            color = "primary",
            width = 3
          ),
          bs4ValueBox(
            value = metrics$edges,
            subtitle = i18n$t("modules.analysis.common.total_edges"),
            icon = icon("arrow-right"),
            color = "success",
            width = 3
          ),
          bs4ValueBox(
            value = round(metrics$density, 3),
            subtitle = i18n$t("modules.analysis.network.network_density"),
            icon = icon("project-diagram"),
            color = "secondary",
            width = 3
          ),
          bs4ValueBox(
            value = metrics$diameter,
            subtitle = i18n$t("modules.analysis.network.network_diameter"),
            icon = icon("arrows-alt"),
            color = "orange",
            width = 3
          )
        ),

        fluidRow(
          column(6,
            wellPanel(
              h5(icon("info-circle"), paste(" ", i18n$t("modules.analysis.common.average_path_length"))),
              h3(round(metrics$avg_path_length, 2)),
              p(class = "text-muted", i18n$t("modules.analysis.common.average_shortest_path_between_any_two_nodes"))
            )
          ),
          column(6,
            wellPanel(
              h5(icon("percentage"), paste(" ", i18n$t("modules.analysis.network.network_connectivity"))),
              h3(paste0(round(metrics$density * 100, 1), "%")),
              p(class = "text-muted", i18n$t("modules.analysis.common.percentage_of_possible_connections_that_exist"))
            )
          )
        ),

        hr(),

        # Node-level metrics
        fluidRow(
          column(12,
            h3(icon("users"), paste(" ", i18n$t("modules.analysis.network.node_level_centrality_metrics")))
          )
        ),

        fluidRow(
          column(12,
            tabsetPanel(
              id = ns("metrics_tabs"),

              # Metrics Table
              tabPanel(
                title = tagList(icon("table"), paste(" ", i18n$t("modules.analysis.network.all_metrics"))),
                br(),
                DTOutput(ns("metrics_table")),
                br(),
                downloadButton(ns("download_metrics"),
                              i18n$t("modules.analysis.network.download_network_metrics"),
                              class = "btn-success")
              ),

              # Visualizations
              tabPanel(
                title = tagList(icon("chart-bar"), paste(" ", i18n$t("modules.analysis.common.visualizations"))),
                br(),
                fluidRow(
                  column(6,
                    selectInput(ns("viz_metric"),
                               i18n$t("modules.analysis.network.select_metric"),
                               choices = setNames(
                                 c("Degree", "Betweenness", "Closeness", "Eigenvector", "PageRank"),
                                 c(i18n$t("modules.analysis.common.degree_centrality"),
                                   i18n$t("modules.analysis.common.betweenness_centrality"),
                                   i18n$t("modules.analysis.common.closeness_centrality"),
                                   i18n$t("modules.analysis.common.eigenvector_centrality"),
                                   i18n$t("modules.analysis.common.pagerank"))),
                               selected = "Degree")
                  ),
                  column(6,
                    numericInput(ns("top_n_nodes"),
                                i18n$t("modules.analysis.common.top_n_nodes"),
                                value = 10,
                                min = 5,
                                max = 50,
                                step = 5)
                  )
                ),
                fluidRow(
                  column(12,
                    plotOutput(ns("metrics_barplot"), height = PLOT_HEIGHT_LG)
                  )
                ),
                div(
                  style = "margin: 10px 0;",
                  downloadButton(ns("download_barplot_png"),
                                i18n$t("modules.analysis.network.btn_download_barplot"),
                                class = "btn-sm btn-outline-primary")
                ),
                hr(),
                fluidRow(
                  column(6,
                    wellPanel(
                      h5(i18n$t("modules.analysis.common.comparison_plot_degree_vs_betweenness")),
                      plotOutput(ns("metrics_comparison"), height = PLOT_HEIGHT_MD),
                      downloadButton(ns("download_comparison_png"),
                                    i18n$t("modules.analysis.network.btn_download_comparison"),
                                    class = "btn-sm btn-outline-primary", style = "margin-top: 8px;")
                    )
                  ),
                  column(6,
                    wellPanel(
                      h5(i18n$t("modules.analysis.common.distribution_histogram")),
                      plotOutput(ns("metrics_histogram"), height = PLOT_HEIGHT_MD),
                      downloadButton(ns("download_histogram_png"),
                                    i18n$t("modules.analysis.network.btn_download_histogram"),
                                    class = "btn-sm btn-outline-primary", style = "margin-top: 8px;")
                    )
                  )
                )
              ),

              # Key Nodes
              tabPanel(
                title = tagList(icon("star"), paste(" ", i18n$t("modules.analysis.common.key_nodes"))),
                br(),
                h4(i18n$t("modules.analysis.network.most_important_nodes_by_different_metrics")),
                fluidRow(
                  column(6,
                    wellPanel(
                      h5(icon("arrows-alt-h"), paste(" ", i18n$t("modules.analysis.common.top_5_nodes_by_degree"))),
                      p(class = "text-muted", i18n$t("modules.analysis.network.most_connected_nodes_in_the_network")),
                      tableOutput(ns("top_degree"))
                    )
                  ),
                  column(6,
                    wellPanel(
                      h5(icon("route"), paste(" ", i18n$t("modules.analysis.common.top_5_nodes_by_betweenness"))),
                      p(class = "text-muted", i18n$t("modules.analysis.common.critical_bridge_nodes_connecting_different_parts")),
                      tableOutput(ns("top_betweenness"))
                    )
                  )
                ),
                fluidRow(
                  column(6,
                    wellPanel(
                      h5(icon("compress-arrows-alt"), paste(" ", i18n$t("modules.analysis.common.top_5_nodes_by_closeness"))),
                      p(class = "text-muted", i18n$t("modules.analysis.common.most_central_nodes_with_shortest_paths_to_others")),
                      tableOutput(ns("top_closeness"))
                    )
                  ),
                  column(6,
                    wellPanel(
                      h5(icon("crown"), paste(" ", i18n$t("modules.analysis.common.top_5_nodes_by_pagerank"))),
                      p(class = "text-muted", i18n$t("modules.analysis.common.most_influential_nodes_based_on_incoming_connections")),
                      tableOutput(ns("top_pagerank"))
                    )
                  )
                )
              ),

              # Interpretation Guide
              metrics_guide_panel(i18n)
            )
          )
        )
      )
    })

    # Metrics table
    output$metrics_table <- safe_renderDT({
      req(metrics_rv$node_metrics_df)

      datatable(
        metrics_rv$node_metrics_df,
        options = list(
          pageLength = 15,
          scrollX = TRUE,
          order = list(list(3, 'desc'))
        ),
        rownames = FALSE,
        filter = 'top'
      ) %>%
        metric_color_bars(metrics_rv$node_metrics_df)
    })

    # Metrics bar plot
    output$metrics_barplot <- safe_renderPlot({
      req(metrics_rv$node_metrics_df, input$viz_metric, input$top_n_nodes)

      df <- metrics_rv$node_metrics_df
      metric_col <- input$viz_metric
      top_n <- min(input$top_n_nodes, nrow(df))

      # Get top N nodes by selected metric
      df_sorted <- df[order(-df[[metric_col]]), ][1:top_n, ]

      # Create bar plot
      par(mar = c(5, 12, 4, 2))
      barplot(
        rev(df_sorted[[metric_col]]),
        names.arg = rev(df_sorted$Label),
        horiz = TRUE,
        las = 1,
        col = colorRampPalette(c("#3498db", "#e74c3c"))(top_n),
        main = i18n$t("modules.analysis.network.bar_plot_top_nodes_by_selected_metric"),
        xlab = metric_col,
        cex.names = 0.8
      )
    })

    # Metrics comparison plot
    output$metrics_comparison <- safe_renderPlot({
      req(metrics_rv$node_metrics_df)

      df <- metrics_rv$node_metrics_df

      # Normalize metrics to 0-1 scale for comparison
      df_norm <- df
      df_norm$Degree_norm <- df$Degree / max(df$Degree)
      df_norm$Betweenness_norm <- df$Betweenness / max(df$Betweenness)
      df_norm$PageRank_norm <- df$PageRank / max(df$PageRank)

      # Get top 10 by degree
      top10 <- df_norm[order(-df_norm$Degree), ][1:min(10, nrow(df_norm)), ]

      # Create comparison plot
      plot(top10$Degree_norm, top10$Betweenness_norm,
           xlim = c(0, 1), ylim = c(0, 1),
           xlab = i18n$t("modules.analysis.common.degree_centrality"),
           ylab = i18n$t("modules.analysis.common.betweenness_centrality"),
           main = i18n$t("modules.analysis.common.comparison_plot_degree_vs_betweenness"),
           pch = 19,
           cex = top10$PageRank_norm * 3 + 0.5,
           col = adjustcolor("#3498db", alpha = 0.6))

      text(top10$Degree_norm, top10$Betweenness_norm,
           labels = top10$Label,
           pos = 3,
           cex = 0.7)

      legend("topright",
             legend = i18n$t("modules.analysis.common.bubble_size_represents_pagerank"),
             bty = "n",
             cex = 0.8)

      abline(h = 0.5, v = 0.5, col = "gray", lty = 2)
    })

    # Metrics histogram
    output$metrics_histogram <- safe_renderPlot({
      req(metrics_rv$node_metrics_df, input$viz_metric)

      df <- metrics_rv$node_metrics_df
      metric_col <- input$viz_metric
      values <- df[[metric_col]]

      hist(values,
           breaks = 20,
           col = "#3498db",
           border = "white",
           main = i18n$t("modules.analysis.common.distribution_histogram"),
           xlab = metric_col,
           ylab = i18n$t("modules.analysis.common.frequency"))

      abline(v = mean(values), col = "red", lwd = 2, lty = 2)
      abline(v = median(values), col = "darkgreen", lwd = 2, lty = 2)

      legend("topright",
             legend = c(i18n$t("modules.analysis.common.mean"), i18n$t("modules.analysis.common.median")),
             col = c("red", "darkgreen"),
             lty = 2,
             lwd = 2)
    })

    # Top nodes tables
    output$top_degree <- safe_renderTable({
      req(metrics_rv$node_metrics_df)
      df <- metrics_rv$node_metrics_df[order(-metrics_rv$node_metrics_df$Degree), ][1:5, c("Label", "Type", "Degree")]
      df
    })

    output$top_betweenness <- safe_renderTable({
      req(metrics_rv$node_metrics_df)
      df <- metrics_rv$node_metrics_df[order(-metrics_rv$node_metrics_df$Betweenness), ][1:5, c("Label", "Type", "Betweenness")]
      df
    })

    output$top_closeness <- safe_renderTable({
      req(metrics_rv$node_metrics_df)
      df <- metrics_rv$node_metrics_df[order(-metrics_rv$node_metrics_df$Closeness), ][1:5, c("Label", "Type", "Closeness")]
      df
    })

    output$top_pagerank <- safe_renderTable({
      req(metrics_rv$node_metrics_df)
      df <- metrics_rv$node_metrics_df[order(-metrics_rv$node_metrics_df$PageRank), ][1:5, c("Label", "Type", "PageRank")]
      df
    })

    # Download handler
    output$download_metrics <- downloadHandler(
      filename = function() {
        generate_export_filename("Network_Metrics", ".xlsx")
      },
      content = function(file) {
        req(metrics_rv$node_metrics_df, metrics_rv$calculated_metrics)

        wb <- createWorkbook()

        # Add node-level metrics sheet
        addWorksheet(wb, "Node_Metrics")
        writeData(wb, "Node_Metrics", metrics_rv$node_metrics_df)

        # Add network-level metrics sheet
        network_metrics_df <- data.frame(
          Metric = c("Nodes", "Edges", "Density", "Diameter", "Avg Path Length"),
          Value = c(
            metrics_rv$calculated_metrics$nodes,
            metrics_rv$calculated_metrics$edges,
            round(metrics_rv$calculated_metrics$density, 4),
            metrics_rv$calculated_metrics$diameter,
            round(metrics_rv$calculated_metrics$avg_path_length, 4)
          )
        )
        addWorksheet(wb, "Network_Metrics")
        writeData(wb, "Network_Metrics", network_metrics_df)

        saveWorkbook(wb, file, overwrite = TRUE)
      }
    )

    # Download bar plot as PNG
    output$download_barplot_png <- downloadHandler(
      filename = function() {
        generate_export_filename("Network_Metrics_Barplot", ".png")
      },
      content = function(file) {
        req(metrics_rv$node_metrics_df, input$viz_metric, input$top_n_nodes)

        df <- metrics_rv$node_metrics_df
        metric_col <- input$viz_metric
        top_n <- min(input$top_n_nodes, nrow(df))
        df_sorted <- df[order(-df[[metric_col]]), ][1:top_n, ]

        png(file, width = 1000, height = max(600, top_n * 40), res = 150)
        par(mar = c(5, 12, 4, 2))
        barplot(
          rev(df_sorted[[metric_col]]),
          names.arg = rev(df_sorted$Label),
          horiz = TRUE,
          las = 1,
          col = colorRampPalette(c("#3498db", "#e74c3c"))(top_n),
          main = paste("Top", top_n, "Nodes by", metric_col),
          xlab = metric_col,
          cex.names = 0.8
        )
        dev.off()
      }
    )

    # Download comparison plot as PNG
    output$download_comparison_png <- downloadHandler(
      filename = function() {
        generate_export_filename("Network_Metrics_Comparison", ".png")
      },
      content = function(file) {
        req(metrics_rv$node_metrics_df)

        df <- metrics_rv$node_metrics_df
        df_norm <- df
        df_norm$Degree_norm <- df$Degree / max(df$Degree)
        df_norm$Betweenness_norm <- df$Betweenness / max(df$Betweenness)
        df_norm$PageRank_norm <- df$PageRank / max(df$PageRank)
        top10 <- df_norm[order(-df_norm$Degree), ][1:min(10, nrow(df_norm)), ]

        png(file, width = 800, height = 600, res = 150)
        plot(top10$Degree_norm, top10$Betweenness_norm,
             xlim = c(0, 1), ylim = c(0, 1),
             xlab = "Degree Centrality",
             ylab = "Betweenness Centrality",
             main = "Degree vs Betweenness Centrality",
             pch = 19,
             cex = top10$PageRank_norm * 3 + 0.5,
             col = adjustcolor("#3498db", alpha = 0.6))
        text(top10$Degree_norm, top10$Betweenness_norm,
             labels = top10$Label, pos = 3, cex = 0.7)
        legend("topright", legend = "Bubble size = PageRank", bty = "n", cex = 0.8)
        abline(h = 0.5, v = 0.5, col = "gray", lty = 2)
        dev.off()
      }
    )

    # Download histogram as PNG
    output$download_histogram_png <- downloadHandler(
      filename = function() {
        generate_export_filename("Network_Metrics_Distribution", ".png")
      },
      content = function(file) {
        req(metrics_rv$node_metrics_df, input$viz_metric)

        df <- metrics_rv$node_metrics_df
        metric_col <- input$viz_metric
        values <- df[[metric_col]]

        png(file, width = 800, height = 600, res = 150)
        hist(values,
             breaks = 20,
             col = "#3498db",
             border = "white",
             main = paste("Distribution of", metric_col),
             xlab = metric_col,
             ylab = "Frequency")
        abline(v = mean(values), col = "red", lwd = 2, lty = 2)
        abline(v = median(values), col = "darkgreen", lwd = 2, lty = 2)
        legend("topright",
               legend = c("Mean", "Median"),
               col = c("red", "darkgreen"),
               lty = 2, lwd = 2)
        dev.off()
      }
    )

  })
}
