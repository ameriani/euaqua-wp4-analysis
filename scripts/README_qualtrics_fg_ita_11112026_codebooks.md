# Definitive Italian PRE and POST: definition review checkpoint

For the current analyses, the supplied cleaned worksheets supersede the earlier
raw-submission selection discussion. Use `07_validate_cleaned_fg_ita_11112026.R`
and `08_describe_cleaned_fg_ita_11112026.R`, documented in
`README_qualtrics_fg_ita_11112026_cleaned.md`. This definition checkpoint still
audits the original exports; its pending-selection file is historical provenance,
not an instruction to reselect records from the supplied cleaned sheets.

## Run and inspect in RStudio

Open the existing RStudio project. Checkpoint 1 remains:

```r
source("scripts/05_import_validate_fg_ita_11112026.R")
View(fg_ita_11112026_import$pre$summary)
View(fg_ita_11112026_import$post$summary)
```

Checkpoint 2 is:

```r
source("scripts/06_prepare_fg_ita_11112026.R")
View(fg_ita_11112026_preparation$pre$codebook$review)
View(fg_ita_11112026_preparation$post$codebook$review)
View(fg_ita_11112026_preparation$post$codebook$repeated_definitions)
View(fg_ita_11112026_preparation$pre$codebook$variables)
View(fg_ita_11112026_preparation$pre$codebook$options)
View(fg_ita_11112026_preparation$post$codebook$options)
View(fg_ita_11112026_preparation$pre$codebook$word_comparison)
View(fg_ita_11112026_preparation$post$codebook$word_comparison)
View(fg_ita_11112026_preparation$pre$duplicates)
View(fg_ita_11112026_preparation$pre$timestamps)
View(fg_ita_11112026_preparation$post$timestamps)
```

Additional safe tables are `codebook$questions`, `codebook$flow`,
`codebook$blank_classification`, `codebook$consent_rules`, and `decisions`.
The preparation object contains definitions and aggregate reviews, not participant
records. The earlier import object's `exports` contain individual records and
must not be printed or opened during shared review.

No final frequency-table or chart objects are created at this checkpoint.
Consequently, there is no session chart to `print()` yet. After the decisions and
definition review, the descriptive checkpoint will provide tested `View()` commands
for frequency tables and `print()` commands for the separate PRE/POST charts.
No reports are generated before those results are reviewed.

## Reproducible implementation and separate outputs

Dependencies remain `jsonlite` and `xml2`. The importer runs in an isolated
environment. Only `fg_ita_11112026_preparation` is assigned by this step; existing
import/pilot objects remain unchanged. The existing pilot QSF parser is reused in
a local function copy; only its pilot-specific C4/C5 wording-comparison tail is
replaced. The pilot source itself is unchanged. QID/ImportId linking, choice order,
flow definitions and export-confirmed mappings retain the existing tested workflow.

English option labels were seeded from pilot definition labels by exact normalized
Italian wording, never by exported numeric codes or matrix row positions. New
definitive options and matrix items are explicitly translated. Definitions are
preserved alongside display labels. Education qualification equivalence remains a
review flag. Subjective organic-aquaculture familiarity is not substituted with
the pilot's different awareness-question response scale. The definitive attention
matrix includes animal welfare; price is its fourth row.

Generated outputs are Git-ignored:

- `outputs/fg-ita-11112026/qualtrics/pre/`
- `outputs/fg-ita-11112026/qualtrics/post/`

Each folder contains `codebook_questions.csv`, `codebook_variables.csv`,
`codebook_options.csv`, `codebook_flow.csv`, `codebook_word_comparison.csv`,
`codebook_repeated_definitions.csv`, `codebook_blank_classification.csv`,
`codebook_consent_rules.csv`, `codebook_mapping_issues.csv`, `codebook_review.csv`,
`duplicate_review.csv`, `timestamp_review.csv`, and `decisions_pending.csv`.
Rerunning replaces this step's definition/aggregate outputs, not original inputs.
All source and pilot-file MD5 integrity checks must pass.

## Definition findings and limits

Question IDs and CSV ImportId metadata distinguish repeated POST export tags:
the exported fish-preference field is QID28 (single choice); QID11 is an inactive
text-entry definition in Trash. The exported label-format field is QID45; QID41 is
in Trash. They remain separate rows in the codebook. Current-QSF activity, export
links and Word content jointly support one exported question for each repeated
tag; this does not prove that no earlier survey version ever used another element.

Word uses visible tags rather than QIDs. Its active question wording and option
text are compared to the QSF after HTML/paragraph normalization; exact original
text is retained to review formatting differences. CSV headings may append
`Selected Choice` or `Altro - Testo`; those descriptors are not wording changes.
These files corroborate definitions, but no historical published-version log or
complete respondent exposure log has been supplied.

Observed mappings come from matching Values and Labels within each questionnaire
by ResponseId. Unobserved codes remain unassigned, even if a Word option number
matches a QSF choice ID. Counts of mapping issues concern definitions, not final
response distributions. All current active categorical questions are single choice;
the matrix is retained as separate items, not a multiple-response scale. Stale
choice objects retained inside POST text-entry definitions are marked nonresponse
metadata and must not be analysed as response scales.

PRE consent C1-C3 controls the refusal/termination branch. C4-C5 concern optional
agreements, although the questionnaire requires an explicit yes/no answer.
The consent table shows aggregate explicit refusals over all retained submissions,
not unique people. Any optional refusal requires activity-specific permission review.
POST does not collect C1-C5, yet retains a branch referring to the inactive C1-C3
definitions. This is a configuration issue requiring review; absence of POST consent
columns is not refusal and does not authorize importing PRE permission decisions by PID.

Conditional Other-text blanks are identified as not applicable only when the parent
has a recognized different selection. This is not a claim that the field was hidden.
Optional/RequestResponse is a definition-level annotation; those blanks still have
an unverified exposure/cause and remain in the unclassified-blank count. Required
blanks in partial submissions are not automatically structural skips. No downstream
consent-branch skip is classified without an observed qualifying refusal. Definitions
alone cannot distinguish every unreached question from every unanswered question.

## Decisions required before respondent-level descriptive results

Repeated PRE PIDs are inspected privately, with pooled counts only. Matching a PID
does not establish that the submissions belong to one person. Partial/finished pairs,
nonblank conflicts, partial-only information and completion order are audited.
Neither the latest nor the finished record is automatically selected. In particular,
demographic disagreement can reflect an edit, an error or PID reuse; the exports
do not establish which. No answers are merged or overwritten.

For private identity review, check the recruitment/contact list and PID assignment
alongside the recipient name/email metadata in the original exports. The script
privately compares those fields within repeated-PID groups and checks their
agreement between Values/Labels; only pooled consistency counts are saved. No
names, email addresses, contact crosswalks or respondent-level profiles are
published. Metadata agreement does not prove who answered; disagreement can flag
a PID-assignment collision rather than repeated submissions by one person. Report
only the verified identity conclusion and approved handling rule back to shared
review. Do not insert participant names or corrections into repository documentation.

On 14 December 2026 the user confirmed acceptance of all observed collection dates,
with no date filter. The user requested private review of the conflicting PRE pair
before choosing a duplicate-handling rule. That rule remains pending; no latest,
finished or most-complete record is selected automatically. `decisions_pending.csv`
records both the confirmed window and the remaining unresolved decisions. No
PRE-POST linkage or attrition inference is performed.

Timestamp metadata explicitly specifies `America/Denver`. `timestamp_review.csv`
shows aggregate source dates and conversions to `Europe/Copenhagen`. Do not treat
the local computer timezone as the export timezone. StartDate is survey start;
EndDate is submission/end, or last interaction for incomplete records; RecordedDate
is recording in Qualtrics. Later recording of unfinished PRE submissions is
consistent with later closure/recording, but does not establish whether closure was
automatic, manual or another process. It is not evidence that answers were supplied
on that recording date. Do not exclude records solely because they postdate the session.
Finished = 1 means reaching an endpoint, which may include screening out or branch
termination; it is not proof that every substantive question was answered.

Official metadata references:

- https://www.qualtrics.com/support/survey-platform/data-and-analysis-module/data/download-data/understanding-your-dataset/
- https://www.qualtrics.com/support/survey-platform/data-and-analysis-module/data/responses-in-progress/

Later descriptive methods remain separate counts/valid-response percentages with
all questionnaire options and explicit denominators, no ordinal means/scores or
combined scales, type-7 age quartiles, text availability only, and a separate consent
audit. Use the shared EUAqua theme and highlight all tied maximum-frequency
categories in its darker blue. The user must review frequency tables and charts
before either PRE or POST report is generated.
