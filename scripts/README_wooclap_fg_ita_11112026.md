# Definitive Italian focus group: Wooclap descriptives and slides

Session: 11 November 2026. Preserve pilot files and the separate Qualtrics analyses.

## Inputs and meaning

The two original workbooks in `data/raw/fg-ita-11112026/05_Wooclap_raw/` are read only. Each contains five records with nonblank, within-export unique PIDs and one explicitly labelled `Media` summary footer. Summary placeholders are not responses. These account records do not independently establish identities or attendance. No cross-group or Qualtrics identity matching is performed.

The R script checks 14 closed activities per group. It reconciles option counts against the main account cells, including multiple selections, checks single-choice sums and the maximum three selections in Q3/Q4, and verifies that original-file hashes remain unchanged. No accounts are removed, recoded, or matched. The `Media` footer is kept separate from account records.

Percentages use each activity's exported respondent count (`Via SMS` plus `Via web`). Q3/Q4 percentages can sum above 100%. The gap relative to five source records is reported as accounts without an exported response, without inferring administration, display, refusal, or reason. No percentage is calculated for activities with zero respondents. All response options remain in aggregate tables.

Q3's last option concerns packaging, including product visibility, environmental impact and label clarity. Q4's last option concerns label clarity alone. Do not equate these options. English chart labels are separate display summaries. The original Italian labels remain in aggregate outputs and slide notes.

Free text: exported response availability only for Q2, Q11 and Q12. No text, word clouds, quotations, comment coding or sentiment analysis. No ordinal means, scales, inferential tests or causal claims.

## RStudio

Open the existing project and run:

```r
source("scripts/09_describe_wooclap_fg_ita_11112026.R")
View(wooclap_fg_ita_11112026$overview)
View(wooclap_fg_ita_11112026$frequencies)
View(wooclap_fg_ita_11112026$free_text_availability)
```

Dependencies: `readxl`, `jsonlite`. The script uses a UTF-8 locale temporarily for Italian text. Existing source objects are not modified; the named Wooclap result object is refreshed on rerun. CSV and JSON results are saved under the ignored `outputs/fg-ita-11112026/wooclap/descriptive/` directory.

## PowerPoint

The separate 12-slide deck uses the supplied EUAqua Executive Board template. It contains 24 editable charts, preserves separate group denominators, and highlights every maximum count in dark blue, including ties. Groups and product numbers are not pooled. The final file is under the ignored `outputs/fg-ita-11112026/presentations/` directory.

The authoring sources are `reports/wooclap_fg_slides.mjs` and `reports/render_wooclap_fg_slides.mjs`. They read the verified aggregate JSON rather than participant files. They require the bundled Node runtime and `@oai/artifact-tool`. On this Mac, run from the project directory:

```sh
/Users/alessandra/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/bin/node reports/render_wooclap_fg_slides.mjs /Users/alessandra/Downloads/EUAQUA_executive_board_08_10_2026.pptx
```

The renderer resolves the installed bundle directly. Set `EUAQUA_NODE_RUNTIME` to the equivalent bundled Node directory on another Mac. Ask Codex to regenerate, finalize and inspect the deck after changes. Do not commit dependencies. Rendering also writes slide previews under ignored outputs. The original template is never modified. The supplied template's embedded Montserrat typography is retained. The slide renderer reads blue/light-blue definitions directly from the centralized R theme, without duplicating brand colour definitions.

## Review before dissemination

Product-image identities and presentation order remain unreconciled with administered stimuli. Until confirmed, labels remain Product 1/2/3 for their own activity and group, without production-method or product-attribute interpretations. The PDFs show the numbered choices and results, but do not by themselves establish product identity.

Q17 in Group A, Q16 in Group B and Q18 in both groups have zero exported responses. Confirm whether each was administered. Zero export counts do not prove zero preference or non-administration. The final slide documents these issues. No conclusions about group differences, changes, or the Italian population are made.

## GitHub Desktop

The generated presentation, previews and aggregates remain ignored. Inspect and commit only these four source files as one Wooclap checkpoint:

- `scripts/09_describe_wooclap_fg_ita_11112026.R`
- `scripts/README_wooclap_fg_ita_11112026.md`
- `reports/wooclap_fg_slides.mjs`
- `reports/render_wooclap_fg_slides.mjs`

Summary: `Add definitive Wooclap descriptives and presentation sources`

Keep unrelated pilot Wooclap and Qualtrics report changes unchecked. Review outgoing commits before pushing. No commit or push is performed automatically.
