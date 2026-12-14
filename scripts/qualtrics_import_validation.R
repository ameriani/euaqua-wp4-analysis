# Import-only helpers. No source file writes, research recoding or participant filtering.
qualtrics_blank <- function(x) is.na(x) | x == ""
qualtrics_whitespace <- function(x) {
  !qualtrics_blank(x) & grepl("^[\\s\\p{Z}\u200B\u200C\u200D\u2060\uFEFF]*$", enc2utf8(x), perl = TRUE)
}
qualtrics_equal <- function(x, y) {
  (qualtrics_blank(x) & qualtrics_blank(y)) |
    (!qualtrics_blank(x) & !qualtrics_blank(y) & x == y)
}

read_qualtrics_submission_csv <- function(path) {
  # Reuse the existing pilot ImportId detector, without executing its import or
  # touching pilot data/outputs. Stop if that helper's definition becomes ambiguous.
  expressions <- as.list(parse("scripts/01_import_qualtrics.R"))
  helper <- Filter(function(e) is.call(e) && identical(e[[1L]], as.name("<-")) &&
    identical(e[[2L]], as.name("has_import_id")), expressions)
  if (length(helper) != 1L) stop("Review the existing ImportId helper before importing.")
  helper_env <- new.env(parent = baseenv())
  eval(helper[[1L]], envir = helper_env)
  export <- read.csv(path, header = TRUE, colClasses = "character", check.names = FALSE,
    na.strings = NULL, fileEncoding = "UTF-8-BOM", comment.char = "", fill = FALSE,
    blank.lines.skip = FALSE)
  if (nrow(export) < 2L || !ncol(export) ||
      helper_env$has_import_id(export[1L, , drop = FALSE]) ||
      !helper_env$has_import_id(export[2L, , drop = FALSE])) {
    stop("Qualtrics metadata rows are not unambiguous; import halted for review.")
  }
  if (any(qualtrics_blank(names(export))) || anyDuplicated(names(export))) {
    stop("Empty or duplicate variable names; import halted for review.")
  }
  metadata <- export[1:2, , drop = FALSE]
  data <- export[-c(1L, 2L), , drop = FALSE]
  rownames(data) <- NULL
  list(data = data, metadata = metadata, metadata_rows = 2L)
}

qualtrics_finished_state <- function(x) {
  # Recognize standard completion metadata in derived checks only. Original cells
  # remain unchanged; substantive questionnaire code mappings are deferred.
  state <- rep("Unrecognized nonmissing", length(x))
  state[qualtrics_blank(x)] <- "Missing"
  state[x %in% c("1", "True", "TRUE", "true")] <- "Finished"
  state[x %in% c("0", "False", "FALSE", "false")] <- "Unfinished"
  state
}

validate_qualtrics_questionnaire <- function(folder, output, phase, session_date) {
  paths <- list.files(folder, full.names = TRUE)
  paths <- paths[!dir.exists(paths) & basename(paths) != ".DS_Store"]
  hashes <- tools::md5sum(paths)
  csv <- paths[grepl("\\.csv$", paths, ignore.case = TRUE)]
  qsf <- paths[grepl("\\.qsf$", paths, ignore.case = TRUE)]
  if (!length(csv) || length(qsf) != 1L) stop("Review export/QSF inventory; expected CSV exports and one QSF.")
  questionnaire <- jsonlite::fromJSON(qsf, simplifyVector = FALSE)
  questions <- Filter(function(e) identical(e$Element, "SQ"), questionnaire$SurveyElements)
  field <- function(q, key) if (is.null(q$Payload[[key]])) "" else as.character(q$Payload[[key]])
  structure <- data.frame(Question_id = vapply(questions, field, "", key = "QuestionID"),
    Export_tag = vapply(questions, field, "", key = "DataExportTag"),
    Question_type = vapply(questions, field, "", key = "QuestionType"))
  repeated_tags <- as.data.frame(table(structure$Export_tag), stringsAsFactors = FALSE)
  names(repeated_tags) <- c("Export_tag", "Question_elements")
  repeated_tags <- repeated_tags[repeated_tags$Question_elements > 1L & nzchar(repeated_tags$Export_tag), ]
  imported <- lapply(csv, read_qualtrics_submission_csv)
  names(imported) <- basename(csv)
  checks <- data.frame(Export = character(), Check = character(), Count = integer(),
    Denominator = integer(), Note = character())
  add <- function(export, check, count, denominator = NA_integer_, note = "") {
    checks[nrow(checks) + 1L, ] <<- list(export, check, as.integer(count), as.integer(denominator), note)
  }
  missingness <- variables <- timing <- list()
  categorical_tags <- unique(structure$Export_tag[structure$Question_type %in% c("MC", "Matrix") & nzchar(structure$Export_tag)])
  roles <- character(length(imported))
  for (i in seq_along(imported)) {
    a <- imported[[i]]; d <- a$data; name <- names(imported)[i]; n <- nrow(d)
    add(name, "Submissions", n)
    add(name, "Variables", ncol(d))
    add(name, "Separated metadata rows", a$metadata_rows)
    for (v in c("Progress", "Status", "StartDate", "EndDate", "RecordedDate", "Duration (in seconds)")) {
      add(name, paste(v, "column present"), v %in% names(d))
    }
    add(name, "Exact duplicate rows beyond first", sum(duplicated(d)), n,
      "All exported columns compared. No rows removed.")
    for (id in c("ResponseId", "PID")) {
      present <- id %in% names(d)
      add(name, paste(id, "column present"), present)
      if (!present) next
      x <- d[[id]]; nonblank <- !qualtrics_blank(x)
      tab <- table(x[nonblank])
      add(name, paste(id, "missing NA/empty"), sum(!nonblank), n)
      add(name, paste(id, "nonempty whitespace-only"), sum(qualtrics_whitespace(x)), n)
      add(name, paste(id, "distinct nonblank values"), length(tab), sum(nonblank))
      add(name, paste(id, "duplicate groups"), sum(tab > 1L), length(tab))
      add(name, paste(id, "rows in duplicate groups"), sum(tab[tab > 1L]), n)
      add(name, paste(id, "duplicate rows beyond first"), sum(duplicated(x[nonblank])), n)
      if (id == "ResponseId") add(name, "ResponseId unexpected format",
        sum(nonblank & !grepl("^R_[A-Za-z0-9]+$", x)), n,
        "Expected standard Qualtrics ResponseId shape; a format flag never removes a row.")
      if (id == "PID") {
        normalized <- toupper(trimws(x, whitespace = "[\\h\\v\u200B\u200C\u200D\u2060\uFEFF]"))
        useful <- !qualtrics_blank(normalized)
        add(name, "PID distinct after diagnostic case/edge-whitespace normalization",
          length(unique(normalized[useful])), sum(useful), "Diagnostic only; stored PID values are unchanged.")
        add(name, "Verified unique respondents", NA_integer_, n,
          "Not established: self-reported PID uniqueness is not independent person/attendance verification.")
      }
    }
    if ("Finished" %in% names(d)) {
      states <- qualtrics_finished_state(d$Finished)
      for (s in c("Finished", "Unfinished", "Missing", "Unrecognized nonmissing")) {
        add(name, paste("Completion:", s), sum(states == s), n)
      }
    } else add(name, "Finished column present", 0L)
    if ("Progress" %in% names(d)) {
      p <- suppressWarnings(as.numeric(d$Progress)); blank <- qualtrics_blank(d$Progress)
      good <- !blank & is.finite(p) & p >= 0 & p <= 100
      add(name, "Progress missing", sum(blank), n)
      add(name, "Progress invalid nonmissing", sum(!blank & !good), n)
      add(name, "Progress equals 100", sum(good & p == 100), n)
      add(name, "Progress below 100", sum(good & p < 100), n)
      if ("Finished" %in% names(d)) {
        state <- qualtrics_finished_state(d$Finished)
        comparable <- good & state %in% c("Finished", "Unfinished")
        add(name, "Finished/Progress inconsistent", sum(comparable & ((state == "Finished") != (p == 100))),
          sum(comparable), "Unrecognized/missing metadata are not interpreted as unfinished.")
      }
    }
    for (v in c("Status", "DistributionChannel")) if (v %in% names(d)) {
      add(name, paste(v, "missing"), sum(qualtrics_blank(d[[v]])), n)
      add(name, paste(v, "distinct nonblank states"), length(unique(d[[v]][!qualtrics_blank(d[[v]])])), n,
        "Administrative code interpretation deferred; no preview/test exclusions.")
    }
    missingness[[i]] <- data.frame(Export = name, Variable = names(d), Total = n,
      Missing_NA_or_empty = vapply(d, function(x) sum(qualtrics_blank(x)), integer(1)),
      Nonempty_whitespace_only = vapply(d, function(x) sum(qualtrics_whitespace(x)), integer(1)))
    variables[[i]] <- data.frame(Export = name, Position = seq_along(d), Variable = names(d))
    for (v in intersect(c("StartDate", "EndDate", "RecordedDate"), names(d))) {
      x <- d[[v]]
      # Strict ISO calendar-date prefix only; timestamps/time zones are not converted.
      iso <- !qualtrics_blank(x) & grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}($|[ T])", x)
      date <- as.Date(ifelse(iso, substr(x, 1, 10), NA_character_), format = "%Y-%m-%d")
      timing[[length(timing) + 1L]] <- data.frame(Export = name, Field = v, Total = n,
        Before_session_day = sum(date < session_date, na.rm = TRUE),
        On_session_day = sum(date == session_date, na.rm = TRUE),
        After_session_day = sum(date > session_date, na.rm = TRUE),
        Missing = sum(qualtrics_blank(x)),
        Unparsed_nonmissing = sum(!qualtrics_blank(x) & is.na(date)))
    }
    categorical <- names(d)[vapply(names(d), function(v) any(v == categorical_tags |
      startsWith(v, paste0(categorical_tags, "_"))), logical(1)) & !grepl("_TEXT$", names(d))]
    cells <- unlist(d[categorical], use.names = FALSE)
    cells <- cells[!qualtrics_blank(cells)]
    numeric_cells <- sum(grepl("^[+-]?[0-9]+([.][0-9]+)?$", cells))
    roles[i] <- if (!length(cells)) "Undetermined" else if (numeric_cells == length(cells)) "Values (content-supported)" else
      if (numeric_cells == 0L) "Labels (content-supported)" else "Mixed/undetermined"
    add(name, "Categorical cells inspected for export role", length(cells))
    add(name, "Numeric-like categorical cells", numeric_cells, length(cells),
      "Role evidence only; no response-option code mapping or recoding performed.")
  }

  # Match only the two representations of this questionnaire, never PRE to POST.
  matching <- data.frame(Check = character(), Count = integer(), Denominator = integer())
  pair_add <- function(check, count, denominator = NA_integer_) {
    matching[nrow(matching) + 1L, ] <<- list(check, as.integer(count), as.integer(denominator))
  }
  ready <- length(imported) == 2L && sum(roles == "Values (content-supported)") == 1L &&
    sum(roles == "Labels (content-supported)") == 1L
  pair_add("Unambiguous Values/Labels pair", ready)
  missing_pattern <- data.frame(Variable = character(), Compared_submissions = integer(), Missing_pattern_mismatches = integer())
  if (ready) {
    values <- imported[[which(roles == "Values (content-supported)")]]$data
    labels <- imported[[which(roles == "Labels (content-supported)")]]$data
    pair_add("Values-only variables", sum(!names(values) %in% names(labels)))
    pair_add("Labels-only variables", sum(!names(labels) %in% names(values)))
    keys_ok <- all(vapply(list(values, labels), function(d) "ResponseId" %in% names(d) &&
      !any(qualtrics_blank(d$ResponseId) | qualtrics_whitespace(d$ResponseId)) && !anyDuplicated(d$ResponseId), logical(1)))
    pair_add("ResponseId keys usable for one-to-one matching", keys_ok)
    if (keys_ok) {
      pair_add("Values-only ResponseId", sum(!values$ResponseId %in% labels$ResponseId), nrow(values))
      pair_add("Labels-only ResponseId", sum(!labels$ResponseId %in% values$ResponseId), nrow(labels))
      index <- match(values$ResponseId, labels$ResponseId)
      matched <- !is.na(index)
      pair_add("Matched submissions", sum(matched), nrow(values))
      aligned <- labels[index[matched], , drop = FALSE]
      original <- values[matched, , drop = FALSE]
      shared <- intersect(names(values), names(labels))
      missing_pattern <- do.call(rbind, lapply(shared, function(v) data.frame(Variable = v,
        Compared_submissions = nrow(original), Missing_pattern_mismatches = sum(
          qualtrics_blank(original[[v]]) != qualtrics_blank(aligned[[v]])))))
      pair_add("Cells with different missingness after matching", sum(missing_pattern$Missing_pattern_mismatches))
      for (v in intersect(c("PID", "StartDate", "EndDate", "RecordedDate", "Progress", "Duration (in seconds)"), shared)) {
        pair_add(paste(v, "mismatches after ResponseId matching"),
          sum(!qualtrics_equal(original[[v]], aligned[[v]])), nrow(original))
      }
      if ("Finished" %in% shared) {
        x <- qualtrics_finished_state(original$Finished); y <- qualtrics_finished_state(aligned$Finished)
        known <- x %in% c("Finished", "Unfinished") & y %in% c("Finished", "Unfinished")
        pair_add("Comparable Finished states", sum(known), nrow(original))
        pair_add("Finished state mismatches", sum(x[known] != y[known]), sum(known))
      }
    }
  }
  inventory <- data.frame(File = basename(paths), Format = tolower(tools::file_ext(paths)),
    MD5 = unname(hashes), Role = "Supporting material")
  inventory$Role[match(basename(csv), inventory$File)] <- roles
  inventory$Role[match(basename(qsf), inventory$File)] <- "Questionnaire QSF; structural inspection only"
  # Inspect Word XML without printing question text or writing extracted files.
  for (path in paths[grepl("\\.docx$", paths, ignore.case = TRUE)]) {
    parts <- unzip(path, list = TRUE)$Name
    if (!"word/document.xml" %in% parts) stop("Invalid Word questionnaire container.")
    xml <- xml2::read_xml(unz(path, "word/document.xml"))
    if (!length(xml2::xml_find_all(xml, "//*[local-name()='t']"))) stop("Empty Word questionnaire XML.")
    inventory$Role[inventory$File == basename(path)] <- "Word questionnaire candidate; XML readable, semantic equivalence deferred"
  }
  stopifnot(identical(hashes, tools::md5sum(paths)))
  canonical <- which(roles == "Values (content-supported)")
  count <- function(check) {
    if (length(canonical) != 1L) return(NA_integer_)
    x <- checks$Count[checks$Export == names(imported)[canonical] & checks$Check == check]
    if (length(x) == 1L) x else NA_integer_
  }
  summary <- data.frame(Questionnaire = phase, Submissions = count("Submissions"),
    Variables = count("Variables"), Distinct_nonblank_PID = count("PID distinct nonblank values"),
    Repeated_PID_extra_submissions = count("PID duplicate rows beyond first"),
    Finished = count("Completion: Finished"), Unfinished = count("Completion: Unfinished"),
    Verified_unique_respondents = NA_integer_, Identity_verification = "Not independently established")
  review_flags <- data.frame(Export = character(), Issue = character(), Count = integer(), Note = character())
  flag <- function(export, issue, value, note) {
    review_flags[nrow(review_flags) + 1L, ] <<- list(export, issue, as.integer(value), note)
  }
  problem <- grepl("missing|whitespace-only|duplicate|unexpected format|invalid|inconsistent|Unrecognized", checks$Check)
  for (i in which(problem & !is.na(checks$Count) & checks$Count > 0L)) {
    flag(checks$Export[i], checks$Check[i], checks$Count[i], "Review; no exclusions, merging or deduplication.")
  }
  for (i in which(grepl("column present$", checks$Check) & checks$Count == 0L)) {
    flag(checks$Export[i], checks$Check[i], 0L, "Column absent; this diagnostic is unavailable.")
  }
  for (i in which(checks$Check == "Completion: Unfinished" & checks$Count > 0L)) {
    flag(checks$Export[i], "Unfinished submissions retained", checks$Count[i], "Completion is not an exclusion rule at this checkpoint.")
  }
  if (!ready) flag("Export pair", "Values/Labels roles require review", NA_integer_, "Do not infer correspondence from row order.")
  for (i in seq_len(nrow(matching))) {
    positive_problem <- grepl("only|mismatches|different missingness", matching$Check[i]) && matching$Count[i] > 0L
    failed_check <- matching$Check[i] == "ResponseId keys usable for one-to-one matching" && matching$Count[i] == 0L
    if (positive_problem || failed_check) flag("Export pair", matching$Check[i], matching$Count[i], "Record correspondence needs review.")
  }
  if (nrow(repeated_tags)) flag("QSF", "Repeated question export tags", nrow(repeated_tags),
    "Review active blocks and flow at checkpoint 2; no automatic choice between question elements.")
  flag("All exports", "Unique respondents not independently verified", NA_integer_,
    "Distinct PIDs are identifier counts, not a verified number of people or attendance.")
  temporal <- do.call(rbind, timing)
  for (i in which(temporal$Unparsed_nonmissing > 0L)) flag(temporal$Export[i],
    paste(temporal$Field[i], "unparsed nonmissing dates"), temporal$Unparsed_nonmissing[i],
    "Calendar-date comparison unavailable for these entries; original strings retained.")
  for (i in which(temporal$After_session_day > 0L)) flag(temporal$Export[i],
    paste(temporal$Field[i], "after session day"), temporal$After_session_day[i],
    "Timing context only: verify the collection window; RecordedDate is not necessarily completion time.")
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  tables <- list(summary = summary, review_flags = review_flags, inventory = inventory,
    checks = checks, variables = do.call(rbind, variables),
    missingness = do.call(rbind, missingness), timing = temporal,
    export_matching = matching, matched_missingness = missing_pattern,
    qsf_structure = structure, qsf_duplicate_tags = repeated_tags)
  for (name in names(tables)) write.csv(tables[[name]], file.path(output, paste0(name, ".csv")),
    row.names = FALSE, na = "", fileEncoding = "UTF-8")
  notes <- c(paste(phase, "import validation only; session reference date:", session_date),
    paste("Actual source folder:", folder),
    "CSV variable header is followed by two recognized metadata rows (question labels and ImportId).",
    "All imported cells stay character data. Original response order and all submissions are retained.",
    "Missing means NA or empty string. Nonempty whitespace-only cells are flagged separately, never silently trimmed.",
    "Missingness does not distinguish optional/branch-skipped fields from unanswered items; review QSF flow at checkpoint 2.",
    "Export roles are inferred from numeric-like versus label-like QSF categorical fields, not filename suffixes.",
    "Record correspondence is checked within each questionnaire by ResponseId, including PID and administrative metadata checks.",
    "A unique ResponseId identifies a submission. A unique self-reported PID is not independent verification of a unique person.",
    "Repeated PID/ResponseId, completion and timing checks are review flags, not exclusion or deduplication rules.",
    "Finished recognizes standard 1/0 and True/False representations only in derived administrative checks.",
    "Status/DistributionChannel code meanings, preview/test-response interpretation and substantive code mappings remain for review.",
    "Dates compare the exported calendar date to the session day without timezone conversion or an assumed collection window.",
    "QSF question elements may be inactive/unused. Repeated export tags need flow review, not automatic resolution.",
    "Word questionnaires are inventoried and checked as readable XML, not verified equivalent to the QSF.",
    "No exclusions, deduplication, substantive recoding, PRE-POST matching, descriptives, charts or reports.",
    "Only aggregate checks and structural definitions are saved; no identifiers, individual responses or free text are written.",
    "Source MD5 checksums were unchanged after reading. Checksums are integrity checks, not cryptographic security guarantees.")
  writeLines(notes, file.path(output, "validation_notes.txt"))
  cbind_missing <- tables$missingness
  stopifnot(all(cbind_missing$Missing_NA_or_empty + cbind_missing$Nonempty_whitespace_only <= cbind_missing$Total))
  list(exports = imported, summary = summary, review_flags = review_flags,
    inventory = inventory, checks = checks, variables = tables$variables,
    missingness = tables$missingness, timing = tables$timing, matching = matching,
    matched_missingness = missing_pattern, qsf_structure = structure,
    qsf_duplicate_tags = repeated_tags, notes = notes)
}
