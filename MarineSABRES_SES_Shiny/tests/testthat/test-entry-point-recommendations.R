# Getting Started tool recommendations by role (found while mapping the WP3
# review's "reuse Getting Started answers" item, 2026-12-06):
#  - choosing two or more roles stopped the recommendations with an error
#    ("is.null(x) || x %in% ..." gets a vector; R >= 4.3 refuses it);
#  - the role ids "educator" and "engo" do not exist (the real ids are
#    educator_researcher and engo_worker), so those roles never matched.

library(testthat)
source_for_test(c("config/entry_points.R", "modules/entry_point_module.R"))

tool_ids <- function(roles) {
  rv <- list(ep0_selected = roles, ep1_selected = NULL, ep2_selected = NULL,
             ep3_selected = NULL, ep4_selected = NULL)
  vapply(get_tool_recommendations(rv, "expert"), function(t) t$id, character(1))
}

test_that("several roles at once give recommendations instead of an error", {
  expect_no_error(ids <- tool_ids(c("policy_creator", "fisher")))
  expect_true("pims" %in% ids)
})

test_that("educators/researchers and eNGO workers get their recommended tools", {
  expect_true("pims" %in% tool_ids("educator_researcher"))
  expect_true("simplification" %in% tool_ids("educator_researcher"))
  expect_true("simplification" %in% tool_ids("engo_worker"))
})

test_that("every role id the recommendations check exists in the role list", {
  src <- paste(deparse(get_tool_recommendations), collapse = "\n")
  used <- unique(regmatches(src, gregexpr('"[a-z_]+"', src))[[1]])
  used <- gsub('"', "", used)
  role_ids <- vapply(EP0_MANAGER_ROLES, function(r) r$id, character(1))
  role_like <- intersect(used, c(role_ids, "educator", "engo"))
  expect_true(all(role_like %in% role_ids), info = paste(setdiff(role_like, role_ids), collapse = ","))
})
