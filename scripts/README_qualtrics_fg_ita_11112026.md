# Definitive Italian focus group: Qualtrics import validation

Checkpoint 2 is documented separately in
`README_qualtrics_fg_ita_11112026_codebooks.md`; it reviews definitions and pending
methodological decisions without generating final descriptive results.
The subsequent supplied-cleaned-input validation and descriptives are documented
in `README_qualtrics_fg_ita_11112026_cleaned.md` (scripts 07 and 08).

## Scope and rerun

This is checkpoint 1 only for the 11 November 2026 session. PRE and POST are
imported independently. No exclusions, deduplication, substantive recoding,
PRE-POST record matching, descriptive analyses, charts or reports are performed.
The eventual codebooks, descriptive analyses and two reports are later checkpoints.

Open the existing RStudio project and run in the Console:

```r
source("scripts/05_import_validate_fg_ita_11112026.R")
View(fg_ita_11112026_import$pre$summary)
View(fg_ita_11112026_import$post$summary)
```

Next, review the safe aggregate checks separately:

```r
View(fg_ita_11112026_import$pre$review_flags)
View(fg_ita_11112026_import$pre$matching)
View(fg_ita_11112026_import$pre$missingness)
View(fg_ita_11112026_import$post$review_flags)
View(fg_ita_11112026_import$post$matching)
View(fg_ita_11112026_import$post$missingness)
```

`checks`, `variables`, `timing`, `inventory`, `qsf_structure`, and
`qsf_duplicate_tags` provide additional aggregate/structural detail. Do not print
the full `fg_ita_11112026_import` list, open its `exports` elements in a shared
session, or save the complete object for sharing: imported data contain identifiers
and individual responses. Only aggregate outputs are saved by the script.

## Inputs and workflow

The requested `01_Qualtrics/pre/` and `post/` paths are not present in this checkout.
The existing files are under:

- `data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA/pre_FG_ITA/`
- `data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA/post_FG_ITA/`

Each folder contains two CSV exports, one QSF and one Word questionnaire candidate.
Nothing is renamed or moved. Export dates in filenames are not assumed to be
submission or session dates. Word XML is checked as readable, but equivalence to
the QSF is deferred to questionnaire-definition review.

Required packages: `jsonlite` and `xml2`. No package installation is performed.
If missing, install them explicitly before rerunning:

```r
install.packages(c("jsonlite", "xml2"))
```

`qualtrics_import_validation.R` provides reusable import/validation functions.
It reuses the existing `has_import_id()` function from `01_import_qualtrics.R`
by loading only its parsed function definition. The pilot import itself is never
executed. The generic CSV reader preserves the pilot importer's text-preserving
settings. Pilot scripts and generated pilot outputs are not changed; their MD5
checksums are compared before and after the new import step, alongside the raw
session materials. Existing RStudio objects remain intact; rerunning replaces only
`fg_ita_11112026_import` and this step's aggregate output files.

## Validation definitions and limits

- The variable-name header is followed by two metadata rows: question labels and
  a recognized ImportId row. These rows are stored separately, not counted as
  submissions. Unexpected structures halt import for review rather than guessing.
- All cells remain character strings. Missingness means NA or an empty string.
  Nonempty whitespace-only cells, including Unicode spaces and invisible
  zero-width/BOM characters, are counted separately without trimming stored data.
  Blank fields may be optional, unused administrative fields or branch-skipped;
  this step does not infer scientific item nonresponse or eligibility.
- Values/Labels roles are supported by the actual numeric-like versus label-like
  content of QSF-declared categorical fields, not by the filename suffix. This
  heuristic can remain undetermined for other exports; it does not establish
  response-option code mappings, which belong to checkpoint 2.
- Correspondence is tested **within each questionnaire** using nonblank unique
  ResponseId values. PID, dates, duration, progress, completion state and blankness
  patterns are then compared in matched records. Original row order is preserved;
  only temporary diagnostic copies are aligned. PRE and POST are never linked.
- Duplicate ResponseIds, identical full rows and repeated nonblank PIDs are
  separate checks. Case/edge-whitespace normalization is diagnostic only and never
  alters imported PID values. Repeated PIDs flag possible repeated submissions;
  no person is identified and no preferred submission is selected.
- Unique ResponseIds count submissions. Distinct self-reported PIDs do not verify
  unique people, identity or attendance; `Verified_unique_respondents` remains
  unavailable rather than being substituted with the PID count.
- Completion checks recognize standard 1/0 and True/False representations of
  Finished in temporary administrative diagnostics. Progress must be finite and
  between 0 and 100. Missing/unrecognized metadata and inconsistent states are
  flagged, not treated automatically as unfinished. Status and distribution-channel
  code interpretation, including preview/test-response decisions, remains deferred.
- Timing checks compare each ISO calendar-date prefix with 11 November 2026.
  They do not convert time zones, assume a collection window or establish session
  attendance. RecordedDate can differ from completion date. Before/after-day counts
  are context for review, not exclusion rules.
- QSF structure is inventoried without generating a codebook. Repeated export tags
  may refer to unused/inactive questions and require block/flow review. No numeric
  mapping is inferred from question or choice IDs.

## Outputs and checkpoint review

Generated outputs are Git-ignored and kept separate:

- `outputs/fg-ita-11112026/qualtrics_import/pre/`
- `outputs/fg-ita-11112026/qualtrics_import/post/`

Each folder contains `summary.csv`, `review_flags.csv`, `inventory.csv`, `checks.csv`,
`variables.csv`, `missingness.csv`, `timing.csv`, `export_matching.csv`,
`matched_missingness.csv`, `qsf_structure.csv`, `qsf_duplicate_tags.csv`, and
`validation_notes.txt`. Counts are not summed across Values and Labels: they are
two representations of the same submissions. No response-level datasets or
individual identifier values are written.

Before proceeding, review repeated submissions, completion flags, collection
timing and QSF structure. Leave all submissions intact until a later explicitly
approved scientific decision. Do not interpret PRE/POST submission-count differences
as attrition without respondent verification and authorized linkage.
