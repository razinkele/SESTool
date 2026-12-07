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
