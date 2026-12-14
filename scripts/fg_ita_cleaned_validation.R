# Reconcile user-supplied cleaned sheets without modifying or repairing any inputs.
fg_email_key <- function(x) tolower(trimws(x))
fg_read_sheet <- function(path, sheet) {
  if (!sheet %in% readxl::excel_sheets(path)) stop("Required workbook sheet missing.")
  x <- as.data.frame(readxl::read_excel(path, sheet = sheet, col_types = "text",
    trim_ws = FALSE, .name_repair = "minimal"), stringsAsFactors = FALSE)
  if (any(is.na(names(x)) | names(x) == "") || anyDuplicated(names(x))) stop("Ambiguous workbook headers.")
  x
}
fg_change_class <- function(before, after, variable) {
  # Comparison classes only. No normalized values replace the supplied cells.
  out <- rep("Unchanged", length(before))
  b <- qualtrics_blank(before); a <- qualtrics_blank(after)
  out[b & a & is.na(before) != is.na(after)] <- "Missing representation (empty string / NA)"
  out[!b & a] <- "Supplied nonblank-to-missing conversion"
  out[b & !a] <- "Supplied missing-to-nonblank change"
  changed <- !b & !a & before != after
  whitespace <- function(x) gsub("[\\s\\p{Z}\u200B\u200C\u200D\u2060\uFEFF]", "", x, perl = TRUE)
  out[changed & whitespace(before) == whitespace(after)] <- "Formatting: whitespace only"
  pending <- changed & out == "Unchanged"
  if (variable %in% c("StartDate", "EndDate", "RecordedDate")) {
    old <- as.numeric(as.POSIXct(before, format = "%Y-%m-%d %H:%M:%S", tz = "UTC"))
    serial <- suppressWarnings(as.numeric(after))
    converted <- (serial - as.numeric(as.Date("1970-01-01") - as.Date("1899-12-30"))) * 86400
    equivalent <- is.finite(old) & is.finite(converted) & abs(old - converted) <= 1
    out[pending & equivalent] <- "Formatting: Excel date serial (within one second)"
  }
  if (variable == "Finished") {
    old <- qualtrics_finished_state(before); new <- qualtrics_finished_state(after)
    equivalent <- old == new & old %in% c("Finished", "Unfinished")
    out[pending & equivalent] <- "Formatting: equivalent completion boolean"
  }
  pending <- changed & out == "Unchanged"
  out[pending] <- "Supplied value change (not proved formatting)"
  out
}

fg_validate_cleaned <- function(import, path, register, phase, output, pid_policy) {
  all <- fg_read_sheet(path, "all")
  clean <- fg_read_sheet(path, "cleaned")
  original <- import$exports[[import$inventory$File[import$inventory$Role == "Labels (content-supported)"]]]$data
  required <- c("PID", "RecipientEmail", "RecipientFirstName", "RecipientLastName", "experiment_group")
  if (!all(required %in% names(clean)) || !all(c("ResponseId", "RecipientEmail") %in% names(all))) stop("Required linkage fields missing.")
  checks <- data.frame(Check = character(), Count = integer(), Denominator = integer(), Note = character())
  add <- function(check, count, denominator = NA_integer_, note = "") {
    checks[nrow(checks) + 1L, ] <<- list(check, as.integer(count), as.integer(denominator), note)
  }
  add("Original submissions", nrow(original))
  add("Workbook all-sheet records", nrow(all))
  add("Analysed cleaned-sheet records", nrow(clean))
  add("ResponseId present in cleaned sheet", "ResponseId" %in% names(clean), note = "Absent ResponseId requires verified email -> all-sheet ResponseId -> original-export bridge.")
  for (v in c("PID", "RecipientEmail")) {
    x <- clean[[v]]
    add(paste(v, "missing in cleaned"), sum(qualtrics_blank(x) | qualtrics_whitespace(x)), nrow(clean))
    add(paste(v, "duplicate rows beyond first"), sum(duplicated(x[!qualtrics_blank(x)])), nrow(clean))
  }
  rid_ok <- !any(qualtrics_blank(all$ResponseId)) && !anyDuplicated(all$ResponseId) &&
    !any(qualtrics_blank(original$ResponseId)) && !anyDuplicated(original$ResponseId)
  email_all <- fg_email_key(all$RecipientEmail); email_clean <- fg_email_key(clean$RecipientEmail)
  email_reg <- fg_email_key(register$email)
  unique_keys <- rid_ok && !anyDuplicated(email_all) && !anyDuplicated(email_clean) && !anyDuplicated(email_reg) &&
    !any(qualtrics_blank(email_all)) && !any(qualtrics_blank(email_clean)) && !any(qualtrics_blank(email_reg))
  if (!unique_keys) stop("Ambiguous identifier keys; no record selection or analysis performed.")
  to_original <- match(all$ResponseId, original$ResponseId)
  to_all <- match(email_clean, email_all)
  to_register <- match(email_clean, email_reg)
  add("All-sheet ResponseIds unmatched to original", sum(is.na(to_original)), nrow(all))
  add("Cleaned emails unmatched to all sheet", sum(is.na(to_all)), nrow(clean))
  add("Cleaned emails unmatched to register", sum(is.na(to_register)), nrow(clean))
  if (anyNA(to_original) || anyNA(to_all) || anyNA(to_register)) stop("Incomplete original/register reconciliation; inspect keys privately.")
  source_index <- to_original[to_all]
  source_ids <- original$ResponseId[source_index]
  add("Derived ResponseId missing", sum(qualtrics_blank(source_ids)), nrow(clean))
  add("Derived ResponseId duplicate rows beyond first", sum(duplicated(source_ids)), nrow(clean))
  if ("ResponseId" %in% names(clean)) {
    add("Cleaned explicit ResponseId disagrees with bridge", sum(!qualtrics_equal(clean$ResponseId, source_ids)), nrow(clean))
  }
  norm <- function(x) tolower(trimws(x))
  name_mismatch <- norm(clean$RecipientFirstName) != norm(register$first_name[to_register]) |
    norm(clean$RecipientLastName) != norm(register$last_name[to_register])
  group_mismatch <- !qualtrics_equal(clean$experiment_group, register$experiment_group[to_register])
  add("Recipient names disagree with register", sum(name_mismatch), nrow(clean))
  add("Experiment group disagrees with register", sum(group_mismatch), nrow(clean))
  add("Cleaned PID differs from email-linked register PID", sum(!qualtrics_equal(clean$PID, register$PID[to_register])), nrow(clean),
    "Identifier policy must explicitly address this; inputs are never repaired.")
  add("Cleaned PID set overlap with register", sum(clean$PID %in% register$PID), nrow(clean))
  add("Cleaned recipient metadata differs from bridged original", sum(vapply(c("RecipientEmail", "RecipientFirstName", "RecipientLastName"),
    function(v) sum(norm(clean[[v]]) != norm(original[[v]][source_index])), integer(1))), nrow(clean) * 3L)
  retained_order <- original$ResponseId[original$ResponseId %in% source_ids]
  add("Retained records in a different order", sum(match(source_ids, retained_order) != seq_along(source_ids)), nrow(clean),
    "Ordering differences do not change records and are not used for matching.")
  removed <- !original$ResponseId %in% source_ids
  add("Supplied removed original submissions", sum(removed), nrow(original))
  add("Removed submissions marked finished", sum(removed & qualtrics_finished_state(original$Finished) == "Finished"), sum(removed))
  add("Removed submissions marked unfinished", sum(removed & qualtrics_finished_state(original$Finished) == "Unfinished"), sum(removed))
  changes <- list()
  compare <- function(new, index, stage) {
    shared <- intersect(names(new), names(original))
    do.call(rbind, lapply(shared, function(v) {
      classes <- fg_change_class(original[[v]][index], new[[v]], v)
      counts <- table(classes)
      data.frame(Stage = stage, Variable = v, Change_class = names(counts), Cells = as.integer(counts),
        Compared_records = nrow(new))
    }))
  }
  changes <- rbind(compare(all, to_original, "Original Labels export -> supplied all sheet"),
    compare(clean, source_index, "Original Labels export -> supplied cleaned sheet"))
  columns <- rbind(data.frame(Change = "Original column omitted from cleaned", Variable = setdiff(names(original), names(clean))),
    data.frame(Change = "Supplied added cleaned column", Variable = setdiff(names(clean), names(original))))
  provenance <- data.frame(Phase = phase, Workbook = basename(path), Input_sheet = "cleaned",
    Original_records = nrow(original), Cleaned_records = nrow(clean), Removed_by_supplied_inputs = sum(removed),
    Identifier_policy = pid_policy, Matching = "Within questionnaire only: cleaned email -> all ResponseId -> original; register linked independently by email")
  # No response-level linkage, identifier values or before/after cell values are exported.
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  tables <- list(validation_checks = checks, supplied_change_audit = changes,
    supplied_column_changes = columns, cleaned_input_provenance = provenance)
  for (name in names(tables)) write.csv(tables[[name]], file.path(output, paste0(name, ".csv")),
    row.names = FALSE, na = "", fileEncoding = "UTF-8")
  failed <- sum(name_mismatch) + sum(group_mismatch) + sum(duplicated(clean$PID)) +
    sum(qualtrics_blank(clean$PID) | qualtrics_whitespace(clean$PID)) + sum(duplicated(source_ids))
  if ("ResponseId" %in% names(clean)) failed <- failed + sum(!qualtrics_equal(clean$ResponseId, source_ids))
  approved <- pid_policy %in% c("Keep supplied cleaned PIDs; validate register by email", "Use register PIDs in derived copy")
  # Preserve the supplied sheet in a private local object; only an explicitly
  # approved derived ID assignment can differ. This is not a PRE-POST crosswalk.
  derived <- clean
  if (pid_policy == "Use register PIDs in derived copy") derived$PID <- register$PID[to_register]
  list(data = derived, supplied_data = clean, original_row_index = source_index,
    checks = checks, changes = changes, column_changes = columns, provenance = provenance,
    passed = failed == 0L && approved, output = output)
}
