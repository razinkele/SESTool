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

test_that("each element's Linked-to column lists exactly its converted links", {
  isa <- normalize_json_project_data(lm_example())$data$isa_data
  d <- isa$drivers
  col <- names(d)[match("linkeda", tolower(names(d)))]
  for (i in seq_len(nrow(d))) {
    id <- lm_ids(d)[i]
    in_matrix <- colnames(isa$adjacency_matrices$d_a)[nzchar(isa$adjacency_matrices$d_a[id, ])]
    listed <- strsplit(d[[col]][i], "|", fixed = TRUE)[[1]]
    expect_setequal(listed[nzchar(listed)], in_matrix)   # the matrix wins: listed-only links dropped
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
    # "Linked to" value and asked for all of them, hiding the other links. Now
    # the old links are kept and nothing is asked (the matrix wins).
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
    expect_identical(p$keys, paste0(did, "|", aid))              # only the new link
    answer_sign_dialog(session, p, setNames("+", p$keys))
    after <- isa_data$adjacency_matrices$d_a
    for (r in rownames(before)) for (cc in colnames(before)) {
      # same sign and strength; a save adds the element's confidence ("+medium" -> "+medium:3")
      if (nzchar(before[r, cc])) expect_identical(sub(":.*$", "", after[r, cc]), sub(":.*$", "", before[r, cc]),
                                                  info = paste(r, cc))
    }
    expect_equal(lm_links(after), lm_links(before) + 1)
    saved <- pd()$data$isa_data
    expect_null(saved$adjacency_matrices$a_d)
    edges <- create_edges_df(saved, saved$adjacency_matrices)
    expect_gt(length(find_all_cycles(create_nodes_df(saved), edges, max_length = 8, max_cycles = 500)), 0)
  })
})

test_that("Standard Entry's load step converts the raw example and asks for no signs", {
  # recover_isa_data() is what every load into Standard Entry runs (also for
  # autosave restores and Import Data, which skip normalize_json_project_data())
  raw <- lm_example()$data$isa_data
  rec <- recover_isa_data(raw)
  expect_equal(nrow(rec$unsigned_links), 0)
  expect_null(rec$adjacency_matrices$a_d)
  expect_equal(lm_links(rec$adjacency_matrices$d_a), lm_links(raw$adjacency_matrices$a_d))
  # the driver whose "Linked to" named an activity the old matrix lacks no longer lists it
  d <- rec$elements$drivers   # recover_isa_data() returns element tables under $elements
  col <- names(d)[match("linkeda", tolower(names(d)))]
  expect_false(is.na(col))
  d6 <- as.character(d[[col]][as.character(d[[names(d)[match("id", tolower(names(d)))]]]) == "D006"])
  expect_length(d6, 1)
  expect_false("A006" %in% strsplit(d6, "|", fixed = TRUE)[[1]])
})

test_that("a reverse matrix that reads both ways (a name shared by both categories) is left alone", {
  isa <- list(
    drivers = data.frame(ID = "D001", Name = "Fishing effort", stringsAsFactors = FALSE),
    activities = data.frame(ID = "A001", Name = "Fishing effort", stringsAsFactors = FALSE),
    adjacency_matrices = list(
      a_d = matrix("-weak:2", 1, 1, dimnames = list("Fishing effort", "Fishing effort")),
      d_a = matrix("+strong:4", 1, 1, dimnames = list("D001", "A001"))))
  out <- migrate_legacy_matrices(isa)
  expect_identical(out$adjacency_matrices$a_d, isa$adjacency_matrices$a_d)
  expect_identical(out$adjacency_matrices$d_a, isa$adjacency_matrices$d_a)
})

test_that("edited-cell flags are re-keyed with their matrix and move with migrated cells", {
  isa <- list(
    drivers = data.frame(ID = c("D001", "D002"), Name = c("Demand", "Jobs"), stringsAsFactors = FALSE),
    activities = data.frame(ID = c("A001", "A002"), Name = c("Fishing", "Tourism"), stringsAsFactors = FALSE),
    adjacency_matrices = list(
      a_d = matrix(c("+medium", "", "", "-weak"), 2, 2, dimnames = list(c("Demand", "Jobs"), c("Fishing", "Tourism")))),
    user_edited_matrices = list(
      a_d = matrix(c(FALSE, FALSE, FALSE, TRUE), 2, 2, dimnames = list(c("Demand", "Jobs"), c("Fishing", "Tourism")))))
  out <- migrate_legacy_matrices(isa)
  expect_identical(out$adjacency_matrices$d_a["D002", "A002"], "-weak")
  expect_true(out$user_edited_matrices$d_a["D002", "A002"])     # the moved cell keeps its flag
  expect_false(out$user_edited_matrices$d_a["D001", "A001"])
  expect_null(out$user_edited_matrices$a_d)

  # a name-keyed forward matrix and its flags
  isa2 <- isa
  isa2$adjacency_matrices <- list(d_a = isa$adjacency_matrices$a_d)
  isa2$user_edited_matrices <- list(d_a = isa$user_edited_matrices$a_d)
  out2 <- migrate_legacy_matrices(isa2)
  expect_identical(rownames(out2$user_edited_matrices$d_a), c("D001", "D002"))
  expect_true(out2$user_edited_matrices$d_a["D002", "A002"])
})

test_that("a cleared cell stays cleared when the whole forward matrix is empty", {
  isa <- lm_example()$data$isa_data
  dids <- as.character(isa$drivers$ID); aids <- as.character(isa$activities$ID)
  isa$adjacency_matrices$d_a <- matrix("", length(dids), length(aids), dimnames = list(dids, aids))
  isa$user_edited_matrices <- list(d_a = matrix(FALSE, length(dids), length(aids), dimnames = list(dids, aids)))
  isa$user_edited_matrices$d_a[dids[1], aids[1]] <- TRUE        # the user cleared D001 -> A001
  out <- migrate_legacy_matrices(isa)$adjacency_matrices$d_a
  expect_identical(out[dids[1], aids[1]], "")
  expect_equal(lm_links(out), lm_links(isa$adjacency_matrices$a_d) - 1)
})

test_that("the older forward names p_mp and mp_es get their links into Linked-to", {
  isa <- list(
    pressures = data.frame(ID = "P001", Name = "Noise", LinkedMPF = "", stringsAsFactors = FALSE),
    marine_processes = data.frame(ID = "MPF001", Name = "Fish behaviour", stringsAsFactors = FALSE),
    adjacency_matrices = list(p_mp = matrix("-medium", 1, 1, dimnames = list("Noise", "Fish behaviour"))))
  out <- migrate_legacy_matrices(isa)
  expect_identical(out$adjacency_matrices$p_mp["P001", "MPF001"], "-medium")
  expect_identical(out$pressures$LinkedMPF, "MPF001")
})

test_that("a loaded row's label-form Linked-to value is saved as bare IDs", {
  ex <- data.frame(ID = "D001", Name = "Demand", LinkedA = "A001: Fishing|A002", stringsAsFactors = FALSE)
  out <- merge_collected_with_existing(ex, data.frame(), "D001", character(0), c("Name", "LinkedA"))
  expect_identical(out$LinkedA, "A001|A002")
})

test_that("a Linked-to column shared by p_mp and p_mpf lists the links of both", {
  isa <- list(
    pressures = data.frame(ID = "P001", Name = "Noise", LinkedMPF = "MPF002", stringsAsFactors = FALSE),
    marine_processes = data.frame(ID = c("MPF001", "MPF002"), Name = c("Fish behaviour", "Mixing"),
                                  stringsAsFactors = FALSE),
    adjacency_matrices = list(
      p_mpf = matrix(c("", "+medium:3"), 1, 2, dimnames = list("P001", c("MPF001", "MPF002"))),
      p_mp  = matrix("-medium", 1, 1, dimnames = list("Noise", "Fish behaviour"))))
  out <- migrate_legacy_matrices(isa)
  expect_setequal(strsplit(out$pressures$LinkedMPF, "|", fixed = TRUE)[[1]], c("MPF001", "MPF002"))
})

test_that("#233 + #234: an older project's G&B -> D links survive adding a loop row in Exercise 6", {
  raw <- lm_example()
  isa <- raw$data$isa_data
  gb_names <- as.character(isa$goods_benefits[[match("name", tolower(names(isa$goods_benefits)))]])
  d_names <- as.character(isa$drivers[[match("name", tolower(names(isa$drivers)))]])
  # the older layout: G&B x D links under the reverse name d_gb, keyed by names
  old <- matrix("", length(gb_names), length(d_names), dimnames = list(gb_names, d_names))
  old[1, 1] <- "+medium"; old[2, 2] <- "-weak"
  raw$data$isa_data$adjacency_matrices$d_gb <- old
  project <- normalize_json_project_data(raw)
  gb_d <- project$data$isa_data$adjacency_matrices$gb_d
  expect_null(project$data$isa_data$adjacency_matrices$d_gb)
  expect_equal(lm_links(gb_d), 2)
  gb_ids <- rownames(gb_d); d_ids <- colnames(gb_d)
  pd <- reactiveVal(project)
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = list(t = function(x, ...) x)), {
    session$setInputs(adj_matrix_select = "gb_d")   # first flush: the load observer runs
    expect_null(sign_choice$pending())
    isa_data$loop_connections <- data.frame(DriverID = d_ids[3], GBID = gb_ids[3], Effect = "+",
                                            Strength = "strong", Confidence = 4, Mechanism = "",
                                            stringsAsFactors = FALSE)
    session$setInputs(save_ex6 = 1)
    m <- isa_data$adjacency_matrices$gb_d
    expect_identical(sub(":.*$", "", m[gb_ids[1], d_ids[1]]), "+medium")   # converted links kept
    expect_identical(sub(":.*$", "", m[gb_ids[2], d_ids[2]]), "-weak")
    expect_identical(m[gb_ids[3], d_ids[3]], "+strong:4")                   # the new loop row
    expect_equal(lm_links(m), 3)
  })
})
