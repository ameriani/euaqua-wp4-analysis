# Supplied cleaned sheets and updated register are authoritative inputs, read-only.
fg_ita_11112026_cleaned <- local({
  for (p in c("readxl", "jsonlite", "xml2")) if (!requireNamespace(p, quietly = TRUE)) stop("Missing required package: ", p)
  e <- new.env(parent = globalenv())
  invisible(capture.output(source("scripts/05_import_validate_fg_ita_11112026.R", local = e)))
  source("scripts/qualtrics_import_validation.R", local = TRUE)
  source("scripts/fg_ita_cleaned_validation.R", local = TRUE)
  paths <- c(pre = "data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA/pre_FG_ITA/IT-EUAQUA-pre-survey-labels.xlsx",
    post = "data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA/post_FG_ITA/IT_EUAQUA_post_survey_labels.xlsx",
    register = "data/raw/Participant_register.xlsx")
  if (!all(file.exists(paths))) stop("Revised workbook or register missing.")
  hashes <- tools::md5sum(paths)
  tracked <- system2("git", "ls-files", stdout = TRUE)
  ignored <- system2("git", c("check-ignore", "--stdin"), input = unname(paths), stdout = TRUE)
  stopifnot(!any(paths %in% tracked), setequal(ignored, unname(paths)))
  register <- fg_read_sheet(paths["register"], "IT_FG")
  stopifnot(all(c("PID", "first_name", "last_name", "email", "experiment_group") %in% names(register)),
    !any(qualtrics_blank(register$PID)), !anyDuplicated(register$PID),
    !any(qualtrics_blank(register$email)), !anyDuplicated(fg_email_key(register$email)))
  # User supplied the cleaned sheets as intended analysis inputs and reaffirmed
  # their PIDs. Keep those IDs; document the separate register PID namespace.
  pid_policy <- "Keep supplied cleaned PIDs; validate register by email"
  result <- lapply(c("pre", "post"), function(phase) fg_validate_cleaned(
    e$fg_ita_11112026_import[[phase]], paths[phase], register, toupper(phase),
    file.path("outputs/fg-ita-11112026/qualtrics", phase), pid_policy))
  names(result) <- c("pre", "post")
  stopifnot(identical(hashes, tools::md5sum(paths)))
  result$input_checks <- data.frame(Input = names(paths), File = basename(paths), Git_ignored = TRUE,
    Git_tracked = FALSE, MD5 = unname(hashes), Read_only_integrity = TRUE)
  result$register_checks <- data.frame(Registered_records = nrow(register), Missing_PID = sum(qualtrics_blank(register$PID)),
    Duplicate_PID = sum(duplicated(register$PID)), Duplicate_email = sum(duplicated(fg_email_key(register$email))))
  for (phase in c("pre", "post")) {
    write.csv(result$input_checks, file.path(result[[phase]]$output, "input_integrity.csv"), row.names = FALSE)
    write.csv(result$register_checks, file.path(result[[phase]]$output, "register_checks.csv"), row.names = FALSE)
  }
  cat("Revised-input reconciliation executed. PRE:", nrow(result$pre$data), "records; POST:", nrow(result$post$data), "records.\n")
  cat("Analysis validation passed:", result$pre$passed && result$post$passed, "\n")
  cat("Cleaned PIDs retained. Register PID differences remain documented; identity consistency uses unique email plus name/group checks.\n")
  result
})
