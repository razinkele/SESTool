# CLAUDE.md - MarineSABRES SES Toolbox

## Project Overview

R/Shiny application for Social-Ecological Systems (SES) analysis using the DAPSIWRM framework. Supports 9 languages with reactive i18n, network visualization, and ML-assisted element classification.

**Version**: see `VERSION` | **R Version**: >= 4.4.1 | **Framework**: bs4Dash + shiny.i18n

## Quick Commands

```bash
# Run the application
Rscript run_app.R
# Or in R: shiny::runApp()

# Run all tests
Rscript tests/run_all_tests.R

# Run testthat suite only
Rscript -e "testthat::test_dir('tests/testthat')"

# Run JSON project loading tests (standalone, no full app bootstrap needed)
Rscript tests/run_json_loading_tests.R

# Run specific test file
Rscript -e "testthat::test_file('tests/testthat/test-i18n-enforcement.R')"

# Validate translations before commit (the same audit CI runs; must report missing=0, hardcoded=0)
micromamba run -n shiny python scripts/_i18n_audit.py

# Pre-deployment validation
Rscript deployment/pre-deploy-check.R

# Add new translation interactively
Rscript scripts/add_translation.R
```

## i18n System (CRITICAL)

This app uses **dual i18n** with `shiny.i18n`. All user-facing text MUST be internationalized.

### 9 Supported Languages
`en`, `es`, `fr`, `de`, `lt`, `pt`, `it`, `no`, `el`

(English, Spanish, French, German, Lithuanian, Portuguese, Italian, Norwegian, Greek)

### Required Patterns

```r
# Module UI functions do NOT call shiny.i18n::usei18n() — app.R includes it once
# and builds the page layout per language (?language=, make_per_language_ui()).
my_module_ui <- function(id, i18n) {
  ns <- NS(id)
  # ... UI code
}

# ALL user-facing text:
h4(i18n$t("Section Title"))
actionButton(ns("save"), i18n$t("Save"))
showNotification(i18n$t("Data saved successfully!"), type = "message")

# Dynamic messages - translate ALL parts:
paste(i18n$t("Found"), count, i18n$t("errors"))
```

### DO NOT Translate
- Technical IDs: `ns("field_id")`
- File paths: `"data/file.csv"`
- Log messages: `debug_log("Processing", "INFO")`
- R error details (translate prefix only): `paste(i18n$t("Error:"), e$message)`

### Translation Files
- Add keys to `translations/common/` or `translations/modules/`
- All 9 languages required for each key
- CI validates translations on every PR

## Module Conventions

### Function Signatures

```r
# UI Function
module_name_ui <- function(id, i18n) {
  ns <- NS(id)
  # ...
}

# Server Function - Standard parameter order
module_name_server <- function(id, project_data_reactive, i18n, event_bus = NULL, ...) {
  moduleServer(id, function(input, output, session) {
    # ...
  })
}
```

### Naming
- Use `snake_case` for functions: `module_name_server()` not `moduleNameServer()`
- UI suffix: `_ui`, Server suffix: `_server`

### Analysis Module Pattern

```r
# All analysis modules should have event_bus parameter:
analysis_*_server <- function(id, project_data_reactive, i18n, event_bus = NULL)

# Stale data observer pattern:
observe({
  req(!is.null(event_bus))
  event_bus$on_isa_change()
  if (isolate(rv$analysis_complete)) {
    showNotification(i18n$t("modules.analysis.common.data_changed_rerun"), ...)
  }
})
```

## DAPSIWRM Framework

The core domain model for SES analysis. Components flow: **D → A → P → C → ES → GB → D** (feedback loop)

| Code | Category | Description |
|------|----------|-------------|
| D | Drivers | Root causes (food security, livelihoods) |
| A | Activities | Human actions (fishing, tourism) |
| P | Pressures | Environmental stressors |
| C | Components/State | Ecosystem elements |
| ES | Ecosystem Services | Ecological services only, no societal elements |
| GB | Goods & Benefits / Welfare | Benefits to people; impacts on welfare are the connections, not elements (no separate Human Wellbeing category) |
| R | Responses | Policy and management interventions; Measures (M) are stored as Responses |

Element names carry no action words and stay neutral ("Fishing effort", not "Reduce fishing" or "Overfishing").

See `DAPSIWRM_FRAMEWORK_RULES.md` for full connection rules and polarity logic.

## Error Handling

```r
# Standard pattern from functions/error_handling.R
tryCatch({
  # risky operation
}, error = function(e) {
  debug_log(paste("Operation failed:", e$message), "ERROR")
  showNotification(
    paste(i18n$t("Error:"), e$message),
    type = "error"
  )
})

# Use debug_log() not cat() for all debug output
debug_log("Processing data", "INFO")

# User-facing error messages (use format_user_error, not raw e$message).
# Pass `context_key` (i18n key) rather than the deprecated raw-English `context` arg —
# the helper translates it via i18n$t() so the prefix matches the user's locale.
tryCatch({
  # risky operation
}, error = function(e) {
  showNotification(
    format_user_error(e, i18n = i18n, context_key = "common.messages.context_saving_project"),
    type = "error"
  )
})
```

## Testing

Test-writing conventions (module behaviour tests, the helper-stub shadowing gotcha, `source_for_test()`) are in `tests/testthat/CLAUDE.md`.

### Accessibility (Known Gap)

The `tests/testthat/test-accessibility.R` file was deleted on 2026-04-11
because it referenced ARIA helper functions that don't exist. ARIA
accessibility is a real feature that needs proper implementation:
- `add_aria_attributes()`, `aria_nav()`, `aria_button()`, `aria_status()`, `sr_only()`

This is tracked as a future task. Do NOT recreate the test file until
the helpers are implemented.

## Git Workflow

- CI runs i18n validation on all PRs
- Pre-commit: Run `Rscript deployment/pre-deploy-check.R`
- Commit messages: Follow conventional commits pattern

## Files to Avoid Editing Directly

- `translations/_merged_translations.json` - Auto-generated, edit source files in `translations/*/`
- `data/ses_knowledge_db_offshore_wind.json` - Generated by `scripts/build_offshore_wind_kb.py`, edit the script instead
- `*.RData` - Session data
- Lock files

## Offshore Wind SES Knowledge Base

`data/ses_knowledge_db_offshore_wind.json` is generated from 187 papers (NID4OCEAN list); rebuild it with the `/kb-build` skill, which has the command and the BibTeX requirement.

## Debugging

```r
# Enable debug mode
Sys.setenv(MARINESABRES_DEBUG = "TRUE")

# Debug logging (not cat())
debug_log("Message here", "CATEGORY")

# Check translation loading
i18n$get_translations()  # See loaded keys
```

## Key Documentation

- `CONTRIBUTING.md` - Full contribution guide with i18n requirements
- `DAPSIWRM_FRAMEWORK_RULES.md` - Domain model and connection rules
- `translations/README.md` - i18n system guide
- `tests/README.md` - Testing framework documentation
- `tests/E2E_TESTING.md` - Browser-based test setup
- `docs/ARCHITECTURE.md` - Architecture Decision Records

## Shell Commands

- Never use `cd <path> && git <cmd>`. Always use `git -C <path> <cmd>` instead.
- If you need to run multiple commands in a subdirectory, use separate tool calls rather than chaining with `&&`.
