# Definition review only. No respondent selection, descriptive tables or charts.
fg_plain <- function(x) {
  if (!length(x) || is.na(x) || !nzchar(x)) return("")
  x <- gsub("\\r\\n", " ", x, fixed = TRUE)
  x <- gsub("\\n", " ", x, fixed = TRUE)
  x <- gsub("</p>|<br\\s*/?>", " ", x, ignore.case = TRUE)
  trimws(gsub("[[:space:]\u00a0]+", " ", xml2::xml_text(xml2::read_html(paste0("<body>", x, "</body>"))), perl = TRUE))
}
fg_canonical <- function(x) vapply(x, function(y) gsub("[\\s\\p{Z}\u200B\u200C\u200D\u2060\uFEFF]", "", fg_plain(y), perl = TRUE), "")
fg_prepare_codebook <- function(import, folder, output, phase, labels) {
  inventory <- import$inventory
  source_files <- file.path(folder, inventory$File)
  before <- tools::md5sum(source_files)
  values <- import$exports[[inventory$File[inventory$Role == "Values (content-supported)"]]]
  label_export <- import$exports[[inventory$File[inventory$Role == "Labels (content-supported)"]]]
  stopifnot(!anyDuplicated(values$data$ResponseId), !anyDuplicated(label_export$data$ResponseId))
  index <- match(values$data$ResponseId, label_export$data$ResponseId)
  stopifnot(!anyNA(index), setequal(values$data$ResponseId, label_export$data$ResponseId))
  aligned <- label_export$data[index, , drop = FALSE]
  metadata <- function(x) data.frame(variable = names(x$data), label = unlist(x$metadata[1, ], use.names = FALSE),
    import_metadata = unlist(x$metadata[2, ], use.names = FALSE))
  vm <- metadata(values); lm <- metadata(label_export)
  qsf_file <- source_files[grepl("\\.qsf$", source_files)]
  qsf <- jsonlite::fromJSON(qsf_file, simplifyVector = FALSE)
  qs <- lapply(Filter(function(x) identical(x$Element, "SQ"), qsf$SurveyElements), `[[`, "Payload")
  names(qs) <- vapply(qs, `[[`, "", "QuestionID")
  ids <- vapply(vm$import_metadata, function(x) jsonlite::fromJSON(x)$ImportId, "")
  research <- which(grepl("^QID[0-9]+($|_)", ids))
  observed <- do.call(rbind, lapply(research, function(i) {
    id <- sub("_.*$", "", ids[i]); p <- qs[[id]]; v <- vm$variable[i]
    categorical <- p$QuestionType %in% c("MC", "Matrix") && !endsWith(ids[i], "_TEXT")
    if (!categorical) return(data.frame(variable = v, observed_code = NA_character_, observed_label = NA_character_))
    keep <- !qualtrics_blank(values$data[[v]])
    if (!any(keep)) return(data.frame(variable = v, observed_code = NA_character_, observed_label = NA_character_))
    unique(data.frame(variable = v, observed_code = values$data[[v]][keep], observed_label = aligned[[v]][keep]))
  }))
  # Reuse the pilot's QID/ImportId linking, option ordering, flow and mapping logic.
  # Its only session-specific tail hard-codes C4/C5 wording comparisons; replace
  # that tail in a local function copy, since POST does not export consent items.
  builder <- build_qualtrics_codebook
  parts <- as.list(body(builder))
  wording <- which(vapply(parts, function(x) is.call(x) && identical(x[[1]], as.name("<-")) &&
    identical(x[[2]], as.name("wording")), logical(1)))
  stopifnot(length(wording) == 1L)
  parts[[wording]] <- quote(wording <- data.frame())
  body(builder) <- as.call(parts)
  cb <- builder(qsf_file, vm, lm, observed)
  questions <- cb$questions
  questions$definition_status <- ifelse(questions$active_in_flow, "In current QSF flow", "Inactive/trash in current QSF")
  questions$export_link_present <- nzchar(questions$exported_variables)
  questions$force_response_setting <- vapply(questions$validation_json, function(x) {
    setting <- jsonlite::fromJSON(x)$Settings$ForceResponse
    if (is.null(setting)) "Not specified" else as.character(setting)
  }, "")
  english <- fg_ita_question_labels
  questions$english_display_label <- english$english[match(questions$export_tag, english$tag)]
  questions$english_display_label[!questions$active_in_flow] <- NA_character_
  questions$english_display_label[questions$question_type == "DB" & questions$active_in_flow] <- "Instructional text (original retained)"
  questions$translation_status <- ifelse(!questions$active_in_flow, "Inactive definition; original retained",
    ifelse(is.na(questions$english_display_label), "English label needs review", "English display translation only; original Italian retained"))
  options <- cb$options
  options$english_display_label <- labels$english[match(fg_canonical(options$option_label), fg_canonical(labels$italian))]
  options$translation_status <- ifelse(is.na(options$english_display_label), "Translation needs review", "Display translation")
  options$translation_status[options$export_tag == "C_education"] <- "Review Italian qualification equivalence; descriptive translation only"
  options$response_option <- options$axis == "Answers" & questions$question_type[match(options$question_id, questions$question_id)] == "Matrix" |
    options$axis == "Choices" & questions$question_type[match(options$question_id, questions$question_id)] == "MC"
  options$mapping_status[!options$response_option] <- "Definition metadata, not a categorical response code"
  options$english_display_label[!options$response_option & questions$question_type[match(options$question_id, questions$question_id)] != "Matrix"] <- NA_character_
  variables <- cb$variables
  qi <- match(variables$question_id, questions$question_id)
  variables$question_type <- questions$question_type[qi]
  variables$selector <- questions$selector[qi]
  variables$active_in_current_qsf <- questions$active_in_flow[qi]
  variables$english_display_label <- questions$english_display_label[qi]
  matrix <- variables$question_type == "Matrix"
  variables$english_display_label[matrix] <- labels$english[match(fg_canonical(variables$matrix_item_text[matrix]), fg_canonical(labels$italian))]
  other_text <- endsWith(variables$import_id, "_TEXT") & variables$question_type == "MC"
  variables$english_display_label[other_text] <- paste(variables$english_display_label[other_text], "- Other text (availability only)")
  if (phase == "POST") variables$english_display_label[variables$variable == "E_oa_subj_knowledge"] <- "Current self-reported familiarity with organic aquaculture"
  variables$analysis_type <- ifelse(variables$question_type == "TE", "Free text availability only",
    ifelse(variables$question_type == "Matrix", "Separate ordinal matrix item", "Categorical item"))
  variables$analysis_type[variables$variable == "C_age"] <- "Quantitative age: median, type-7 quartiles, min-max"
  variables$analysis_type[endsWith(variables$import_id, "_TEXT") & variables$question_type == "MC"] <- "Conditional other-text availability only"
  variables$analysis_type[variables$variable %in% paste0("C", 1:5)] <- "Separate consent audit"
  variables$multiple_response <- variables$question_type == "MC" & grepl("^MA", variables$selector)
  variables$values_heading_exact <- vm$label[match(variables$variable, vm$variable)]
  variables$labels_heading_exact <- lm$label[match(variables$variable, lm$variable)]
  variables$export_headings_agree_after_format_normalization <- fg_canonical(variables$values_heading_exact) == fg_canonical(variables$labels_heading_exact)
  variables$heading_matches_qsf <- vapply(seq_len(nrow(variables)), function(i) {
    heading <- fg_canonical(variables$values_heading_exact[i]); stem <- fg_canonical(variables$question_text[i])
    if (variables$question_type[i] == "Matrix") grepl(stem, heading, fixed = TRUE) &&
      grepl(fg_canonical(variables$matrix_item_text[i]), heading, fixed = TRUE) else
        heading == stem || startsWith(heading, paste0(stem, "-SelectedChoice")) ||
        (endsWith(variables$import_id[i], "_TEXT") && startsWith(heading, paste0(stem, "-")))
  }, logical(1))

  # Word exports identify questions by visible tag, not QID. Record that limitation.
  doc <- source_files[grepl("\\.docx$", source_files)]
  word <- xml2::read_xml(unz(doc, "word/document.xml"))
  paragraphs <- vapply(xml2::xml_find_all(word, "//*[local-name()='p']"), function(p)
    paste(xml2::xml_text(xml2::xml_find_all(p, ".//*[local-name()='t']")), collapse = ""), "")
  starts <- which(vapply(paragraphs, function(p) any(startsWith(p, paste0(questions$export_tag, " "))), logical(1)))
  word_comparison <- do.call(rbind, lapply(seq_len(nrow(questions)), function(i) {
    hits <- which(startsWith(paragraphs, paste0(questions$export_tag[i], " ")))
    txt <- if (length(hits) == 1L) substring(paragraphs[hits], nchar(questions$export_tag[i]) + 2L) else ""
    status <- if (!length(hits)) "Not present in Word" else if (length(hits) > 1L) "Repeated Word tag; manual review" else
      if (identical(fg_plain(txt), questions$question_text[i])) "Same wording after HTML/paragraph normalization" else
        if (fg_canonical(txt) == fg_canonical(questions$question_text[i])) "Whitespace/invisible-character difference only" else "Wording difference: review"
    data.frame(question_id = questions$question_id[i], export_tag = questions$export_tag[i],
      active_in_current_qsf = questions$active_in_flow[i], word_occurrences = length(hits),
      qsf_text = questions$question_text[i], word_text = txt, comparison = status,
      attribution = "Word tag/text evidence, not proof of historical administration or QID identity")
  }))
  options$word_option_text_present <- vapply(seq_len(nrow(options)), function(i) {
    hits <- which(startsWith(paragraphs, paste0(options$export_tag[i], " ")))
    if (length(hits) != 1L) return(NA)
    end <- starts[starts > hits]; end <- if (length(end)) min(end) - 1L else length(paragraphs)
    candidates <- sub("[[:space:]]+\\([0-9]+\\).*$", "", paragraphs[seq.int(hits + 1L, end)])
    fg_canonical(options$option_label[i]) %in% fg_canonical(candidates)
  }, logical(1))
  duplicate_definitions <- questions[duplicated(questions$export_tag) | duplicated(questions$export_tag, fromLast = TRUE),
    c("question_id", "export_tag", "question_type", "question_text", "block_id", "block_name", "active_in_flow", "exported_variables")]

  # Blank classification is restricted to what the current definitions establish.
  # Lack of a complete respondent display log prevents equating all blanks with skips.
  blanks <- do.call(rbind, lapply(seq_len(nrow(variables)), function(i) {
    v <- variables$variable[i]; b <- qualtrics_blank(values$data[[v]])
    conditional <- 0L; rule <- "No verified respondent-level display history; blank cause unresolved"
    if (variables$question_type[i] == "MC" && endsWith(variables$import_id[i], "_TEXT")) {
      id <- variables$question_id[i]; choice <- sub("_TEXT$", "", substring(variables$import_id[i], nchar(id) + 2L))
      parent <- variables$variable[variables$question_id == id & !endsWith(variables$import_id, "_TEXT")]
      p <- qs[[id]]; target <- fg_canonical(p$Choices[[choice]]$Display)
      if (length(parent) == 1L && identical(p$Choices[[choice]]$TextEntry, "true")) {
        selected <- fg_canonical(aligned[[parent]])
        valid_labels <- fg_canonical(vapply(p$Choices, function(x) x$Display, ""))
        conditional <- sum(b & selected %in% valid_labels & selected != target)
        rule <- "Other-text not applicable when a recognized different parent choice is selected; not proof field was hidden"
      }
    }
    setting <- questions$force_response_setting[qi[i]]
    optional <- setting %in% c("OFF", "RequestResponse")
    data.frame(variable = v, submissions = nrow(values$data), blanks = sum(b),
      verified_conditionally_inapplicable = conditional,
      blank_on_optional_or_request_item = if (optional) sum(b) - conditional else 0L,
      remaining_unclassified_blanks = sum(b) - conditional,
      force_response_setting = setting, rule = rule,
      limitation = "Optional blank does not prove display or intentional nonresponse; no exclusions")
  }))
  # Never persist arbitrary unknown categorical text from an export.
  issues <- cb$mapping_issues
  if (nrow(issues)) {
    issues$observed_label <- "Unmatched categorical label withheld; review privately"
    issues$observed_code[!grepl("^[0-9]{1,3}$", issues$observed_code)] <- "Unrecognized code withheld"
  }
  consent <- questions[questions$export_tag %in% paste0("C", 1:5),
    c("question_id", "export_tag", "question_text", "active_in_flow", "export_link_present", "force_response_setting")]
  branches <- cb$flow$node_json[cb$flow$type == "Branch"]
  consent$referenced_in_branch <- vapply(consent$question_id, function(id) any(grepl(paste0('"QuestionID":"', id, '"'), branches, fixed = TRUE)), logical(1))
  consent$rule_status <- ifelse(consent$active_in_flow,
    ifelse(consent$referenced_in_branch, "Declining triggers current-QSF termination branch", "Optional agreement; yes/no answer is required by ForceResponse"),
    "Inactive in POST; not collected here; do not infer consent")
  consent$observed_explicit_declines <- vapply(consent$export_tag, function(v)
    if (v %in% names(aligned)) sum(fg_canonical(aligned[[v]]) == fg_canonical("Non acconsento")) else NA_integer_, integer(1))
  # In these files, the only substantive routing condition is the required-consent
  # termination branch. No observed explicit decline verifies a downstream skip.
  branch_refs_inactive <- sum(consent$referenced_in_branch & !consent$active_in_flow)
  blanks$verified_branch_skips <- 0L
  if (any(consent$active_in_flow & consent$referenced_in_branch & consent$observed_explicit_declines > 0L, na.rm = TRUE)) {
    stop("Observed consent termination needs respondent-level routing review before classifying blanks.")
  }
  review <- data.frame(Check = c("Defined question elements", "Active current-QSF question elements",
    "Export-linked questionnaire fields", "Active multiple-response fields", "Explicit RecodeValues entries",
    "Unmatched observed categorical mappings", "Active wording differences in Word", "Consent columns exported"),
    Count = c(nrow(questions), sum(questions$active_in_flow), nrow(variables), sum(variables$multiple_response),
      cb$recode_entries, nrow(issues), sum(word_comparison$active_in_current_qsf & grepl("Wording difference|Repeated Word", word_comparison$comparison)),
      sum(paste0("C", 1:5) %in% names(values$data))))
  review <- rbind(review, data.frame(Check = "Branch references to inactive consent questions", Count = branch_refs_inactive))
  active_response <- options$active_in_flow & options$response_option
  review <- rbind(review, data.frame(Check = c("Active response options without English labels",
    "Active response options absent from Word text", "Export headings not reconciled with QSF",
    "Unconfirmed response-option mappings (variable-option pairs)"),
    Count = c(sum(active_response & is.na(options$english_display_label)),
      sum(active_response & !options$word_option_text_present, na.rm = TRUE), sum(!variables$heading_matches_qsf),
      sum(active_response & options$mapping_status != "Confirmed by matched Values/Labels exports"))))
  tables <- list(questions = questions, variables = variables, options = options, flow = cb$flow,
    word_comparison = word_comparison, repeated_definitions = duplicate_definitions,
    blank_classification = blanks, consent_rules = consent, mapping_issues = issues, review = review)
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  for (name in names(tables)) write.csv(tables[[name]], file.path(output, paste0("codebook_", name, ".csv")),
    row.names = FALSE, na = "", fileEncoding = "UTF-8")
  stopifnot(identical(before, tools::md5sum(source_files)))
  tables
}

fg_review_records <- function(import, output, phase, confirmed_decisions) {
  a <- import$exports[[import$inventory$File[import$inventory$Role == "Values (content-supported)"]]]
  d <- a$data
  fields <- names(d)[grepl("^QID", vapply(unlist(a$metadata[2, ], use.names = FALSE),
    function(x) jsonlite::fromJSON(x)$ImportId, ""))]
  groups <- Filter(function(g) length(g) > 1L, split(seq_len(nrow(d)), d$PID))
  paired <- Filter(function(g) length(g) == 2L && sum(d$Finished[g] == "1") == 1L && sum(d$Finished[g] == "0") == 1L, groups)
  contact_fields <- c("RecipientFirstName", "RecipientLastName", "RecipientEmail")
  contact_available <- all(contact_fields %in% names(d))
  label_export <- import$exports[[import$inventory$File[import$inventory$Role == "Labels (content-supported)"]]]$data
  index <- match(d$ResponseId, label_export$ResponseId)
  stopifnot(!anyNA(index))
  contact_mismatches <- if (contact_available && all(contact_fields %in% names(label_export)))
    sum(vapply(contact_fields, function(v) sum(!qualtrics_equal(d[[v]], label_export[[v]][index])), integer(1))) else NA_integer_
  metrics <- c(repeated_pid_groups = length(groups), finished_unfinished_pairs = length(paired),
    pairs_identical_questionnaire_fields = 0L,
    pairs_with_conflicting_nonblank_answers = 0L, conflicting_cells_pooled = 0L,
    conflicting_consent_cells_pooled = 0L, conflicting_demographic_cells_pooled = 0L,
    partial_only_nonblank_cells_pooled = 0L, pairs_without_overlapping_answers = 0L,
    pairs_where_latest_enddate_is_unfinished = 0L,
    recipient_metadata_export_mismatch_cells = contact_mismatches,
    pairs_with_comparable_recipient_metadata = 0L, pairs_with_matching_recipient_names = 0L,
    pairs_with_matching_recipient_email = 0L, conflicting_pairs_with_different_recipient_names = 0L,
    conflicting_pairs_with_different_recipient_email = 0L)
  for (g in paired) {
    finished <- g[d$Finished[g] == "1"]; partial <- g[d$Finished[g] == "0"]
    x <- unlist(d[finished, fields]); y <- unlist(d[partial, fields]); shared <- !qualtrics_blank(x) & !qualtrics_blank(y)
    conflict <- shared & x != y
    metrics["pairs_identical_questionnaire_fields"] <- metrics["pairs_identical_questionnaire_fields"] + all(qualtrics_equal(x, y))
    metrics["pairs_with_conflicting_nonblank_answers"] <- metrics["pairs_with_conflicting_nonblank_answers"] + any(conflict)
    metrics["conflicting_cells_pooled"] <- metrics["conflicting_cells_pooled"] + sum(conflict)
    metrics["conflicting_consent_cells_pooled"] <- metrics["conflicting_consent_cells_pooled"] + sum(conflict & fields %in% paste0("C", 1:5))
    metrics["conflicting_demographic_cells_pooled"] <- metrics["conflicting_demographic_cells_pooled"] + sum(conflict & fields %in% c("C_age", "C_gender", "C_education", "C_occupation"))
    metrics["partial_only_nonblank_cells_pooled"] <- metrics["partial_only_nonblank_cells_pooled"] + sum(qualtrics_blank(x) & !qualtrics_blank(y))
    metrics["pairs_without_overlapping_answers"] <- metrics["pairs_without_overlapping_answers"] + !any(shared)
    metrics["pairs_where_latest_enddate_is_unfinished"] <- metrics["pairs_where_latest_enddate_is_unfinished"] + (d$EndDate[partial] > d$EndDate[finished])
    if (contact_available && !any(qualtrics_blank(unlist(d[g, contact_fields])))) {
      # Private diagnostic comparison only: no names, emails or contact crosswalk
      # are returned, saved or printed, and no submissions are selected or merged.
      names_agree <- all(vapply(contact_fields[1:2], function(v)
        identical(tolower(trimws(d[[v]][finished])), tolower(trimws(d[[v]][partial]))), logical(1)))
      email_agrees <- identical(tolower(trimws(d$RecipientEmail[finished])), tolower(trimws(d$RecipientEmail[partial])))
      metrics["pairs_with_comparable_recipient_metadata"] <- metrics["pairs_with_comparable_recipient_metadata"] + 1L
      metrics["pairs_with_matching_recipient_names"] <- metrics["pairs_with_matching_recipient_names"] + names_agree
      metrics["pairs_with_matching_recipient_email"] <- metrics["pairs_with_matching_recipient_email"] + email_agrees
      metrics["conflicting_pairs_with_different_recipient_names"] <- metrics["conflicting_pairs_with_different_recipient_names"] + (any(conflict) && !names_agree)
      metrics["conflicting_pairs_with_different_recipient_email"] <- metrics["conflicting_pairs_with_different_recipient_email"] + (any(conflict) && !email_agrees)
    }
  }
  duplicate_review <- data.frame(Check = names(metrics), Count = as.integer(metrics))
  timing <- do.call(rbind, lapply(c("StartDate", "EndDate", "RecordedDate"), function(v) {
    timezone <- jsonlite::fromJSON(a$metadata[2, v])$timeZone
    if (is.null(timezone)) stop("Timestamp timezone missing; do not assume one.")
    time <- as.POSIXct(d[[v]], format = "%Y-%m-%d %H:%M:%S", tz = timezone)
    local_dates <- as.Date(format(time, tz = "Europe/Copenhagen", format = "%Y-%m-%d"))
    source_dates <- as.Date(format(time, tz = timezone, format = "%Y-%m-%d"))
    data.frame(Field = v, Export_timezone = timezone, Reporting_timezone = "Europe/Copenhagen",
      Parsed = sum(!is.na(time)), Missing_or_unparsed = sum(is.na(time)),
      First_source_date = as.character(min(source_dates, na.rm = TRUE)), Last_source_date = as.character(max(source_dates, na.rm = TRUE)),
      First_Copenhagen_date = as.character(min(local_dates, na.rm = TRUE)), Last_Copenhagen_date = as.character(max(local_dates, na.rm = TRUE)),
      Calendar_day_changes_on_conversion = sum(source_dates != local_dates, na.rm = TRUE))
  }))
  decisions <- data.frame(Decision = c("Duplicate handling", "Accepted collection window", "Respondent identity verification"),
    Status = c(if (phase == "PRE") confirmed_decisions$duplicate_handling else "No repeated POST PID detected; no removal applied",
      confirmed_decisions$collection_window, "Not independently established; distinct PIDs do not verify people"),
    Scope = phase, Decision_record_date = confirmed_decisions$record_date)
  write.csv(duplicate_review, file.path(output, "duplicate_review.csv"), row.names = FALSE)
  write.csv(timing, file.path(output, "timestamp_review.csv"), row.names = FALSE)
  write.csv(decisions, file.path(output, "decisions_pending.csv"), row.names = FALSE)
  list(duplicates = duplicate_review, timestamps = timing, decisions = decisions)
}
