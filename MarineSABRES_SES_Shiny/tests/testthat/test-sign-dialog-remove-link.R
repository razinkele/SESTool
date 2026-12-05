# Feedback P42 (2026-12-02): a connection made by mistake could only be signed
# in the "choose the sign" dialog (or every new link cancelled at once). Each
# row now has "Remove this link": the link is left out and unticked from the
# element's Linked-to list, the others are signed.

source_for_test(c("functions/data_structure.R", "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R", "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R", "functions/persistent_storage.R",
                  "server/event_bus_setup.R", "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

test_that("split_removed_links separates removed links from signed ones", {
  links <- data.frame(src_id = c("ES001", "ES001"), tgt_id = c("GB001", "GB002"),
                      matrix_key = "es_gb", transposed = FALSE, stringsAsFactors = FALSE)
  p <- split_removed_links(links, c("ES001|GB001" = "+", "ES001|GB002" = "remove"))
  expect_equal(p$removed$tgt_id, "GB002")
  expect_equal(p$signed$tgt_id, "GB001")
  expect_equal(p$signs, c("ES001|GB001" = "+"))
})

test_that("P42: a link ticked 'Remove this link' is left out and unticked; the other is signed", {
  pd <- shiny::reactiveVal(list(project_id = "p42", data = list(isa_data = list())))
  testServer(isa_data_entry_server,
             args = list(project_data_reactive = pd, i18n = make_test_i18n(),
                         event_bus = create_event_bus("p42")), {
    session$flushReact()
    session$setInputs(add_gb = 1); session$setInputs(add_gb = 2)
    g <- session$getReturned()()$gb_panel_ids
    for (k in 1:2) do.call(session$setInputs, setNames(
      list(c("Fish catch", "Tourism income")[k], "Provisioning", "d", "Fishers", "High", "Stable"),
      paste0(c("gb_name_", "gb_type_", "gb_desc_", "gb_stakeholder_", "gb_importance_", "gb_trend_"), g[k])))
    session$setInputs(save_ex1 = 1)
    session$setInputs(add_es = 1)
    e <- session$getReturned()()$es_panel_ids[[1]]
    do.call(session$setInputs, setNames(
      list("Fish provision", "Provisioning", "d",
           c(paste0(g[1], ": Fish catch"), paste0(g[2], ": Tourism income")), "Spawning grounds", "4"),
      paste0(c("es_name_", "es_type_", "es_desc_", "es_linkedgb_", "es_mechanism_", "es_confidence_"), e)))
    session$setInputs(save_ex2a = 1)
    pend <- sign_choice$pending()
    expect_setequal(pend$keys, paste0(e, "|", g))
    answer_sign_dialog(session, pend, setNames(c("+", "remove"), paste0(e, "|", g)))
    session$flushReact()
    expect_null(sign_choice$pending())
    isa <- isolate(pd())$data$isa_data
    expect_equal(isa$adjacency_matrices$es_gb[e, g[1]], "+medium:4")
    expect_false(nzchar(isa$adjacency_matrices$es_gb[e, g[2]]))
    linked <- parse_linked(isa$ecosystem_services$LinkedGB)
    expect_true(any(grepl(g[1], linked, fixed = TRUE)))
    expect_false(any(grepl(g[2], linked, fixed = TRUE)))
    # saving again does not ask about the removed link (testServer does not
    # apply updateSelectInput, so set the select as the browser shows it)
    do.call(session$setInputs, setNames(list(paste0(g[1], ": Fish catch")), paste0("es_linkedgb_", e)))
    session$setInputs(save_ex2a = 2)
    expect_null(sign_choice$pending())
  })
})
