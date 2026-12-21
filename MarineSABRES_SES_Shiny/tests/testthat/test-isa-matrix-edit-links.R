# User feedback 2026-12-21 "Can not edit connections": the link columns of the
# ISA Data Entry tables are fixed. Links of an element that has no form are
# edited in the matrix review table; the element table now says so and its
# link column follows such an edit.
source_for_test(c("modules/isa_data_entry_module.R",
                  "functions/isa_form_builders.R",
                  "functions/matrix_from_linked.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

ml_i18n <- list(t = function(x, ...) x)

ml_activities <- function() {
  data.frame(ID = c("A001", "A002"), Name = c("Fishing", "Tourism"),
             LinkedP = c("P001", ""), stringsAsFactors = FALSE)
}
ml_a_p <- function(a1 = c("+medium:3", ""), a2 = c("", "")) {
  matrix(c(a1, a2), 2, 2, byrow = TRUE, dimnames = list(c("A001", "A002"), c("P001", "P002")))
}

test_that("the element's link column is re-derived from the edited matrix row", {
  added <- linked_column_after_matrix_edit(ml_activities(), ml_a_p(a1 = c("+medium:3", "-strong:4")),
                                           "a_p", 1, 2)
  expect_equal(parse_linked(added$LinkedP[1]), c("P001", "P002"))
  expect_equal(added$LinkedP[2], "")                       # other elements untouched

  removed <- linked_column_after_matrix_edit(ml_activities(), ml_a_p(a1 = c("", "")), "a_p", 1, 1)
  expect_equal(removed$LinkedP[1], "")

  first_link <- linked_column_after_matrix_edit(ml_activities(), ml_a_p(a2 = c("", "+weak:2")),
                                                "a_p", 2, 2)
  expect_equal(parse_linked(first_link$LinkedP[2]), "P002")
})

test_that("an element without the link column gets it", {
  df <- ml_activities()[, c("ID", "Name")]
  out <- linked_column_after_matrix_edit(df, ml_a_p(), "a_p", 1, 1)
  expect_equal(parse_linked(out$LinkedP[1]), "P001")
  expect_equal(out$LinkedP[2], "")
})

test_that("gb_r is declared on the responses, the matrix columns", {
  resp <- data.frame(ID = c("R001", "R002"), Name = c("MSP", "Quota"), LinkedGB = "",
                     stringsAsFactors = FALSE)
  gb_r <- matrix(c("", "+medium:3", "", "-weak:2"), 2, 2, byrow = TRUE,
                 dimnames = list(c("GB001", "GB002"), c("R001", "R002")))
  out <- linked_column_after_matrix_edit(resp, gb_r, "gb_r", 2, 2)
  expect_equal(parse_linked(out$LinkedGB[2]), c("GB001", "GB002"))
  expect_equal(out$LinkedGB[1], "")                        # only the edited response
})

test_that("nothing is updated for an element open in a form, gb_d, or a cell out of range", {
  expect_null(linked_column_after_matrix_edit(ml_activities(), ml_a_p(), "a_p", 1, 1, live_ids = "A001"))
  expect_null(linked_column_after_matrix_edit(ml_activities(), ml_a_p(), "gb_d", 1, 1))
  expect_null(linked_column_after_matrix_edit(ml_activities(), ml_a_p(), "a_p", 3, 1))
  expect_null(linked_column_after_matrix_edit(ml_activities()[0, ], ml_a_p(), "a_p", 1, 1))
})

test_that("ISA Data Entry: a link added or removed in the matrix table shows in the element table", {
  pd <- reactiveVal(list(data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = ml_i18n), {
    session$setInputs(adj_matrix_select = "a_p")   # first flush: load observer runs once
    isa_data$activities <- ml_activities()
    isa_data$pressures <- data.frame(ID = c("P001", "P002"), Name = c("Bycatch", "Noise"),
                                     stringsAsFactors = FALSE)
    isa_data$adjacency_matrices <- list(a_p = ml_a_p())

    # add A001 -> P002
    session$setInputs(adj_matrix_view_cell_edit = list(row = 1, col = 2, value = "-strong:4"))
    expect_equal(isa_data$adjacency_matrices$a_p["A001", "P002"], "-strong:4")
    expect_equal(parse_linked(isa_data$activities$LinkedP[1]), c("P001", "P002"))
    expect_equal(parse_linked(pd()$data$isa_data$activities$LinkedP[1]), c("P001", "P002"))

    # remove A001 -> P001
    session$setInputs(adj_matrix_view_cell_edit = list(row = 1, col = 1, value = ""))
    expect_equal(isa_data$adjacency_matrices$a_p["A001", "P001"], "")
    expect_equal(parse_linked(isa_data$activities$LinkedP[1]), "P002")

    # a refused edit changes nothing
    session$setInputs(adj_matrix_view_cell_edit = list(row = 2, col = 1, value = "maybe"))
    expect_equal(isa_data$activities$LinkedP[2], "")
  })
})

test_that("the element tables say where links are edited, and the matrix table how", {
  tools <- as.character(element_table_tools_ui(shiny::NS("isa"), "a", ml_i18n))
  expect_match(tools, "modules.isa.data_entry.common.links_edit_hint", fixed = TRUE)
  expect_match(tools, "modules.isa.data_entry.common.table_edit_hint", fixed = TRUE)   # kept
  src <- paste(readLines(file.path(dirname(dirname(getwd())), "modules", "isa_data_entry_module.R"),
                         warn = FALSE), collapse = "\n")
  expect_match(src, "modules.isa.data_entry.matrix.cell_edit_hint", fixed = TRUE)
})
