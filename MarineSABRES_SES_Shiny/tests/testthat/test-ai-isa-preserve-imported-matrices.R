# AI ISA auto-save must not rebuild the matrices of an imported model
# (Martinique model, 2026-11-27).
#
# After "Load SES Models" the AI ISA assistant recovers the project into its
# UI (step 11) and its auto-save writes it back via save_to_project_format().
# Its connection list only covers the link types it proposes, so rebuilding
# the matrices from it dropped every R->R, R->MPF and off-framework link: the
# 31-link Martinique model showed 13 links in the CLD. The Excel import was
# already protected through metadata$data_source == "excel_import"; the SES
# Models import sets "ses_models" and was not.

source_for_test("modules/ai_isa/data_persistence.R")

preserve_rv <- function() {
  list(
    elements = list(
      drivers = list(), activities = list(), pressures = list(),
      states = list(list(name = "Habitats")), impacts = list(), welfare = list(),
      responses = list(list(name = "Protected Areas"), list(name = "Local rules"))
    ),
    suggested_connections = list(),
    approved_connections = integer()
  )
}

imported_project <- function(source) {
  r_mpf <- matrix("", 2, 1, dimnames = list(c("Protected Areas", "Local rules"), "Habitats"))
  r_mpf["Protected Areas", "Habitats"] <- "+medium:3"
  r_r <- matrix("", 2, 2, dimnames = list(c("Protected Areas", "Local rules"), c("Protected Areas", "Local rules")))
  r_r["Local rules", "Protected Areas"] <- "+strong:3"
  list(data = list(isa_data = list(adjacency_matrices = list(r_mpf = r_mpf, r_r = r_r)),
                   metadata = list(data_source = source)))
}

for (src in c("ses_models", "excel_import")) {
  test_that(paste0("save_to_project_format keeps the matrices of a '", src, "' project"), {
    skip_if_not(exists("save_to_project_format", mode = "function"), "not available")
    before <- imported_project(src)
    after <- save_to_project_format(preserve_rv(), before, 3)
    expect_identical(after$data$isa_data$adjacency_matrices, before$data$isa_data$adjacency_matrices)
  })
}

test_that("an AI-assistant project still gets its matrices rebuilt", {
  skip_if_not(exists("save_to_project_format", mode = "function"), "not available")
  before <- imported_project("ai_assistant")
  after <- save_to_project_format(preserve_rv(), before, 3)
  expect_false(identical(after$data$isa_data$adjacency_matrices, before$data$isa_data$adjacency_matrices))
})
