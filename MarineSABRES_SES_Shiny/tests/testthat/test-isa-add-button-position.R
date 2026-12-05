# Feedback P36 (2026-11-24): "In ISA Data Entry, the button to add other
# elements (like Add Marine Process) is above the white boxes in which you
# describe the elements. It should be below those boxes; that is more
# intuitive." Each exercise now lists its entry boxes first and the Add button
# under them, so a new box appears right above the button just clicked.

root <- if (basename(getwd()) == "testthat") dirname(dirname(getwd())) else getwd()
src <- paste(readLines(file.path(root, "modules/isa_data_entry_module.R"), warn = FALSE,
                       encoding = "UTF-8"), collapse = "\n")

pairs <- c(gb = "gb_entries", es = "es_entries", mpf = "mpf_entries", p = "p_entries",
           a = "a_entries", d = "d_entries", response = "r_entries")

test_that("P36: every Add button sits below its entry boxes", {
  for (k in names(pairs)) {
    btn <- regexpr(sprintf('actionButton(ns("add_%s")', k), src, fixed = TRUE)
    box <- regexpr(sprintf('ns("%s")', pairs[[k]]), src, fixed = TRUE)
    expect_true(btn > 0 && box > 0, info = k)
    expect_lt(box, btn, label = paste(k, "entries position"))
    expect_lt(btn - box, 300, label = paste(k, "button directly under its entries"))
  }
})
