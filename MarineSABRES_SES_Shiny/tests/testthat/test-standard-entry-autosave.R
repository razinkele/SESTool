# tests/testthat/test-standard-entry-autosave.R
# Feedback P46/P38 (laguna, 2026-11-24 / 2026-12-03): after a reload or the
# next day, the recovered Standard Entry project held only Goods & Benefits.
#
# Cause: auto-save writes immediately the first time the project has content
# (the Exercise 1 save), and after that — when the event bus is present, as it
# always is in app.R — it saves only on event_bus$on_isa_change(). ISA Data
# Entry synced every later exercise into project data but never emitted that
# event, so no later save ever reached the autosave file.
source_for_test(c("functions/data_structure.R",
                  "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R",
                  "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R",
                  "functions/persistent_storage.R",
                  "server/event_bus_setup.R",
                  "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R",
                  "modules/auto_save_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)
auto_save_server <- get("auto_save_server", envir = .GlobalEnv)

set_in <- function(session, vals) do.call(session$setInputs, vals)

# Exercise 1 (one Good & Benefit), driven through the real form inputs.
# Returns the GB id.
enter_ex1 <- function(session) {
  session$setInputs(add_gb = 1)
  g <- session$getReturned()()$gb_panel_ids[[1]]
  set_in(session, setNames(list("Fish catch", "Provisioning", "d", "Fishers", "High", "Stable"),
                           paste0(c("gb_name_", "gb_type_", "gb_desc_", "gb_stakeholder_",
                                    "gb_importance_", "gb_trend_"), g)))
  session$setInputs(save_ex1 = 1)
  g
}

test_that("P46: every Standard Entry save that reaches project data emits isa_change", {
  bus <- create_event_bus("p46")
  pd <- shiny::reactiveVal(list(project_id = "p46", data = list(isa_data = list())))
  count <- function() isolate(bus$on_isa_change())
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(), event_bus = bus), {
    session$flushReact()
    n0 <- count()

    g <- enter_ex1(session)
    expect_equal(nrow(isolate(pd())$data$isa_data$goods_benefits), 1)
    expect_gt(count(), n0)                       # Exercise 1 announced
    n1 <- count()

    # Exercise 2a declares a link without a sign: nothing is synced (and so
    # nothing announced) until the sign dialog is answered.
    session$setInputs(add_es = 1)
    e <- session$getReturned()()$es_panel_ids[[1]]
    set_in(session, setNames(list("Fish provision", "Provisioning", "d", paste0(g, ": Fish catch"), "m", "3"),
                             paste0(c("es_name_", "es_type_", "es_desc_", "es_linkedgb_",
                                      "es_mechanism_", "es_confidence_"), e)))
    session$setInputs(save_ex2a = 1)
    expect_false(is.null(sign_choice$pending()))
    expect_equal(NROW(isolate(pd())$data$isa_data$ecosystem_services), 0)
    expect_equal(count(), n1)

    answer_sign_dialog(session, sign_choice$pending(), setNames("+", paste0(e, "|", g)))
    expect_equal(nrow(isolate(pd())$data$isa_data$ecosystem_services), 1)
    expect_gt(count(), n1)                       # announced once the data landed
  })
})

test_that("P46: the announcement does not feed back into further announcements", {
  bus <- create_event_bus("p46-loop")
  pd <- shiny::reactiveVal(list(project_id = "p46l", data = list(isa_data = list())))
  count <- function() isolate(bus$on_isa_change())
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(), event_bus = bus), {
    session$flushReact()
    enter_ex1(session)
    n <- count()
    # the project write re-runs the load observer; that must not sync or emit
    for (i in 1:3) session$flushReact()
    pd(isolate(pd()))                            # another module rewrites the project as-is
    session$flushReact()
    expect_equal(count(), n)
  })
})

test_that("P46: a project rewrite while the sign dialog is open does not lose the pending exercise", {
  # The emit makes the reactive pipeline write the project (regenerated CLD)
  # shortly after a save; that write must not wipe rows still waiting for
  # their signs.
  bus <- create_event_bus("p46-pending")
  pd <- shiny::reactiveVal(list(project_id = "p46p", data = list(isa_data = list())))
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(), event_bus = bus), {
    session$flushReact()
    g <- enter_ex1(session)
    session$setInputs(add_es = 1)
    e <- session$getReturned()()$es_panel_ids[[1]]
    set_in(session, setNames(list("Fish provision", "Provisioning", "d", paste0(g, ": Fish catch"), "m", "3"),
                             paste0(c("es_name_", "es_type_", "es_desc_", "es_linkedgb_",
                                      "es_mechanism_", "es_confidence_"), e)))
    session$setInputs(save_ex2a = 1)
    expect_false(is.null(sign_choice$pending()))

    p <- isolate(pd())                           # the pipeline's write: same ISA, new CLD
    p$data$cld <- list(nodes = data.frame(id = g), edges = data.frame())
    p$last_modified <- Sys.time()
    pd(p)
    session$flushReact()

    expect_false(is.null(sign_choice$pending()))
    answer_sign_dialog(session, sign_choice$pending(), setNames("+", paste0(e, "|", g)))
    isa <- isolate(pd())$data$isa_data
    expect_equal(nrow(isa$ecosystem_services), 1)
    expect_equal(isa$adjacency_matrices$es_gb[e, g], "+medium:3")
  })
})

# The auto-save half of the chain: after the first (immediate) save, a later
# change reaches the autosave file only through on_isa_change().
with_server_mode <- function(root, code) {
  old <- get("get_persistent_autosave_path", envir = .GlobalEnv)
  assign("get_persistent_autosave_path", function(...) NULL, envir = .GlobalEnv)
  on.exit(assign("get_persistent_autosave_path", old, envir = .GlobalEnv), add = TRUE)
  withr::with_options(list(marinesabres.server_autosave_root = root), force(code))
}
gb_project <- function(n_es = 0) {
  isa <- list(goods_benefits = data.frame(ID = "GB001", Name = "Fish catch", stringsAsFactors = FALSE))
  if (n_es > 0) isa$ecosystem_services <- data.frame(ID = sprintf("ES%03d", seq_len(n_es)),
                                                    Name = paste("es", seq_len(n_es)),
                                                    stringsAsFactors = FALSE)
  list(project_id = "p", data = list(isa_data = isa), metadata = list())
}

test_that("P46: with the event bus, a later change is autosaved only once isa_change is emitted", {
  root <- tempfile("srvauto_")
  tok <- strrep("c3", 16)
  with_server_mode(root, {
    bus <- create_event_bus("p46-autosave")
    pdr <- shiny::reactiveVal(list(project_id = "p", data = list(isa_data = list()), metadata = list()))
    testServer(auto_save_server,
               args = list(project_data_reactive = pdr, i18n = list(t = function(k, ...) k),
                           event_bus = bus, browser_token_reactive = shiny::reactiveVal(tok)), {
      session$flushReact()
      path <- server_autosave_path(tok, create = FALSE)

      pdr(gb_project()); session$flushReact()        # first content: immediate save
      expect_true(file.exists(path))
      expect_null(readRDS(path)$data$isa_data$ecosystem_services)

      pdr(gb_project(n_es = 1)); session$flushReact()  # later change, not announced
      expect_null(readRDS(path)$data$isa_data$ecosystem_services)

      bus$emit_isa_change("test")
      session$flushReact()
      # let the adaptive debounce elapse without sleeping: backdate the change
      debounce_state$last_change_time <- Sys.time() - 60
      session$elapse(2100)
      expect_equal(nrow(readRDS(path)$data$isa_data$ecosystem_services), 1)
    })
  })
})
