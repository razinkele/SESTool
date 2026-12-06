# modules/ai_isa/prefill.R
# Getting Started answers -> AI assistant suggestions (proposal step 2, WP3
# tool review: users entered the same information twice). Pure helpers; the
# keyword tables are in config/entry_points.R.

#' Which answers and keyword table feed an assistant category
#' @return list(field, table) or NULL when the category is not pre-filled
prefill_source <- function(category) {
  switch(category,
    drivers    = list(field = "needs",   table = "ENTRY_POINT_DRIVER_KEYWORDS"),
    activities = list(field = "sectors", table = "ENTRY_POINT_ACTIVITY_KEYWORDS"),
    main_issue = list(field = "risks",   table = "ENTRY_POINT_ISSUE_KEYWORDS"),
    NULL)
}

#' Saved Getting Started ids for one answer field ("needs", "sectors", "risks")
prefill_answer_ids <- function(answers, field) {
  if (!is.list(answers)) return(character(0))
  ids <- unlist(answers[[field]], use.names = FALSE)
  if (is.null(ids)) character(0) else as.character(ids)
}

#' TRUE for each name that one of the ids' keywords matches as whole words,
#' with an optional plural "s", case ignored
entry_point_keyword_match <- function(names, ids, table) {
  kws <- unique(unlist(table[intersect(ids, names(table))], use.names = FALSE))
  if (length(names) == 0 || length(kws) == 0) return(logical(length(names)))
  pattern <- paste0("(^|[^[:alnum:]])(", paste(kws, collapse = "|"), ")s?($|[^[:alnum:]])")
  grepl(pattern, tolower(as.character(names)), perl = TRUE)
}

#' Names in `names` matched by the answers for `category`
prefill_matches <- function(names, category, answers) {
  src <- prefill_source(category)
  if (is.null(src) || !exists(src$table)) return(logical(length(names)))
  entry_point_keyword_match(names, prefill_answer_ids(answers, src$field), get(src$table))
}

#' Put suggestions matching the Getting Started answers first (stable order).
#' The renderer and the click handler must both use this, before the 12-item
#' cut, so button i is the same suggestion in both.
order_by_entry_point <- function(suggestions, category, answers) {
  if (length(suggestions) < 2) return(suggestions)
  m <- prefill_matches(suggestions, category, answers)
  if (!any(m)) return(suggestions)
  suggestions[c(which(m), which(!m))]
}

#' Names to pre-select: the matched names among those shown, at most `cap`
#' (0 = no limit)
prefill_targets <- function(shown, category, answers, cap = 0L) {
  hits <- shown[prefill_matches(shown, category, answers)]
  if (cap > 0L && length(hits) > cap) hits <- hits[seq_len(cap)]
  as.character(hits)
}
