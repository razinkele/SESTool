# functions/data_structure.R
# Data structure definitions and initialization functions

# ============================================================================
# ELEMENT ID GENERATION
# ============================================================================

#' Generate element IDs from a prefix and numeric indices
#'
#' @param prefix ID prefix string (e.g., "D", "MPF") or element type name
#' @param n Numeric vector of indices, or length to generate 1:n
#' @return Character vector of IDs like "D001", "MPF002"
generate_element_id <- function(prefix, n) {
  if (length(n) == 1 && n >= 1) n <- seq_len(n)
  paste0(prefix, sprintf("%03d", n))
}

#' One new element ID for a running counter (e.g. the 2nd stakeholder -> "SH002").
#' generate_element_id(prefix, n) returns ALL ids 1..n for a single n, so it must
#' not be used to create one row.
next_element_id <- function(prefix, n) paste0(prefix, sprintf("%03d", as.integer(n)))

#' Counter safe against loaded projects that lack (or under-count) their counter:
#' max(counter, largest integer suffix among ids starting with prefix).
safe_counter <- function(counter, ids, prefix) {
  c0 <- suppressWarnings(as.numeric(counter))
  if (length(c0) != 1 || is.na(c0)) c0 <- 0
  ids <- as.character(ids)
  ids <- ids[!is.na(ids) & startsWith(ids, prefix)]
  suf <- suppressWarnings(as.numeric(sub(paste0("^", prefix), "", ids)))
  suf <- suf[!is.na(suf) & is.finite(suf)]
  max(c0, suf)
}

# Stable, monotonic element IDs. Allocated once per element and never reused
# within a session, so removing/reordering rows does not reassign survivors'
# IDs — keeping LinkedX refs and ID-keyed matrices valid across edits.
#
# Counters live in an environment. The module-global `.stable_id_counters` is
# the default (used by unit tests), but each Shiny session creates its OWN
# store via new_stable_id_store() and threads it through `store=` so concurrent
# users never clobber each other's id sequence (this app keeps state
# session-local — see the i18n design).
.stable_id_counters <- new.env(parent = emptyenv())

new_stable_id_store <- function() new.env(parent = emptyenv())

# Guardrail (L24): the process-global .stable_id_counters is only safe for unit
# tests / non-Shiny use. If an allocator is called WITHOUT an explicit session
# store while a Shiny session is active, warn — sharing global counters across
# concurrent users causes cross-session ID collisions. Pass new_stable_id_store().
.warn_if_global_store_in_session <- function(store_was_missing) {
  if (isTRUE(store_was_missing) && !is.null(shiny::getDefaultReactiveDomain())) {
    warning(
      "stable-id allocator called without a session-local `store=` inside a Shiny session; ",
      "the process-global .stable_id_counters risks cross-session ID collisions. ",
      "Pass a session store, e.g. store = new_stable_id_store().",
      call. = FALSE
    )
  }
  invisible(NULL)
}

reset_stable_id_counter <- function(prefix, store = .stable_id_counters) {
  .warn_if_global_store_in_session(missing(store))
  assign(prefix, 0L, envir = store); invisible(NULL)
}

seed_stable_id_counter <- function(prefix, existing_ids, store = .stable_id_counters) {
  .warn_if_global_store_in_session(missing(store))
  nums <- suppressWarnings(as.integer(sub(paste0("^", prefix), "", existing_ids)))
  nums <- nums[!is.na(nums)]
  assign(prefix, if (length(nums)) max(nums) else 0L, envir = store)
  invisible(NULL)
}

generate_stable_element_id <- function(prefix, store = .stable_id_counters) {
  .warn_if_global_store_in_session(missing(store))
  cur <- if (exists(prefix, envir = store, inherits = FALSE))
    get(prefix, envir = store) else 0L
  nxt <- cur + 1L
  assign(prefix, nxt, envir = store)
  paste0(prefix, sprintf("%03d", nxt))
}

#' Repair legacy element IDs that are duplicated or blank (a symptom of the
#' positional-ID bug — projects saved while it was live can contain dupes).
#' The FIRST occurrence of an id is preserved (so existing LinkedX refs still
#' resolve to it); later duplicates and blanks get fresh stable ids seeded past
#' the high-water mark of the good ids. The counter `store` is always advanced
#' past the loaded ids so subsequent add_* allocations never collide. Matrices
#' are left to be rebuilt from LinkedX on next save.
#' @param element_df loaded element data.frame (or NULL/empty)
#' @param prefix element ID prefix (e.g. "ES")
#' @param store counter environment (session-local in the module; global default for tests)
#' @return list(df = repaired data.frame, repaired = logical scalar)
reconcile_loaded_element_ids <- function(element_df, prefix, store = .stable_id_counters) {
  .warn_if_global_store_in_session(missing(store))
  if (is.null(element_df) || !nrow(element_df)) return(list(df = element_df, repaired = FALSE))

  # Detect the id column case-insensitively. Legacy/fork/JSON-origin/re-saved
  # projects can carry a lowercase `id` (normalize_json_project_data lowercases
  # all element columns). Rename it to canonical uppercase `ID` so the caller's
  # `as.character(rec$df$ID)` is non-empty. If NO id column exists at all, treat
  # every row as needing a fresh stable id.
  repaired_structure <- FALSE
  id_col <- names(element_df)[match("id", tolower(names(element_df)))]
  if (!is.null(id_col) && !is.na(id_col)) {
    if (id_col != "ID") {
      # A pure case rename changes no data, so it is NOT reported as a repair
      # (it used to raise the 'IDs repaired ... duplicates from an older
      # version' toast on every autosave recovery of a template project).
      names(element_df)[names(element_df) == id_col] <- "ID"
    }
    ids <- as.character(element_df$ID)
  } else {
    # No id column present — every row is "bad" and needs an id.
    ids <- rep(NA_character_, nrow(element_df))
    repaired_structure <- TRUE
  }

  bad <- duplicated(ids) | is.na(ids) | !nzchar(ids)
  if (!any(bad)) {
    seed_stable_id_counter(prefix, ids, store)
    element_df$ID <- ids
    return(list(df = element_df, repaired = repaired_structure))
  }
  seed_stable_id_counter(prefix, ids[!bad], store)
  for (k in which(bad)) ids[k] <- generate_stable_element_id(prefix, store)
  element_df$ID <- ids
  list(df = element_df, repaired = TRUE)
}

# ============================================================================
# DATA STRUCTURE TEMPLATES
# ============================================================================

#' Create empty project data structure
#' 
#' @param project_name Project name
#' @param da_site Demonstration area site
#' @return List with complete project structure
create_empty_project <- function(project_name = "New Project", da_site = NULL) {
  
  list(
    project_id = generate_id("PROJ"),
    project_name = project_name,
    created_at = Sys.time(),
    last_modified = Sys.time(),
    user = Sys.info()["user"],
    version = ifelse(exists("APP_VERSION"), APP_VERSION, "1.0"),
    # WP5 Phase 1 (1.12.0): minimum app version required to load this project
    # without losing data. Older versions silently ignore unknown fields, so
    # forward-loading is safe; downgrade-saving would discard newer-version
    # blocks (e.g. Phase 4 impact_assessment). server/project_io.R surfaces a
    # warning to the user when a loaded project's min_app_version exceeds the
    # currently running APP_VERSION.
    min_app_version = "1.12.0",

    data = list(
      # Project metadata
      metadata = list(
        da_site = da_site,
        focal_issue = NULL,
        definition_statement = NULL,
        time_horizon = NULL,
        spatial_scale = NULL,
        system_in_focus = NULL,
        meta_system = NULL,
        sub_systems = NULL,
        regional_sea = NULL,
        regional_sea_display = NULL,
        ecosystem_type = NULL
      ),
      
      # PIMS data
      # Stakeholder/engagement/communication slots match the pims_stakeholder_module
      # schema (TitleCase columns). Power and Interest hold stable categorical
      # keys "HIGH"/"MEDIUM"/"LOW"/"" — locale-independent so comparisons stay
      # correct across language switches.
      pims = list(
        stakeholders = data.frame(
          ID = character(),
          Name = character(),
          Type = character(),
          Sector = character(),
          Contact = character(),
          Interests = character(),
          Role = character(),
          Power = character(),
          Interest = character(),
          Attitude = character(),
          EngagementLevel = character(),
          DateAdded = character(),
          NERoles = character(),
          SourceId = character()
        ),
        readiness = list(version = "1.0", respondents = data.frame(RespondentId = character(), EnteredAt = character(), Source = character(), Role = character(), stringsAsFactors = FALSE), counter = 0),

        engagements = data.frame(
          ID = character(),
          StakeholderID = character(),
          StakeholderName = character(),
          Method = character(),
          Date = character(),
          Objectives = character(),
          Outcomes = character(),
          Status = character(),
          Facilitator = character()
        ),

        communications = data.frame(
          ID = character(),
          Audience = character(),
          Type = character(),
          Date = character(),
          Frequency = character(),
          Message = character(),
          Responsible = character()
        ),

        stakeholder_counter = 0,
        engagement_counter = 0,
        communication_counter = 0,

        risks = data.frame(
          id = character(),
          date_identified = as.Date(character()),
          description = character(),
          likelihood = character(),
          severity = character(),
          mitigation_actions = character(),
          owner = character(),
          status = character()
        ),

        resources = data.frame(
          id = character(),
          type = character(),
          description = character(),
          quantity = numeric(),
          unit = character(),
          cost = numeric(),
          allocated_to = character(),
          notes = character()
        ),

        data_management = list(
          dmp_exists = FALSE,
          gdpr_compliant = FALSE,
          data_sources = data.frame(
            source_name = character(),
            type = character(),
            provider = character(),
            quality_rating = character(),
            last_updated = as.Date(character())
          )
        ),
        
        evaluation = list(
          process = data.frame(
            question = character(),
            response_type = character(),
            responses = character()
          ),
          outcome = data.frame(
            objective = character(),
            indicator = character(),
            baseline = numeric(),
            target = numeric(),
            current = numeric(),
            deadline = as.Date(character())
          )
        )
      ),

      # Response measures — concrete interventions with effectiveness/feasibility
      # scoring, impact links, and implementation milestones. Schema matches the
      # response_module reactiveValues. Effectiveness/Feasibility hold stable
      # categorical keys "HIGH"/"MEDIUM"/"LOW"/"UNKNOWN"/"" for locale-stable
      # priority scoring across language switches.
      response_measures = list(
        # WS-3a register schema (functions/response_measures_schema.R); guarded
        # because tests/run_json_loading_tests.R sources this file standalone.
        measures = if (exists("empty_measures_df", mode = "function")) empty_measures_df() else data.frame(
          ID = character(), Name = character(), Type = character(), Target = character(),
          Description = character(), Mechanism = character(), TargetElement = character(),
          Effectiveness = character(), Feasibility = character(), Cost = numeric(),
          Status = character(), Stakeholders = character(), Barriers = character(),
          DateAdded = character()
        ),
        impacts = data.frame(
          ResponseID = character(),
          ProblemType = character(),
          ProblemElementID = character(),
          ImpactStrength = character(),
          Timeframe = character()
        ),
        milestones = data.frame(
          ResponseID = character(),
          Milestone = character(),
          TargetDate = character(),
          Status = character(),
          Notes = character()
        ),
        counter = 0
      ),

      # ISA data
      isa_data = list(
        goods_benefits = create_empty_element_df("Goods & Benefits"),
        ecosystem_services = create_empty_element_df("Ecosystem Services"),
        marine_processes = create_empty_element_df("Marine Processes & Functioning"),
        pressures = create_empty_element_df("Pressures"),
        activities = create_empty_element_df("Activities"),
        drivers = create_empty_element_df("Drivers"),
        responses = create_empty_element_df("Responses"),  # Management responses/measures (R/M in DAPSI(W)R(M))
        
        # BOT data
        bot_data = list(
          goods_benefits = data.frame(
            date = as.Date(character()),
            element_id = character(),
            value = numeric()
          ),
          ecosystem_services = data.frame(
            date = as.Date(character()),
            element_id = character(),
            value = numeric()
          ),
          marine_processes = data.frame(
            date = as.Date(character()),
            element_id = character(),
            value = numeric()
          ),
          pressures = data.frame(
            date = as.Date(character()),
            element_id = character(),
            value = numeric()
          ),
          activities = data.frame(
            date = as.Date(character()),
            element_id = character(),
            value = numeric()
          ),
          drivers = data.frame(
            date = as.Date(character()),
            element_id = character(),
            value = numeric()
          ),
          responses = data.frame(
            date = as.Date(character()),
            element_id = character(),
            value = numeric()
          )
        ),
        
        # Adjacency matrices - DAPSIWRM framework
        # MATRIX CONVENTION: All matrices use SOURCE×TARGET format (rows=SOURCE, cols=TARGET)
        # FORWARD CAUSAL FLOW: Drivers → Activities → Pressures → Marine Processes → Ecosystem Services → Welfare (Goods & Benefits)
        # FEEDBACK/RESPONSES: Welfare → Responses → (Drivers, Activities, Pressures)
        adjacency_matrices = list(
          # Forward causal chain
          d_a = NULL,      # Drivers → Activities
          a_p = NULL,      # Activities → Pressures
          p_mpf = NULL,    # Pressures → Marine Processes & Functions
          mpf_es = NULL,   # Marine Processes → Ecosystem Services
          es_gb = NULL,    # Ecosystem Services → Welfare (Goods & Benefits)
          
          # Feedback loop closure
          gb_d = NULL,     # Welfare → Drivers (perception/demand feedback)
          
          # Response measures (management interventions)
          gb_r = NULL,     # Welfare → Responses (problems drive responses)
          r_d = NULL,      # Responses → Drivers (policy targeting drivers)
          r_a = NULL,      # Responses → Activities (regulations on activities)
          r_p = NULL,      # Responses → Pressures (direct pressure mitigation)
          r_mpf = NULL,    # Responses → Marine Processes (restoration / protection)
          r_r = NULL       # Responses → Responses (policy interactions)
        )
      ),
      
      # CLD data
      cld = list(
        nodes = NULL,
        edges = NULL,
        loops = NULL,
        metrics = NULL,
        simplified = FALSE,
        simplification_history = list()
      ),

      # Analysis results
      analysis = list(
        loops = NULL,  # Loop detection results
        leverage_points = NULL,  # Leverage point analysis results
        scenarios = list(),  # Scenario analysis results

        # DTU dynamics analysis results
        dynamics = list(
          # Numeric adjacency matrix used for all dynamics analyses
          numeric_matrix = NULL,
          matrix_params = list(
            source = NULL,             # "cld" or "isa"
            weight_map = NULL,
            include_confidence = FALSE,
            timestamp = NULL
          ),

          # Qualitative: Laplacian stability
          laplacian = list(
            eigenvalues = NULL,        # named numeric vector
            direction = NULL,          # "rows" or "cols"
            fiedler_value = NULL,
            n_components = NULL,
            timestamp = NULL
          ),

          # Qualitative: Boolean network
          boolean = list(
            rules = NULL,              # data frame (targets, factors)
            n_states = NULL,
            n_attractors = NULL,
            attractors = NULL,         # list of data frames
            basins = NULL,             # numeric vector
            timestamp = NULL
          ),

          # Quantitative: deterministic simulation
          simulation = list(
            time_series = NULL,        # matrix (nodes x timesteps)
            n_iter = NULL,
            initial_state = NULL,
            diverged = FALSE,
            timestamp = NULL
          ),

          # Quantitative: participation ratio
          participation_ratio = NULL,   # data frame (node, PR)

          # Quantitative: Monte Carlo state-shift
          state_shift = list(
            final_states = NULL,       # matrix (nodes x simulations)
            n_simulations = NULL,
            randomization_type = NULL,
            target_nodes = NULL,
            success_rate = NULL,
            timestamp = NULL
          ),

          # Intervention scenarios
          interventions = list(),

          # ML: random forest importance
          rf_importance = list(
            importance = NULL,         # data frame
            top_variables = NULL,
            oob_error = NULL,
            timestamp = NULL
          )
        )
      )
    )
  )
}

#' Drop recomputable analysis results, keep user work
#'
#' Loops and metrics are recomputed from the CLD and must be cleared when it
#' changes. Everything else under data$analysis is user work (WS-0 scenarios,
#' WS-6 impact assessment) and survives. Replaces the three former wholesale
#' `data$analysis <- list(loops = NULL, metrics = NULL)` writes, which silently
#' destroyed those blocks (WS-6a final review).
#'
#' @param project Project list (the value of project_data_reactive())
#' @param reason Optional character; when given, cleared_at and reason are recorded
#' @return The project list
clear_analysis_results <- function(project, reason = NULL) {
  a <- project$data$analysis
  if (!is.list(a)) a <- list()
  a$loops <- NULL
  a$metrics <- NULL
  if (!is.null(reason)) {
    a$cleared_at <- Sys.time()
    a$reason <- as.character(reason)
  }
  project$data$analysis <- a
  project
}

#' Create empty element dataframe
#' 
#' @param element_type Type of DAPSI(W)R(M) element
#' @return Empty dataframe with appropriate columns
create_empty_element_df <- function(element_type) {
  
  base_cols <- data.frame(
    id = character(),
    name = character(),
    indicator = character(),
    indicator_unit = character(),
    data_source = character(),
    time_horizon_start = as.Date(character()),
    time_horizon_end = as.Date(character()),
    baseline_value = numeric(),
    current_value = numeric(),
    notes = character()
  )
  
  # Add element-specific columns
  if (element_type == "Ecosystem Services") {
    base_cols$category <- character()  # Provisioning, Regulating, etc.
  } else if (element_type == "Marine Processes & Functioning") {
    base_cols$process_type <- character()
  } else if (element_type == "Pressures") {
    base_cols$type <- character()  # ExP or EnMP
    base_cols$spatial_scale <- character()
    base_cols$relevant_policies <- character()
  } else if (element_type == "Activities") {
    base_cols$scale <- character()  # Individual, Group, etc.
    base_cols$relevant_policies <- character()
    base_cols$implementation_quality <- character()
  } else if (element_type == "Drivers") {
    base_cols$needs_category <- character()
    base_cols$trends <- character()
  } else if (element_type == "Responses") {
    # Response measures / policy instruments (R/M in DAPSI(W)R(M))
    base_cols$measure_type <- character()  # e.g., regulatory, economic, informational
    base_cols$target_elements <- character()  # Which DAPSI elements this targets
    base_cols$expected_effect <- character()  # Expected outcome
    base_cols$implementation_cost <- numeric()  # Cost estimate
    base_cols$feasibility <- character()  # Low, Medium, High
    base_cols$stakeholder_acceptance <- character()  # Acceptance level
  }

  return(base_cols)
}

# ============================================================================
# ADJACENCY MATRIX FUNCTIONS
# ============================================================================

#' Create empty adjacency matrix
#'
#' MATRIX CONVENTION: All matrices use SOURCE×TARGET format
#' - Matrix name: source_target (e.g., "es_gb" means ES→GB)
#' - Matrix structure: rows=SOURCE elements, cols=TARGET elements
#' - Cell [i,j]: Connection from SOURCE[i] to TARGET[j]
#' - This convention eliminates the need for matrix transpositions
#'
#' @param from_elements Vector of source element names
#' @param to_elements Vector of target element names
#' @return Matrix with empty cells, rows=from_elements, cols=to_elements
create_empty_adjacency_matrix <- function(from_elements, to_elements) {

  if (length(from_elements) == 0 || length(to_elements) == 0) {
    return(matrix(nrow = 0, ncol = 0))
  }

  mat <- matrix("", nrow = length(from_elements), ncol = length(to_elements))
  rownames(mat) <- from_elements
  colnames(mat) <- to_elements

  return(mat)
}

#' Create adjacency matrix (alias for create_empty_adjacency_matrix)
#'
#' @param row_names Vector of row names
#' @param col_names Vector of column names
#' @return Matrix with empty cells
create_adjacency_matrix <- function(row_names, col_names) {
  create_empty_adjacency_matrix(row_names, col_names)
}

#' Convert adjacency matrix to edge list
#' 
#' @param adj_matrix Adjacency matrix
#' @param from_ids Vector of source node IDs
#' @param to_ids Vector of target node IDs
#' @return Dataframe with from, to, and value columns
adjacency_to_edgelist <- function(adj_matrix, from_ids, to_ids) {

  if (is.null(adj_matrix) || nrow(adj_matrix) == 0 || ncol(adj_matrix) == 0) {
    return(data.frame(from = character(0), to = character(0), value = character(0)))
  }

  # Use list accumulation instead of incremental rbind (O(n) vs O(n^2))
  edges_list <- vector("list", nrow(adj_matrix) * ncol(adj_matrix))
  idx <- 0L

  for (i in seq_len(nrow(adj_matrix))) {
    for (j in seq_len(ncol(adj_matrix))) {
      value <- adj_matrix[i, j]

      if (!is.na(value) && value != "") {
        idx <- idx + 1L
        edges_list[[idx]] <- data.frame(
          from = from_ids[i],
          to = to_ids[j],
          value = value
        )
      }
    }
  }

  if (idx == 0L) {
    return(data.frame(from = character(0), to = character(0), value = character(0)))
  }

  do.call(rbind, edges_list[seq_len(idx)])
}

#' Convert edge list to adjacency matrix
#' 
#' @param edgelist Dataframe with from, to, value columns
#' @param from_names Vector of row names
#' @param to_names Vector of column names
#' @return Matrix
edgelist_to_adjacency <- function(edgelist, from_names, to_names) {
  
  mat <- matrix("", nrow = length(from_names), ncol = length(to_names))
  rownames(mat) <- from_names
  colnames(mat) <- to_names
  
  for (i in seq_len(nrow(edgelist))) {
    from_idx <- which(from_names == edgelist$from[i])
    to_idx <- which(to_names == edgelist$to[i])
    
    if (length(from_idx) > 0 && length(to_idx) > 0) {
      mat[from_idx, to_idx] <- edgelist$value[i]
    }
  }
  
  return(mat)
}

# ============================================================================
# DATA VALIDATION FUNCTIONS
# ============================================================================

#' Validate project data structure
#'
#' Wrapper around validate_project_structure() that returns list format
#' and includes ISA/PIMS validation.
#'
#' @param project_data Project data list
#' @return List with valid (logical) and errors (character vector)
validate_project_data <- function(project_data) {
  # Delegate structural validation to canonical validator
  errors <- validate_project_structure(project_data)

  # Add ISA validation if data is present and no structural errors
  if (length(errors) == 0 && !is.null(project_data$data$isa_data)) {
    isa_errors <- validate_isa_structure(project_data$data$isa_data)
    errors <- c(errors, isa_errors)
  }

  # Add PIMS validation if data is present and no structural errors
  if (length(errors) == 0 && !is.null(project_data$data$pims)) {
    pims_errors <- validate_pims_data(project_data$data$pims)
    errors <- c(errors, pims_errors)
  }

  list(
    valid = length(errors) == 0,
    errors = errors
  )
}

#' Validate ISA data structure
#'
#' @param isa_data ISA data list
#' @return Character vector of errors
validate_isa_structure <- function(isa_data) {

  errors <- c()

  # Check each element type
  element_types <- c("goods_benefits", "ecosystem_services",
                    "marine_processes", "pressures", "activities", "drivers")

  for (elem_type in element_types) {
    if (!is.null(isa_data[[elem_type]])) {
      elem_errors <- validate_element_data(isa_data[[elem_type]], elem_type)
      if (length(elem_errors) > 0) {
        errors <- c(errors, paste(elem_type, ":", elem_errors))
      }
    }
  }

  # Check adjacency matrices consistency
  if (!is.null(isa_data$adjacency_matrices)) {
    adj_errors <- validate_adjacency_matrices(isa_data)
    errors <- c(errors, adj_errors)
  }

  return(errors)
}

#' Validate PIMS data
#' 
#' @param pims_data PIMS data list
#' @return Character vector of errors
validate_pims_data <- function(pims_data) {
  
  errors <- c()
  
  # Validate stakeholders
  if (!is.null(pims_data$stakeholders) && nrow(pims_data$stakeholders) > 0) {
    stakeholders <- pims_data$stakeholders
    valid_levels <- c("", "HIGH", "MEDIUM", "LOW")

    if ("Power" %in% names(stakeholders) &&
        !all(stakeholders$Power %in% valid_levels)) {
      errors <- c(errors, "Stakeholder Power values must be HIGH, MEDIUM, LOW, or empty")
    }

    if ("Interest" %in% names(stakeholders) &&
        !all(stakeholders$Interest %in% valid_levels)) {
      errors <- c(errors, "Stakeholder Interest values must be HIGH, MEDIUM, LOW, or empty")
    }
  }
  
  return(errors)
}

#' Validate adjacency matrices are consistent with elements
#' 
#' @param isa_data ISA data list
#' @return Character vector of errors
validate_adjacency_matrices <- function(isa_data) {
  
  errors <- c()
  
  # Get element counts
  n_gb <- if (!is.null(isa_data$goods_benefits)) nrow(isa_data$goods_benefits) else 0
  n_es <- if (!is.null(isa_data$ecosystem_services)) nrow(isa_data$ecosystem_services) else 0
  n_mpf <- if (!is.null(isa_data$marine_processes)) nrow(isa_data$marine_processes) else 0
  n_p <- if (!is.null(isa_data$pressures)) nrow(isa_data$pressures) else 0
  n_a <- if (!is.null(isa_data$activities)) nrow(isa_data$activities) else 0
  n_d <- if (!is.null(isa_data$drivers)) nrow(isa_data$drivers) else 0
  n_r <- if (!is.null(isa_data$responses)) nrow(isa_data$responses) else 0

  # MATRIX CONVENTION: SOURCE x TARGET (rows=SOURCE, cols=TARGET)
  # Forward causal chain: D -> A -> P -> MPF -> ES -> GB

  # Check d_a matrix (Drivers -> Activities)
  # Matrix format: rows=D, cols=A (D x A)
  if (!is.null(isa_data$adjacency_matrices$d_a)) {
    mat <- isa_data$adjacency_matrices$d_a

    if (nrow(mat) != n_d || ncol(mat) != n_a) {
      errors <- c(errors,
        sprintf("d_a matrix dimensions (%d rows x %d cols) don't match elements (%d D x %d A)",
                nrow(mat), ncol(mat), n_d, n_a))
    }
  }

  # Check a_p matrix (Activities -> Pressures)
  # Matrix format: rows=A, cols=P (A x P)
  if (!is.null(isa_data$adjacency_matrices$a_p)) {
    mat <- isa_data$adjacency_matrices$a_p

    if (nrow(mat) != n_a || ncol(mat) != n_p) {
      errors <- c(errors,
        sprintf("a_p matrix dimensions (%d rows x %d cols) don't match elements (%d A x %d P)",
                nrow(mat), ncol(mat), n_a, n_p))
    }
  }

  # Check p_mpf matrix (Pressures -> Marine Processes & Functions)
  # Matrix format: rows=P, cols=MPF (P x MPF)
  if (!is.null(isa_data$adjacency_matrices$p_mpf)) {
    mat <- isa_data$adjacency_matrices$p_mpf

    if (nrow(mat) != n_p || ncol(mat) != n_mpf) {
      errors <- c(errors,
        sprintf("p_mpf matrix dimensions (%d rows x %d cols) don't match elements (%d P x %d MPF)",
                nrow(mat), ncol(mat), n_p, n_mpf))
    }
  }

  # Check mpf_es matrix (Marine Processes -> Ecosystem Services)
  # Matrix format: rows=MPF, cols=ES (MPF x ES)
  if (!is.null(isa_data$adjacency_matrices$mpf_es)) {
    mat <- isa_data$adjacency_matrices$mpf_es

    if (nrow(mat) != n_mpf || ncol(mat) != n_es) {
      errors <- c(errors,
        sprintf("mpf_es matrix dimensions (%d rows x %d cols) don't match elements (%d MPF x %d ES)",
                nrow(mat), ncol(mat), n_mpf, n_es))
    }
  }

  # Check es_gb matrix (Ecosystem Services -> Goods & Benefits)
  # Matrix format: rows=ES, cols=GB (ES x GB)
  if (!is.null(isa_data$adjacency_matrices$es_gb)) {
    mat <- isa_data$adjacency_matrices$es_gb

    if (nrow(mat) != n_es || ncol(mat) != n_gb) {
      errors <- c(errors,
        sprintf("es_gb matrix dimensions (%d rows x %d cols) don't match elements (%d ES x %d GB)",
                nrow(mat), ncol(mat), n_es, n_gb))
    }
  }

  # Feedback loop closure

  # Check gb_d matrix (Goods & Benefits -> Drivers)
  # Matrix format: rows=GB, cols=D (GB x D)
  if (!is.null(isa_data$adjacency_matrices$gb_d)) {
    mat <- isa_data$adjacency_matrices$gb_d

    if (nrow(mat) != n_gb || ncol(mat) != n_d) {
      errors <- c(errors,
        sprintf("gb_d matrix dimensions (%d rows x %d cols) don't match elements (%d GB x %d D)",
                nrow(mat), ncol(mat), n_gb, n_d))
    }
  }

  # Response measures matrices

  # Check gb_r matrix (Goods & Benefits -> Responses)
  # Matrix format: rows=GB, cols=R (GB x R)
  if (!is.null(isa_data$adjacency_matrices$gb_r)) {
    mat <- isa_data$adjacency_matrices$gb_r

    if (nrow(mat) != n_gb || ncol(mat) != n_r) {
      errors <- c(errors,
        sprintf("gb_r matrix dimensions (%d rows x %d cols) don't match elements (%d GB x %d R)",
                nrow(mat), ncol(mat), n_gb, n_r))
    }
  }

  # Check r_d matrix (Responses -> Drivers)
  # Matrix format: rows=R, cols=D (R x D)
  if (!is.null(isa_data$adjacency_matrices$r_d)) {
    mat <- isa_data$adjacency_matrices$r_d

    if (nrow(mat) != n_r || ncol(mat) != n_d) {
      errors <- c(errors,
        sprintf("r_d matrix dimensions (%d rows x %d cols) don't match elements (%d R x %d D)",
                nrow(mat), ncol(mat), n_r, n_d))
    }
  }

  # Check r_a matrix (Responses -> Activities)
  # Matrix format: rows=R, cols=A (R x A)
  if (!is.null(isa_data$adjacency_matrices$r_a)) {
    mat <- isa_data$adjacency_matrices$r_a

    if (nrow(mat) != n_r || ncol(mat) != n_a) {
      errors <- c(errors,
        sprintf("r_a matrix dimensions (%d rows x %d cols) don't match elements (%d R x %d A)",
                nrow(mat), ncol(mat), n_r, n_a))
    }
  }

  # Check r_p matrix (Responses -> Pressures)
  # Matrix format: rows=R, cols=P (R x P)
  if (!is.null(isa_data$adjacency_matrices$r_p)) {
    mat <- isa_data$adjacency_matrices$r_p

    if (nrow(mat) != n_r || ncol(mat) != n_p) {
      errors <- c(errors,
        sprintf("r_p matrix dimensions (%d rows x %d cols) don't match elements (%d R x %d P)",
                nrow(mat), ncol(mat), n_r, n_p))
    }
  }


  return(errors)
}

# ============================================================================
# DATA IMPORT/EXPORT FUNCTIONS
# ============================================================================

#' Export project to RDS file
#' 
#' @param project_data Project data list
#' @param file_path Output file path
#' @return NULL (side effect: saves file)
export_project_rds <- function(project_data, file_path) {
  
  # Update last modified time
  project_data$last_modified <- Sys.time()
  
  # Save
  saveRDS(project_data, file_path)
  
  debug_log(paste("Project saved to:", file_path), "DATA")
}

# ============================================================================
# JSON PROJECT DATA NORMALIZATION
# ============================================================================

#' Normalize JSON-parsed project data to internal format
#'
#' When project data is loaded from JSON (via jsonlite::fromJSON), column names
#' may be uppercase (ID, Name, Type) and non-data-frame ISA fields (connections,
#' adjacency_matrices, bot_data) may be nested lists. This function normalizes
#' everything to the internal convention used by the app.
#'
#' @param data Project data list parsed from JSON
#' @return Normalized project data list, or NULL if input is invalid
#' @export
normalize_json_project_data <- function(data) {
  if (!is.list(data)) return(NULL)

  # ISA element categories that should be data frames with lowercase columns
  element_types <- c("drivers", "activities", "pressures", "marine_processes",
                     "ecosystem_services", "goods_benefits", "responses")

  isa <- data$data$isa_data
  if (!is.null(isa) && is.list(isa)) {
    for (etype in element_types) {
      el <- isa[[etype]]
      if (is.null(el)) next

      # Convert list-of-lists to data frame (happens with simplifyVector = FALSE)
      if (is.list(el) && !is.data.frame(el) && length(el) > 0) {
        el <- tryCatch({
          # Key-union bind: toJSON() without na = "null" omits NA fields, so rows
          # can be ragged; a strict rbind() would drop the whole category (WS-4).
          rows <- lapply(el, function(x) {
            x[vapply(x, is.null, logical(1))] <- NA   # JSON null -> NA, keep the key
            as.data.frame(x, stringsAsFactors = FALSE)
          })
          # bind_rows() refuses a column whose type differs between rows (3 vs
          # "High" in hand-edited JSON); fall back to character columns rather
          # than lose the category. Clean files keep their column types.
          tryCatch(dplyr::bind_rows(rows), error = function(e) {
            dplyr::bind_rows(lapply(rows, function(r) {
              r[] <- lapply(r, function(v) if (is.atomic(v)) as.character(v) else v)
              r
            }))
          })
        }, error = function(e) {
          debug_log(paste("Cannot convert", etype, "to data.frame:", e$message), "WARN")
          NULL
        })
      }

      if (is.data.frame(el)) {
        # Lowercase all column names
        names(el) <- tolower(names(el))

        # Ensure required columns exist with defaults
        if (!"id" %in% names(el) && nrow(el) > 0) {
          prefix <- switch(etype,
            drivers = "D", activities = "A", pressures = "P",
            marine_processes = "MPF", ecosystem_services = "ES",
            goods_benefits = "GB", responses = "R", "X"
          )
          el$id <- paste0(prefix, sprintf("%03d", seq_len(nrow(el))))
        }
        if (!"name" %in% names(el) && nrow(el) > 0) {
          el$name <- el$id
        }
        if (!"indicator" %in% names(el) && nrow(el) > 0) {
          el$indicator <- NA_character_
        }
      }

      isa[[etype]] <- el
    }

    # Normalize connections: ensure each connection is a list, not a df row.
    # simplifyVector = TRUE turns uniform JSON arrays into data frames,
    # but downstream code (connection_review_tabbed) uses `conn$field` which
    # requires list elements, not named character vectors from df rows.
    conn_fields <- c("suggested", "approved")
    if (!is.null(isa$connections) && is.list(isa$connections)) {
      for (cf in conn_fields) {
        cf_data <- isa$connections[[cf]]
        if (is.data.frame(cf_data) && nrow(cf_data) > 0) {
          # Convert data frame rows to list-of-lists (unbox each value to scalar)
          isa$connections[[cf]] <- lapply(seq_len(nrow(cf_data)), function(row_i) {
            row <- as.list(cf_data[row_i, , drop = FALSE])
            lapply(row, function(v) if (length(v) == 1) v[[1]] else v)
          })
        }
      }
    }

    # Rebuild matrices (nested lists / dimname-less) after a JSON round trip
    isa <- restore_isa_matrices(isa)

    # Projects saved from an AI-assistant template before PR #129 had no
    # links in the diagram; rebuild them from the saved connection list. This
    # runs before the conversion below: the old template matrices are garbled,
    # so they must not be converted; the rebuilt (name-keyed) matrices are then
    # re-keyed to IDs and listed in "Linked to" like any older project.
    # (repair_template_connection_matrices() is in functions/ai_isa_matrices.R:
    # in the assistant's module file the live app never found it, 2026-12-23.)
    repaired_links <- 0L
    isa <- tryCatch({
      fixed <- repair_template_connection_matrices(isa)
      if (length(attr(fixed, "repaired_matrices"))) {
        repaired_links <- sum(vapply(fixed$adjacency_matrices[attr(fixed, "repaired_matrices")],
                                     function(m) sum(!is.na(m) & m != ""), numeric(1)))
        attr(fixed, "repaired_matrices") <- NULL
      }
      fixed
    }, error = function(e) {
      # stderr, so the Shiny Server log keeps it (debug_log is silent unless DEBUG_MODE is on)
      message("[LOAD] Template matrix repair failed: ", conditionMessage(e))
      isa
    })

    # Older layouts: forward links under reverse names (a_d), name-keyed matrices
    isa <- migrate_legacy_matrices(isa)

    data$data$isa_data <- isa
    if (repaired_links > 0) attr(data, "repaired_template_links") <- as.integer(repaired_links)
  }

  # Response register: codes + full schema on every JSON load path (WP5 WS-3a)
  if (is.list(data$data) && is.list(data$data$response_measures) &&
      exists("normalize_response_measures", mode = "function")) {
    data$data$response_measures$measures <- normalize_response_measures(data$data$response_measures$measures)
  }

  # PIMS stakeholders: WS-9a schema (NERoles, SourceId) on every JSON load path
  if (is.list(data$data) && is.list(data$data$pims) && !is.null(data$data$pims$stakeholders) &&
      exists("normalize_stakeholders", mode = "function")) {
    data$data$pims$stakeholders <- normalize_stakeholders(data$data$pims$stakeholders)
    # the 14-column register needs 1.30.0 as soon as it has a row
    if (nrow(data$data$pims$stakeholders) > 0 && exists("stamp_min_app_version", mode = "function") &&
        exists("WP5_GOVERNANCE_MIN_APP_VERSION") && !is.null(WP5_GOVERNANCE_MIN_APP_VERSION)) {
      data <- stamp_min_app_version(data, WP5_GOVERNANCE_MIN_APP_VERSION)
    }
  }

  # PIMS readiness answers: WS-9b schema on every JSON load path; respondents need 1.31.0
  if (is.list(data$data) && is.list(data$data$pims) && !is.null(data$data$pims$readiness) &&
      exists("normalize_readiness", mode = "function")) {
    bank <- if (exists("load_wp5_readiness_items", mode = "function")) load_wp5_readiness_items() else NULL
    data$data$pims$readiness <- normalize_readiness(data$data$pims$readiness, bank)
    if (readiness_has_respondents(data$data$pims$readiness) && exists("stamp_min_app_version", mode = "function") &&
        exists("WP5_READINESS_MIN_APP_VERSION")) {
      data <- stamp_min_app_version(data, WP5_READINESS_MIN_APP_VERSION)
    }
  }

  # PIMS workshops (WS-10): schema on every JSON load path; a workshop or a TenetSource needs 1.32.0
  if (is.list(data$data) && exists("normalize_workshops", mode = "function")) {
    if (is.list(data$data$pims) && !is.null(data$data$pims$workshops)) {
      data$data$pims$workshops <- normalize_workshops(data$data$pims$workshops)
    }
    if (workshops_need_version(data$data$pims$workshops, data$data$response_measures$measures) &&
        exists("stamp_min_app_version", mode = "function") && exists("WP5_WORKSHOP_MIN_APP_VERSION")) {
      data <- stamp_min_app_version(data, WP5_WORKSHOP_MIN_APP_VERSION)
    }
  }

  # Legacy scenario location -> data$analysis$scenarios (WP5 WS-0). Done here
  # so EVERY JSON load path gets it: project_io (via
  # normalize_and_reconcile_project), local-storage load and the
  # language-switch restore (restore_project_from_json_text).
  data <- migrate_legacy_scenarios(data)

  # WP5 impact assessment (WS-6a): canonical block on every JSON/RDS load path
  # (tryCatch: a bug in the normaliser must drop the block, not fail the project load)
  if (is.list(data$data) && is.list(data$data$analysis) &&
      !is.null(data$data$analysis$impact_assessment) &&
      exists("normalize_impact_assessment", mode = "function")) {
    data$data$analysis$impact_assessment <- tryCatch(
      normalize_impact_assessment(data$data$analysis$impact_assessment),
      error = function(e) {
        debug_log(paste("impact_assessment dropped on load:", conditionMessage(e)), "WP5")
        NULL
      })
  }

  data
}

# ============================================================================
# JSON ROUND-TRIP OF ADJACENCY MATRICES (review 2026-10-07 N4)
# ============================================================================
# jsonlite writes a character matrix as nested row arrays WITHOUT dimnames.
# Read back with simplifyVector = FALSE (local storage, language switch) it is
# a list of lists; with simplifyVector = TRUE (.json project load) a matrix
# without dimnames. Either way the CLD saw no edges, user-edited flags were
# lost and rebuilds wiped the arms. Writers now add a small dimnames sidecar
# (with_matrix_dimnames_sidecar) and the reader rebuilds real matrices
# (restore_isa_matrices), falling back to the element ID order for older files.

#' Element categories behind each SOURCE x TARGET matrix key
#' @return named list key -> c(source_category, target_category)
matrix_key_categories <- function() {
  list(
    d_a = c("drivers", "activities"), a_p = c("activities", "pressures"),
    p_mpf = c("pressures", "marine_processes"), p_mp = c("pressures", "marine_processes"),
    mpf_es = c("marine_processes", "ecosystem_services"), mp_es = c("marine_processes", "ecosystem_services"),
    es_gb = c("ecosystem_services", "goods_benefits"), gb_d = c("goods_benefits", "drivers"),
    gb_r = c("goods_benefits", "responses"), r_d = c("responses", "drivers"),
    r_a = c("responses", "activities"), r_p = c("responses", "pressures"),
    r_mpf = c("responses", "marine_processes"), r_r = c("responses", "responses")
  )
}

# ============================================================================
# OLDER MATRIX LAYOUTS (converted on load)
# ============================================================================

#' Reverse matrix names older projects (and the bundled example) used for
#' forward links: "a_d" holds Drivers x Activities links, i.e. what "d_a" holds now.
LEGACY_REVERSE_MATRICES <- list(a_d = "d_a", p_a = "a_p", mpf_p = "p_mpf", es_mpf = "mpf_es",
                                gb_es = "es_gb", d_gb = "gb_d", p_r = "r_p")

#' Forward matrices whose links each source element also lists in a "Linked to"
#' column (Standard Entry rebuilds these matrices from that column on save).
LINKED_COLUMN_OF_MATRIX <- list(
  es_gb  = list(src = "ecosystem_services", col = "LinkedGB"),
  mpf_es = list(src = "marine_processes",   col = "LinkedES"),
  mp_es  = list(src = "marine_processes",   col = "LinkedES"),
  p_mpf  = list(src = "pressures",          col = "LinkedMPF"),
  p_mp   = list(src = "pressures",          col = "LinkedMPF"),
  a_p    = list(src = "activities",         col = "LinkedP"),
  d_a    = list(src = "drivers",            col = "LinkedA")
)

.legacy_norm_name <- function(x) tolower(trimws(gsub("\\s+", " ", as.character(x))))

#' IDs and names of one element category, or NULL when IDs are missing or repeated
.element_key_map <- function(isa, category) {
  df <- isa[[category]]
  if (!is.data.frame(df) || nrow(df) == 0) return(NULL)
  ic <- names(df)[match("id", tolower(names(df)))]
  nc <- names(df)[match("name", tolower(names(df)))]
  if (is.na(ic)) return(NULL)
  ids <- as.character(df[[ic]])
  if (anyNA(ids) || any(!nzchar(ids)) || anyDuplicated(ids)) return(NULL)
  nms <- if (is.na(nc)) rep(NA_character_, length(ids)) else .legacy_norm_name(df[[nc]])
  list(ids = ids, names = nms)
}

#' Element ID of each matrix label (an ID, or a name that one element alone has); NA otherwise
.labels_to_ids <- function(labels, km) {
  vapply(as.character(labels), function(l) {
    if (l %in% km$ids) return(l)
    hit <- which(!is.na(km$names) & km$names == .legacy_norm_name(l))
    if (length(hit) == 1) km$ids[hit] else NA_character_
  }, character(1), USE.NAMES = FALSE)
}

#' Re-key a matrix to element IDs, full size and in element order
#'
#' The diagram reads matrices by position and Standard Entry carries cells over
#' by ID, so a matrix keyed by element names (older projects, the example) loses
#' its links on the next save. Returns NULL when a row or column holding a link
#' names no element of the category (or names one twice): such a matrix is left
#' as it is.
#' @param m matrix with dimnames; @param rkm,ckm .element_key_map() of its row/column category
#' @return the re-keyed matrix, or NULL
rekey_matrix_to_ids <- function(m, rkm, ckm) {
  if (!is.matrix(m) || is.null(rownames(m)) || is.null(colnames(m)) || is.null(rkm) || is.null(ckm)) return(NULL)
  filled <- !is.na(m) & nzchar(m)
  r_ids <- .labels_to_ids(rownames(m), rkm)
  c_ids <- .labels_to_ids(colnames(m), ckm)
  need_r <- rowSums(filled) > 0
  need_c <- colSums(filled) > 0
  if (anyNA(r_ids[need_r]) || anyNA(c_ids[need_c])) return(NULL)
  if (anyDuplicated(r_ids[!is.na(r_ids)]) || anyDuplicated(c_ids[!is.na(c_ids)])) return(NULL)
  out <- matrix("", length(rkm$ids), length(ckm$ids), dimnames = list(rkm$ids, ckm$ids))
  idx <- which(filled, arr.ind = TRUE)
  if (nrow(idx) > 0) {
    out[cbind(match(r_ids[idx[, 1]], rkm$ids), match(c_ids[idx[, 2]], ckm$ids))] <- as.character(m[idx])
  }
  out
}

#' Re-key edited-cell flags with the same label mapping as their matrix
#' @return logical matrix rows = rkm$ids, cols = ckm$ids (FALSE where nothing maps)
.rekey_flags <- function(fl, rkm, ckm) {
  out <- matrix(FALSE, length(rkm$ids), length(ckm$ids), dimnames = list(rkm$ids, ckm$ids))
  if (!is.matrix(fl) || is.null(rownames(fl)) || is.null(colnames(fl))) return(out)
  r_ids <- .labels_to_ids(rownames(fl), rkm); c_ids <- .labels_to_ids(colnames(fl), ckm)
  idx <- which(matrix(fl %in% TRUE, nrow(fl), ncol(fl)), arr.ind = TRUE)
  idx <- idx[!is.na(r_ids[idx[, 1]]) & !is.na(c_ids[idx[, 2]]), , drop = FALSE]
  if (nrow(idx) > 0) out[cbind(match(r_ids[idx[, 1]], rkm$ids), match(c_ids[idx[, 2]], ckm$ids))] <- TRUE
  out
}

#' Convert older matrix layouts on load
#'
#' 1. A forward matrix stored under the old reverse name (a_d holding D x A
#'    links) moves to the forward name (d_a). When the forward matrix exists too
#'    (made after loading the project), the old matrix's links fill its empty
#'    cells that the user did not edit: until now those links vanished from the diagram.
#'    A reverse-named matrix whose rows are not the forward source elements
#'    (a genuine A -> D matrix, or one without names) is left as it is.
#' 2. Forward matrices keyed by element names are re-keyed to element IDs.
#' 3. Each converted matrix's links become the source elements' "Linked to"
#'    column (bare IDs), so the next save, which rebuilds the matrix from that
#'    column, keeps them. The matrix wins: a link the column listed but the
#'    old matrix lacks (no sign) is dropped instead of being asked for.
#' Idempotent; a matrix that cannot be placed on the elements is left unchanged.
#' @param isa isa_data list (element columns in any case)
#' @return isa, converted
migrate_legacy_matrices <- function(isa) {
  if (!is.list(isa) || !is.list(isa$adjacency_matrices) || !length(isa$adjacency_matrices)) return(isa)
  am <- isa$adjacency_matrices
  ue <- if (is.list(isa$user_edited_matrices)) isa$user_edited_matrices else list()
  cats <- matrix_key_categories()
  km <- function(cat) .element_key_map(isa, cat)
  has_links <- function(m) is.matrix(m) && any(!is.na(m) & nzchar(m))
  changed <- character(0)

  # 2 (first, so step 1 can merge into an ID-keyed forward matrix)
  for (k in names(cats)) {
    m <- am[[k]]
    if (!is.matrix(m)) next
    rk <- km(cats[[k]][1]); ck <- km(cats[[k]][2])
    if (is.null(rk) || is.null(ck)) next
    if (all(rownames(m) %in% rk$ids) && all(colnames(m) %in% ck$ids)) next  # already ID-keyed
    new <- rekey_matrix_to_ids(m, rk, ck)
    if (is.null(new)) next
    am[[k]] <- new
    if (is.matrix(ue[[k]])) ue[[k]] <- .rekey_flags(ue[[k]], rk, ck)
    changed <- c(changed, k)
  }

  # 1
  for (rev in names(LEGACY_REVERSE_MATRICES)) {
    fwd <- LEGACY_REVERSE_MATRICES[[rev]]
    old <- am[[rev]]
    if (!is.matrix(old)) next
    rk <- km(cats[[fwd]][1]); ck <- km(cats[[fwd]][2])
    new <- rekey_matrix_to_ids(old, rk, ck)
    if (is.null(new)) next
    # when the matrix also reads as a genuine reverse matrix (an element name
    # shared by both categories), its direction cannot be told: leave it
    if (has_links(old) && !is.null(rekey_matrix_to_ids(old, ck, rk))) next
    cur <- am[[fwd]]
    cur_k <- if (is.matrix(cur)) rekey_matrix_to_ids(cur, rk, ck) else NULL
    if (is.null(cur_k) && has_links(cur)) next      # forward matrix cannot be placed
    new_fl <- if (is.matrix(ue[[rev]])) .rekey_flags(ue[[rev]], rk, ck) else NULL
    if (!is.null(cur_k)) {
      # fill only empty forward cells the user did not edit (or clear) in the
      # matrix table, also when the whole forward matrix is empty
      cur_fl <- if (is.matrix(ue[[fwd]])) .rekey_flags(ue[[fwd]], rk, ck) else NULL
      fill <- (is.na(cur_k) | !nzchar(cur_k)) & nzchar(new)
      if (!is.null(cur_fl)) fill <- fill & !cur_fl
      cur_k[fill] <- new[fill]
      if (!is.null(cur_fl) || !is.null(new_fl)) {
        fl <- if (is.null(cur_fl)) matrix(FALSE, nrow(cur_k), ncol(cur_k), dimnames = dimnames(cur_k)) else cur_fl
        if (!is.null(new_fl)) fl[fill] <- new_fl[fill]   # a moved cell keeps its own flag
        ue[[fwd]] <- fl
      }
      new <- cur_k
    } else {
      ue[[fwd]] <- new_fl
    }
    am[[fwd]] <- new
    am[[rev]] <- NULL
    ue[[rev]] <- NULL
    changed <- c(changed, fwd)
  }
  if (!length(changed)) return(isa)
  changed <- unique(changed)
  if (length(ue) || is.list(isa$user_edited_matrices)) isa$user_edited_matrices <- ue

  # 3: one pass per "Linked to" column; p_mp/p_mpf and mp_es/mpf_es share a
  # column, so it lists the links of every ID-keyed matrix that feeds it
  lc_keys <- names(LINKED_COLUMN_OF_MATRIX)
  lc_id <- vapply(LINKED_COLUMN_OF_MATRIX, function(x) paste(x$src, x$col), character(1))
  for (grp in unique(lc_id[lc_keys %in% changed])) {
    keys <- lc_keys[lc_id == grp]
    lc <- LINKED_COLUMN_OF_MATRIX[[keys[1]]]
    df <- isa[[lc$src]]
    if (!is.data.frame(df) || nrow(df) == 0) next
    tk <- km(cats[[keys[1]]][2])
    ms <- Filter(function(m) is.matrix(m) && !is.null(tk) && all(colnames(m) %in% tk$ids), am[keys])
    if (!length(ms)) next
    ic <- names(df)[match("id", tolower(names(df)))]
    col <- names(df)[match(tolower(lc$col), tolower(names(df)))]
    if (is.na(ic)) next
    if (is.na(col)) { col <- lc$col; df[[col]] <- "" }
    vals <- as.character(df[[col]]); vals[is.na(vals)] <- ""
    for (i in seq_len(nrow(df))) {
      id <- as.character(df[[ic]][i])
      linked <- unlist(lapply(ms, function(m) {
        if (!(id %in% rownames(m))) return(character(0))
        colnames(m)[!is.na(m[id, ]) & nzchar(m[id, ])]
      }), use.names = FALSE)
      # bare IDs: the save compares "Linked to" segments with element IDs as
      # they are, so a label segment ("A001: Name") would not count
      vals[i] <- paste(unique(linked), collapse = "|")
    }
    df[[col]] <- vals
    isa[[lc$src]] <- df
  }

  isa$adjacency_matrices <- am
  if (exists("debug_log", mode = "function")) {
    debug_log(sprintf("Older matrix layouts converted: %s", paste(changed, collapse = ", ")), "LOAD")
  }
  isa
}

#' Rebuild a matrix from what jsonlite produced (matrix, list of rows, empty)
#' @param x matrix / list-of-row-lists / NULL
#' @param logical TRUE for user_edited flags
#' @return matrix (character or logical) or NULL when x cannot be read
.json_to_matrix <- function(x, logical = FALSE) {
  if (is.null(x)) return(NULL)
  m <- if (is.matrix(x)) x else if (is.list(x) || is.atomic(x)) {
    if (length(x) == 0) return(if (logical) matrix(FALSE, 0, 0) else matrix("", 0, 0))
    rows <- lapply(x, function(r) {
      r <- if (is.list(r)) lapply(r, function(v) if (is.null(v) || length(v) == 0) NA else v[[1]]) else as.list(r)
      unlist(r, use.names = FALSE)
    })
    lens <- vapply(rows, length, integer(1))
    if (length(unique(lens)) != 1) return(NULL)            # ragged -> unreadable
    do.call(rbind, rows)
  } else return(NULL)
  dn <- dimnames(m)
  if (logical) {
    m2 <- matrix(as.logical(m), nrow(m), ncol(m)); m2[is.na(m2)] <- FALSE
  } else {
    m2 <- matrix(as.character(m), nrow(m), ncol(m)); m2[is.na(m2)] <- ""
  }
  dimnames(m2) <- dn
  m2
}

.element_ids_of <- function(isa, category) {
  df <- isa[[category]]
  if (!is.data.frame(df) || nrow(df) == 0) return(character(0))
  col <- names(df)[match("id", tolower(names(df)))]
  if (is.na(col)) return(character(0))
  as.character(df[[col]])
}

#' Rebuild adjacency / user_edited matrices after a JSON round trip
#'
#' Keeps matrices that already carry dimnames; otherwise attaches dimnames from
#' the writer's sidecar (isa$matrix_dimnames) or, for older files, from the
#' element ID order when the dimensions match. A matrix that cannot be placed
#' is dropped with a warning rather than attached positionally to the wrong
#' elements.
#' @param isa isa_data list
#' @return isa with real matrices and the sidecar removed
restore_isa_matrices <- function(isa) {
  if (!is.list(isa)) return(isa)
  side <- isa$matrix_dimnames
  cats <- matrix_key_categories()
  fix_list <- function(lst, kind, logical) {
    if (!is.list(lst) || length(lst) == 0) return(lst)
    out <- list()
    for (k in names(lst)) {
      m <- .json_to_matrix(lst[[k]], logical = logical)
      if (is.null(m)) {
        if (exists("debug_log", mode = "function")) debug_log(sprintf("JSON load: matrix '%s' unreadable, dropped", k), "WARN")
        next
      }
      if (is.null(rownames(m)) || is.null(colnames(m))) {
        dn <- side[[kind]][[k]]
        rn <- if (is.list(dn)) unlist(dn$rows %||% dn[[1]]) else NULL
        cn <- if (is.list(dn)) unlist(dn$cols %||% dn[[2]]) else NULL
        if (is.null(rn) || length(rn) != nrow(m) || length(cn) != ncol(m)) {
          cc <- cats[[k]]
          rn <- if (!is.null(cc)) .element_ids_of(isa, cc[1]) else character(0)
          cn <- if (!is.null(cc)) .element_ids_of(isa, cc[2]) else character(0)
        }
        if (length(rn) == nrow(m) && length(cn) == ncol(m) && nrow(m) > 0 && ncol(m) > 0) {
          dimnames(m) <- list(as.character(rn), as.character(cn))
        } else if (nrow(m) > 0 && ncol(m) > 0) {
          if (exists("debug_log", mode = "function")) {
            debug_log(sprintf("JSON load: cannot place matrix '%s' (%dx%d) on the elements, dropped", k, nrow(m), ncol(m)), "WARN")
          }
          next
        }
      }
      out[[k]] <- m
    }
    out
  }
  isa$adjacency_matrices   <- fix_list(isa$adjacency_matrices,   "adjacency",   FALSE)
  isa$user_edited_matrices <- fix_list(isa$user_edited_matrices, "user_edited", TRUE)
  isa$matrix_dimnames <- NULL
  isa
}

#' Add the matrix dimnames sidecar before serialising a project to JSON
#' @param project_data project list
#' @return project_data with data$isa_data$matrix_dimnames set (no-op if absent)
with_matrix_dimnames_sidecar <- function(project_data) {
  isa <- project_data$data$isa_data
  if (!is.list(isa)) return(project_data)
  grab <- function(lst) {
    if (!is.list(lst)) return(list())
    out <- list()
    for (k in names(lst)) {
      m <- lst[[k]]
      if (is.matrix(m) && !is.null(rownames(m)) && !is.null(colnames(m))) {
        out[[k]] <- list(rows = I(rownames(m)), cols = I(colnames(m)))
      }
    }
    out
  }
  project_data$data$isa_data$matrix_dimnames <- list(adjacency = grab(isa$adjacency_matrices),
                                                     user_edited = grab(isa$user_edited_matrices))
  project_data
}

#' Parse + validate + normalise a project serialised to JSON in the browser
#'
#' Used by the language-switch restore (sessionStorage round trip), which used
#' to skip normalisation and left element tables as lists and matrices as
#' nested lists after every language change.
#' @param json_text JSON string
#' @return normalised project list, or NULL when invalid
restore_project_from_json_text <- function(json_text) {
  parsed <- safe_parse_json(json_text)
  if (is.null(parsed)) return(NULL)
  v <- validate_json_project_input(parsed)
  if (!isTRUE(v$valid)) return(NULL)
  normalize_json_project_data(v$data)
}

# ============================================================================
# LOAD-PATH HARDENING HELPER
# ============================================================================

#' Convert a jsonlite-simplified scenario data.frame back to a list of lists
#'
#' fromJSON(simplifyVector = TRUE) turns a list of scenario objects into a
#' data.frame (nested modifications become data.frame columns). Round-trip it
#' through JSON with simplifyVector = FALSE to restore one list per scenario.
#' Non-data.frame input is returned unchanged.
#' @keywords internal
.scenarios_as_list <- function(x) {
  if (!is.data.frame(x)) return(x)
  tryCatch(
    jsonlite::fromJSON(
      jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", na = "null"),
      simplifyVector = FALSE
    ),
    error = function(e) {
      if (exists("debug_log", mode = "function")) {
        debug_log(paste("scenario data.frame conversion failed:", e$message), "WARN")
      }
      list()
    }
  )
}

#' Move legacy project$data$scenarios into project$data$analysis$scenarios
#'
#' The scenario builder historically saved to data$scenarios while the schema
#' (create_empty_project) declares data$analysis$scenarios. Merge by id;
#' entries already at the canonical location win. Non-list items are dropped.
#' A data.frame at either location (the shape produced by
#' fromJSON(simplifyVector = TRUE) on the JSON load path) is converted back to
#' a list of scenario lists, not dropped. Pure and idempotent. (WP5 spec WS-0)
#' @param project Project list
#' @return Project list with data$scenarios removed
migrate_legacy_scenarios <- function(project) {
  if (!is.list(project) || !is.list(project$data)) return(project)
  has_legacy <- "scenarios" %in% names(project$data)
  if (!has_legacy && !is.data.frame(project$data$analysis$scenarios)) return(project)

  legacy <- .scenarios_as_list(project$data$scenarios)
  canonical <- .scenarios_as_list(project$data$analysis$scenarios)
  if (!is.list(canonical)) canonical <- list()

  sid <- function(s) {
    v <- s$id
    if (is.null(v) || length(v) != 1 || is.na(v)) NA_character_ else as.character(v)
  }
  ids <- vapply(canonical, function(s) if (is.list(s)) sid(s) else NA_character_, character(1))

  dropped <- 0L
  if (is.list(legacy) && !is.data.frame(legacy)) {
    for (s in legacy) {
      if (!is.list(s) || is.data.frame(s)) { dropped <- dropped + 1L; next }
      id <- sid(s)
      if (!is.na(id) && id %in% ids) next
      canonical[[length(canonical) + 1L]] <- s
      ids <- c(ids, id)
    }
  } else if (!is.null(legacy)) {
    dropped <- 1L
  }
  if (dropped > 0L && exists("debug_log", mode = "function")) {
    debug_log(sprintf("migrate_legacy_scenarios: dropped %d malformed legacy scenario item(s)", dropped), "WP5")
  }

  if (!is.list(project$data$analysis)) project$data$analysis <- list()
  project$data$analysis$scenarios <- canonical
  project$data$scenarios <- NULL
  project
}

#' Raise project$min_app_version to `version` if it is higher (never lowers)
#'
#' Used by WP5 features that add optional project blocks, so an older app
#' version shows the downgrade warning in server/project_io.R. (WP5 spec WS-0)
#' @param project Project list
#' @param version Character "major.minor.patch"
#' @return Project list
stamp_min_app_version <- function(project, version) {
  valid <- function(v) is.character(v) && length(v) == 1 && grepl("^[0-9]+(\\.[0-9]+){1,3}$", v)
  if (!valid(version)) stop("stamp_min_app_version: invalid version '", version, "'")
  if (!is.list(project)) return(project)
  current <- project$min_app_version
  if (!valid(current) || utils::compareVersion(version, current) > 0) {
    project$min_app_version <- version
  }
  project
}

#' Normalize and reconcile a loaded project (Task B2 — load-path hardening)
#'
#' A single pure helper that every load path (rds / json / autosave) can call
#' to produce app-ready ISA data.  It:
#'   1. Calls \code{normalize_json_project_data()} to lowercase element columns
#'      project-wide (repairs the uppercase-ID-reaching-ISA-modules bug).
#'   2. Runs \code{reconcile_loaded_element_ids()} on each of the 6 element
#'      data frames to deduplicate IDs and seed the stable-id counter.
#'
#' The prefix mapping mirrors \code{recover_isa_data()} in
#' \code{functions/standard_entry_excel_import.R} exactly so all callers share
#' the same ELEMENT_ID_PREFIX semantics.
#'
#' @param project Top-level project list (as returned by readRDS / fromJSON).
#'   If NULL or not a list, returned unchanged.
#' @param id_store Counter environment (session-local in modules; default
#'   creates a fresh store so the function is safe for tests and standalone
#'   scripts without side effects on the global store).
#' @return Modified project list, or the original value when input is invalid.
#' @seealso \code{\link{normalize_json_project_data}},
#'   \code{\link{reconcile_loaded_element_ids}}, \code{\link{new_stable_id_store}}
normalize_and_reconcile_project <- function(project, id_store = NULL) {
  # Guard: must be a list to do anything useful
  if (is.null(project) || !is.list(project)) return(project)

  # Step 1: normalize column casing project-wide (id -> id lowercase, etc.)
  project <- normalize_json_project_data(project)

  # (Step 1 also migrates legacy data$scenarios -> data$analysis$scenarios.)

  # Step 2: reconcile element IDs in the 6 element frames
  if (is.null(id_store)) id_store <- new_stable_id_store()

  # Prefix mapping mirrors recover_isa_data()'s id_load_map exactly
  id_load_map <- list(
    goods_benefits     = ELEMENT_ID_PREFIX$welfare,
    ecosystem_services = ELEMENT_ID_PREFIX$impacts,
    marine_processes   = ELEMENT_ID_PREFIX$states,
    pressures          = ELEMENT_ID_PREFIX$pressures,
    activities         = ELEMENT_ID_PREFIX$activities,
    drivers            = ELEMENT_ID_PREFIX$drivers,
    # responses were missing, so they kept a lowercase 'id' through every
    # load / autosave recovery (review 2026-10-07 N24)
    responses          = ELEMENT_ID_PREFIX$responses
  )

  isa <- project$data$isa_data
  if (is.list(isa)) {
    for (k in names(id_load_map)) {
      df <- isa[[k]]
      if (is.data.frame(df) && nrow(df) > 0) {
        rec <- reconcile_loaded_element_ids(df, id_load_map[[k]], id_store)
        isa[[k]] <- rec$df
        if (isTRUE(rec$repaired) && exists("debug_log", mode = "function")) {
          debug_log(
            paste0("normalize_and_reconcile_project: repaired IDs in '", k, "'"),
            "INFO"
          )
        }
      }
    }
    project$data$isa_data <- isa
  }

  project
}

# ============================================================================
# PROJECT VALIDATION FUNCTIONS
# ============================================================================

#' Validate project data structure
#'
#' Validates that a project object has all required fields and correct types.
#' This is the canonical implementation - other duplicates have been removed.
#'
#' @param data Project data list
#' @return Character vector of error messages (empty if valid)
#' @export
validate_project_structure <- function(data) {
  errors <- c()

  # Check if data is a list
  if (!is.list(data)) {
    errors <- c(errors, "Project data must be a list")
    return(errors)
  }

  # Essential keys (must have)
  essential_keys <- c("project_id", "project_name", "data")
  missing_keys <- setdiff(essential_keys, names(data))

  if (length(missing_keys) > 0) {
    errors <- c(errors, paste("Missing required fields:",
                             paste(missing_keys, collapse = ", ")))
  }

  # Check that data is a list
  if (!"data" %in% names(data) || !is.list(data$data)) {
    errors <- c(errors, "Project data$data must be a list")
  }

  # Basic type validation
  if ("project_id" %in% names(data)) {
    if (!is.character(data$project_id) || length(data$project_id) != 1) {
      errors <- c(errors, "project_id must be a single character string")
    }
  }

  if ("project_name" %in% names(data)) {
    if (!is.character(data$project_name) || length(data$project_name) != 1) {
      errors <- c(errors, "project_name must be a single character string")
    }
  }

  # Date validation - accept both 'created' and 'created_at' field names
  has_created <- "created" %in% names(data)
  has_created_at <- "created_at" %in% names(data)

  if (!has_created && !has_created_at) {
    errors <- c(errors, "Missing creation date field (created or created_at)")
  } else {
    # Validate the date field that exists
    created_field <- if (has_created) data$created else data$created_at
    if (!inherits(created_field, "POSIXct") && !is.character(created_field)) {
      errors <- c(errors, "Creation date must be POSIXct or character")
    }
  }

  # Validate last_modified if present (optional for backward compatibility)
  if ("last_modified" %in% names(data)) {
    if (!inherits(data$last_modified, "POSIXct") && !is.character(data$last_modified)) {
      errors <- c(errors, "last_modified must be POSIXct or character")
    }
  }

  return(errors)
}

#' Validate DAPSI(W)R(M) element data
#'
#' Validates element data frame and returns any validation errors.
#' This is the canonical implementation - other duplicates have been removed.
#'
#' @param data Element data frame
#' @param element_type Element type name
#' @return Character vector of error messages (empty if valid)
#' @export
validate_element_data <- function(data, element_type) {
  errors <- c()

  # Check required columns
  required_cols <- c("id", "name", "indicator")
  missing_cols <- setdiff(required_cols, names(data))

  if (length(missing_cols) > 0) {
    errors <- c(errors, paste("Missing required columns:",
                             paste(missing_cols, collapse = ", ")))
  }

  # Check for duplicate IDs
  if (any(duplicated(data$id))) {
    errors <- c(errors, "Duplicate IDs found")
  }

  # Check for empty names
  if (any(is.na(data$name) | data$name == "")) {
    errors <- c(errors, "Empty names found")
  }

  return(errors)
}

#' Validate adjacency matrix
#'
#' Validates adjacency matrix format and values.
#' This is the canonical implementation - other duplicates have been removed.
#'
#' @param adj_matrix Adjacency matrix to validate
#' @return Character vector of error messages (empty if valid)
#' @export
validate_adjacency_matrix <- function(adj_matrix) {
  errors <- c()

  # Check if matrix
  if (!is.matrix(adj_matrix)) {
    errors <- c(errors, "Not a valid matrix")
    return(errors)
  }

  # Check dimensions
  if (nrow(adj_matrix) == 0 || ncol(adj_matrix) == 0) {
    errors <- c(errors, "Matrix has zero dimensions")
  }

  # Check values
  valid_values <- c("", NA,
                   paste0("+", CONNECTION_STRENGTH),
                   paste0("-", CONNECTION_STRENGTH))

  invalid_values <- !adj_matrix %in% valid_values
  if (any(invalid_values, na.rm = TRUE)) {
    errors <- c(errors, "Invalid connection values found")
  }

  return(errors)
}

# ============================================================================
# SAFE WRAPPER FUNCTIONS
# These add NULL checks and error handling before calling the core functions above.
# ============================================================================

#' Validate a DAPSI(W)R(M) element type string
#'
#' @param type Character string of element type to validate
#' @return TRUE if valid, otherwise stops with an error
#' @export
validate_element_type <- function(type) {
  if (is.null(type)) stop("Element type is NULL")
  valid_types <- c(
    "Goods & Benefits",
    "Ecosystem Services",
    "Marine Processes & Functioning",
    "Pressures",
    "Activities",
    "Drivers",
    "Responses"
  )
  if (!type %in% valid_types) stop("Invalid element type")
  TRUE
}

#' Validate that adjacency matrix dimension inputs are not NULL
#'
#' @param from_elements Vector of source element names
#' @param to_elements Vector of target element names
#' @return TRUE if valid, otherwise stops with an error
#' @export
validate_adjacency_dimensions <- function(from_elements, to_elements) {
  if (is.null(from_elements)) stop("from_elements is NULL")
  if (is.null(to_elements)) stop("to_elements is NULL")
  TRUE
}

#' Safe wrapper around create_empty_project with input validation
#'
#' Validates and sanitizes inputs before creating a project. Returns NULL on failure.
#'
#' @param project_name Character string for the project name (max 200 chars)
#' @param da_site Optional demonstration area site (character or NULL)
#' @return Project data list, or NULL if inputs are invalid
#' @export
create_empty_project_safe <- function(project_name = "New Project", da_site = NULL) {
  # Validate project_name
  if (is.null(project_name) || !is.character(project_name) || nchar(trimws(project_name)) == 0) return(NULL)
  # Truncate if too long
  if (nchar(project_name) > 200) project_name <- substr(project_name, 1, 200)

  # Validate da_site: must be character or NULL
  if (!is.null(da_site) && !is.character(da_site)) {
    da_site <- NULL
  }

  proj <- tryCatch({
    create_empty_project(project_name, da_site)
  }, error = function(e) {
    if (exists("debug_log", mode = "function")) {
      debug_log(sprintf("create_empty_project_safe failed: %s", e$message), "DATA_STRUCTURE")
    }
    NULL
  })

  # Ensure required fields are present
  if (is.null(proj) || !all(c("project_id", "project_name", "data") %in% names(proj))) return(NULL)

  # Ensure metadata da_site is character or NULL
  if (!is.null(proj$data$metadata$da_site) && !is.character(proj$data$metadata$da_site)) {
    proj$data$metadata$da_site <- NULL
  }

  return(proj)
}

#' Safely add an element row to an ISA data list
#'
#' Validates inputs and appends the row to the specified element type.
#'
#' @param isa_data ISA data list containing element data frames
#' @param elem_name Character key for the element type (e.g., "drivers")
#' @param elem_row Data frame row or list to append
#' @return Updated ISA data list, NULL if isa_data is NULL, or unchanged isa_data on invalid input
#' @export
add_element_safe <- function(isa_data, elem_name, elem_row) {
  # If isa_data is NULL, return NULL per tests
  if (is.null(isa_data)) return(NULL)
  if (!is.list(isa_data)) stop("isa_data must be a list")
  if (is.null(elem_name) || !nzchar(elem_name)) return(isa_data)
  if (is.null(elem_row)) return(isa_data)

  # Validate element type - must be one of expected keys or create if missing
  valid_elem_names <- c("goods_benefits", "ecosystem_services", "marine_processes", "pressures", "activities", "drivers", "responses")
  if (!elem_name %in% valid_elem_names) return(isa_data)

  # Ensure element list exists
  if (is.null(isa_data[[elem_name]])) {
    isa_data[[elem_name]] <- create_empty_element_df(gsub("_", " ", elem_name))
  }

  # Append row (coerce to data.frame if needed)
  if (!is.data.frame(elem_row)) elem_row <- as.data.frame(elem_row)
  isa_data[[elem_name]] <- rbind(isa_data[[elem_name]], elem_row)

  return(isa_data)
}

#' Safe wrapper around create_empty_element_df with type validation
#'
#' @param element_type Character string of DAPSI(W)R(M) element type
#' @return Empty data frame for the element type, or NULL if type is invalid
#' @export
create_empty_element_df_safe <- function(element_type) {
  if (is.null(element_type) || !is.character(element_type)) return(NULL)
  # Use existing implementation
  if (!element_type %in% c(
    "Goods & Benefits","Ecosystem Services","Marine Processes & Functioning",
    "Pressures","Activities","Drivers","Responses"
  )) return(NULL)
  create_empty_element_df(element_type)
}

#' Safe wrapper around create_empty_adjacency_matrix with NULL checks
#'
#' Deduplicates element names and returns NULL instead of erroring on bad input.
#'
#' @param from_elements Vector of source element names
#' @param to_elements Vector of target element names
#' @return Adjacency matrix, or NULL if inputs are NULL
#' @export
create_empty_adjacency_matrix_safe <- function(from_elements, to_elements) {
  if (is.null(from_elements) || is.null(to_elements)) {
    if (exists("debug_log", mode = "function")) {
      debug_log("create_empty_adjacency_matrix_safe: NULL from_elements or to_elements", "DATA_STRUCTURE")
    }
    return(NULL)
  }
  # Remove duplicates and preserve order
  from_u <- unique(from_elements)
  to_u <- unique(to_elements)
  # If either vector empty, return empty matrix with 0 rows
  if (length(from_u) == 0 || length(to_u) == 0) {
    if (exists("debug_log", mode = "function")) {
      debug_log("create_empty_adjacency_matrix_safe: empty from or to elements after deduplication", "DATA_STRUCTURE")
    }
    return(matrix(nrow = 0, ncol = 0))
  }
  create_empty_adjacency_matrix(from_u, to_u)
}

#' Safe wrapper around adjacency_to_edgelist with input validation
#'
#' @param mat Adjacency matrix with row and column names
#' @param from_ids Vector of source IDs matching matrix rows
#' @param to_ids Vector of target IDs matching matrix columns
#' @return Edge list data frame, or NULL on invalid input
#' @export
adjacency_to_edgelist_safe <- function(mat, from_ids, to_ids) {
  log_fn <- if (exists("debug_log", mode = "function")) debug_log else function(...) invisible(NULL)

  if (is.null(mat)) {
    log_fn("adjacency_to_edgelist_safe: mat is NULL", "DATA_STRUCTURE")
    return(NULL)
  }
  if (!is.matrix(mat)) {
    log_fn(sprintf("adjacency_to_edgelist_safe: mat is not a matrix (class: %s)", class(mat)[1]), "DATA_STRUCTURE")
    return(NULL)
  }
  if (is.null(rownames(mat)) || is.null(colnames(mat))) {
    log_fn("adjacency_to_edgelist_safe: mat missing rownames or colnames", "DATA_STRUCTURE")
    return(NULL)
  }
  if (length(from_ids) != nrow(mat) || length(to_ids) != ncol(mat)) {
    log_fn(sprintf("adjacency_to_edgelist_safe: dimension mismatch - from_ids(%d) vs rows(%d), to_ids(%d) vs cols(%d)",
                   length(from_ids), nrow(mat), length(to_ids), ncol(mat)), "DATA_STRUCTURE")
    return(NULL)
  }
  adjacency_to_edgelist(mat, from_ids, to_ids)
}

#' Safe wrapper around edgelist_to_adjacency with input validation
#'
#' @param edgelist Data frame with from, to, and value columns
#' @param from_names Vector of row names for the resulting matrix
#' @param to_names Vector of column names for the resulting matrix
#' @return Adjacency matrix, or NULL on invalid input
#' @export
edgelist_to_adjacency_safe <- function(edgelist, from_names, to_names) {
  log_fn <- if (exists("debug_log", mode = "function")) debug_log else function(...) invisible(NULL)

  if (is.null(edgelist)) {
    log_fn("edgelist_to_adjacency_safe: edgelist is NULL", "DATA_STRUCTURE")
    return(NULL)
  }
  if (!is.data.frame(edgelist)) {
    log_fn(sprintf("edgelist_to_adjacency_safe: edgelist is not a data.frame (class: %s)", class(edgelist)[1]), "DATA_STRUCTURE")
    return(NULL)
  }
  if (!all(c("from", "to", "value") %in% names(edgelist))) {
    log_fn(sprintf("edgelist_to_adjacency_safe: edgelist missing required columns. Has: %s", paste(names(edgelist), collapse = ", ")), "DATA_STRUCTURE")
    return(NULL)
  }
  edgelist_to_adjacency(edgelist, from_names, to_names)
}

#' Safe wrapper around validate_project_data that handles NULL input
#'
#' @param project_data Project data list, or NULL
#' @return List with valid (logical) and errors (character vector)
#' @export
validate_project_data_safe <- function(project_data) {
  if (is.null(project_data)) return(list(valid = FALSE, errors = c("Project is NULL")))
  validate_project_data(project_data)
}

#' Safe wrapper around validate_isa_structure with NULL and type checks
#'
#' @param isa_data ISA data list, or NULL
#' @return Character vector of error messages
#' @export
validate_isa_structure_safe <- function(isa_data) {
  if (is.null(isa_data)) return(c("ISA data is NULL"))
  if (!is.list(isa_data)) return(c("ISA data must be a list"))
  errs <- c()
  for (n in names(isa_data)) {
    df <- isa_data[[n]]
    if (!is.data.frame(df)) {
      errs <- c(errs, paste(n, "is not a dataframe"))
      next
    }
    # Require id and name columns
    if (!all(c("id", "name") %in% names(df))) {
      errs <- c(errs, paste(n, "missing id or name columns"))
    }
  }
  errs
}

#' Safe wrapper around validate_pims_data with NULL handling
#'
#' @param pims_data PIMS data list, or NULL
#' @return Character vector of error messages (empty if valid or NULL)
#' @export
validate_pims_data_safe <- function(pims_data) {
  errs <- c()
  if (is.null(pims_data)) return(errs)
  if (!is.null(pims_data$stakeholders) && nrow(pims_data$stakeholders) > 0) {
    valid_levels <- c("", "HIGH", "MEDIUM", "LOW")
    if ("Power" %in% names(pims_data$stakeholders) &&
        !all(pims_data$stakeholders$Power %in% valid_levels)) {
      errs <- c(errs, "Power")
    }
    if ("Interest" %in% names(pims_data$stakeholders) &&
        !all(pims_data$stakeholders$Interest %in% valid_levels)) {
      errs <- c(errs, "Interest")
    }
  }
  errs
}

#' Create a complete empty ISA data structure with all element types
#'
#' @return List of empty data frames for each DAPSI(W)R(M) element type
#' @export
create_empty_isa_structure_safe <- function() {
  list(
    goods_benefits = create_empty_element_df("Goods & Benefits"),
    ecosystem_services = create_empty_element_df("Ecosystem Services"),
    marine_processes = create_empty_element_df("Marine Processes & Functioning"),
    pressures = create_empty_element_df("Pressures"),
    activities = create_empty_element_df("Activities"),
    drivers = create_empty_element_df("Drivers")
  )
}

#' Safely update an element row in an ISA data list by ID
#'
#' @param isa_data ISA data list containing element data frames
#' @param elem_name Character key for the element type (e.g., "drivers")
#' @param id Character ID of the element to update
#' @param new_element Named list or data frame row with updated values
#' @return Updated ISA data list, or unchanged isa_data if element not found
#' @export
update_element_safe <- function(isa_data, elem_name, id, new_element) {
  if (is.null(isa_data) || is.null(isa_data[[elem_name]])) return(isa_data)
  df <- isa_data[[elem_name]]
  idx <- which(df$id == id)
  if (length(idx) == 0) return(isa_data)
  df[idx, names(new_element)] <- new_element
  isa_data[[elem_name]] <- df
  isa_data
}

#' Safely delete an element row from an ISA data list by ID
#'
#' @param isa_data ISA data list containing element data frames
#' @param elem_name Character key for the element type (e.g., "drivers")
#' @param id Character ID of the element to delete
#' @return Updated ISA data list with the element removed
#' @export
delete_element_safe <- function(isa_data, elem_name, id) {
  if (is.null(isa_data) || is.null(isa_data[[elem_name]])) return(isa_data)
  df <- isa_data[[elem_name]]
  df <- df[df$id != id, , drop = FALSE]
  isa_data[[elem_name]] <- df
  isa_data
}

# ============================================================================
# CANONICAL ELEMENT COLUMN CASE (review 2026-10-07 N24)
# ============================================================================
#' Canonical Standard Entry column names (the ISA module's schema)
ISA_CANONICAL_COLUMNS <- c("ID", "Name", "Type", "Description", "Stakeholder", "Importance",
                           "Trend", "LinkedGB", "LinkedES", "LinkedMPF", "LinkedP", "LinkedA",
                           "LinkedD", "LinkedR", "Mechanism", "Confidence", "Spatial", "Intensity",
                           "Temporal", "Sector", "Scale", "Frequency", "Controllability",
                           "Indicator")

#' Rename element columns to their canonical case
#'
#' normalize_json_project_data() lowercases element columns, so project files,
#' autosaves and JSON loads reached the ISA module as `ID + name + linkedgb`
#' while the module reads `Name` / `LinkedGB` (empty link labels, dropped Kumu
#' labels, by-name rebuild skipped). Pure; unknown columns are left alone and a
#' canonical column that already exists is never overwritten.
#' @param df element data.frame
#' @return df with canonical column names
canonicalize_element_columns <- function(df) {
  if (!is.data.frame(df) || ncol(df) == 0) return(df)
  nm <- names(df)
  for (cn in ISA_CANONICAL_COLUMNS) {
    if (cn %in% nm) next
    hit <- which(tolower(nm) == tolower(cn))
    if (length(hit) >= 1) nm[hit[1]] <- cn
  }
  names(df) <- nm
  df
}
