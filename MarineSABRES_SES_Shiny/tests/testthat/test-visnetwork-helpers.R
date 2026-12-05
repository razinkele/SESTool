test_that("create_edges_df deduplicates edges from overlapping matrices", {
  skip_if_not(exists("create_edges_df", mode = "function"),
              "create_edges_df not available")

  # Create ISA data with one response and one pressure
  isa_data <- list(
    drivers = data.frame(id = "D1", name = "Driver1", stringsAsFactors = FALSE),
    activities = data.frame(id = "A1", name = "Activity1", stringsAsFactors = FALSE),
    pressures = data.frame(id = "P1", name = "Pressure1", stringsAsFactors = FALSE),
    marine_processes = NULL,
    ecosystem_services = NULL,
    goods_benefits = NULL,
    responses = data.frame(id = "R1", name = "Response1", stringsAsFactors = FALSE)
  )

  # Create BOTH r_p and p_r matrices (should produce same edge)
  r_p_mat <- matrix("+", nrow = 1, ncol = 1,
                     dimnames = list("Response1", "Pressure1"))
  p_r_mat <- matrix("+", nrow = 1, ncol = 1,
                     dimnames = list("Pressure1", "Response1"))

  adj_matrices <- list(r_p = r_p_mat, p_r = p_r_mat)

  edges <- create_edges_df(isa_data, adj_matrices)

  # Edge IDs are built as PREFIX_INDEX (e.g., "R_1", "P_1")
  # Should have exactly 1 R->P edge, not 2
  r_to_p <- edges[edges$from == "R_1" & edges$to == "P_1", ]
  expect_equal(nrow(r_to_p), 1,
               info = "Duplicate edges from r_p and p_r matrices must be deduplicated")
})

# ---------------------------------------------------------------------------
# Task 4: Behavioral test — create_edges_df deduplicates gb_es/es_gb legacy matrices
# ---------------------------------------------------------------------------
test_that("create_edges_df deduplicates gb_es and es_gb legacy matrices", {
  skip_if_not(exists("create_edges_df", mode = "function"), "not available")
  isa_data <- list(
    drivers = NULL, activities = NULL, pressures = NULL,
    marine_processes = NULL,
    ecosystem_services = data.frame(id = "ES1", name = "Service1", stringsAsFactors = FALSE),
    goods_benefits = data.frame(id = "GB1", name = "Benefit1", stringsAsFactors = FALSE),
    responses = NULL
  )
  es_gb_mat <- matrix("+", nrow = 1, ncol = 1, dimnames = list("Service1", "Benefit1"))
  gb_es_mat <- matrix("+", nrow = 1, ncol = 1, dimnames = list("Benefit1", "Service1"))
  adj <- list(es_gb = es_gb_mat, gb_es = gb_es_mat)
  edges <- create_edges_df(isa_data, adj)
  es_to_gb <- edges[grepl("ES", edges$from) & grepl("GB", edges$to), ]
  expect_true(nrow(es_to_gb) <= 1,
              info = "Duplicate es_gb/gb_es edges must be deduplicated")
})

# ---------------------------------------------------------------------------
# Reverse-direction links next to forward ones (Martinique model, 2026-11-27)
# The Excel importer writes an off-framework A->D link to "a_d" and a P->A link
# to "p_a" (SOURCE x TARGET). When "d_a"/"a_p" also held links, create_edges_df()
# dropped them, so the CLD showed 28 of the model's 31 connections.
# Non-square fixture so a transposition cannot pass unnoticed.
# ---------------------------------------------------------------------------
reverse_link_fixture <- function() {
  isa <- list(
    drivers = data.frame(ID = c("d1", "d2"), Name = c("Economy", "Respect"), stringsAsFactors = FALSE),
    activities = data.frame(ID = c("a1", "a2", "a3"),
                            Name = c("Fisheries", "Tourism", "Farming"), stringsAsFactors = FALSE),
    pressures = data.frame(ID = c("p1", "p2"), Name = c("Pollution", "Erosion"), stringsAsFactors = FALSE),
    marine_processes = NULL, ecosystem_services = NULL, goods_benefits = NULL, responses = NULL
  )
  d_a <- matrix("", 2, 3, dimnames = list(isa$drivers$Name, isa$activities$Name))
  d_a["Respect", "Tourism"] <- "+medium:3"
  a_d <- matrix("", 3, 2, dimnames = list(isa$activities$Name, isa$drivers$Name))
  a_d["Fisheries", "Economy"] <- "+strong:4"
  a_d["Farming", "Economy"] <- "+medium:3"
  a_p <- matrix("", 3, 2, dimnames = list(isa$activities$Name, isa$pressures$Name))
  a_p["Farming", "Pollution"] <- "+strong:3"
  p_a <- matrix("", 2, 3, dimnames = list(isa$pressures$Name, isa$activities$Name))
  p_a["Pollution", "Fisheries"] <- "-strong:4"
  list(isa = isa, mats = list(d_a = d_a, a_d = a_d, a_p = a_p, p_a = p_a))
}

test_that("create_edges_df draws reverse-direction links next to forward ones", {
  skip_if_not(exists("create_edges_df", mode = "function"), "not available")
  fx <- reverse_link_fixture()
  edges <- create_edges_df(fx$isa, fx$mats)
  pairs <- paste(edges$from, edges$to, edges$polarity)
  expect_setequal(pairs, c(
    "D_2 A_2 +",   # Respect -> Tourism   (d_a)
    "A_1 D_1 +",   # Fisheries -> Economy (a_d)
    "A_3 D_1 +",   # Farming -> Economy   (a_d)
    "A_3 P_1 +",   # Farming -> Pollution (a_p)
    "P_1 A_1 -"    # Pollution -> Fisheries (p_a)
  ))
})

test_that("a reverse-named matrix that only mirrors its forward twin adds no edge", {
  skip_if_not(exists("create_edges_df", mode = "function"), "not available")
  fx <- reverse_link_fixture()
  mats <- fx$mats
  mats$a_d <- t(mats$d_a)  # legacy alias: same links, reverse name
  mats$p_a <- NULL
  edges <- create_edges_df(fx$isa, mats)
  expect_setequal(paste(edges$from, edges$to), c("D_2 A_2", "A_3 P_1"))
})

# ---------------------------------------------------------------------------
# Reverse-named matrices with no forward twin (Tuscan DA models, 2026-11-27)
# A lone "gb_es" / "d_gb" was drawn twice: once untransposed as if it were the
# forward matrix and once transposed by the legacy block, giving reversed and
# mis-wired arrows. The row/column names tell the two layouts apart.
# ---------------------------------------------------------------------------
lone_reverse_fixture <- function() {
  list(
    drivers = NULL, activities = NULL, pressures = NULL, marine_processes = NULL,
    ecosystem_services = data.frame(ID = c("es1", "es2", "es3"),
                                    Name = c("Fish provision", "Recreation", "Coastal protection"),
                                    stringsAsFactors = FALSE),
    goods_benefits = data.frame(ID = c("gb1", "gb2"), Name = c("Food", "Income"),
                                stringsAsFactors = FALSE),
    responses = NULL
  )
}

test_that("a lone genuine reverse matrix is drawn once, in its own direction", {
  skip_if_not(exists("create_edges_df", mode = "function"), "not available")
  isa <- lone_reverse_fixture()
  gb_es <- matrix("", 2, 3, dimnames = list(isa$goods_benefits$Name, isa$ecosystem_services$Name))
  gb_es["Income", "Coastal protection"] <- "+medium:3"   # GB_2 -> ES_3
  edges <- create_edges_df(isa, list(gb_es = gb_es))
  expect_setequal(paste(edges$from, edges$to, edges$polarity), "GB_2 ES_3 +")
})

test_that("a lone legacy alias (forward links under the reverse name) is drawn once, forward", {
  skip_if_not(exists("create_edges_df", mode = "function"), "not available")
  isa <- lone_reverse_fixture()
  # example_isa_data layout: named gb_es, stored ES x GB, holds ES -> GB links
  gb_es <- matrix("", 3, 2, dimnames = list(isa$ecosystem_services$Name, isa$goods_benefits$Name))
  gb_es["Coastal protection", "Income"] <- "+strong:3"   # ES_3 -> GB_2
  edges <- create_edges_df(isa, list(gb_es = gb_es))
  expect_setequal(paste(edges$from, edges$to, edges$polarity), "ES_3 GB_2 +")
})

test_that("one matching axis is enough to recognise a legacy alias", {
  skip_if_not(exists("create_edges_df", mode = "function"), "not available")
  isa <- lone_reverse_fixture()
  # rows carry an old ES label that no longer matches; columns are GB names
  gb_es <- matrix("", 3, 2, dimnames = list(c("Fish provision", "Recreation (old)", "Coastal protection"),
                                            isa$goods_benefits$Name))
  gb_es["Recreation (old)", "Food"] <- "+weak:3"   # ES_2 -> GB_1
  edges <- create_edges_df(isa, list(gb_es = gb_es))
  expect_setequal(paste(edges$from, edges$to), "ES_2 GB_1")
})
