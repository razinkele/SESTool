# modules/ai_isa/step_navigation.R
# AI ISA Assistant - Step Navigation
# Purpose: Handle forward and backward navigation through the DAPSI(W)R(M) wizard
#
# Extracted from ai_isa_assistant_module.R for better maintainability
# Dependencies: shinyjs (for runJs scroll), connection_generator.R (for generate_connections)

#' Which elements the connections were suggested from
#'
#' A key of every element name per DAPSIWRM category. Coming back to the
#' connection review with the same key reuses the suggested connections and the
#' review so far; a different key means a fresh review (D6.2 issue 16).
#'
#' @param elements rv$elements (named list of categories, each a list of elements)
#' @return Character vector, one entry per category
ai_isa_elements_key <- function(elements) {
  if (is.null(elements) || length(elements) == 0) return(character(0))
  cats <- sort(names(elements))
  vapply(cats, function(cat) {
    els <- elements[[cat]]
    nms <- if (is.list(els)) vapply(els, function(e) as.character(e$name %||% ""), "") else character(0)
    paste0(cat, ":", paste(nms, collapse = "\u001f"))
  }, character(1), USE.NAMES = FALSE)
}

# One key per connection: category and element name at both ends
ai_isa_conn_key <- function(cn) {
  paste(cn$from_type %||% cn$from_category %||% "", cn$from_name %||% cn$from %||% "",
        cn$to_type %||% cn$to_category %||% "", cn$to_name %||% cn$to %||% "", sep = "|")
}

#' The approved connections that survive a change of the element set
#'
#' Approvals are positions in the suggested list. When the elements change and
#' the list is suggested again, the approved connections whose two elements
#' are still there are carried over by name (re-pointed at their elements'
#' new positions), so no approval can land on a different connection and no
#' approved link is dropped from the project on the next Save.
carry_approved_connections <- function(suggested, approved, elements) {
  names_of <- function(cat) vapply(elements[[cat]] %||% list(),
                                   function(x) as.character(x$name %||% "")[1], character(1))
  idx <- as.integer(unlist(approved))
  idx <- idx[idx >= 1 & idx <= length(suggested)]
  kept <- list(); seen <- character(0)
  for (cn in suggested[idx]) {
    cn$from_type <- cn$from_type %||% cn$from_category
    cn$to_type   <- cn$to_type %||% cn$to_category
    cn$from_name <- cn$from_name %||% cn$from
    cn$to_name   <- cn$to_name %||% cn$to
    if (is.null(cn$from_type) || is.null(cn$to_type) ||
        !((cn$from_name %||% "") %in% names_of(cn$from_type)) ||
        !((cn$to_name %||% "") %in% names_of(cn$to_type))) next
    k <- ai_isa_conn_key(cn)
    if (k %in% seen) next
    kept <- c(kept, list(cn)); seen <- c(seen, k)
  }
  reindex_connections(kept, elements)
}

#' Setup Step Navigation Functions
#'
#' Creates and returns move_to_next_step and move_to_previous_step closures
#' that are bound to the module's reactive context.
#'
#' @param rv Reactive values containing AI ISA state
#' @param session Shiny session object
#' @param i18n i18n translator object
#' @param QUESTION_FLOW Question flow definition list
#'
#' @return List with two functions: move_to_next_step, move_to_previous_step
setup_step_navigation <- function(rv, session, i18n, QUESTION_FLOW) {

  # Move to previous step (Back button functionality)
  move_to_previous_step <- function() {
    # Check if we can move backward
    if (rv$current_step > 0) {
      rv$current_step <- rv$current_step - 1
      # An open "Other" text box hides the step's buttons (including Back)
      rv$show_text_input <- FALSE

      # Get the previous step info
      prev_step <- QUESTION_FLOW[[rv$current_step + 1]]

      # Add AI message indicating we're going back
      rv$conversation <- c(rv$conversation, list(
        list(type = "ai",
             message = paste0(i18n$t("modules.isa.ai_assistant.go_back_to_previous_step"), ": ", prev_step$title),
             timestamp = Sys.time())
      ))

      # Re-ask the previous question
      rv$conversation <- c(rv$conversation, list(
        list(type = "ai", message = prev_step$question, timestamp = Sys.time())
      ))

      # Force UI re-render
      rv$render_counter <- (rv$render_counter %||% 0) + 1

      # Scroll to bottom
      shinyjs::runjs(sprintf("document.getElementById('%s').scrollTop = document.getElementById('%s').scrollHeight",
                            session$ns("chat_container"), session$ns("chat_container")))
    }
  }

  # Move to next step
  move_to_next_step <- function() {
    # Check if we can move forward before incrementing
    if (rv$current_step < length(QUESTION_FLOW)) {
      rv$current_step <- rv$current_step + 1
    }

    if (rv$current_step < length(QUESTION_FLOW)) {
      # Add next question
      next_step <- QUESTION_FLOW[[rv$current_step + 1]]

      # If moving to connection review step, generate connections first
      if (next_step$type == "connection_review") {
        # Check if we have any elements
        total_elements <- sum(
          length(rv$elements$drivers),
          length(rv$elements$activities),
          length(rv$elements$pressures),
          length(rv$elements$states),
          length(rv$elements$impacts),
          length(rv$elements$welfare),
          length(rv$elements$responses)
        )

        elements_key <- ai_isa_elements_key(rv$elements)
        unchanged <- length(rv$suggested_connections) > 0 &&
          identical(elements_key, rv$connections_elements_key)

        if (unchanged) {
          # Back from the review and forward again with the same elements:
          # keep the connections, their amendments and the approvals.
          message <- paste0(next_step$question, " ",
                            sprintf(i18n$t("modules.isa.ai_assistant.connections_kept_count"),
                                    length(rv$suggested_connections)))
        } else if (total_elements == 0) {
          # No elements - show helpful message
          message <- paste0(
            i18n$t("modules.isa.ai_assistant.no_elements_yet"), " ",
            i18n$t("modules.isa.to_create_connections_you_need_to_add_at_least_som"), " ",
            i18n$t("modules.isa.please_go_back_through_the_previous_steps_and_add_")
          )
        } else {
          # A new set of connections: approvals are positions in the
          # suggested list, so they are not reused as positions. The approved
          # connections whose elements are still there are carried over by
          # name, first in the new list and still approved; the rest is
          # suggested afresh (the review panel starts a fresh review).
          had_review <- length(rv$approved_connections) > 0
          kept <- carry_approved_connections(rv$suggested_connections, rv$approved_connections, rv$elements)
          rv$approved_connections <- list()
          rv$connections_elements_key <- elements_key
          if (had_review) {
            showNotification(
              if (length(kept)) sprintf(i18n$t("modules.isa.ai_assistant.connections_regenerated_kept_count"), length(kept))
              else i18n$t("modules.isa.ai_assistant.connections_regenerated_after_change"),
              type = "warning", duration = 8)
          }

          # Generate connections with progress indicator
          conn_count <- 0
          too_many <- FALSE
          withProgress(message = i18n$t("modules.isa.ai_assistant.analyzing_your_elements_and_generating_connections"),
                      value = 0, {
            incProgress(0.3, detail = i18n$t("modules.isa.ai_assistant.this_may_take_a_moment"))

            # Generate connections (from connection_generator.R)
            debug_log("[AI ISA] About to call generate_connections()...\n")
            all_connections <- generate_connections(rv$elements, i18n = i18n)
            debug_log(sprintf("[AI ISA] generate_connections() returned %d connections\n", length(all_connections)))

            # Carried-over approvals first; generated duplicates of them dropped
            kept_keys <- vapply(kept, ai_isa_conn_key, character(1))
            all_connections <- Filter(function(cn) !(ai_isa_conn_key(cn) %in% kept_keys), all_connections)

            # Limit to 200 connections for tabbed display (distributed across tabs)
            max_connections <- 200
            room <- max(0L, max_connections - length(kept))
            too_many <<- length(all_connections) > room
            rv$suggested_connections <- c(kept, utils::head(all_connections, room))
            rv$approved_connections <- seq_along(kept)
            conn_count <<- length(rv$suggested_connections)

            # Add a generation timestamp to force UI refresh
            attr(rv$suggested_connections, "generated_at") <- Sys.time()

            debug_log(sprintf("[AI ISA] Generated %d connections for review at %s\n",
                       length(rv$suggested_connections), Sys.time()))
            if (length(rv$suggested_connections) > 0) {
              debug_log(sprintf("[AI ISA] First connection structure: %s\n",
                         paste(names(rv$suggested_connections[[1]]), collapse=", ")))
            }

            incProgress(0.7, detail = i18n$t("modules.isa.ai_assistant.finalizing_connections"))
          })

          if (conn_count == 0) {
            message <- paste0(
              sprintf(i18n$t("modules.isa.ai_assistant.elements_added_with_count"), total_elements, 0L), " ",
              i18n$t("modules.isa.try_adding_more_elements_to_different_categories_d")
            )
          } else {
            base_message <- paste0(next_step$question, " ",
                             sprintf(i18n$t("modules.isa.ai_assistant.identified_connections_count"), conn_count), " ",
                             i18n$t("modules.isa.ai_assistant.review_each_connection_below_and_approve_or_reject_them"))

            if (too_many) {
              message <- paste0(base_message, " ",
                               i18n$t("modules.isa.ai_assistant.note_i_found_more_connections_but_limited_to"), " ", max_connections,
                               " ", i18n$t("modules.isa.distributed_across_tabs_to_keep_the_interface_resp"))
            } else {
              message <- base_message
            }
          }
        }

        rv$conversation <- c(rv$conversation, list(
          list(type = "ai", message = message, timestamp = Sys.time())
        ))
      } else {
        rv$conversation <- c(rv$conversation, list(
          list(type = "ai", message = next_step$question, timestamp = Sys.time())
        ))
      }
    } else {
      # All done
      rv$conversation <- c(rv$conversation, list(
        list(type = "ai",
             message = i18n$t("modules.isa.ai_assistant.completion_message"),
             timestamp = Sys.time())
      ))
    }

    # Scroll to bottom
    shinyjs::runjs(sprintf("document.getElementById('%s').scrollTop = document.getElementById('%s').scrollHeight",
                          session$ns("chat_container"), session$ns("chat_container")))
  }

  return(list(
    move_to_next_step = move_to_next_step,
    move_to_previous_step = move_to_previous_step
  ))
}
