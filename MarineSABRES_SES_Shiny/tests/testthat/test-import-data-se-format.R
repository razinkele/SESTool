# tests/testthat/test-import-data-se-format.R
# The sidebar "Import Data" menu (generic Elements/Connections importer) must
# ALSO accept a Standard Entry export (per-category element sheets + Matrix_*),
# routing it through read_standard_entry_workbook + recover_isa_data so it loads
# with edges recovered by name despite the legacy duplicate-ID / empty-forward
# pathology.
source_for_test("functions/isa_export_helpers.R")
source_for_test("functions/standard_entry_excel_import.R")
source_for_test("functions/matrix_from_linked.R")
source_for_test("modules/import_data_module.R")
import_data_server <- get("import_data_server", envir = .GlobalEnv)  # defeat any stub

.idse_i18n <- list(t = function(x, ...) x)

test_that("Import Data menu loads a Standard Entry export (legacy pathology) with recovered edges", {
  isa <- list(
    goods_benefits = data.frame(ID = "GB001", Name = "Food", Type = "", Description = "",
                                Stakeholder = "", Importance = "", Trend = "", stringsAsFactors = FALSE),
    ecosystem_services = data.frame(ID = "ES001", Name = "Fish", Type = "", Description = "",
                                    LinkedGB = "GB001: Food", Mechanism = "", Confidence = "High",
                                    stringsAsFactors = FALSE),
    marine_processes = data.frame(
      ID = c("MPF005", "MPF005"), Name = c("Fish biomass", "Biodiversity richness"),
      Type = "", Description = "", LinkedES = c("ES001: Fish", "ES001: Fish"),
      Mechanism = "", Spatial = "", stringsAsFactors = FALSE),
    pressures = data.frame(ID = "P001", Name = "Overfishing", Type = "", Description = "",
                           LinkedMPF = "MPF005: Biodiversity richness",
                           Intensity = "", Spatial = "", Temporal = "", stringsAsFactors = FALSE),
    activities = data.frame(ID = character(), Name = character()),
    drivers = data.frame(ID = "D001", Name = "Demand", Type = "", Description = "",
                         LinkedA = "", Trend = "", Controllability = "", stringsAsFactors = FALSE),
    adjacency_matrices = list(
      es_gb = matrix("", 1, 1, dimnames = list("ES001", "GB001")),         # present but empty
      gb_d  = matrix("+Strong:3", 1, 1, dimnames = list("GB001", "D001"))  # faithful
    )
  )
  wb <- openxlsx::createWorkbook(); write_isa_element_sheets(wb, isa, include_adjacency = TRUE)
  tmp <- tempfile(fileext = ".xlsx"); openxlsx::saveWorkbook(wb, tmp, overwrite = TRUE)

  pdr <- reactiveVal(init_session_data())
  testServer(import_data_server,
    args = list(project_data_reactive = pdr, i18n = .idse_i18n,
                parent_session = NULL, event_bus = NULL), {
      session$setInputs(excel_file = data.frame(
        name = "ISA_Export.xlsx", size = 1, type = "", datapath = tmp, stringsAsFactors = FALSE))
      session$flushReact()

      # LinkedX-only links have no sign in the file: nothing is imported until
      # the "choose signs" dialog is answered (evidenced polarity)
      p <- sign_choice$pending()
      expect_false(is.null(p))
      expect_null(pdr()$data$isa_data$marine_processes)
      answer_sign_dialog(session, p, setNames(rep("+", length(p$keys)), p$keys))
      session$flushReact()

      pd <- pdr()
      isa_loaded <- pd$data$isa_data
      # duplicate MPF id reconciled to two unique elements
      expect_equal(nrow(isa_loaded$marine_processes), 2)
      expect_equal(length(unique(isa_loaded$marine_processes$ID)), 2)
      # faithful gb_d preserved
      expect_equal(isa_loaded$adjacency_matrices$gb_d["GB001", "D001"], "+Strong:3")
      # forward edges recovered (es_gb rebuilt from label LinkedGB)
      expect_true(any(nzchar(isa_loaded$adjacency_matrices$es_gb)))
      # CLD built with edges -> the diagram won't be empty
      expect_gt(nrow(pd$data$cld$edges), 0)
      expect_identical(pd$data$metadata$data_source, "excel_import")
  })
})

test_that("Import Data menu still rejects a non-Standard-Entry, non-Elements/Connections workbook", {
  wb <- openxlsx::createWorkbook()
  openxlsx::addWorksheet(wb, "RandomSheet")
  openxlsx::writeData(wb, "RandomSheet", data.frame(foo = 1, bar = 2))
  tmp <- tempfile(fileext = ".xlsx"); openxlsx::saveWorkbook(wb, tmp, overwrite = TRUE)

  pdr <- reactiveVal(init_session_data())
  testServer(import_data_server,
    args = list(project_data_reactive = pdr, i18n = .idse_i18n,
                parent_session = NULL, event_bus = NULL), {
      session$setInputs(excel_file = data.frame(
        name = "bad.xlsx", size = 1, type = "", datapath = tmp, stringsAsFactors = FALSE))
      session$flushReact()
      # nothing loaded (no isa_data elements committed)
      pd <- pdr()
      gb <- pd$data$isa_data$goods_benefits
      expect_true(is.null(gb) || nrow(gb) == 0)
  })
})

test_that("Import Data: a link marked 'Remove this link' is left out; the others get their signs (P42)", {
  isa <- list(
    goods_benefits = data.frame(ID = c("GB001", "GB002"), Name = c("Food", "Income"), Type = "",
                                Description = "", Stakeholder = "", Importance = "", Trend = "",
                                stringsAsFactors = FALSE),
    ecosystem_services = data.frame(ID = "ES001", Name = "Fish", Type = "", Description = "",
                                    LinkedGB = "GB001: Food|GB002: Income", Mechanism = "",
                                    Confidence = "High", stringsAsFactors = FALSE),
    marine_processes = data.frame(ID = character(), Name = character()),
    pressures = data.frame(ID = character(), Name = character()),
    activities = data.frame(ID = character(), Name = character()),
    drivers = data.frame(ID = character(), Name = character())
  )
  wb <- openxlsx::createWorkbook(); write_isa_element_sheets(wb, isa, include_adjacency = TRUE)
  tmp <- tempfile(fileext = ".xlsx"); openxlsx::saveWorkbook(wb, tmp, overwrite = TRUE)

  pdr <- reactiveVal(init_session_data())
  testServer(import_data_server,
    args = list(project_data_reactive = pdr, i18n = .idse_i18n,
                parent_session = NULL, event_bus = NULL), {
      session$setInputs(excel_file = data.frame(
        name = "ISA_Export.xlsx", size = 1, type = "", datapath = tmp, stringsAsFactors = FALSE))
      session$flushReact()
      p <- sign_choice$pending()
      expect_false(is.null(p))
      expect_length(p$keys, 2)
      rm_key <- p$keys[grepl("GB002", p$keys)]
      expect_length(rm_key, 1)
      signs <- setNames(rep("+", length(p$keys)), p$keys); signs[rm_key] <- "remove"
      answer_sign_dialog(session, p, signs)
      session$flushReact()

      a <- pdr()$data$isa_data
      m <- a$adjacency_matrices$es_gb
      expect_match(m["ES001", "GB001"], "^[+]")          # kept, with the chosen sign
      expect_false(nzchar(m["ES001", "GB002"] %||% ""))     # removed link not imported
      lc <- intersect(c("LinkedGB", "linkedgb"), names(a$ecosystem_services))[1]
      expect_false(grepl("GB002", a$ecosystem_services[[lc]]))   # and unticked from Linked-to
      expect_true(grepl("GB001", a$ecosystem_services[[lc]]))
  })
})

test_that("Import Data: a strength chosen in the sign dialog is imported with the link", {
  # User feedback 2026-12-21 "How to choose the strength of the link?": the
  # dialog is shared with ISA Data Entry, so the choice applies here too.
  isa <- list(
    goods_benefits = data.frame(ID = c("GB001", "GB002"), Name = c("Food", "Income"), Type = "",
                                Description = "", Stakeholder = "", Importance = "", Trend = "",
                                stringsAsFactors = FALSE),
    ecosystem_services = data.frame(ID = "ES001", Name = "Fish", Type = "", Description = "",
                                    LinkedGB = "GB001: Food|GB002: Income", Mechanism = "",
                                    Confidence = "High", stringsAsFactors = FALSE),
    marine_processes = data.frame(ID = character(), Name = character()),
    pressures = data.frame(ID = character(), Name = character()),
    activities = data.frame(ID = character(), Name = character()),
    drivers = data.frame(ID = character(), Name = character())
  )
  wb <- openxlsx::createWorkbook(); write_isa_element_sheets(wb, isa, include_adjacency = TRUE)
  tmp <- tempfile(fileext = ".xlsx"); openxlsx::saveWorkbook(wb, tmp, overwrite = TRUE)

  pdr <- reactiveVal(init_session_data())
  testServer(import_data_server,
    args = list(project_data_reactive = pdr, i18n = .idse_i18n,
                parent_session = NULL, event_bus = NULL), {
      session$setInputs(excel_file = data.frame(
        name = "ISA_Export.xlsx", size = 1, type = "", datapath = tmp, stringsAsFactors = FALSE))
      session$flushReact()
      p <- sign_choice$pending()
      expect_false(is.null(p))
      expect_length(p$keys, 2)
      strong_row <- p$input_ids[grepl("GB001", p$keys)]
      expect_length(strong_row, 1)
      do.call(session$setInputs, setNames(list("strong"), paste0("sign_choice-", strong_row, "_str")))
      answer_sign_dialog(session, p, setNames(rep("+", length(p$keys)), p$keys))
      session$flushReact()

      m <- pdr()$data$isa_data$adjacency_matrices$es_gb
      expect_match(m["ES001", "GB001"], "^[+]strong:[1-5]$")   # the chosen strength
      expect_match(m["ES001", "GB002"], "^[+]medium:[1-5]$")   # left at its preset
  })
})
