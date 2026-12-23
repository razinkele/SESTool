# User feedback 2026-12-21 "How to choose the strength of the link?": every
# link approved in the "choose the sign" dialog was saved as "medium". The
# dialog now offers the strength per row, and a later save keeps it.
source_for_test(c("functions/data_structure.R",
                  "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R",
                  "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R",
                  "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

st_i18n <- list(t = function(x, ...) x)

st_links <- function() {
  data.frame(matrix_key = "d_a", src_id = "D1", tgt_id = c("A1", "A2"),
             linked_col = "LinkedA", suffix = c("medium:3", "strong:4"), transposed = FALSE,
             stringsAsFactors = FALSE)
}
st_matrix <- function() list(d_a = matrix("", 1, 2, dimnames = list("D1", c("A1", "A2"))))

test_that("a suffix takes another strength and keeps the rest", {
  expect_equal(set_suffix_strength("medium:3", "strong"), "strong:3")
  expect_equal(set_suffix_strength("medium:3:short-term", "weak"), "weak:3:short-term")
  expect_equal(set_suffix_strength("", "strong"), "strong")
  expect_equal(suffix_strength("Strong:4"), "strong")
  expect_true(is.na(suffix_strength("")))
})

test_that("apply_chosen_signs writes the chosen strength, else the link's own", {
  signs <- c("D1|A1" = "+", "D1|A2" = "-")
  plain <- apply_chosen_signs(st_matrix(), st_links(), signs)
  expect_equal(plain$d_a["D1", "A1"], "+medium:3")
  expect_equal(plain$d_a["D1", "A2"], "-strong:4")

  attr(signs, "strength") <- c("D1|A1" = "strong", "D1|A2" = "weak")
  chosen <- apply_chosen_signs(st_matrix(), st_links(), signs)
  expect_equal(chosen$d_a["D1", "A1"], "+strong:3")
  expect_equal(chosen$d_a["D1", "A2"], "-weak:4")

  attr(signs, "strength") <- c("D1|A1" = "enormous")          # not a strength: ignored
  expect_equal(apply_chosen_signs(st_matrix(), st_links(), signs)$d_a["D1", "A1"], "+medium:3")
})

test_that("a chosen strength reaches a matrix that is stored transposed (gb_r)", {
  links <- data.frame(matrix_key = "gb_r", src_id = "R1", tgt_id = "GB1", linked_col = "LinkedGB",
                      suffix = "medium:3", transposed = TRUE, stringsAsFactors = FALSE)
  signs <- structure(c("R1|GB1" = "+"), strength = c("R1|GB1" = "weak"))
  am <- apply_chosen_signs(list(gb_r = matrix("", 1, 1, dimnames = list("GB1", "R1"))), links, signs)
  expect_equal(am$gb_r["GB1", "R1"], "+weak:3")
})

test_that("leaving a link out keeps the strengths chosen for the others", {
  signs <- structure(c("D1|A1" = "+", "D1|A2" = "remove"), strength = c("D1|A1" = "strong"))
  parts <- split_removed_links(st_links(), signs)
  expect_equal(parts$removed$tgt_id, "A2")
  expect_equal(as.vector(parts$signs), "+")               # as.vector: without names and the strength attribute
  expect_equal(apply_chosen_signs(st_matrix(), parts$signed, parts$signs)$d_a["D1", "A1"], "+strong:3")
  # an answer without chosen strengths stays a plain named vector
  expect_null(attributes(split_removed_links(st_links(), c("D1|A1" = "+", "D1|A2" = "-"))$signs)$strength)
})

test_that("the sign dialog presets each strength from the link and reports only the changed ones", {
  got <- "untouched"
  testServer(sign_choice_server, args = list(i18n = st_i18n), {
    res <- session$returned
    res$open(st_links(), c(D1 = "Demand", A1 = "Fishing", A2 = "Tourism"), function(s) got <<- s)
    ids <- res$pending()$input_ids
    str_ids <- paste0(ids, "_str")
    # the browser sends each select's preset: medium for A1, the link's own "strong" for A2
    do.call(session$setInputs, setNames(list("+", "-", "medium", "strong"), c(ids, str_ids)))
    session$setInputs(confirm = 1)
    expect_identical(got, c("D1|A1" = "+", "D1|A2" = "-"))      # nothing changed: plain answer

    res$open(st_links(), c(), function(s) got <<- s)
    ids <- res$pending()$input_ids
    do.call(session$setInputs, setNames(list("+", "-", "strong", "strong"), c(ids, paste0(ids, "_str"))))
    session$setInputs(confirm = 2)
    expect_equal(as.vector(got), c("+", "-"))
    expect_equal(attr(got, "strength"), c("D1|A1" = "strong"))  # A2 stayed at its preset
  })
})

test_that("a rebuild keeps the strength of a signed cell and refreshes its confidence", {
  ex <- matrix(c("+strong:3", "-weak:3", ""), 1, dimnames = list("D1", c("A1", "A2", "A3")))
  df <- data.frame(ID = "D1", LinkedA = "A1|A2", Confidence = "5")
  r <- rebuild_matrix_from_linked(df, "LinkedA", "D1", c("A1", "A2", "A3"), existing_matrix = ex)
  expect_equal(r$matrix["D1", "A1"], "+strong:5")
  expect_equal(r$matrix["D1", "A2"], "-weak:5")
  expect_equal(nrow(r$unsigned_links), 0)
  # a cell whose strength cannot be read falls back to the default
  odd <- matrix("+x", 1, dimnames = list("D1", "A1"))
  r2 <- rebuild_matrix_from_linked(data.frame(ID = "D1", LinkedA = "A1", Confidence = "3"),
                                   "LinkedA", "D1", "A1", existing_matrix = odd)
  expect_equal(r2$matrix["D1", "A1"], "+medium:3")
})

test_that("Standard Entry: a strength chosen in the sign dialog is saved and survives the next save", {
  pd <- reactiveVal(list(data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = st_i18n), {
    session$setInputs(adj_matrix_select = "d_a")   # first flush: load observer runs once
    isa_data$activities <- data.frame(ID = c("A001", "A002"), Name = c("Fishing", "Tourism"),
                                      stringsAsFactors = FALSE)
    session$setInputs(add_d = 1)
    did <- isa_data$d_panel_ids[[1]]
    do.call(session$setInputs, setNames(list("Demand", c("A001: Fishing", "A002: Tourism")),
                                        paste0(c("d_name_", "d_linkeda_"), did)))
    session$setInputs(save_ex5 = 1)
    p <- sign_choice$pending()
    expect_length(p$input_ids, 2)
    keys <- paste0(did, c("|A001", "|A002"))
    expect_setequal(p$keys, keys)
    strong_row <- p$input_ids[match(keys[1], p$keys)]
    do.call(session$setInputs, setNames(list("strong"), paste0("sign_choice-", strong_row, "_str")))
    answer_sign_dialog(session, p, setNames(c("+", "-"), keys))
    expect_null(sign_choice$pending())
    first <- isa_data$adjacency_matrices$d_a[did, ]
    expect_match(first[["A001"]], "^\\+strong:[1-5]$")
    expect_match(first[["A002"]], "^-medium:[1-5]$")

    session$setInputs(save_ex5 = 2)               # same exercise saved again, nothing new
    expect_null(sign_choice$pending())
    expect_identical(isa_data$adjacency_matrices$d_a[did, ], first)
    expect_identical(pd()$data$isa_data$adjacency_matrices$d_a[did, "A001"], first[["A001"]])
  })
})

test_that("the sign dialog row wraps and the strength select fits its longest choice", {
  # live 1.37.22 at a 24px browser font: the fixed 120px select showed "Mitte" and the row
  # ran past the dialog edge
  base <- if (basename(getwd()) == "testthat") "../.." else "."
  css <- paste(readLines(file.path(base, "www", "custom.css")), collapse = "\n")
  expect_match(css, ".sign-choice-row { flex-wrap: wrap;", fixed = TRUE)
  expect_match(css, ".sign-choice-strength select.form-control { width: auto;", fixed = TRUE)
  src <- paste(readLines(file.path(base, "modules", "sign_choice_module.R")), collapse = "\n")
  expect_false(grepl('width = "120px"', src, fixed = TRUE))
})
