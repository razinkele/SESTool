# User feedback 2026-12-21 "Can not edit connections": the link columns of the
# ISA Data Entry tables are fixed. Links of an element that has no form are
# edited in the matrix review table; the element table now says so and its
# link column follows such an edit.
source_for_test(c("functions/data_structure.R",
                  "modules/isa_data_entry_module.R",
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

# Two categories without any link have no stored matrix; the review table then
# had nothing to edit, so a first link could not be entered there.
ml_isa <- function() {
  list(activities = ml_activities(),
       pressures = data.frame(ID = c("P001", "P002"), Name = c("Bycatch", "Noise"),
                              stringsAsFactors = FALSE))
}

test_that("the review table offers an empty grid when no matrix is stored", {
  m <- matrix_for_review(ml_isa(), list(), "a_p")
  expect_equal(dimnames(m), list(c("A001", "A002"), c("P001", "P002")))
  expect_true(all(m == ""))
  expect_equal(dim(matrix_for_review(ml_isa(), NULL, "a_p")), c(2L, 2L))
  expect_null(matrix_for_review(list(activities = ml_activities()), list(), "a_p"))   # no pressures
  expect_null(matrix_for_review(ml_isa(), list(), "d_a"))                             # no drivers
})

test_that("a stored matrix is shown as it is, and gains elements added since", {
  stored <- ml_a_p()
  expect_identical(matrix_for_review(ml_isa(), list(a_p = stored), "a_p"), stored)
  one <- matrix("-strong:4", 1, 1, dimnames = list("A001", "P001"))
  m <- matrix_for_review(ml_isa(), list(a_p = one), "a_p")
  expect_equal(dimnames(m), list(c("A001", "A002"), c("P001", "P002")))
  expect_equal(m["A001", "P001"], "-strong:4")
  expect_equal(sum(m != ""), 1L)
  # rows of elements that are no longer listed are kept, after the listed ones
  orphan <- matrix(c("", "+weak:2"), 2, 1, dimnames = list(c("A001", "A009"), "P001"))
  kept <- matrix_for_review(ml_isa(), list(a_p = orphan), "a_p")
  expect_equal(kept["A009", "P001"], "+weak:2")
  expect_equal(rownames(kept), c("A001", "A002", "A009"))
  # a matrix whose rows are all of unlisted elements matches nothing: unchanged
  only_orphan <- matrix("+weak:2", 1, 1, dimnames = list("A009", "P001"))
  expect_identical(matrix_for_review(ml_isa(), list(a_p = only_orphan), "a_p"), only_orphan)
  # the diagram reads a matrix by position: rows and columns follow the
  # elements' order, each cell staying with its names
  swapped <- matrix(c("", "+weak:2"), 2, 1, dimnames = list(c("A002", "A001"), "P002"))
  ordered <- matrix_for_review(ml_isa(), list(a_p = swapped), "a_p")
  expect_equal(dimnames(ordered), list(c("A001", "A002"), c("P001", "P002")))
  expect_equal(ordered["A001", "P002"], "+weak:2")
  expect_equal(sum(ordered != ""), 1L)
  # rows or columns keyed by element names, not IDs (older projects, the
  # example project): shown unchanged, never extended with empty ID rows
  by_name <- matrix("+weak:2", 1, 1, dimnames = list("Fishing", "P001"))
  expect_identical(matrix_for_review(ml_isa(), list(a_p = by_name), "a_p"), by_name)
  by_name_col <- matrix("+weak:2", 1, 1, dimnames = list("A001", "Bycatch"))
  expect_identical(matrix_for_review(ml_isa(), list(a_p = by_name_col), "a_p"), by_name_col)
  # a name twice cannot be matched: shown unchanged
  twice <- matrix("+weak:2", 2, 1, dimnames = list(c("A001", "A001"), "P001"))
  expect_identical(matrix_for_review(ml_isa(), list(a_p = twice), "a_p"), twice)
  # a matrix without names is shown unchanged
  bare <- matrix("+medium:3", 1, 1)
  expect_identical(matrix_for_review(ml_isa(), list(a_p = bare), "a_p"), bare)
})

test_that("the user-edited flags follow the grid, earlier edits stay flagged", {
  one <- matrix("-strong:4", 1, 1, dimnames = list("A001", "P001"))
  flag <- matrix(TRUE, 1, 1, dimnames = list("A001", "P001"))
  out <- matrices_for_review_edit(ml_isa(), list(a_p = one), list(a_p = flag), "a_p")
  expect_equal(dim(out$am$a_p), c(2L, 2L))
  expect_equal(dimnames(out$ue$a_p), dimnames(out$am$a_p))
  expect_true(out$ue$a_p["A001", "P001"])
  expect_equal(sum(out$ue$a_p), 1L)
  same <- matrices_for_review_edit(ml_isa(), list(a_p = ml_a_p()), list(), "a_p")
  expect_identical(same$am$a_p, ml_a_p())                    # aligned: untouched
  expect_null(same$ue$a_p)
})

test_that("ISA Data Entry: a first link between two categories can be entered in the matrix table", {
  pd <- reactiveVal(list(data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = ml_i18n), {
    session$setInputs(adj_matrix_select = "a_p")   # first flush: load observer runs once
    isa_data$activities <- data.frame(ID = c("A001", "A002"), Name = c("Fishing", "Tourism"),
                                      LinkedP = "", stringsAsFactors = FALSE)
    isa_data$pressures <- data.frame(ID = c("P001", "P002"), Name = c("Bycatch", "Noise"),
                                     stringsAsFactors = FALSE)
    isa_data$adjacency_matrices <- list()          # no a_p matrix stored

    session$setInputs(adj_matrix_view_cell_edit = list(row = 2, col = 1, value = "+weak:2"))
    m <- isa_data$adjacency_matrices$a_p
    expect_equal(dimnames(m), list(c("A001", "A002"), c("P001", "P002")))
    expect_equal(m["A002", "P001"], "+weak:2")
    expect_equal(sum(m != ""), 1L)
    expect_true(isa_data$user_edited_matrices$a_p["A002", "P001"])
    expect_equal(parse_linked(isa_data$activities$LinkedP[2]), "P001")
    expect_equal(pd()$data$isa_data$adjacency_matrices$a_p["A002", "P001"], "+weak:2")
  })
})
