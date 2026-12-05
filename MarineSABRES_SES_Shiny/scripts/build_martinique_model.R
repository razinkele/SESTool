# Build the Martinique SES model workbook for the SES Models browser.
#
# Source: data/Martinique - most important elements and connections.xlsx
#   One sheet ("Connections - top 31") with columns Sending elements,
#   Receiving elements, Frequency and Strength. ASSUMED (not documented in
#   the source): Frequency = number of groups that drew the link (2 or 3);
#   Strength = signed sum of per-group scores on a roughly ±5 scale
#   (frequency-2 rows reach 10, frequency-3 rows reach 15).
#   Element names carry R make.names() damage ("Awareness...Knowledge"), so
#   the original separators below are guesses.
#
# Output: SESModels/Martinique DA/Martinique - most important elements and connections.xlsx
#   Elements sheet (Label, Type, Description) + Connections sheet
#   (From, To, Direction, Label, Type, Strength, Confidence, Score, Frequency),
#   the layout load_ses_model_file() and the Excel importer expect.
#
# Mapping rules (review these, they are judgement calls):
#   - Names: dots restored to "/", "(...)" and spaces as guessed below.
#   - Types: ELEMENT_TYPES table below.
#   - Label (polarity): sign of the source Strength.
#   - Strength: per-group mean |Strength| / Frequency on the ±5 scale:
#       >= 4.5 strong, >= 3 medium, < 3 weak.
#   - Confidence (1-5): Frequency 3 -> 4, Frequency 2 -> 3 (the importer default).
#   - Score and Frequency keep the original numbers (ignored by the importer).
#
# Run: Rscript scripts/build_martinique_model.R

SRC <- "data/Martinique - most important elements and connections.xlsx"
OUT_DIR <- "SESModels/Martinique DA"
OUT <- file.path(OUT_DIR, "Martinique - most important elements and connections.xlsx")

NAME_FIX <- c(
  "Awareness...Knowledge"                              = "Awareness / Knowledge",
  "Cultural.heritage...Traditions"                     = "Cultural heritage / Traditions",
  "Geophysical..water..air..sediment..characteristics" = "Geophysical (water, air, sediment) characteristics",
  "Political.trust...Good.governance"                  = "Political trust / Good governance",
  "Urbanisation...Coastal.development"                 = "Urbanisation / Coastal development",
  "Intrinsic.value.of.nature"                          = "Intrinsic value of nature",
  "National.governance.and.policy"                     = "National governance and policy",
  "Local.rules.and.regulations"                        = "Local rules and regulations",
  "Large.scale.tourism"                                = "Large-scale tourism",
  "Small.scale.tourism"                                = "Small-scale tourism"
)
clean_name <- function(x) {
  out <- ifelse(x %in% names(NAME_FIX), NAME_FIX[x], gsub(".", " ", x, fixed = TRUE))
  unname(trimws(gsub("\\s+", " ", out)))
}

# Type strings must match type_mapping in functions/excel_import_helpers.R
ELEMENT_TYPES <- c(
  # Drivers: societal needs, values and conditions
  "Economy"                            = "Driver",
  "Awareness / Knowledge"              = "Driver",
  "Political trust / Good governance"  = "Driver",
  "Respect"                            = "Driver",
  "Intrinsic value of nature"          = "Driver",
  # Activities
  "Agriculture"                        = "Activity",
  "Local fisheries"                    = "Activity",
  "Large-scale tourism"                = "Activity",
  "Small-scale tourism"                = "Activity",
  "Urbanisation / Coastal development" = "Activity",
  # Pressures
  "Pollution"                          = "Pressure",
  "Disturbance"                        = "Pressure",
  "Erosion"                            = "Pressure",
  "Overexploitation"                   = "Pressure",
  "Natural hazards"                    = "Pressure",
  # State
  "Biodiversity"                       = "Marine Process and Function",
  "Habitats"                           = "Marine Process and Function",
  "Geophysical (water, air, sediment) characteristics" = "Marine Process and Function",
  # Goods & Benefits (cultural benefit; ES are ecological only)
  "Cultural heritage / Traditions"     = "Good and Benefit",
  # Responses: governance, policy and management measures
  "Protected Areas"                    = "Response",
  "Local rules and regulations"        = "Response",
  "Strategic plans"                    = "Response",
  "Sanitation"                         = "Response",
  "Education"                          = "Response",
  "Communication"                      = "Response",
  "Local governance"                   = "Response",
  "National governance and policy"     = "Response"
)

src <- as.data.frame(readxl::read_excel(SRC, sheet = 1))
names(src) <- c("from", "to", "frequency", "score")

conn <- data.frame(
  From = clean_name(src$from),
  To = clean_name(src$to),
  stringsAsFactors = FALSE
)
per_group <- abs(src$score) / src$frequency
conn$Direction  <- "directed"
conn$Label      <- ifelse(src$score < 0, "-", "+")
conn$Type       <- "causal loop"
conn$Strength   <- ifelse(per_group >= 4.5, "strong", ifelse(per_group >= 3, "medium", "weak"))
conn$Confidence <- ifelse(src$frequency >= 3, 4L, 3L)
conn$Score      <- src$score
conn$Frequency  <- src$frequency

labels <- sort(unique(c(conn$From, conn$To)))
untyped <- setdiff(labels, names(ELEMENT_TYPES))
unused <- setdiff(names(ELEMENT_TYPES), labels)
if (length(untyped) || length(unused)) {
  stop("Type table out of sync. Untyped: ", paste(untyped, collapse = ", "),
       " | Unused: ", paste(unused, collapse = ", "))
}

elements <- data.frame(
  Label = labels,
  Type = unname(ELEMENT_TYPES[labels]),
  Description = "",
  stringsAsFactors = FALSE
)

dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)
wb <- openxlsx::createWorkbook()
openxlsx::addWorksheet(wb, "Elements")
openxlsx::writeData(wb, "Elements", elements)
openxlsx::addWorksheet(wb, "Connections")
openxlsx::writeData(wb, "Connections", conn)
openxlsx::saveWorkbook(wb, OUT, overwrite = TRUE)

cat("Wrote", OUT, "-", nrow(elements), "elements,", nrow(conn), "connections\n")
