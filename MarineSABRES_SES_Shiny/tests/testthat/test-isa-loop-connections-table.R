# Feedback P44 (2026-12-02): "Current Loop Connections: the connections are
# written by codes, could it be codes and their real names". P43 (2026-12-02):
# "in exercise 6: closing loop, it is impossible to delete a connection".

source_for_test(c("functions/data_structure.R",
                  "functions/polarity_evidence.R",
                  "functions/matrix_from_linked.R",
                  "functions/standard_entry_excel_import.R",
                  "functions/isa_form_builders.R",
                  "modules/sign_choice_module.R",
                  "modules/isa_data_entry_module.R"))
isa_data_entry_server <- get("isa_data_entry_server", envir = .GlobalEnv)

tag_i18n <- list(t = function(x, ...) paste0("<", x, ">"))

drivers <- data.frame(ID = c("D001", "D002"), Name = c("Food demand", "Jobs"),
                      stringsAsFactors = FALSE)
gbs <- data.frame(ID = c("GB001", "GB002"), Name = c("Fish catch", "Tourism income"),
                  stringsAsFactors = FALSE)
loops <- data.frame(DriverID = c("D001", "D002"), GBID = c("GB001", "GB002"),
                    Effect = c("+", "-"), Strength = c("medium", "strong"),
                    Confidence = c(3, 5), Mechanism = "", stringsAsFactors = FALSE)

test_that("P44: the loop table names both elements next to their codes", {
  tab <- format_loop_connections_table(loops, drivers, gbs, tag_i18n)
  # the saved direction: Goods & Benefits -> Driver (matrix gb_d)
  expect_equal(tab[[1]], c("GB001: Fish catch → D001: Food demand",
                           "GB002: Tourism income → D002: Jobs"))
  expect_equal(nrow(tab), 2)
})

test_that("the loop table is translated: headers and values", {
  tab <- format_loop_connections_table(loops, drivers, gbs, tag_i18n)
  expect_true(all(grepl("^<.*>$", names(tab))))
  expect_equal(tab[[2]], c("<common.choices.effect_positive>", "<common.choices.effect_negative>"))
  expect_equal(tab[[3]], c("<common.labels.medium>", "<common.labels.strong>"))
  expect_equal(tab[[4]], c("<common.labels.medium>", "<common.labels.very_high>"))
  empty <- format_loop_connections_table(loops[0, ], drivers, gbs, tag_i18n)
  expect_equal(nrow(empty), 0)
})

test_that("a connection to an element that no longer exists still shows its code", {
  tab <- format_loop_connections_table(loops, drivers[1, ], gbs, tag_i18n)
  expect_equal(tab[[1]][2], "GB002: Tourism income → D002")
})

test_that("P43: selected loop connections can be deleted, and their saved cells are cleared", {
  pd <- reactiveVal(list(data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = tag_i18n), {
    isa_data$drivers <- drivers
    isa_data$goods_benefits <- gbs
    isa_data$loop_connections <- loops
    session$setInputs(save_ex6 = 1)
    expect_equal(isa_data$adjacency_matrices$gb_d["GB002", "D002"], "-strong:5")

    # Nothing selected: nothing deleted
    session$setInputs(delete_loop = 1)
    expect_equal(nrow(isa_data$loop_connections), 2)

    session$setInputs(loop_connections_table_rows_selected = 2L)
    session$setInputs(delete_loop = 2)
    expect_equal(isa_data$loop_connections$DriverID, "D001")
    expect_equal(isa_data$adjacency_matrices$gb_d["GB002", "D002"], "")
    expect_equal(isa_data$adjacency_matrices$gb_d["GB001", "D001"], "+medium:3")
    expect_equal(pd()$data$isa_data$loop_connections$DriverID, "D001")   # synced to the project
  })
})

test_that("the Effect label says Effect, not 'Climate change effects on marine ecosystems'", {
  root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
  tr <- jsonlite::fromJSON(file.path(root, "translations/modules/isa_data_entry.json"),
                           simplifyVector = FALSE)$translation
  expect_equal(tr[["modules.isa.data_entry.common.effect"]]$en, "Effect")
  expect_false(any(grepl("limat|Klima|κλιμα", unlist(tr[["modules.isa.data_entry.common.effect"]]))))
})

test_that("the Strength header has no trailing colon", {
  colon_i18n <- list(t = function(x, ...) if (x == "modules.isa.data_entry.common.strength") "Stärke :" else x)
  tab <- format_loop_connections_table(loops, drivers, gbs, colon_i18n)
  expect_equal(names(tab)[3], "Stärke")
})

test_that("deleting one of two rows for the same pair keeps the saved cell", {
  pd <- reactiveVal(list(data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = tag_i18n), {
    isa_data$drivers <- drivers
    isa_data$goods_benefits <- gbs
    isa_data$loop_connections <- rbind(loops, loops[1, ])   # D001 -> GB001 listed twice
    session$setInputs(save_ex6 = 1)
    session$setInputs(loop_connections_table_rows_selected = 3L)
    session$setInputs(delete_loop = 1)
    expect_equal(nrow(isa_data$loop_connections), 2)
    expect_equal(isa_data$adjacency_matrices$gb_d["GB001", "D001"], "+medium:3")
  })
})

test_that("the Exercise 6 form puts the good/benefit before the driver, the saved direction", {
  pd <- reactiveVal(list(data = list(isa_data = list())))
  testServer(isa_data_entry_server, args = list(project_data_reactive = pd, i18n = tag_i18n), {
    isa_data$drivers <- drivers
    isa_data$goods_benefits <- gbs
    html <- as.character(output$loop_connections$html %||% output$loop_connections)
    gb_at <- regexpr("loop_gb\"", html, fixed = TRUE)
    driver_at <- regexpr("loop_driver\"", html, fixed = TRUE)
    expect_gt(gb_at, 0)
    expect_gt(driver_at, 0)
    expect_lt(gb_at, driver_at)   # read left to right: Goods/Benefit -> Driver
  })
})
