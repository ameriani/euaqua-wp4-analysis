# Revised PRE and POST inputs: validation and independent descriptives

## 1. Validate the supplied cleaned sheets

From the RStudio project root:

```r
source("scripts/07_validate_cleaned_fg_ita_11112026.R")
View(fg_ita_11112026_cleaned$input_checks)
View(fg_ita_11112026_cleaned$register_checks)
View(fg_ita_11112026_cleaned$pre$checks)
View(fg_ita_11112026_cleaned$post$checks)
View(fg_ita_11112026_cleaned$pre$changes)
View(fg_ita_11112026_cleaned$post$changes)
```

The object contains private imported records as well as safe aggregate checks.
Never print the full object or open `$data`/`$supplied_data` in a shared session.
The commands above show only aggregate validation tables. Dependencies are `readxl`,
`jsonlite` and `xml2`; no package installation is performed by these scripts.

Actual sources (read-only):

- `data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA/pre_FG_ITA/IT-EUAQUA-pre-survey-labels.xlsx`, sheet `cleaned`.
- `data/raw/fg-ita-11112026/01_Qualtrics_FG_ITA/post_FG_ITA/IT_EUAQUA_post_survey_labels.xlsx`, sheet `cleaned`.
- `data/raw/Participant_register.xlsx`, sheet `IT_FG`.

The script verifies that all three files are Git-ignored and untracked, checks
missing/duplicate identifiers, and verifies that their MD5 checksums remain unchanged.
Excel temporary lock files are not analysis inputs. No workbooks are modified.

The cleaned sheets do not retain ResponseId. Their unique email fields link each
record to its own workbook's `all` sheet; the retained ResponseId then links to the
original Labels CSV. Recipient names/email are checked against the original and the
register; experiment group is checked against the register. Matching never uses
row position and never links PRE to POST. Diagnostic email keys use case/edge-space
normalization without altering any stored cells. All joins must be one-to-one.

The cleaned-sheet PIDs are the user's intended analysis IDs and are retained.
The saved register's PID set differs; its exact agreement/disagreement is reported
separately rather than claimed away. Register validation therefore uses the unique
email/name/group bridge, without substituting register IDs or creating a shared
identifier crosswalk. Distinct IDs and matching registration metadata do not prove
who physically answered, but they establish consistency with the supplied register.

The original CSV remains the full source. A workbook's `all` sheet can already be
a retained subset; it must not be assumed to contain all original submissions.
Supplied row removals and their completion status are counted, but no additional
record is selected, deduplicated or removed. The supplied workbooks supersede the
earlier raw-import duplicate-handling question for these analyses. All observed
collection dates are accepted; no date filtering occurs.

`supplied_change_audit.csv` compares the original Labels export to both workbook
sheets. It records counts by variable and change class, never individual values:

- Empty-string/NA representation changes are distinguished from genuinely changed
  missingness. No literal categorical answer is silently treated as missing.
- Whitespace-only changes are formatting; original free text is never published.
- Equivalent Finished booleans and Excel timestamp serials are separately classified.
  Timestamp equivalence compares wall-clock representations within one second,
  without silently introducing a time-zone conversion.
- Other differences remain supplied value changes of unverified nature. In these
  inputs some administrative IP/geolocation cells differ in the `all` bridge sheet;
  those columns are absent from cleaned, are not used to establish identity and do
  not enter substantive analysis. They are not assumed to be harmless formatting.
- Added/dropped columns and changed ordering are recorded separately. All retained
  PRE research answers agree with their originals; POST text edits are whitespace-only.
  These are verified reconciliation findings, not new cleaning instructions.

## 2. Run and review the separate descriptive analyses

```r
source("scripts/08_describe_cleaned_fg_ita_11112026.R")
View(fg_ita_11112026_descriptives$pre$overview)
View(fg_ita_11112026_descriptives$post$overview)
View(fg_ita_11112026_descriptives$pre$categorical$D_fish_freq$frequency_table)
View(fg_ita_11112026_descriptives$post$categorical$E_fav_fish_type$frequency_table)
print(fg_ita_11112026_descriptives$pre$categorical$D_fish_freq$chart)
print(fg_ita_11112026_descriptives$post$categorical$E_fav_fish_type$chart)
View(fg_ita_11112026_descriptives$pre$age)
View(fg_ita_11112026_descriptives$pre$text_availability)
View(fg_ita_11112026_descriptives$post$text_availability)
View(fg_ita_11112026_descriptives$pre$consent)
View(fg_ita_11112026_descriptives$post$consent)
```

This reruns validation in isolation and stops if it fails. It also reruns the
definition review independently of participant selection, preserving the original
pilot data/codebook objects and outputs. No global import objects are overwritten.
The descriptive object contains only aggregate results and charts. Additional
dependencies are `ggplot2`, `systemfonts` and `ragg`.

Each categorical item includes all QSF response options, including zeros, in
questionnaire order. Labels are matched to unambiguous export-confirmed mappings
in a derived vector; original Italian cells remain unchanged. The verified pilot
count/percentage helper is reused without executing the pilot analysis. Total,
valid, missing and unmapped nonmissing counts are explicit. Percentages use only
that item's valid mapped records; NA/empty cells are missing, while other unmapped
values are reported separately without displaying arbitrary text.

No active multiple-response questions are present: each matrix row is a separate
single-response item. Denominators therefore count records, not selections. No
ordinal means, scores, collapsed categories, combined scales or reader-only analyses
are computed. Never, non-reader and insufficient-information options remain valid.
No main-item structural skip is inferred solely from missingness; Other-text
inapplicability is checked from a recognized different parent choice. Optional
text blanks do not prove either display or intentional nonresponse.
Education display labels retain the codebook's qualification-equivalence review
flag; they are descriptive translations, not a harmonized international classification.

Age uses a derived finite numeric copy, reporting valid/missing/invalid counts,
median, quartiles and min-max. R `quantile(type = 7)` uses linear interpolation at
`h = 1 + (n - 1) * p`. QSF-range and noninteger flags are retained without automatic
participant exclusions. No age bands are added. Free text is reduced to nonblank
and blank counts, recognizing Unicode spaces and zero-width/BOM characters.

Consent frequencies are saved under `consent_audit`, with agreement/refusal/missing/
unmapped counts against total records. Optional permissions remain activity-specific;
refusals do not cause automatic exclusion from substantive descriptives. POST does
not collect consent here, and no PRE permission is transferred to POST.

Charts use the shared EUAqua palette/theme. The darker blue highlights every tied
maximum; other categories use light blue. The pilot builder's behavior is unchanged.
Font selection and actual renderer resolution are recorded in `font_report.csv`;
PNG export uses ragg and applies the selected family to annotations and theme text.
No fonts are downloaded. Review small marginal demographic groups before sharing.

## Saved outputs and limits

Validation outputs are saved separately under:

- `outputs/fg-ita-11112026/qualtrics/pre/`
- `outputs/fg-ita-11112026/qualtrics/post/`

Files include `input_integrity.csv`, `register_checks.csv`, `validation_checks.csv`,
`supplied_change_audit.csv`, `supplied_column_changes.csv`, and
`cleaned_input_provenance.csv`. These are aggregate tables only.

Each phase's `descriptive/` subfolder contains item frequency tables, response
summaries, PNG charts, age/text summaries, a separate consent audit, font metadata,
`verification.csv`, `questionnaire_coverage.csv`, `analysis_notes.txt` and
`analysis_decisions.csv`. Numerical and mode/tie-colour checks run automatically.
Earlier codebook/raw-import audit
files refer to the uncleaned original submissions and remain provenance, not the
analysed sample. Generated outputs are ignored by Git and replaced on rerun.

All results apply only to the supplied focus-group records. No PRE-POST matching,
paired comparisons, tests, group comparisons or causal analyses are performed.
Review the tables and charts before generating either final report.
