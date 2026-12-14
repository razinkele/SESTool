# tests/testthat/test-isa-table-editing.R
# User feedback 2026-12-10 "Not possible to edit" / 2026-12-14 "No data":
# after loading a project (.rds or Excel) the Standard Entry showed Exercise 0
# empty and the element tables were read-only, so loaded elements could be
# neither corrected nor deleted. These pure helpers back the editable tables,
# the "Delete selected" buttons and the Exercise 0 pre-fill.
source_for_test("functions/matrix_from_linked.R")
source_for_test("functions/isa_form_builders.R")

gb_df <- function() data.frame(
  ID = c("GB001", "GB002"), Name = c("Fish catch", "Tourism"),
  Type = c("Provisioning", "Cultural"), Description = c("", ""),
  stringsAsFactors = FALSE)

# ---- exercise0_values ------------------------------------------------------

test_that("exercise0_values returns the saved case info", {
  v <- exercise0_values(list(name = "Baltic", description = "Desc",
                             geographic_scope = "Baltic Sea", temporal_scope = "2000-2024",
                             welfare_impacts = "W", key_stakeholders = "K"))
  expect_equal(v$name, "Baltic")
  expect_equal(v$geographic_scope, "Baltic Sea")
  expect_equal(v$key_stakeholders, "K")
})

test_that("exercise0_values falls back to project metadata when nothing was saved", {
  v <- exercise0_values(list(), list(project_name = "My project", da_site = "Lithuania",
                                     focal_issue = "Offshore wind"))
  expect_equal(v$name, "My project")
  expect_equal(v$geographic_scope, "Lithuania")
  expect_equal(v$description, "Offshore wind")
  expect_equal(v$temporal_scope, "")
})

test_that("exercise0_values tolerates NULL, NA and empty-list fields", {
  v <- exercise0_values(list(name = NA, description = list()), NULL)
  expect_true(all(vapply(v, function(x) identical(x, ""), logical(1))))
  expect_setequal(names(v), c("name", "description", "geographic_scope", "temporal_scope",
                              "welfare_impacts", "key_stakeholders"))
})

# ---- isa_table_locked_cols -------------------------------------------------

test_that("ID, Linked* and registry columns are locked; others editable", {
  cols <- c("ID", "Name", "Type", "LinkedGB", "linkedes", "Registry_Id", "Description")
  expect_equal(isa_table_locked_cols(cols), c(1L, 4L, 5L, 6L))
})

# ---- apply_element_cell_edit -----------------------------------------------

test_that("a description edit updates the cell", {
  res <- apply_element_cell_edit(gb_df(), row = 2, col = 4, value = "Beach visits")
  expect_true(res$ok)
  expect_equal(res$df$Description[2], "Beach visits")
  expect_null(res$renamed)
})

test_that("a name edit is trimmed and reported as a rename", {
  res <- apply_element_cell_edit(gb_df(), row = 1, col = 2, value = "  Fish landings ")
  expect_true(res$ok)
  expect_equal(res$df$Name[1], "Fish landings")
  expect_equal(res$renamed, list(id = "GB001", old = "Fish catch", new = "Fish landings"))
})

test_that("lowercase loaded frames (name/id columns) are handled", {
  df <- gb_df(); names(df) <- tolower(names(df))
  res <- apply_element_cell_edit(df, row = 1, col = 2, value = "Fish landings")
  expect_true(res$ok)
  expect_equal(res$renamed$id, "GB001")
})

test_that("a blank or duplicate name is refused and the frame is unchanged", {
  blank <- apply_element_cell_edit(gb_df(), row = 1, col = 2, value = "   ")
  expect_false(blank$ok)
  expect_equal(blank$error_key, "modules.isa.data_entry.common.name_required")
  expect_identical(blank$df, gb_df())

  dup <- apply_element_cell_edit(gb_df(), row = 1, col = 2, value = "tourism")
  expect_false(dup$ok)
  expect_equal(dup$error_key, "modules.isa.data_entry.common.name_duplicate")
})

test_that("a locked column or an out-of-range cell is refused", {
  expect_false(apply_element_cell_edit(gb_df(), row = 1, col = 1, value = "X")$ok)
  expect_false(apply_element_cell_edit(gb_df(), row = 9, col = 2, value = "X")$ok)
  expect_false(apply_element_cell_edit(gb_df(), row = 1, col = 9, value = "X")$ok)
})

# ---- rename_element_in_matrices --------------------------------------------

test_that("a rename follows into name-keyed matrices on the right side only", {
  m <- matrix(c("+", ""), 1, 2, dimnames = list("Fish stock", c("Fish catch", "Tourism")))
  m2 <- matrix("", 1, 1, dimnames = list("Fish catch", "Fishers"))  # gb_d: GB on rows
  am <- list(es_gb = m, gb_d = m2)
  ue <- list(es_gb = matrix(FALSE, 1, 2, dimnames = dimnames(m)))
  out <- rename_element_in_matrices(am, ue, "gb", "Fish catch", "Fish landings")
  expect_equal(colnames(out$am$es_gb), c("Fish landings", "Tourism"))
  expect_equal(rownames(out$am$es_gb), "Fish stock")
  expect_equal(rownames(out$am$gb_d), "Fish landings")
  expect_equal(colnames(out$ue$es_gb), c("Fish landings", "Tourism"))
  expect_equal(out$am$es_gb["Fish stock", "Fish landings"], "+")
})

test_that("ID-keyed matrices are untouched by a rename", {
  m <- matrix("+", 1, 1, dimnames = list("ES001", "GB001"))
  out <- rename_element_in_matrices(list(es_gb = m), list(), "gb", "Fish catch", "X")
  expect_identical(out$am$es_gb, m)
})

test_that("a rename does not touch another category's matrices with the same name", {
  m <- matrix("", 1, 1, dimnames = list("Fish catch", "Fish catch2"))  # a_p
  out <- rename_element_in_matrices(list(a_p = m), list(), "gb", "Fish catch", "X")
  expect_identical(out$am$a_p, m)
})

# ---- delete_isa_elements ---------------------------------------------------

test_that("deleting elements drops their rows, matrix rows/cols and links to them", {
  es <- data.frame(ID = c("ES001", "ES002"), Name = c("Fish stock", "Beach"),
                   LinkedGB = c("GB001|GB002", "GB002"), stringsAsFactors = FALSE)
  elements <- list(goods_benefits = gb_df(), ecosystem_services = es)
  am <- list(es_gb = matrix(c("+", "", "+", "+"), 2, 2,
                            dimnames = list(c("ES001", "ES002"), c("GB001", "GB002"))),
             gb_d = matrix("+", 1, 1, dimnames = list("Fish catch", "D001")))
  ue <- list(es_gb = matrix(FALSE, 2, 2, dimnames = dimnames(am$es_gb)))

  out <- delete_isa_elements(elements, "goods_benefits", "GB001", am, ue, cat = "gb")

  expect_equal(out$elements$goods_benefits$ID, "GB002")
  expect_equal(out$elements$ecosystem_services$LinkedGB, c("GB002", "GB002"))
  expect_equal(colnames(out$am$es_gb), "GB002")
  expect_equal(colnames(out$ue$es_gb), "GB002")
  expect_equal(nrow(out$am$gb_d), 0L)           # name-keyed row pruned too
  expect_equal(out$removed_ids, "GB001")
})

test_that("deleting nothing changes nothing", {
  elements <- list(goods_benefits = gb_df())
  out <- delete_isa_elements(elements, "goods_benefits", character(0), list(), list())
  expect_identical(out$elements, elements)
  expect_length(out$removed_ids, 0)
})

# ---- review findings (PR #212) ---------------------------------------------

test_that("a name equal to an element ID is refused", {
  res <- apply_element_cell_edit(gb_df(), row = 1, col = 2, value = "gb002")
  expect_false(res$ok)
  expect_equal(res$error_key, "modules.isa.data_entry.common.name_is_an_id")
})

test_that("a rename never touches an ID-keyed axis, even if names look like IDs", {
  m <- matrix("+", 1, 2, dimnames = list("ES001", c("GB001", "GB002")))
  out <- rename_element_in_matrices(list(es_gb = m), list(), "gb", "GB002", "Tourism",
                                    ids = c("GB001", "GB002"))
  expect_identical(out$am$es_gb, m)
  out2 <- rename_element_in_matrices(list(es_gb = m), list(), "gb", "Fish", "GB002",
                                     ids = c("GB001", "GB002"))
  expect_identical(out2$am$es_gb, m)
})

test_that("deleting by name prunes only the deleted category's axis", {
  # name-keyed es_gb where an ES and a GB are both called "Fish"
  m <- matrix(c("+", "+", "", "+"), 2, 2,
              dimnames = list(c("Fish", "Beach"), c("Fish", "Tourism")))
  gb <- data.frame(ID = c("GB001", "GB002"), Name = c("Fish", "Tourism"), stringsAsFactors = FALSE)
  out <- delete_isa_elements(list(goods_benefits = gb), "goods_benefits", "GB001",
                             list(es_gb = m), list(), cat = "gb")
  expect_equal(colnames(out$am$es_gb), "Tourism")
  expect_equal(rownames(out$am$es_gb), c("Fish", "Beach"))   # the ES "Fish" survives
})
