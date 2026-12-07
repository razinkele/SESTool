# test-intervention-press.R
# Lasting ("held-on") intervention: the long-run change each element settles
# at while the measure stays in place (WP3 #23; proposal 2026-12-07).
# The DTU-port pulse functions (ses_add_intervention / ses_compare_interventions)
# are left as they are; this is a separate engine.

library(testthat)

source_for_test("functions/ses_dynamics.R")

chain <- function(w = 0.5) {
  # A -> B -> C, all positive
  m <- matrix(0, 3, 3, dimnames = list(c("A", "B", "C"), c("A", "B", "C")))
  m["A", "B"] <- w; m["B", "C"] <- w
  m
}

test_that("a fading model is not scaled and gives the exact long-run change", {
  r <- ses_press_intervention(chain(), c(A = 1))
  expect_false(r$scaled)
  expect_equal(r$scale_factor, 1)
  # x = (I - t(A))^-1 b: A = 1, B = 0.5, C = 0.25
  expect_equal(setNames(r$comparison$change, r$comparison$node), c(A = 1, B = 0.5, C = 0.25))
  expect_equal(r$comparison$direction, c("increase", "increase", "increase"))
})

test_that("the result equals the simulation with the measure held on", {
  set.seed(3)
  m <- matrix(0, 6, 6, dimnames = list(letters[1:6], letters[1:6]))
  m[cbind(c(1, 2, 3, 4, 5, 6, 2), c(2, 3, 4, 5, 6, 1, 5))] <- c(0.5, -0.5, 1, 0.25, -1, 0.5, 0.5)
  stopifnot(max(Mod(eigen(m, only.values = TRUE)$values)) < 1)
  eff <- c(a = 0.5, c = -1)
  r <- ses_press_intervention(m, eff)
  b <- setNames(numeric(6), letters[1:6]); b[names(eff)] <- eff
  x <- rep(0, 6); for (i in 1:2000) x <- as.vector(t(m) %*% x) + b
  expect_equal(setNames(r$comparison$change, r$comparison$node), setNames(x, letters[1:6]), tolerance = 1e-8)
})

test_that("a decrease on the affected element flips every downstream direction", {
  up <- ses_press_intervention(chain(), c(A = 0.5))
  down <- ses_press_intervention(chain(), c(A = -0.5))
  expect_equal(down$comparison$change, -up$comparison$change)
  expect_equal(down$comparison$direction, rep("decrease", 3))
})

test_that("elements the measure cannot reach show no measurable change", {
  r <- ses_press_intervention(chain(), c(B = 1))
  expect_equal(r$comparison$direction[r$comparison$node == "A"], "none")
  expect_equal(r$comparison$change[r$comparison$node == "A"], 0)
})

test_that("a growing model is scaled so its largest eigenvalue is 0.9", {
  m <- matrix(0, 2, 2, dimnames = list(c("X", "Y"), c("X", "Y")))
  m["X", "Y"] <- 1; m["Y", "X"] <- 1.5          # eigenvalue sqrt(1.5) > 1
  r <- ses_press_intervention(m, c(X = 0.5))
  expect_true(r$scaled)
  expect_equal(r$rho, sqrt(1.5))
  expect_equal(r$scale_factor, 0.9 / sqrt(1.5))
  ms <- m * r$scale_factor
  expect_equal(max(Mod(eigen(ms, only.values = TRUE)$values)), 0.9)
  x <- solve(diag(2) - t(ms), c(0.5, 0))
  expect_equal(r$comparison$change, as.vector(x))
  expect_true(all(is.finite(r$comparison$change)))
})

test_that("rounding noise is not labelled as a change (threshold relative to the largest change)", {
  m <- chain(); m["B", "C"] <- 1e-9
  r <- ses_press_intervention(m, c(A = 1))
  expect_equal(r$comparison$direction, c("increase", "increase", "none"))
})

test_that("bad input is refused with a clear message", {
  expect_error(ses_press_intervention(chain(), c(Z = 1)), "not in the model")
  expect_error(ses_press_intervention(chain(), numeric(0)), "at least one")
})

# S -| T directly, and S -> A <-> B -> T: the amplified long path wins only
# when links are strong, so T's direction depends on the scale factor.
flip_model <- function() {
  n <- c("S", "A", "B", "T")
  m <- matrix(0, 4, 4, dimnames = list(n, n))
  m["S", "T"] <- -0.5; m["S", "A"] <- 1; m["A", "B"] <- 1; m["B", "A"] <- 1; m["B", "T"] <- 1
  m
}

test_that("in a scaled model, an element whose direction depends on the factor is 'uncertain'", {
  r <- ses_press_intervention(flip_model(), c(S = 1))
  expect_true(r$scaled)
  d <- setNames(r$comparison$direction, r$comparison$node)
  expect_equal(d[["T"]], "uncertain")
  expect_equal(d[["A"]], "increase")   # positive at every factor
  expect_equal(r$n_uncertain, 1L)
  # the reported change is still the one at target_rho
  expect_gt(r$comparison$change[r$comparison$node == "T"], 0)
})

test_that("an unscaled model is never 'uncertain'", {
  m <- flip_model(); m["B", "A"] <- 0.5   # largest eigenvalue < 1
  r <- ses_press_intervention(m, c(S = 1))
  expect_false(r$scaled)
  expect_false(any(r$comparison$direction == "uncertain"))
  expect_equal(r$n_uncertain, 0L)
})

test_that("a target eigenvalue that would not fade is refused", {
  m <- matrix(1, 1, 1, dimnames = list("A", "A"))
  expect_error(ses_press_intervention(m, c(A = 1), target_rho = 1.1), "target_rho")
  expect_error(ses_press_intervention(m, c(A = 1), target_rho = NA), "target_rho")
  expect_equal(ses_press_intervention(m, c(A = 1))$comparison$change, 10)
})

test_that("a very small real change is kept, not clipped to zero", {
  m <- matrix(0, 1, 1, dimnames = list("A", "A"))
  r <- ses_press_intervention(m, c(A = 1e-13))
  expect_equal(r$comparison$change, 1e-13)
  expect_equal(r$comparison$direction, "increase")
})
