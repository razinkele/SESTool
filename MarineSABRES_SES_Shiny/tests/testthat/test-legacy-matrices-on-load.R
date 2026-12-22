# Older projects, and the bundled example, keep forward links under the reverse
# matrix names (a_d holding Drivers x Activities links) keyed by element NAMES.
# Saving Exercise 5 after loading one rebuilt "d_a" from each driver's single
# "Linked to" value; from then on the diagram ignored "a_d", and the example's
# other D -> A links (and the loops through them) were gone (feedback 66,
# live check 2026-12-22). Such matrices are now converted when a project loads.
source_for_test(c("functions/data_structure.R",
                  "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R",
                  "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R",
                  "functions/visnetwork_helpers.R",
                  "functions/network_analysis.R",
                  "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

lm_example <- function() {
  td <- getwd()
  root <- if (basename(td) == "testthat") dirname(dirname(td)) else td
  readRDS(file.path(root, "data", "example_baltic_sea_fisheries.rds"))
}
lm_links <- function(m) sum(!is.na(m) & nzchar(m))
lm_ids <- function(df) as.character(df[[match("id", tolower(names(df)))]])

test_that("loading the example converts its reverse-named matrices to forward, ID-keyed ones", {
  raw <- lm_example()$data$isa_data
  isa <- normalize_json_project_data(lm_example())$data$isa_data
  am <- isa$adjacency_matrices
  pairs <- c(a_d = "d_a", p_a = "a_p", mpf_p = "p_mpf", es_mpf = "mpf_es", gb_es = "es_gb", d_gb = "gb_d")
  for (old in names(pairs)) {
    fwd <- pairs[[old]]
    if (is.null(raw$adjacency_matrices[[old]])) next
    expect_null(am[[old]], info = old)
    expect_true(is.matrix(am[[fwd]]), info = fwd)
    expect_equal(lm_links(am[[fwd]]), lm_links(raw$adjacency_matrices[[old]]), info = fwd)
  }
  # full size, in element order, keyed by IDs
  expect_identical(rownames(am$d_a), lm_ids(isa$drivers))
  expect_identical(colnames(am$d_a), lm_ids(isa$activities))
  # a cell lands on the right pair: row 2 of the old a_d is the second driver
  # (D002), its first link the first activity (A001)
  expect_identical(am$d_a[lm_ids(isa$drivers)[2], lm_ids(isa$activities)[1]],
                   raw$adjacency_matrices$a_d[2, 1])
  # the feedback matrix d_gb (GB x D under the old name) becomes gb_d
  expect_identical(am$gb_d[lm_ids(isa$goods_benefits)[1], lm_ids(isa$drivers)[1]], "-weak")
})

test_that("every converted link is listed in its element's Linked-to column", {
  isa <- normalize_json_project_data(lm_example())$data$isa_data
  d <- isa$drivers
  col <- names(d)[match("linkeda", tolower(names(d)))]
  for (i in seq_len(nrow(d))) {
    id <- lm_ids(d)[i]
    in_matrix <- colnames(isa$adjacency_matrices$d_a)[nzchar(isa$adjacency_matrices$d_a[id, ])]
    listed <- strsplit(d[[col]][i], "|", fixed = TRUE)[[1]]
    expect_true(all(in_matrix %in% listed), info = id)
    expect_false(any(grepl(":", listed)), info = id)   # bare IDs, no labels
  }
})

test_that("the conversion is idempotent and keeps the example's loops", {
  once <- normalize_json_project_data(lm_example())
  twice <- normalize_json_project_data(once)
  expect_identical(twice$data$isa_data$adjacency_matrices, once$data$isa_data$adjacency_matrices)
  isa <- once$data$isa_data
  nodes <- create_nodes_df(isa)
  edges <- create_edges_df(isa, isa$adjacency_matrices)
  expect_gt(length(find_all_cycles(nodes, edges, max_length = 8, max_cycles = 500)), 0)
})

test_that("a project already saved with both a_d and d_a gets the old links back", {
  isa <- lm_example()$data$isa_data
  dids <- as.character(isa$drivers$ID); aids <- as.character(isa$activities$ID)
  # what an Exercise 5 save made of it: d_a with the one declared link per driver
  isa$adjacency_matrices$d_a <- matrix("", length(dids), length(aids), dimnames = list(dids, aids))
  isa$adjacency_matrices$d_a[dids[1], aids[2]] <- "+strong:4"   # a link the user added
  out <- migrate_legacy_matrices(isa)$adjacency_matrices
  expect_null(out$a_d)
  expect_identical(out$d_a[dids[1], aids[2]], "+strong:4")        # kept
  expect_identical(out$d_a[dids[2], aids[1]], isa$adjacency_matrices$a_d[2, 1])  # restored
  expect_equal(lm_links(out$d_a), lm_links(isa$adjacency_matrices$a_d) + 1)
})

test_that("the merge leaves a cell the user cleared in the matrix table empty", {
  isa <- lm_example()$data$isa_data
  dids <- as.character(isa$drivers$ID); aids <- as.character(isa$activities$ID)
  isa$adjacency_matrices$d_a <- matrix("", length(dids), length(aids), dimnames = list(dids, aids))
  isa$adjacency_matrices$d_a[dids[1], aids[1]] <- "+strong:4"
  isa$user_edited_matrices <- list(d_a = matrix(FALSE, length(dids), length(aids), dimnames = list(dids, aids)))
  isa$user_edited_matrices$d_a[dids[2], aids[1]] <- TRUE         # cleared on purpose
  out <- migrate_legacy_matrices(isa)
  expect_identical(out$adjacency_matrices$d_a[dids[2], aids[1]], "")
  expect_identical(out$adjacency_matrices$d_a[dids[2], aids[2]], isa$adjacency_matrices$a_d[2, 2])
  expect_true(out$user_edited_matrices$d_a[dids[2], aids[1]])
})

test_that("a genuine reverse matrix and one without names are left as they are", {
  isa <- list(
    drivers = data.frame(ID = c("D001", "D002"), Name = c("Demand", "Jobs"), stringsAsFactors = FALSE),
    activities = data.frame(ID = c("A001", "A002"), Name = c("Fishing", "Tourism"), stringsAsFactors = FALSE),
    adjacency_matrices = list(
      # A -> D links (rows are activities): an off-framework link, not an alias
      a_d = matrix(c("+medium:3", "", "", ""), 2, 2, dimnames = list(c("A001", "A002"), c("D001", "D002"))),
      d_a = matrix(c("", "+strong:4", "", ""), 2, 2, dimnames = list(c("D001", "D002"), c("A001", "A002"))),
      p_a = matrix(c("+", "", "", ""), 2, 2)   # no names: cannot be placed
    ))
  out <- migrate_legacy_matrices(isa)
  expect_identical(out$adjacency_matrices$a_d, isa$adjacency_matrices$a_d)
  expect_identical(out$adjacency_matrices$d_a, isa$adjacency_matrices$d_a)
  expect_identical(out$adjacency_matrices$p_a, isa$adjacency_matrices$p_a)
})

test_that("a matrix naming an element that does not exist is left as it is", {
  isa <- list(
    drivers = data.frame(ID = "D001", Name = "Demand", stringsAsFactors = FALSE),
    activities = data.frame(ID = "A001", Name = "Fishing", stringsAsFactors = FALSE),
    adjacency_matrices = list(a_d = matrix("+medium", 1, 1, dimnames = list("Demand", "Gone activity"))))
  expect_identical(migrate_legacy_matrices(isa), isa)
})

test_that("Standard Entry: saving Exercise 5 after loading the example keeps all its D -> A links", {
  project <- normalize_json_project_data(lm_example())
  before <- project$data$isa_data$adjacency_matrices$d_a
  pd <- reactiveVal(project)
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = list(t = function(x, ...) x)), {
    session$setInputs(adj_matrix_select = "d_a")   # first flush: the load observer runs
    # before: no forward d_a, so the load rebuilt it from each driver's single
    # "Linked to" value and asked for signs, hiding the other links
    expect_null(sign_choice$pending())
    expect_equal(lm_links(isa_data$adjacency_matrices$d_a), lm_links(before))
    session$setInputs(add_d = 1)
    did <- tail(isa_data$d_panel_ids, 1)
    aid <- colnames(before)[1]
    do.call(session$setInputs, setNames(list("New driver", paste0(aid, ": x")),
                                        paste0(c("d_name_", "d_linkeda_"), did)))
    session$setInputs(save_ex5 = 1)
    p <- sign_choice$pending()
    expect_false(is.null(p))
    message("asked: ", paste(p$keys, collapse = ", "))
    new_key <- paste0(did, "|", aid)
    expect_true(new_key %in% p$keys)
    # any other link asked is one a driver's own "Linked to" lists but the old
    # matrix lacks: a declared link without a sign (before, its label was read
    # as an unknown ID and ignored)
    raw_d <- lm_example()$data$isa_data$drivers
    for (k in setdiff(p$keys, new_key)) {
      parts <- strsplit(k, "|", fixed = TRUE)[[1]]
      listed <- trimws(sub(":.*$", "", strsplit(raw_d$LinkedA[raw_d$ID == parts[1]], "|", fixed = TRUE)[[1]]))
      expect_true(parts[2] %in% listed, info = k)
      expect_false(nzchar(before[parts[1], parts[2]]), info = k)
    }
    answer_sign_dialog(session, p, setNames(rep("+", length(p$keys)), p$keys))
    after <- isa_data$adjacency_matrices$d_a
    for (r in rownames(before)) for (cc in colnames(before)) {
      # same sign and strength; a save adds the element's confidence ("+medium" -> "+medium:3")
      if (nzchar(before[r, cc])) expect_identical(sub(":.*$", "", after[r, cc]), sub(":.*$", "", before[r, cc]),
                                                  info = paste(r, cc))
    }
    expect_equal(lm_links(after), lm_links(before) + length(p$keys))
    saved <- pd()$data$isa_data
    expect_null(saved$adjacency_matrices$a_d)
    edges <- create_edges_df(saved, saved$adjacency_matrices)
    expect_gt(length(find_all_cycles(create_nodes_df(saved), edges, max_length = 8, max_cycles = 500)), 0)
  })
})

test_that("Standard Entry's load step converts the raw example and asks for no signs", {
  # recover_isa_data() is what every load into Standard Entry runs (also for
  # autosave restores, which skip normalize_json_project_data())
  raw <- lm_example()$data$isa_data
  rec <- recover_isa_data(raw)
  expect_equal(nrow(rec$unsigned_links), 0)
  expect_null(rec$adjacency_matrices$a_d)
  expect_equal(lm_links(rec$adjacency_matrices$d_a), lm_links(raw$adjacency_matrices$a_d))
})

test_that("a loaded row's label-form Linked-to value is saved as bare IDs", {
  ex <- data.frame(ID = "D001", Name = "Demand", LinkedA = "A001: Fishing|A002", stringsAsFactors = FALSE)
  out <- merge_collected_with_existing(ex, data.frame(), "D001", character(0), c("Name", "LinkedA"))
  expect_identical(out$LinkedA, "A001|A002")
})
