# Test-writing conventions (tests/testthat)

## Module tests

**Module signature-contract tests**: `test-<module-name>-module.R` for all 22 `modules/*_module.R` files. Each asserts UI returns valid shiny tags, namespaces IDs, server function exists with the conventional `(id, project_data_reactive, i18n, ..., event_bus = NULL)` signature. The previously signature-only set (entry-point, feedback-admin, recent-projects, template-ses, export-reports, prepare-report) now also carries **behavior tests** that drive the real server via `testServer()` and assert observable effects (so they fail if the module body is `NULL`). Pattern: each re-binds the real server from `.GlobalEnv` before `testServer()` because `helper-stubs.R` defines a stub in testthat's helper env that shadows the `.GlobalEnv` copy `source_for_test()` writes — without the re-bind, `testServer()` drives the stub. Inside the `testServer()` block the module function's locals (e.g. `rv`) are in scope, so assert on them directly (see `test-entry-point-module.R`); `session$getReturned()` also works for modules that return a reactive. Never end a behaviour test in `expect_true(TRUE)` — it passes against the stub.

## Helpers available to new tests

- `source_for_test(c("modules/x.R", "server/y.R"))` (defined in `tests/testthat/helper-00-load-functions.R`) — sources production files into `.GlobalEnv` using an absolute path derived from `getwd()`. Use this when your test targets a file NOT in global.R's auto-load chain (modules/*.R, server/*.R, some functions/*.R). See `test-entry-point-module.R` for a minimal example.
- `helper-stubs.R` provides minimal stubs for module UI/server functions. Stubs mirror the real module signatures (commit `f93135a` aligned them). When writing a new signature-assertion test, the real module source (via `source_for_test`) should override the stub.
