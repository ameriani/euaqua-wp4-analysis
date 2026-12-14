# Checkpoint 2 only: definitions and aggregate methodological review. No selection.
fg_ita_11112026_preparation <- local({
  e <- new.env(parent = globalenv())
  invisible(capture.output(source("scripts/05_import_validate_fg_ita_11112026.R", local = e)))
  source("scripts/qualtrics_import_validation.R", local = TRUE)
  source("scripts/qualtrics_codebook.R", local = TRUE)
  source("scripts/fg_ita_qualtrics_display_labels.R", local = TRUE)
  source("scripts/fg_ita_codebook_review.R", local = TRUE)
  raw <- "data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA"
  protected <- c(list.files(raw, recursive = TRUE, full.names = TRUE),
    list.files("outputs/pilot-ita-30092026", recursive = TRUE, full.names = TRUE),
    "scripts/01_import_qualtrics.R", "scripts/02_prepare_qualtrics.R", "scripts/03_describe_qualtrics.R",
    "scripts/qualtrics_codebook.R", "scripts/euaqua_plot_theme.R")
  hashes <- tools::md5sum(protected)
  # User decisions recorded on the client date, not inferred from the data.
  confirmed_decisions <- list(
    duplicate_handling = "Pending private identity/PID-assignment review of the conflicting PRE pair; no selection rule",
    collection_window = "Confirmed: accept all observed collection dates; do not filter by date",
    record_date = "2026-12-14")
  results <- lapply(c("pre", "post"), function(phase) {
    output <- file.path("outputs/fg-ita-11112026/qualtrics", phase)
    import <- e$fg_ita_11112026_import[[phase]]
    codebook <- fg_prepare_codebook(import, file.path(raw, paste0(phase, "_FG_ITA")), output,
      toupper(phase), fg_ita_option_labels)
    review <- fg_review_records(import, output, toupper(phase), confirmed_decisions)
    list(codebook = codebook, duplicates = review$duplicates, timestamps = review$timestamps,
      decisions = review$decisions)
  })
  names(results) <- c("pre", "post")
  stopifnot(identical(hashes, tools::md5sum(protected)))
  cat("PRE and POST definition review executed. Original inputs and pilot files unchanged.\n")
  cat("Separate codebooks and aggregate reviews saved; no submission selection or final descriptives.\n")
  results
})
