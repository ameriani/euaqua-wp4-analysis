# Independent PRE/POST descriptives from validated user-supplied cleaned sheets.
fg_ita_11112026_descriptives <- local({
  e <- new.env(parent = globalenv())
  invisible(capture.output(source("scripts/07_validate_cleaned_fg_ita_11112026.R", local = e)))
  validation <- e$fg_ita_11112026_cleaned
  if (!validation$pre$passed || !validation$post$passed) {
    stop("Revised-input validation has not passed. Review validation checks and the identifier policy; no descriptives generated.")
  }
  invisible(capture.output(source("scripts/06_prepare_fg_ita_11112026.R", local = e)))
  source("scripts/euaqua_plot_theme.R", local = TRUE)
  source("scripts/qualtrics_import_validation.R", local = TRUE)
  source("scripts/fg_ita_codebook_review.R", local = TRUE)
  for (p in c("ggplot2", "systemfonts", "ragg")) if (!requireNamespace(p, quietly = TRUE)) stop("Required package: ", p)
  font <- euaqua_font_report()
  family <- font$Resolved_regular_family
  # Reuse the pilot's categorical count/percentage checker without executing its
  # data import or analysis. The helper is independent of the pilot sample.
  find_assignment <- function(x, name) {
    if (!is.call(x) && !is.expression(x) && !is.pairlist(x)) return(list())
    if (is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name(name))) return(list(x))
    unlist(lapply(as.list(x), find_assignment, name = name), recursive = FALSE)
  }
  expression <- find_assignment(parse("scripts/03_describe_qualtrics.R"), "count_options")
  stopifnot(length(expression) == 1L)
  eval(expression[[1L]], envir = environment())
  pilot_paths <- c(list.files("outputs/pilot-ita-30092026", recursive = TRUE, full.names = TRUE),
    "scripts/01_import_qualtrics.R", "scripts/02_prepare_qualtrics.R", "scripts/03_describe_qualtrics.R")
  pilot_hash <- tools::md5sum(pilot_paths)
  write_table <- function(x, path) write.csv(x, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")
  result <- lapply(c("pre", "post"), function(phase) {
    phase_name <- toupper(phase); d <- validation[[phase]]$data
    b <- e$fg_ita_11112026_preparation[[phase]]$codebook
    stopifnot(all(b$variables$variable %in% names(d)), all(b$variables$active_in_current_qsf),
      all(b$variables$heading_matches_qsf), !any(b$variables$multiple_response))
    active_word <- b$word_comparison[b$word_comparison$active_in_current_qsf, ]
    if (any(grepl("Wording difference|Repeated Word|Not present", active_word$comparison))) {
      stop("Active questionnaire wording needs review; no silent choice of source version.")
    }
    root <- file.path("outputs/fg-ita-11112026/qualtrics", phase, "descriptive")
    dir.create(root, recursive = TRUE, showWarnings = FALSE)
    categorical <- list(); overview <- list(); texts <- list(); consents <- list(); age <- NULL
    for (i in seq_len(nrow(b$variables))) {
      info <- b$variables[i, ]; v <- info$variable; x <- d[[v]]
      title <- info$english_display_label
      folder <- file.path(root, if (v %in% paste0("C", 1:5)) "consent_audit" else "items", v)
      dir.create(folder, recursive = TRUE, showWarnings = FALSE)
      if (v == "C_age") {
        missing <- qualtrics_blank(x) | qualtrics_whitespace(x)
        numeric_copy <- suppressWarnings(as.numeric(x)); valid <- !missing & is.finite(numeric_copy)
        invalid <- !missing & !is.finite(numeric_copy)
        q <- if (any(valid)) as.numeric(stats::quantile(numeric_copy[valid], c(.25, .5, .75), type = 7)) else rep(NA_real_, 3L)
        question <- b$questions[b$questions$question_id == info$question_id, ]
        rule <- jsonlite::fromJSON(question$validation_json)$Settings$ValidNumber
        lower <- as.numeric(rule$Min); upper <- as.numeric(rule$Max)
        age <- data.frame(Total = length(x), Valid = sum(valid), Missing = sum(missing),
          Invalid_nonmissing = sum(invalid), Median_years = q[2], Q1_years = q[1], Q3_years = q[3],
          Minimum_years = if (any(valid)) min(numeric_copy[valid]) else NA_real_,
          Maximum_years = if (any(valid)) max(numeric_copy[valid]) else NA_real_,
          Outside_QSF_range = sum(valid & (numeric_copy < lower | numeric_copy > upper), na.rm = TRUE),
          Noninteger = sum(valid & numeric_copy != trunc(numeric_copy), na.rm = TRUE),
          Denominator = sum(valid), Quartile_method = "R quantile(type = 7): h = 1 + (n - 1) * p; linear interpolation")
        stopifnot(age$Valid + age$Missing + age$Invalid_nonmissing == age$Total)
        write_table(age, file.path(folder, "age_summary.csv"))
      } else if (info$question_type == "TE" || endsWith(info$import_id, "_TEXT")) {
        blank <- qualtrics_blank(x) | qualtrics_whitespace(x)
        inapplicable <- rep(FALSE, length(x))
        if (info$question_type == "MC") {
          parent <- b$variables[b$variables$question_id == info$question_id & !endsWith(b$variables$import_id, "_TEXT"), ]
          choice <- sub("_TEXT$", "", substring(info$import_id, nchar(info$question_id) + 2L))
          opts <- b$options[b$options$question_id == info$question_id & b$options$response_option, ]
          target <- opts$option_label[opts$qsf_option_id == choice]
          selected <- fg_canonical(d[[parent$variable]])
          inapplicable <- blank & selected %in% fg_canonical(opts$option_label) & selected != fg_canonical(target)
        }
        entry <- data.frame(Variable = v, English_label = title, Total = length(x), Nonblank = sum(!blank),
          Blank = sum(blank), Conditionally_inapplicable_blank = sum(inapplicable),
          Other_blank_cause_unverified = sum(blank & !inapplicable), Availability_denominator = length(x))
        stopifnot(entry$Nonblank + entry$Blank == entry$Total)
        texts[[v]] <- entry
        write_table(entry, file.path(folder, "text_availability.csv"))
      } else {
        defs <- b$options[b$options$variable == v & b$options$response_option & b$options$active_in_flow, ]
        defs <- defs[order(defs$display_position), ]
        stopifnot(nrow(defs) > 0L, !anyNA(defs$english_display_label), !anyDuplicated(defs$display_position))
        # Match Labels input to verified definitions, then use the existing pilot
        # counter on a derived code vector. Original Italian cells are untouched.
        missing <- qualtrics_blank(x)
        labels <- vapply(x, fg_plain, "")
        known <- defs$mapping_status == "Confirmed by matched Values/Labels exports"
        index <- match(labels, defs$option_label)
        mapped <- !missing & !is.na(index) & known[ifelse(is.na(index), 1L, index)]
        derived_code <- rep("[unmapped label]", length(x)); derived_code[missing] <- ""
        derived_code[mapped] <- defs$exported_code[index[mapped]]
        counted <- count_options(derived_code, defs)
        s <- counted$summary
        s$Verified_structural_skips <- 0L
        s$Missing_cause <- "Blank answers; no main-item skip inferred without respondent-level routing evidence"
        ft <- data.frame(Questionnaire_order = defs$display_position, Response_option = defs$english_display_label,
          Count = counted$counts, Percent_of_valid_responses = counted$percentages,
          Italian_option = defs$option_label, Mapping_status = defs$mapping_status)
        write_table(ft, file.path(folder, "frequency_table.csv"))
        write_table(s, file.path(folder, "response_summary.csv"))
        write_table(data.frame(Variable = v, Unmapped_nonmissing = s$Unmapped_nonmissing_responses), file.path(folder, "unmapped_summary.csv"))
        overview[[v]] <- data.frame(Variable = v, s)
        if (v %in% paste0("C", 1:5)) {
          yes <- match("Acconsento", defs$option_label); no <- match("Non acconsento", defs$option_label)
          consents[[v]] <- data.frame(Item = v, Role = if (v %in% paste0("C", 1:3)) "Required participation flow" else "Optional permission",
            Total = length(x), Agreement = ft$Count[yes], Refusal = ft$Count[no], Missing = s$Missing_responses,
            Unmapped = s$Unmapped_nonmissing_responses, Count_denominator = length(x),
            Review_required = ft$Count[no] + s$Missing_responses + s$Unmapped_nonmissing_responses > 0L)
        } else {
          chart <- euaqua_session_frequency_plot(ft, s, title, phase_name, family)
          path <- file.path(folder, paste0(v, "_bar_chart.png"))
          euaqua_export_plot(chart, path, height = if (v == "D_diet_type") 8.5 else if (nrow(ft) >= 6L) 7.5 else 6.5)
          categorical[[v]] <- list(frequency_table = ft, summary = s, chart = chart, chart_path = path)
        }
      }
    }
    overview <- do.call(rbind, overview); rownames(overview) <- NULL
    texts <- do.call(rbind, texts); rownames(texts) <- NULL
    consent <- if (length(consents)) do.call(rbind, consents) else data.frame(
      Status = "Consent not collected in POST; no permission inferred or transferred from PRE")
    write_table(overview, file.path(root, "categorical_response_overview.csv"))
    write_table(texts, file.path(root, "free_text_availability.csv"))
    write_table(consent, file.path(root, "consent_audit.csv"))
    write_table(font, file.path(root, "font_report.csv"))
    verification <- do.call(rbind, lapply(names(categorical), function(v) {
      a <- categorical[[v]]; ft <- a$frequency_table; s <- a$summary
      labels <- vapply(d[[v]], fg_plain, "")
      expected <- vapply(ft$Italian_option, function(label) sum(labels == label), integer(1))
      expected[ft$Mapping_status != "Confirmed by matched Values/Labels exports"] <- 0L
      built <- ggplot2::ggplot_build(a$chart)
      colours <- ifelse(s$Valid_mapped_responses > 0L & ft$Count == max(ft$Count),
        euaqua_palette[["blue"]], euaqua_palette[["light_blue"]])
      stopifnot(identical(ft$Count, unname(expected)),
        identical(built$data[[1L]]$fill, colours), sum(ft$Count) == s$Valid_mapped_responses)
      if (s$Percent_denominator > 0L) stopifnot(all(abs(ft$Percent_of_valid_responses -
        100 * expected / s$Percent_denominator) < 1e-10))
      data.frame(Variable = v, Analysed_records = nrow(d), Valid = s$Valid_mapped_responses,
        Missing = s$Missing_responses, Unmapped = s$Unmapped_nonmissing_responses,
        Denominator = s$Percent_denominator, Count_check = TRUE, Percent_check = TRUE,
        Mode_and_ties_colour_check = TRUE, Chart_MD5 = unname(tools::md5sum(a$chart_path)))
    }))
    write_table(verification, file.path(root, "verification.csv"))
    write_table(b$variables[, c("variable", "question_id", "english_display_label", "analysis_type")],
      file.path(root, "questionnaire_coverage.csv"))
    write_table(data.frame(Decision = c("Analysis inputs", "Record selection", "Identifiers", "Collection dates", "Earlier raw-import flags"),
      Status = c("User-supplied cleaned worksheet", "Retain every cleaned-sheet record; no further exclusions",
        validation[[phase]]$provenance$Identifier_policy, "All supplied dates accepted; no date filter",
        "Original-submission review remains provenance only; supplied cleaned selection supersedes its pending duplicate question")),
      file.path(root, "analysis_decisions.csv"))
    writeLines(c(paste(phase_name, "descriptives use the supplied cleaned sheet only."),
      "All supplied records retained. No date filtering, deduplication, PRE-POST linkage or group comparisons.",
      "Categorical valid responses have unambiguous export-confirmed mappings; missing means NA/empty; other values are not silently trimmed.",
      "Percent = 100 * count / valid mapped responses for that item. Zero-count options retained in questionnaire order.",
      "No active multiple-response questions: denominators count records, not selections. Matrix rows are separate single-response items.",
      "No ordinal means, scores, collapsed categories or combined scales. Never/non-reader/insufficient-information responses remain categories.",
      "No main-item structural skips were inferred from blank cells. Other-text applicability is checked separately.",
      "Age uses a derived finite numeric copy, quantile(type=7), median, min-max; invalid, range and integer flags never cause automatic participant exclusions.",
      "Free text: Unicode/zero-width-aware blankness counts only; no quotations, translation or coding.",
      "Consent audit is separate and counts selections, not blanket permission for later analyses. POST consent is not inferred.",
      "All tied highest counts use the shared darker blue; other bars use light blue. Font resolution is recorded.",
      "Results describe these supplied focus-group records only. Review small marginal demographic groups before wider dissemination."
    ), file.path(root, "analysis_notes.txt"))
    list(analysed_records = nrow(d), categorical = categorical, overview = overview, age = age,
      text_availability = texts, consent = consent, font = font)
  })
  names(result) <- c("pre", "post")
  stopifnot(identical(pilot_hash, tools::md5sum(pilot_paths)))
  cat("Separate PRE and POST descriptive tables/charts executed; pilot outputs unchanged.\n")
  result
})
