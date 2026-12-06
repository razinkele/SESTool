# test-ai-isa-prefill.R
# Proposal step 2 (WP3 tool review, March 2026: users entered the same
# information twice). The AI assistant puts suggestions matching the saved
# Getting Started answers first and pre-selects them, once, on entering the
# main issue, Drivers and Activities steps. Clear removes only those.

library(testthat)
library(shiny)

local({
  td   <- getwd()
  root <- if (basename(td) == "testthat") dirname(dirname(td)) else td
  old_wd <- setwd(root)
  on.exit(setwd(old_wd), add = TRUE)
  for (sm in c("config/entry_points.R", "modules/ai_isa/prefill.R",
               "modules/ai_isa/connection_generator.R", "modules/ai_isa/ui_components.R",
               "modules/ai_isa/question_flow.R", "modules/ai_isa/data_persistence.R",
               "modules/ai_isa/ui_renderers.R", "modules/ai_isa/template_handlers.R",
               "modules/ai_isa/action_handlers.R", "modules/ai_isa/step_navigation.R",
               "modules/ai_isa_assistant_module.R")) {
    tryCatch(sys.source(file.path(root, sm), envir = .GlobalEnv),
             error = function(e) message("could not source ", sm, ": ", e$message))
  }
})

ai_isa_assistant_server <- get("ai_isa_assistant_server", envir = .GlobalEnv)
i18n_stub <- list(t = function(key, ...) if (key == "common.misc.step_d_of_d") "Step %d of %d" else key,
                  get_translation_language = function() "en")
kb_root <- local({
  td <- getwd(); if (basename(td) == "testthat") dirname(dirname(td)) else td
})

# ---------------------------------------------------------------------------
# Pure helpers and tables
# ---------------------------------------------------------------------------

test_that("keywords match whole words with an optional plural s", {
  tbl <- list(x = c("port", "sand", "fishery"))
  m <- entry_point_keyword_match(c("Port operations", "Ferry ports", "Maritime transport",
                                   "Sandeel fishery", "Sand extraction", "Fisheries"), "x", tbl)
  expect_identical(m, c(TRUE, TRUE, FALSE, TRUE, TRUE, FALSE))   # "Sandeel fishery" via "fishery"
  expect_identical(entry_point_keyword_match(c("A", "B"), character(0), tbl), c(FALSE, FALSE))
})

test_that("matching suggestions move first, in their original order", {
  s <- c("Coastal protection", "Food security", "Employment", "Trade and commerce")
  ans <- list(needs = "employment")
  expect_identical(order_by_entry_point(s, "drivers", ans),
                   c("Employment", "Trade and commerce", "Coastal protection", "Food security"))
  expect_identical(order_by_entry_point(s, "drivers", NULL), s)
  expect_identical(order_by_entry_point(s, "pressures", ans), s)       # not a pre-filled category
  expect_identical(prefill_targets(s, "drivers", ans, cap = 1L), "Employment")
})

test_that("every table id is a Getting Started id and keywords are plain lower-case words", {
  ids <- function(x) vapply(x, function(e) e$id, "")
  checks <- list(list(ENTRY_POINT_DRIVER_KEYWORDS, ids(EP1_BASIC_NEEDS)),
                 list(ENTRY_POINT_ACTIVITY_KEYWORDS, ids(EP2_ACTIVITY_SECTORS)),
                 list(ENTRY_POINT_ISSUE_KEYWORDS, ids(EP3_RISKS_HAZARDS)))
  for (ck in checks) {
    expect_setequal(names(ck[[1]]), ck[[2]])
    kws <- unlist(ck[[1]], use.names = FALSE)
    expect_true(all(grepl("^[a-z0-9 ]+$", kws)), info = paste(kws[!grepl("^[a-z0-9 ]+$", kws)], collapse = ", "))
  }
})

test_that("every keyword list matches at least one real suggestion (no silent typos)", {
  kb_names <- function(cat) {
    out <- character(0)
    for (f in c("data/ses_knowledge_db.json", "data/ses_knowledge_db_offshore_wind.json")) {
      d <- jsonlite::fromJSON(file.path(kb_root, f), simplifyVector = FALSE)
      cs <- if (!is.null(d$contexts)) d$contexts else d
      for (ctx in cs) if (is.list(ctx)) {
        el <- if (!is.null(ctx$elements)) ctx$elements else ctx
        out <- c(out, vapply(el[[cat]] %||% list(), function(e) as.character(e$name %||% ""), ""))
      }
    }
    unique(out)
  }
  issues <- unique(unlist(lapply(get_regional_seas_knowledge_base(i18n_stub), function(s) s$common_issues)))
  sets <- list(list(ENTRY_POINT_DRIVER_KEYWORDS, kb_names("drivers")),
               list(ENTRY_POINT_ACTIVITY_KEYWORDS, kb_names("activities")),
               list(ENTRY_POINT_ISSUE_KEYWORDS, issues))
  for (st in sets) {
    for (id in names(st[[1]])) {
      for (kw in st[[1]][[id]]) {
        expect_true(any(entry_point_keyword_match(st[[2]], id, setNames(list(kw), id))),
                    info = paste(id, kw))
      }
    }
  }
})

# ---------------------------------------------------------------------------
# The real assistant server
# ---------------------------------------------------------------------------

fixed_drivers <- c("Coastal protection", "Food security", "Employment",
                   "Recreation and tourism", "Trade and commerce")
# QUESTION_FLOW lives in the server: pass it from inside testServer()
step_of <- function(key, flow) {
  which(vapply(flow, function(s) s$title_key %||% "", "") == key) - 1L
}
project_with <- function(answers) {
  reactiveVal(list(project_id = "p", data = list(isa_data = list(), metadata = list(),
                                                 entry_point = answers)))
}
with_fixed_suggestions <- function(code) {
  old <- get("get_context_suggestions", envir = .GlobalEnv)
  assign("get_context_suggestions", function(category, ..., return_sources = FALSE) {
    s <- if (category == "drivers") fixed_drivers else character(0)
    if (return_sources) list(suggestions = s, sources = setNames(rep("universal", length(s)), s)) else s
  }, envir = .GlobalEnv)
  on.exit(assign("get_context_suggestions", old, envir = .GlobalEnv))
  force(code)
}
names_of <- function(els) vapply(els, function(e) e$name, "")

test_that("entering Drivers pre-selects the suggestions matching the saved needs", {
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_identical(names_of(rv$elements$drivers), c("Employment", "Trade and commerce"))
      expect_identical(rv$prefilled$drivers, c("Employment", "Trade and commerce"))
      html <- paste(as.character(output$quick_options$html), collapse = "")
      expect_match(html, "prefilled_from_getting_started", fixed = TRUE)
      expect_match(html, session$ns("prefill_clear"), fixed = TRUE)
      # Employment is the first button
      expect_match(html, paste0(session$ns("quick_opt_1"), "[^>]*>[^<]*Employment"))

      # Button 1 is the first suggestion shown (Employment): a click deselects it
      session$setInputs(quick_opt_1 = 1)
      expect_identical(names_of(rv$elements$drivers), "Trade and commerce")

      # Leaving and coming back does not pre-select it again
      rv$current_step <- step_of("drivers", QUESTION_FLOW) - 1L
      session$flushReact()
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_identical(names_of(rv$elements$drivers), "Trade and commerce")
    }))
})

test_that("Clear removes only the pre-selected names", {
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      rv$elements$drivers <- c(rv$elements$drivers, list(list(name = "My own driver", description = "")))
      session$setInputs(prefill_clear = 1)
      expect_identical(names_of(rv$elements$drivers), "My own driver")
      expect_null(rv$prefilled$drivers)
    }))
})

test_that("without saved answers, or with drivers already chosen, nothing is pre-selected", {
  with_fixed_suggestions({
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(NULL), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_length(rv$elements$drivers, 0)
    })
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$elements$drivers <- list(list(name = "Loaded driver", description = ""))
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_identical(names_of(rv$elements$drivers), "Loaded driver")
    })
  })
})

test_that("entering the main issue step pre-selects the issues matching the saved risks", {
  testServer(ai_isa_assistant_server,
             args = list(project_data_reactive = project_with(list(risks = c("bio_micro", "tech_extractive"))),
                         i18n = i18n_stub), {
    rv$context$regional_sea <- "baltic"
    rv$current_step <- step_of("main_issue", QUESTION_FLOW)
    session$flushReact()
    expect_setequal(rv$selected_issues, c("Eutrophication", "Overfishing", "Pollution"))
    session$setInputs(prefill_clear = 1)
    expect_length(rv$selected_issues, 0)
  })
})

test_that("Start over allows pre-selection again", {
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_true("drivers" %in% rv$prefill_applied)
      session$setInputs(confirm_start_over = 1)
      expect_length(rv$prefill_applied, 0)
      expect_length(rv$prefilled, 0)
    }))
})

test_that("an assistant holding a recovered project pre-selects nothing", {
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$recovered_snapshot <- list(elements = list())     # following a recovered project
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_length(rv$elements$drivers, 0)
    }))
})

test_that("a saved and reloaded assistant session keeps the user's deselections", {
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      rv$elements$drivers <- list()                        # the user removed them all
      saved <- get_session_data(rv)
      rv$prefill_applied <- character(0); rv$prefilled <- list()
      rv$current_step <- 0; session$flushReact()
      restore_session_data(rv, saved)
      session$flushReact()
      expect_length(rv$elements$drivers, 0)
      expect_true("drivers" %in% rv$prefill_applied)
      # a session saved before the record existed counts as done
      old <- saved; old$prefill_applied <- NULL
      rv$current_step <- 0; session$flushReact()
      restore_session_data(rv, old)
      session$flushReact()
      expect_length(rv$elements$drivers, 0)
    }))
})

test_that("answers changed while a step is open do not reorder its buttons", {
  proj <- project_with(list(needs = "employment"))
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server, args = list(project_data_reactive = proj, i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      pd <- proj(); pd$data$entry_point <- list(needs = "welfare"); proj(pd)   # Getting Started redone
      rv$render_counter <- rv$render_counter + 1                               # a re-render
      session$flushReact()
      html <- paste(as.character(output$quick_options$html), collapse = "")
      expect_match(html, paste0(session$ns("quick_opt_1"), "[^>]*>[^<]*Employment"))
    }))
})

test_that("the notice names the Getting Started page as the menu does", {
  i18n_pg <- list(t = function(key, ...) switch(key,
    common.misc.step_d_of_d = "Step %d of %d",
    ui.sidebar.getting_started = "Kom i gang",
    modules.isa.ai_assistant.prefilled_from_getting_started = "Fra {page}.",
    key), get_translation_language = function() "no")
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_pg), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      html <- paste(as.character(output$quick_options$html), collapse = "")
      expect_match(html, "Fra Kom i gang.", fixed = TRUE)
    }))
})

test_that("at beginner level pre-selection leaves one slot free for the user's own choice", {
  skip_if_not(exists("get_level_config"), "user level config not loaded")
  lim <- get_level_config("beginner")$max_elements_per_category
  skip_if(is.null(lim) || lim < 2L, "no beginner limit above 1")
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = c("employment", "welfare", "enjoyment"))),
                           i18n = i18n_stub, user_level_reactive = reactive("beginner")), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_length(rv$elements$drivers, lim - 1L)
      expect_identical(names_of(rv$elements$drivers),
                       head(c("Coastal protection", "Employment", "Recreation and tourism", "Trade and commerce"), lim - 1L))
      # the user's first own click on an unselected suggestion is accepted
      html <- paste(as.character(output$quick_options$html), collapse = "")
      ids <- regmatches(html, gregexpr(paste0(session$ns("quick_opt_"), "[0-9]+"), html))[[1]]
      n <- as.integer(sub(".*_", "", unique(ids)))
      free <- setdiff(n, seq_len(lim - 1L))[1]
      do.call(session$setInputs, setNames(list(1), paste0("quick_opt_", free)))
      expect_length(rv$elements$drivers, lim)
    }))
})

test_that("without a per-category limit pre-selection takes every match", {
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = c("employment", "welfare", "enjoyment"))),
                           i18n = i18n_stub, user_level_reactive = reactive("expert")), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_length(rv$elements$drivers, 4L)
    }))
})

test_that("the record survives the JSON round-trip of the browser-stored session", {
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server,
               args = list(project_data_reactive = project_with(list(needs = "employment")), i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      rv$elements$drivers <- rv$elements$drivers[1]          # the user removed one
      js <- jsonlite::toJSON(get_session_data(rv), auto_unbox = TRUE, null = "null", force = TRUE)
      back <- jsonlite::fromJSON(js, simplifyVector = FALSE)
      rv$prefill_applied <- character(0); rv$prefilled <- list()
      restore_session_data(rv, back)
      expect_true("drivers" %in% rv$prefill_applied)
      expect_identical(rv$prefilled$drivers, c("Employment", "Trade and commerce"))
      session$setInputs(prefill_clear = 1)                   # Clear still works on the restored record
      expect_length(rv$elements$drivers, 0)
    }))
})

test_that("opening a different project resets the record; writes to the same one do not", {
  proj <- shiny::reactiveVal(list(project_id = "A", data = list(isa_data = list(), metadata = list(),
                                                                 entry_point = list(needs = "employment"))))
  with_fixed_suggestions(
    testServer(ai_isa_assistant_server, args = list(project_data_reactive = proj, i18n = i18n_stub), {
      rv$context$regional_sea <- "baltic"
      rv$current_step <- step_of("drivers", QUESTION_FLOW)
      session$flushReact()
      expect_true("drivers" %in% rv$prefill_applied)
      pd <- proj(); pd$data$metadata$x <- 1; proj(pd)        # same project, another write
      session$flushReact()
      expect_true("drivers" %in% rv$prefill_applied)
      proj(list(project_id = "B", data = list(isa_data = list(), metadata = list())))
      session$flushReact()
      expect_length(rv$prefill_applied, 0)
      expect_length(rv$prefilled, 0)
    }))
})
