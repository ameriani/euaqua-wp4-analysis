# Step 1 only: independent PRE and POST submission imports and aggregate validation.
# Run from the RStudio project root; do not print the full result (contains raw data).
fg_ita_11112026_import <- local({
  needed <- c("jsonlite", "xml2")
  missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) stop("Required packages missing: ", paste(missing, collapse = ", "))
  source("scripts/qualtrics_import_validation.R", local = TRUE)
  base <- "data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA"
  if (!dir.exists(base)) stop("Actual Qualtrics source folder not found; see import documentation.")
  # Preserve and verify both source inputs and the existing pilot workflow/output files.
  protected <- unique(c(list.files("outputs/pilot-ita-30092026", recursive = TRUE, full.names = TRUE),
    c("scripts/01_import_qualtrics.R", "scripts/02_prepare_qualtrics.R",
      "scripts/03_describe_qualtrics.R", "scripts/qualtrics_codebook.R", "scripts/euaqua_plot_theme.R"),
    list.files(base, recursive = TRUE, full.names = TRUE)))
  protected <- protected[file.exists(protected) & !dir.exists(protected)]
  before <- tools::md5sum(protected)
  # Never join or compare identifiers across these two calls.
  pre <- validate_qualtrics_questionnaire(file.path(base, "pre_FG_ITA"),
    "outputs/fg-ita-11112026/qualtrics_import/pre", "PRE", as.Date("2026-11-11"))
  post <- validate_qualtrics_questionnaire(file.path(base, "post_FG_ITA"),
    "outputs/fg-ita-11112026/qualtrics_import/post", "POST", as.Date("2026-11-11"))
  stopifnot(identical(before, tools::md5sum(protected)))
  cat("PRE and POST import validation executed; original inputs and pilot files unchanged.\n")
  print(rbind(pre$summary, post$summary), row.names = FALSE)
  cat("Distinct PID counts are not verified unique respondents. No exclusions or PRE-POST matching.\n")
  list(pre = pre, post = post)
})
