# tests/testthat/test-linked-choice-refresh.R
# Feedback P41 (laguna, 2026-12-02): renaming an element whose connections were
# already set left the old name in the later exercises' "Linked to" fields.
# Feedback P37 (2026-11-24): Exercise 3's "linked MPF" field stayed empty.
#
# Cause (both): a "Linked to" select got its choices once, when its panel was
# added, and was never refreshed when the exercise it points to was saved.
source_for_test(c("functions/data_structure.R",
                  "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R",
                  "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R",
                  "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

# --- pure helper ---------------------------------------------------------------

test_that("relabel_linked_selection keeps ticks by ID under the new labels", {
  new <- c("", "GB001: Fish catch", "GB002: Tourism")
  expect_equal(relabel_linked_selection("GB001: Fish cach", new), "GB001: Fish catch")
  expect_equal(relabel_linked_selection(c("GB002: Turism", "GB001: x"), new),
               c("GB002: Tourism", "GB001: Fish catch"))
})

test_that("relabel_linked_selection drops ticks whose element is gone", {
  new <- c("", "GB002: Tourism")
  expect_equal(relabel_linked_selection(c("GB001: Fish", "GB002: Tourism"), new), "GB002: Tourism")
  expect_equal(relabel_linked_selection("GB001: Fish", new), "")
})

test_that("relabel_linked_selection handles empty and bare-ID values", {
  new <- c("", "GB001: Fish catch")
  expect_equal(relabel_linked_selection(NULL, new), "")
  expect_equal(relabel_linked_selection("", new), "")
  expect_equal(relabel_linked_selection("GB001", new), "GB001: Fish catch")
})

# --- module behaviour ---------------------------------------------------------

stub_global <- function(name, value, env = parent.frame()) {
  had <- exists(name, envir = .GlobalEnv, inherits = FALSE)
  old <- if (had) get(name, envir = .GlobalEnv) else NULL
  assign(name, value, envir = .GlobalEnv)
  withr::defer(if (had) assign(name, old, envir = .GlobalEnv) else rm(list = name, envir = .GlobalEnv),
               envir = env)
}
# Records updateSelectInput(choices, selected) per input id.
stub_select_updates <- function(env = parent.frame()) {
  rec <- new.env(); rec$sent <- list()
  real <- shiny::updateSelectInput
  stub_global("updateSelectInput", function(session, inputId, label = NULL, choices = NULL, selected = NULL) {
    rec$sent[[length(rec$sent) + 1]] <- list(id = inputId, choices = choices, selected = selected)
    real(session, inputId, label = label, choices = choices, selected = selected)
  }, env)
  rec
}
last_update_for <- function(rec, id) {
  hits <- Filter(function(s) identical(s$id, id), rec$sent)
  if (length(hits) == 0) return(NULL)
  hits[[length(hits)]]
}
set_in <- function(session, vals) do.call(session$setInputs, vals)

test_that("P41: renaming a Good & Benefit relabels the open ES panels and keeps the tick", {
  upd <- stub_select_updates()
  pd <- shiny::reactiveVal(list(project_id = "p41", data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    session$setInputs(add_gb = 1)
    g <- session$getReturned()()$gb_panel_ids[[1]]
    gb_ids <- paste0(c("gb_name_", "gb_type_", "gb_desc_", "gb_stakeholder_",
                       "gb_importance_", "gb_trend_"), g)
    set_in(session, setNames(list("Fish cach", "Provisioning", "d", "Fishers", "High", "Stable"), gb_ids))
    session$setInputs(save_ex1 = 1)

    session$setInputs(add_es = 1)
    e <- session$getReturned()()$es_panel_ids[[1]]
    sel <- paste0("es_linkedgb_", e)
    set_in(session, setNames(list("Fish provision", "Provisioning", paste0(g, ": Fish cach")),
                             c(paste0("es_name_", e), paste0("es_type_", e), sel)))

    # fix the typo in Exercise 1 and save again
    set_in(session, setNames(list("Fish catch"), paste0("gb_name_", g)))
    session$setInputs(save_ex1 = 2)

    u <- last_update_for(upd, sel)
    expect_false(is.null(u))
    expect_true(paste0(g, ": Fish catch") %in% u$choices)
    expect_false(paste0(g, ": Fish cach") %in% u$choices)
    expect_equal(u$selected, paste0(g, ": Fish catch"))
  })
})

test_that("P37: a Pressure panel added before Exercise 2b was saved is offered the MPFs once it is", {
  upd <- stub_select_updates()
  pd <- shiny::reactiveVal(list(project_id = "p37", data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    session$setInputs(add_p = 1)                       # no MPF saved yet: empty list
    p <- session$getReturned()()$p_panel_ids[[1]]
    sel <- paste0("p_linkedmpf_", p)
    set_in(session, setNames(list("Nutrient input"), paste0("p_name_", p)))

    session$setInputs(add_mpf = 1)
    m <- session$getReturned()()$mpf_panel_ids[[1]]
    set_in(session, setNames(list("Seagrass extent"), paste0("mpf_name_", m)))
    session$setInputs(save_ex2b = 1)

    u <- last_update_for(upd, sel)
    expect_false(is.null(u))
    expect_true(paste0(m, ": Seagrass extent") %in% u$choices)
  })
})

test_that("P41: Response panels follow renames in every category they link to", {
  upd <- stub_select_updates()
  pd <- shiny::reactiveVal(list(project_id = "p41r", data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    session$setInputs(add_response = 1)
    r <- session$getReturned()()$r_panel_ids[[1]]
    set_in(session, setNames(list(""), paste0("r_name_", r)))   # a rendered panel reports its (empty) name
    session$setInputs(add_mpf = 1)
    m <- session$getReturned()()$mpf_panel_ids[[1]]
    set_in(session, setNames(list("Seagrass extent"), paste0("mpf_name_", m)))
    session$setInputs(save_ex2b = 1)
    u <- last_update_for(upd, paste0("r_linkedmpf_", r))
    expect_false(is.null(u))
    expect_true(paste0(m, ": Seagrass extent") %in% u$choices)
  })
})

# Exercise 1 with one GB, then an ES panel ticking it; returns list(g, e, sel).
gb_then_es_ticked <- function(session, gb_name = "Fish catch") {
  session$setInputs(add_gb = 1)
  g <- session$getReturned()()$gb_panel_ids[[1]]
  set_in(session, setNames(list(gb_name, "Provisioning", "d", "Fishers", "High", "Stable"),
                           paste0(c("gb_name_", "gb_type_", "gb_desc_", "gb_stakeholder_",
                                    "gb_importance_", "gb_trend_"), g)))
  session$setInputs(save_ex1 = 1)
  session$setInputs(add_es = 1)
  e <- session$getReturned()()$es_panel_ids[[1]]
  sel <- paste0("es_linkedgb_", e)
  set_in(session, setNames(list("Fish provision", "Provisioning", "d", paste0(g, ": ", gb_name), "m", "3"),
                           paste0(c("es_name_", "es_type_", "es_desc_", "es_linkedgb_",
                                    "es_mechanism_", "es_confidence_"), e)))
  list(g = g, e = e, sel = sel)
}

test_that("P41: a Cancel in the sign dialog is not undone by the refresh", {
  upd <- stub_select_updates()
  pd <- shiny::reactiveVal(list(project_id = "p41c", data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    x <- gb_then_es_ticked(session)
    session$setInputs(save_ex2a = 1)
    answer_sign_dialog(session, sign_choice$pending(), NULL)      # Cancel
    session$flushReact()
    u <- last_update_for(upd, x$sel)
    expect_false(is.null(u))
    expect_false(any(startsWith(as.character(u$selected), x$g)))  # declined link stays unticked
  })
})

test_that("P41: after a rename the link is still stored by ID", {
  pd <- shiny::reactiveVal(list(project_id = "p41id", data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = make_test_i18n()), {
    session$flushReact()
    x <- gb_then_es_ticked(session, "Fish cach")
    session$setInputs(save_ex2a = 1)
    answer_sign_dialog(session, sign_choice$pending(), setNames("+", paste0(x$e, "|", x$g)))
    set_in(session, setNames(list("Fish catch"), paste0("gb_name_", x$g)))
    session$setInputs(save_ex1 = 2)
    isa <- isolate(pd())$data$isa_data
    expect_equal(isa$goods_benefits$Name, "Fish catch")
    expect_equal(parse_linked(isa$ecosystem_services$LinkedGB[1]), x$g)
    expect_equal(isa$adjacency_matrices$es_gb[x$e, x$g], "+medium:3")
  })
})
