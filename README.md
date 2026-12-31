# fhircdm (development) <img src="man/figures/logo.png" align="right" height="120" alt="fhircdm hexagonal logo" />

**Shows how a few fictitious HL7® FHIR® R4 resources would look in three OMOP CDM 5.4 tables, and explains every decision.**

[Español](README.es.md) · [Technical evidence](docs/EVIDENCE.md) · [Adapter design](docs/CDM-ADAPTER-ROADMAP.md) · [News](NEWS.md) · [MIT license](LICENSE.md)

> **Development version 0.0.1.9000. Not on CRAN.** It accepts only fictitious
> data and codes: identifiers must start with `DEMO-`. It cannot be used to
> load a real OMOP database or for research. This document describes the code
> in this same revision.

## Contents

- [What problem it solves](#what-problem-it-solves)
- [OMOP CDM 5.4 from scratch](#omop-cdm-54-from-scratch)
- [What it covers and what it does not](#what-it-covers-and-what-it-does-not)
- [Installation](#installation)
- [First steps](#first-steps)
- [Full walkthrough](#full-walkthrough)
- [Conversion rules](#conversion-rules)
- [Function reference](#function-reference)
- [How it works and its place in the family](#how-it-works-and-its-place-in-the-family)
- [Input and output formats](#input-and-output-formats)
- [Common errors](#common-errors)
- [Frequently asked questions](#frequently-asked-questions)
- [Security and privacy](#security-and-privacy)
- [Known limits](#known-limits)
- [Status, versions and evidence](#status-versions-and-evidence)
- [Development and contributing](#development-and-contributing)
- [How to cite](#how-to-cite)
- [License and trademarks](#license-and-trademarks)

## What problem it solves

A hospital keeps its data in FHIR, designed to exchange records between
systems. A research team wants them in OMOP, designed to compare many patients
with the same tables. Moving from one to the other forces decisions that are
often hidden:

- FHIR says `gender: female`. Is that the sex at birth? Not necessarily.
- Only the birth year of the patient is known. Do you invent the month?
- Two records with the same identifier contradict each other. Which one counts?
- A local code has no equivalent. Do you let it through?

`fhircdm` is a small test bench for seeing those decisions with invented data.
It does not guess: it writes what it did in a ledger and, when in doubt, it
rejects the whole set.

**Use it to** learn how FHIR and OMOP relate, to teach, or to discuss
conversion rules with reproducible examples.

**Do not use it to** convert real data, create an OMOP database, look up
standard concepts, run studies or demonstrate conformance.

## OMOP CDM 5.4 from scratch

**OMOP CDM** is a common data model: a set of SQL tables with agreed names,
columns and meanings. The [OHDSI](https://ohdsi.org/) community maintains it.
If two hospitals keep their data in those tables, the same query works in both.
**5.4** is the version of the model.

It has 39 tables. The central ones revolve around the person:

```mermaid
flowchart LR
  P["PERSON: who"] --> V["VISIT_OCCURRENCE: when they were seen"]
  P --> M["MEASUREMENT: what was measured"]
  V --> M
  C["CONCEPT: dictionary of codes"] -.-> P
  C -.-> V
  C -.-> M
```

The key idea is the **concept**. Instead of storing the code of each hospital,
OMOP uses a common number, the `concept_id`, taken from standard vocabularies.
The original code is kept separately.

| Term | What it means |
|---|---|
| **`concept_id`** | Number that identifies a meaning: a unit, a test, a type of visit. |
| **Concept `0`** | "No matching concept". It does not mean zero or "normal". |
| **Domain** | Area a concept belongs to: Visit, Measurement, Unit... |
| **`*_type_concept_id`** | Where the data came from: health record, claim, survey. |
| **`*_source_value`** | The original text or code. |
| **Local concepts** | Those invented by each institution. They are numbered from 2,000,000,000. |
| **Surrogate key** | Internal number that replaces the original identifier. |

And the FHIR terms that appear here:

| Term | What it means |
|---|---|
| **Resource** | A record: `Patient`, `Encounter` (a visit) or `Observation` (a result). |
| **Reference** | Link between records, such as `"Patient/DEMO-P"`. |
| **Coding** | A code with its system and version. |
| **Vocabulary** | In this package, the table that assigns each fictitious code to a fictitious `concept_id`. |
| **Scope** (`source_scope`) | Name of the source. It avoids confusing two patients `1` from different hospitals. |

## What it covers and what it does not

Of the 39 tables in OMOP CDM 5.4, this branch produces **three, and not
complete ones**. The columns have the official names and order; this was
checked for this document against the [OHDSI field file](https://github.com/OHDSI/CommonDataModel/blob/main/inst/csv/OMOP_CDMv5.4_Field_Level.csv).
Whatever cannot be known is left empty (`NA`).

| Table | Source resource | Columns it can fill | Always empty |
|---|---|---|---|
| `PERSON` | `Patient` | 11 of 18: identifier, year, month and day of birth, source identifier and six demographic concepts fixed at `0` | Time of birth, gender, race and ethnicity texts, location, provider and care site |
| `VISIT_OCCURRENCE` | Finished `Encounter` | 10 of 17: identifier, person, dates, date-times, class, provenance and source code | Provider, care site, admission, discharge and previous visit |
| `MEASUREMENT` | Final `Observation` with an integer | 14 of 23: identifier, person, date, date-time, concept, value, unit, visit, provenance and source texts | Separate time, operator, ranges, coded value, provider, visit detail and event |

**The other 36 do not exist here:**

| Group | Missing tables |
|---|---|
| Clinical data | `OBSERVATION_PERIOD`, `VISIT_DETAIL`, `CONDITION_OCCURRENCE`, `DRUG_EXPOSURE`, `PROCEDURE_OCCURRENCE`, `DEVICE_EXPOSURE`, `OBSERVATION`, `DEATH`, `NOTE`, `NOTE_NLP`, `SPECIMEN`, `FACT_RELATIONSHIP` |
| Health system and costs | `LOCATION`, `CARE_SITE`, `PROVIDER`, `PAYER_PLAN_PERIOD`, `COST` |
| Derived and metadata | `DRUG_ERA`, `DOSE_ERA`, `CONDITION_ERA`, `EPISODE`, `EPISODE_EVENT`, `METADATA`, `CDM_SOURCE` |
| Vocabulary | `CONCEPT`, `VOCABULARY`, `DOMAIN`, `CONCEPT_CLASS`, `CONCEPT_RELATIONSHIP`, `RELATIONSHIP`, `CONCEPT_SYNONYM`, `CONCEPT_ANCESTOR`, `SOURCE_TO_CONCEPT_MAP`, `DRUG_STRENGTH` |
| Results | `COHORT`, `COHORT_DEFINITION` |

There are no diagnoses, drugs or procedures. Experiments with those three
tables and with PCORnet exist in other commits, which are **not in this
branch**. They are described in [docs/EVIDENCE.md](docs/EVIDENCE.md).

The [official HL7 Vulcan guide for going from FHIR to OMOP](https://hl7.org/fhir/uv/omop/en/index.html)
is not implemented either; it is based on FHIR R5. This package is independent
and starts from R4 4.0.1.

## Installation

You need **R 4.1.0 or later** and two CRAN packages: `digest` and `jsonlite`.
`fhircdm` has no compiled code. On Windows and macOS, CRAN usually offers the
dependencies already compiled. Linux may need a compiler.

Install the exact revision this document was tested with:

<!-- no-run -->
```r
install.packages(c("remotes", "digest", "jsonlite"))
remotes::install_github("f-slg/fhircdm",
                        ref = "5f1212e9e067aae4b076e709cfcd60110ee93aad")
```

Several revisions share the number 0.0.1.9000. Until this branch is merged
into `main`, installing without `ref` gives you earlier code, with different
rules for dates and visits.

Check that it worked. Four functions should appear:

```r
library(fhircdm)
sort(getNamespaceExports("fhircdm"))
#> [1] "omop_demo_resources"       "omop_preview"
#> [3] "omop_synthetic_vocabulary" "omop_vocabulary"
```

## First steps

The package includes one patient, one visit and one measurement, all invented.

```r
library(fhircdm)

resources  <- omop_demo_resources()
vocabulary <- omop_synthetic_vocabulary()
provenance <- list(
  system  = "https://example.invalid/omop-preview/provenance",
  version = "DEMO-V1",
  code    = "DEMO-EXTRACT"
)

result <- omop_preview(
  resources, vocabulary,
  expected_vocabulary_version = vocabulary$version,
  expected_vocabulary_sha256  = vocabulary$sha256,
  source_scope = "demo-hospital",
  provenance   = provenance
)

result$accepted
#> [1] TRUE
sapply(result$tables, dim)
#>      PERSON VISIT_OCCURRENCE MEASUREMENT
#> [1,]      1                1           1
#> [2,]     18               17          23
```

`accepted` says that everything was accepted. Each table has one row and its
18, 17 and 23 official columns. Many are empty, so look only at those that hold
something:

```r
with_data <- function(table) table[, colSums(!is.na(table)) > 0, drop = FALSE]

str(with_data(result$tables$PERSON))
#> 'data.frame':	1 obs. of  11 variables:
#>  $ person_id                  : int 2049938453
#>  $ gender_concept_id          : int 0
#>  $ year_of_birth              : int 2000
#>  $ month_of_birth             : int 2
#>  $ day_of_birth               : int 29
#>  $ race_concept_id            : int 0
#>  $ ethnicity_concept_id       : int 0
#>  $ person_source_value        : chr "DEMO-P"
#>  $ gender_source_concept_id   : int 0
#>  $ race_source_concept_id     : int 0
#>  $ ethnicity_source_concept_id: int 0
```

The zeros for gender, race and ethnicity mean "no matching concept". The
resource said `gender: female`, but the package does not turn it into sex at
birth. The ledger explains it:

```r
ledger <- result$ledger
ledger[ledger$resource_type == "Patient",
       c("field", "status", "reason", "source_value")]
#>             field   status                                 reason
#> 16             id   mapped             scoped_synthetic_surrogate
#> 17      birthDate   mapped                  known_components_only
#> 18         gender withheld administrative_gender_not_sex_at_birth
#> 19 race_ethnicity  unknown            no_source_data_no_inference
#>    source_value
#> 16       DEMO-P
#> 17   2000-02-29
#> 18       female
#> 19         <NA>
```

## Full walkthrough

You will read resources from JSON, use your own vocabulary, review the tables
and see a rejection. The blocks run in order, in the same session.

### 1. Read the resources

`omop_preview()` takes an **R list**, not a file. Use
`simplifyVector = FALSE` so that `jsonlite` does not transform the lists.

```r
json <- '[
  {"resourceType": "Patient", "id": "DEMO-ANA", "birthDate": "1984-03", "gender": "female"},
  {"resourceType": "Patient", "id": "DEMO-LUIS", "birthDate": "1990-07-15"},
  {"resourceType": "Encounter", "id": "DEMO-V1", "status": "finished",
   "class": {"system": "https://example.invalid/demo/visit", "version": "DEMO-1", "code": "DEMO-OFFICE"},
   "subject": {"reference": "Patient/DEMO-ANA"},
   "period": {"start": "2026-01-05T09:00:00-05:00", "end": "2026-01-05T09:30:00-05:00"}},
  {"resourceType": "Observation", "id": "DEMO-G1", "status": "final",
   "code": {"coding": [{"system": "https://example.invalid/demo/lab", "version": "DEMO-1", "code": "DEMO-GLUCOSE"}]},
   "subject": {"reference": "Patient/DEMO-ANA"},
   "encounter": {"reference": "Encounter/DEMO-V1"},
   "effectiveDateTime": "2026-01-05T09:10:00-05:00",
   "valueQuantity": {"value": 92, "unit": "DEMO-MGDL", "system": "https://example.invalid/demo/unit", "code": "DEMO-MGDL"}},
  {"resourceType": "Observation", "id": "DEMO-G2", "status": "final",
   "code": {"coding": [{"system": "https://example.invalid/demo/lab", "version": "DEMO-1", "code": "DEMO-GLUCOSE"}]},
   "subject": {"reference": "Patient/DEMO-LUIS"},
   "effectiveDateTime": "2026-01-06",
   "valueQuantity": {"value": 131, "unit": "DEMO-MGDL", "system": "https://example.invalid/demo/unit", "code": "DEMO-MGDL"}}
]'
my_resources <- jsonlite::fromJSON(json, simplifyVector = FALSE)
length(my_resources)
#> [1] 5
```

### 2. Prepare the vocabulary

Each row says: "this code from this system equals this concept". The numbers
are invented and must be between 2,000,000,000 and 2,147,483,647.

```r
base <- "https://example.invalid/demo/"
mapping <- data.frame(
  role           = c("visit", "measurement", "unit", "visit_type", "measurement_type"),
  source_system  = paste0(base, c("visit", "lab", "unit", "origin", "origin")),
  source_version = c("DEMO-1", "DEMO-1", "", "DEMO-1", "DEMO-1"),
  source_code    = c("DEMO-OFFICE", "DEMO-GLUCOSE", "DEMO-MGDL", "DEMO-EHR", "DEMO-EHR"),
  concept_id     = 2000000101:2000000105,
  domain         = c("Visit", "Measurement", "Unit", "Type Concept", "Type Concept"),
  unit_system    = c(NA, paste0(base, "unit"), NA, NA, NA),
  unit_code      = c(NA, "DEMO-MGDL", NA, NA, NA)
)
my_vocabulary <- omop_vocabulary(mapping, version = "DEMO-MAP-1", synthetic = TRUE)
my_vocabulary$sha256
#> [1] "sha256:15dc2a7be5e658de58a2d534b31971358e8498133142967eb2e45b2aa8c3f412"
```

That hash identifies the vocabulary you reviewed. Write it down: if someone
changes a row, the hash will be different and the conversion will stop.

### 3. Convert

```r
convert <- function(resources, ...) {
  omop_preview(
    resources, my_vocabulary,
    expected_vocabulary_version = "DEMO-MAP-1",
    expected_vocabulary_sha256  = my_vocabulary$sha256,
    source_scope = "demo-hospital",
    provenance   = list(system = paste0(base, "origin"), version = "DEMO-1",
                        code = "DEMO-EHR"),
    ...
  )
}
r <- convert(my_resources)
sapply(r$tables, nrow)
#>           PERSON VISIT_OCCURRENCE      MEASUREMENT
#>                2                1                2
```

In reproducible work, write the hash as text instead of taking it from the same
object. Only then does it check anything.

### 4. Review the tables

```r
r$tables$PERSON[, c("person_id", "year_of_birth", "month_of_birth",
                    "day_of_birth", "person_source_value")]
#>    person_id year_of_birth month_of_birth day_of_birth person_source_value
#> 1 2029990047          1984              3           NA            DEMO-ANA
#> 2  577949588          1990              7           15           DEMO-LUIS
```

Only the year and month are known for Ana. The day stays empty.

```r
r$tables$VISIT_OCCURRENCE[, c("visit_occurrence_id", "person_id",
                              "visit_concept_id", "visit_start_datetime")]
#>   visit_occurrence_id  person_id visit_concept_id      visit_start_datetime
#> 1            19395425 2029990047       2000000101 2026-01-05T09:00:00-05:00

r$tables$MEASUREMENT[, c("person_id", "visit_occurrence_id", "measurement_date",
                         "value_as_number", "unit_concept_id")]
#>    person_id visit_occurrence_id measurement_date value_as_number
#> 1 2029990047            19395425       2026-01-05              92
#> 2  577949588                  NA       2026-01-06             131
#>   unit_concept_id
#> 1      2000000103
#> 2      2000000103
```

The measurement of Luis mentions no visit. The package leaves
`visit_occurrence_id` empty; it does not look for a nearby visit.

### 5. Follow the trail

`identity` joins each new number to its source record:

```r
r$identity[, c("resource_type", "source_id", "omop_table", "omop_id")]
#>   resource_type source_id       omop_table    omop_id
#> 1     Encounter   DEMO-V1 VISIT_OCCURRENCE   19395425
#> 2   Observation   DEMO-G1      MEASUREMENT   56129513
#> 3   Observation   DEMO-G2      MEASUREMENT 1057532216
#> 4       Patient  DEMO-ANA           PERSON 2029990047
#> 5       Patient DEMO-LUIS           PERSON  577949588
```

`ledger` keeps one line per decision. Filter those that are not direct
conversions:

```r
r$ledger[r$ledger$status != "mapped", c("source_id", "field", "status", "reason")]
#>    source_id              field   status
#> 15   DEMO-G1 valueQuantity.unit retained
#> 20   DEMO-G2          encounter  unknown
#> 24   DEMO-G2 valueQuantity.unit retained
#> 27  DEMO-ANA             gender withheld
#> 28  DEMO-ANA     race_ethnicity  unknown
#> 31 DEMO-LUIS             gender withheld
#> 32 DEMO-LUIS     race_ethnicity  unknown
#>                                    reason
#> 15                    original_unit_label
#> 20                      no_visit_inferred
#> 24                    original_unit_label
#> 27 administrative_gender_not_sex_at_birth
#> 28            no_source_data_no_inference
#> 31 administrative_gender_not_sex_at_birth
#> 32            no_source_data_no_inference
```

`manifest` summarizes the conversion and its hashes:

```r
r$manifest[c("input_records", "output_rows", "vocabulary_version",
             "clinical_validation", "complete_cdm")] |> str()
#> List of 5
#>  $ input_records      : int 5
#>  $ output_rows        : int 5
#>  $ vocabulary_version : chr "DEMO-MAP-1"
#>  $ clinical_validation: chr "not_performed"
#>  $ complete_cdm       : logi FALSE
```

### 6. Provoke a rejection

Change the glucose to a number with decimals. By default, the function raises
an error. With `strict = FALSE` it returns a rejected result that you can
inspect:

```r
with_decimal <- my_resources
with_decimal[[4]]$valueQuantity$value <- 92.5

bad <- convert(with_decimal, strict = FALSE)
bad$accepted
#> [1] FALSE
bad$reason
#> [1] "exact_r_integer_measurement_required"
is.null(bad$tables)
#> [1] TRUE
bad$ledger[, c("input_index", "resource_type", "source_id", "status")]
#>   input_index resource_type source_id   status
#> 1           4   Observation   DEMO-G1 rejected
```

`input_index` says that the problem is in the fourth resource. A single invalid
resource rejects the whole set: there are never partial tables.

## Conversion rules

### Which fields are accepted

Only the fields in this table are allowed. **Any other field causes a
rejection**, even if FHIR allows it. That way nothing is lost silently.

| Resource | Required | Optional |
|---|---|---|
| `Patient` | `resourceType`, `id`, `birthDate` | `gender` |
| `Encounter` | `resourceType`, `id`, `status` = `finished`, `class`, `subject`, `period` with `start` and `end` | None |
| `Observation` | `resourceType`, `id`, `status` = `final`, `code` with a single coding, `subject`, `effectiveDateTime`, `valueQuantity` with `value`, `unit`, `system` and `code` | `encounter` |

Identifiers and codes start with `DEMO-` followed by letters, digits, dots or
hyphens, up to 50 characters in total. Systems start with
`https://example.invalid/`.

### Person

- The birth year is required. Month and day are copied only if they exist.
- `gender` is noted in the ledger with the status `withheld`. It does not reach
  `PERSON`.
- Race and ethnicity stay at `0`. They are not inferred from anything.

### Dates and times

- A full date (`2026-01-05`) or a date-time with a UTC offset
  (`2026-01-05T09:10:00-05:00` or ending in `Z`) is accepted.
- The date column is the **local day written** in the source. The order between
  two times uses the real instant.
- The original text and up to nine decimal digits in the seconds are kept.
- If there is only a date, the date-time column is empty.
- Leap seconds and events before a full birth date are rejected. With a partial
  birth date, that rule does not apply.

### Visits

- Start and end must both be dates or both be date-times.
- The end cannot be before the start, either as an instant or as a local day.
- Two visits of one person may share only their first or last day. Other
  overlaps are rejected.

### Measurements

- The value must be an R integer. `92` in JSON works; `92.0` and `92.5` do not.
- The unit must be exactly the one the vocabulary assigns to that test. There is
  no unit conversion.
- `unit` and `code` must be equal.

### Repeats and identity

- Two identical resources count as one and the repeat is noted.
- Two resources with the same identity and different content reject everything.
- Numbers are calculated from the scope, the FHIR version, the type and the
  identifier. The same input always gives the same numbers; another scope gives
  others.
- If two identities gave the same number, the set would be rejected. That check
  covers only one call.

```r
repeated <- convert(c(my_resources, my_resources[1]))
repeated$manifest$exact_duplicate_records
#> [1] 1
identical(repeated$tables, r$tables)
#> [1] TRUE

contradictory <- my_resources[1]
contradictory[[1]]$birthDate <- "1985"
convert(c(my_resources, contradictory), strict = FALSE)$reason
#> [1] "same_identity_content_conflict"
```

## Function reference

| Function | What it does |
|---|---|
| [`omop_preview()`](#omop_preview) | Converts fictitious resources into three tables |
| [`omop_vocabulary()`](#omop_vocabulary) | Checks your fictitious vocabulary and calculates its hash |
| [`omop_synthetic_vocabulary()`](#omop_synthetic_vocabulary) | Returns the example vocabulary |
| [`omop_demo_resources()`](#omop_demo_resources) | Returns the three example resources |

### `omop_preview()`

<!-- no-run -->
```r
omop_preview(resources, vocabulary, expected_vocabulary_version,
             expected_vocabulary_sha256, source_scope, provenance,
             fhir_version = "4.0.1", cdm_version = "5.4", strict = TRUE)
```

| Argument | What it accepts | Default |
|---|---|---|
| `resources` | Plain list, without names, of 1 to 1000 resources | Required |
| `vocabulary` | Result of `omop_vocabulary()` or `omop_synthetic_vocabulary()` | Required |
| `expected_vocabulary_version` | Version you expect, as text | Required |
| `expected_vocabulary_sha256` | Hash you expect: `sha256:` and 64 characters | Required |
| `source_scope` | Name of the source: starts with `demo-`, up to 64 characters | Required |
| `provenance` | List with `system`, `version` and `code`. It must exist in the vocabulary as `visit_type` if there are visits and as `measurement_type` if there are measurements | Required |
| `fhir_version` | Only `"4.0.1"` | `"4.0.1"` |
| `cdm_version` | Only `"5.4"` | `"5.4"` |
| `strict` | `TRUE` raises an error; `FALSE` returns the rejection | `TRUE` |

It **returns** a list:

| Element | If accepted | If rejected with `strict = FALSE` |
|---|---|---|
| `accepted` | `TRUE` | `FALSE` |
| `tables` | `PERSON`, `VISIT_OCCURRENCE` and `MEASUREMENT` | `NULL` |
| `identity` | Relation between source and new numbers | `NULL` |
| `ledger` | Ledger of decisions | Ledger; the last line explains the rejection |
| `manifest` | Summary and hashes | `NULL` |
| `scope` | Reminder of the scope | Absent |
| `reason` | Absent | Reason code |
| `remote_writes` | Inside `manifest`, `FALSE` | `FALSE` |

With `strict = TRUE`, the error is of class `fhircdm_error`. It carries `code`,
`index`, `resource_type` and `result`, which is the same rejected result.

### `omop_vocabulary()`

<!-- no-run -->
```r
omop_vocabulary(mapping, version, synthetic = FALSE)
```

| Argument | What it accepts | Default |
|---|---|---|
| `mapping` | `data.frame` of 1 to 1000 rows with eight exact columns, in order | Required |
| `version` | Text starting with `DEMO-` | Required |
| `synthetic` | Must be `TRUE`, to declare that the data are invented | `FALSE`, which is rejected |

The columns of `mapping`:

| Column | Content |
|---|---|
| `role` | `visit`, `measurement`, `unit`, `visit_type` or `measurement_type` |
| `source_system` | System of the code, under `https://example.invalid/` |
| `source_version` | Version `DEMO-...`; for units, empty text `""` |
| `source_code` | Code `DEMO-...` |
| `concept_id` | Fictitious number, not repeated, from 2,000,000,000 |
| `domain` | `Visit`, `Measurement`, `Unit` or `Type Concept`, according to `role` |
| `unit_system`, `unit_code` | Unit of a measurement. Otherwise, `NA` |

It **returns** an object with `version`, `sha256`, `synthetic`, `scope` and
`mapping`. The order of the rows does not change the hash:

```r
reversed <- omop_vocabulary(mapping[5:1, ], "DEMO-MAP-1", synthetic = TRUE)
identical(reversed$sha256, my_vocabulary$sha256)
#> [1] TRUE
```

### `omop_synthetic_vocabulary()`

It has no arguments. It returns an invented vocabulary of five rows, which
matches `omop_demo_resources()`:

```r
omop_synthetic_vocabulary()$mapping[, c("role", "source_code", "concept_id", "domain")]
#>               role  source_code concept_id       domain
#> 1 measurement_type DEMO-EXTRACT 2000000005 Type Concept
#> 2      measurement     DEMO-LAB 2000000002  Measurement
#> 3             unit    DEMO-UNIT 2000000003         Unit
#> 4       visit_type DEMO-EXTRACT 2000000004 Type Concept
#> 5            visit   DEMO-VISIT 2000000001        Visit
```

### `omop_demo_resources()`

It has no arguments. It returns a list with a fictitious `Patient`, `Encounter`
and `Observation`:

```r
vapply(omop_demo_resources(), function(x) paste(x$resourceType, x$id), "")
#> [1] "Patient DEMO-P"     "Encounter DEMO-V"   "Observation DEMO-M"
```

## How it works and its place in the family

```mermaid
flowchart LR
  A["Fictitious R4 resources"] --> B["Strict review"]
  V["Fictitious vocabulary with hash"] --> C["Conversion"]
  B -- "All correct" --> C
  B -- "One doubt" --> X["Rejection of the whole set"]
  C --> D["PERSON, VISIT_OCCURRENCE, MEASUREMENT"]
  C --> E["Identities, ledger and manifest"]
```

| Package | What it is for |
|---|---|
| [fhircore](https://github.com/f-slg/fhircore) | Shared version, identity and reference pieces |
| [fhirbuild](https://github.com/f-slg/fhirbuild) | Build FHIR resources from tables |
| [fhirviews](https://github.com/f-slg/fhirviews) | Turn FHIR resources into tables and query servers |
| [fhiretl](https://github.com/f-slg/fhiretl) | Load those tables into SQLite with provenance |
| [fhirstack](https://github.com/f-slg/fhirstack) | Check that the versions of the family are compatible |
| **fhircdm** | Synthetic preview of FHIR to OMOP |
| [fhirsafe](https://github.com/f-slg/fhirsafe) | Pseudonymize resources and measure re-identification risk |

`fhircdm` works on its own: it needs none of the others.

## Input and output formats

**Input.** A FHIR R4 resource as an R list. In JSON:

```json
{"resourceType": "Patient", "id": "DEMO-LUIS", "birthDate": "1990-07-15"}
```

**Output.** Three `data.frame`s. `VISIT_OCCURRENCE` and `MEASUREMENT` store
dates as `Date`. The `*_datetime` columns are **text**, so that the original
offset is not lost. Identifiers are integers.

**Ledger.** One row per decision, with these columns:

| Column | Content |
|---|---|
| `input_index` | Position of the resource in your list |
| `resource_type`, `source_id` | Source resource |
| `omop_table`, `omop_id` | Target row |
| `field` | Field it refers to |
| `status` | Result, according to the next table |
| `reason` | Reason |
| `source_system`, `source_version`, `source_value` | Original value |
| `target_concept_id` | Chosen concept |

| Status | Meaning |
|---|---|
| `mapped` | Converted |
| `retained` | Original value noted |
| `withheld` | Deliberately not passed to the table. For `gender` it always appears, even if the resource did not have it |
| `unknown` | There was no data and none was inferred |
| `deduplicated` | There were identical copies |
| `not_emitted` | It had been prepared, but there was a rejection |
| `rejected` | Reason for the rejection |

**Manifest.** It includes versions, counts, hashes of the vocabulary, the
source, the tables and the ledger, the provenance and three reminders:
`remote_writes = FALSE`, `clinical_validation = "not_performed"` and
`complete_cdm = FALSE`. The hashes detect differences. They are not a signature
and do not prove clinical equivalence.

## Common errors

The literal message is always the same and contains no data:

```r
error <- tryCatch(convert(with_decimal), fhircdm_error = identity)
conditionMessage(error)
#> [1] "Synthetic OMOP preview rejected; no tables emitted."
error$code
#> [1] "exact_r_integer_measurement_required"
c(error$index, error$resource_type)
#> [1] "4"           "Observation"
```

The useful part is `error$code`. Every code in these tables was really provoked
in order to write them.

**In the resources:**

| Code | Cause | Solution |
|---|---|---|
| `plain_bounded_resource_list_required` | Not a plain list, empty, or more than 1000 | Use `fromJSON(..., simplifyVector = FALSE)` and split into sets that keep all their links |
| `unsupported_resource_type` | Resource other than the three allowed | Remove it |
| `synthetic_id_required` | `id` without `DEMO-` | Use only invented data |
| `unsupported_or_missing_field` | A field is missing or there is an extra one | Compare with [the accepted fields](#which-fields-are-accepted) |
| `missing_or_invalid_birth_year`, `invalid_birth_month`, `invalid_birth_date` | Impossible or badly written birth date | Use `YYYY`, `YYYY-MM` or `YYYY-MM-DD` |
| `invalid_administrative_gender` | `gender` outside `male`, `female`, `other`, `unknown` | Correct or omit the field |
| `unsupported_encounter_status` | The visit is not `finished` | Leave out those that have not ended |
| `inconsistent_visit_period` | End before start, or a mix of date and date-time | Review the period |
| `overlapping_visit_periods` | Two visits of the person overlap | Review their dates |
| `unsupported_observation_status` | The result is not `final` | Leave out the rest |
| `ambiguous_observation_coding` | No coding or more than one | Leave exactly one |
| `synthetic_coding_required` | System, version or code that is not fictitious | Use `https://example.invalid/` and `DEMO-` |
| `explicit_full_date_or_utc_required` | Incomplete date or time without offset | Add `Z` or `-05:00` |
| `exact_r_integer_measurement_required` | The value has decimals or is of type `double` | Use an integer, such as `92L` |
| `explicit_synthetic_unit_required` | Unit that is not fictitious, or `unit` different from `code` | Make them equal |
| `measurement_unit_mismatch` | Unit different from the one in the vocabulary | Correct the unit or the vocabulary |
| `unmapped_or_ambiguous_concept` | The code or the provenance is not in the vocabulary | Add the missing row |
| `unsupported_reference` | Absolute or versioned reference, or to another type | Use `Patient/DEMO-...` |
| `dangling_patient_reference`, `dangling_encounter_reference` | The linked resource is not in the list | Include it |
| `encounter_patient_mismatch` | The visit and the measurement belong to different people | Correct the link |
| `event_before_full_birth_date` | Event before birth | Review the dates |
| `same_identity_content_conflict` | Two versions of the same record | Decide which one counts and leave one |

**In the arguments and the vocabulary:**

| Code | Cause | Solution |
|---|---|---|
| `invalid_strict_mode` | `strict` is neither `TRUE` nor `FALSE` | Correct it |
| `unsupported_version` | Another version of FHIR or OMOP | Use `4.0.1` and `5.4` |
| `synthetic_scope_required` | `source_scope` without `demo-` | For example, `demo-hospital` |
| `explicit_vocabulary_pin_required` | The vocabulary does not come from `omop_vocabulary()` or the hash is badly written | Create it again |
| `vocabulary_pin_mismatch` | The version or the hash does not match | Review what changed before accepting the new one |
| `synthetic_vocabulary_required` | `synthetic = TRUE` is missing or the version does not start with `DEMO-` | Add it |
| `invalid_vocabulary_shape` | Different columns or another order | Use the eight exact columns |
| `synthetic_custom_concept_ids_required` | Number out of range, or a text column of another type | Use 2,000,000,000 or more |
| `wrong_vocabulary_domain` | `domain` does not match `role` | See [the column table](#omop_vocabulary) |
| `synthetic_source_codes_required` | System or code that is not fictitious | Use `https://example.invalid/` and `DEMO-` |
| `source_version_contract` | Version on a unit, or missing elsewhere | Leave `""` only on units |
| `ambiguous_vocabulary` | Repeated key or `concept_id` | Remove the repeat |
| `invalid_measurement_unit_contract` | Measurement without a unit, or a unit on another type of row | Fill `unit_*` only on measurements |
| `unresolved_measurement_unit` | The unit of a measurement has no row of its own | Add the `unit` row |

The code contains three more internal checks that could not be provoked:
`surrogate_id_collision`, `internal_schema_mismatch` and
`internal_foreign_key_mismatch`. If you see one of the last two,
[report the problem](https://github.com/f-slg/fhircdm/issues).

## Frequently asked questions

**Can I remove the `DEMO-` restriction to use my data?** That is not planned.
Real vocabularies, validation and governance are missing. The restriction is
there to prevent that use.

**Are the `concept_id`s from OMOP?** No. They are invented numbers in the range
that OMOP reserves for local concepts. You will not find them in
[Athena](https://athena.ohdsi.org/).

**Can I load the tables into an OMOP database?** You should not. 36 tables are
missing, the concepts are false and the times are text.

**Does it read files or servers?** No. You read the JSON and give it a list.

**Does it write anything?** No. It only returns R objects.

**Why does it reject everything for a single error?** So that nobody uses an
incomplete set by accident without knowing it.

**Can I join two calls?** With care. Numbers do not clash within one call, but
nobody checks between calls. Overlaps between them are not detected either.

**What about PCORnet, Sentinel or i2b2?** They are not in this branch. See
[the adapter design](docs/CDM-ADAPTER-ROADMAP.md).

**What is `fhiromopflow`?** The former name of the package. The old classes are
kept as aliases.

## Security and privacy

- It does not use the network, download vocabularies or write files.
- The obligation to use `DEMO-` is a barrier against mistakes. It **does not
  detect disguised real data** or anonymize them.
- `identity` and `ledger` contain the original identifiers, and the ledger also
  contains dates and values.
- Surrogate numbers are calculated without a secret key. Anyone who knows the
  scope and the identifier can repeat them. **They are not safe pseudonyms.**
- The error message contains no data, but `error$result$ledger` does include
  identifiers and values.

The package does not guarantee anonymity, legal compliance or clinical
validity. Do not post real data in the issues.

## Known limits

- Three of 39 tables, none complete.
- At most 1000 resources per call.
- Only integers in measurements. No decimals, texts, comparators (`<`, `>`) or
  components.
- Only finished visits and final results. It does not handle corrections.
- No real vocabularies, no `OBSERVATION_PERIOD` and no visit detail.
- It does not run the OHDSI [Data Quality Dashboard](https://ohdsi.github.io/DataQualityDashboard/).
- It works with R objects that are already read. It does not see the original
  JSON text and cannot certify that it is faithful to it.
- It remembers nothing between calls and does not join people from different
  sources.
- Temporal consistency is limited to the rules described.

## Status, versions and evidence

| What | Status |
|---|---|
| This revision | 0.0.1.9000, in development |
| CRAN | Not published |
| Implemented target | OMOP CDM 5.4, three tables |
| Data used | Fictitious only |
| This document | Examples run with R 4.5.2 on Linux |
| Windows and macOS | Not checked; the GitHub workflows use Linux |

CI results, exact commits and the separate experiments (six OMOP tables and
PCORnet) are in **[docs/EVIDENCE.md](docs/EVIDENCE.md)**. The first version is
described in [docs/INITIAL-MVP-EVIDENCE.md](docs/INITIAL-MVP-EVIDENCE.md). That
evidence belongs to other revisions.

Changes are in [NEWS.md](NEWS.md).

## Development and contributing

From a copy of the repository, with `testthat` installed:

```sh
R CMD build .
R CMD check --no-manual fhircdm_0.0.1.9000.tar.gz
```

To report a problem or propose a change, open an
[issue](https://github.com/f-slg/fhircdm/issues) with an invented example and
the `code` of the error. Give each new rule one test of success and one of
rejection.

## How to cite

The repository has no `CITATION.cff` file. Give the version and the commit:

> Salas Guerrero, Ronald Fabricio. *fhircdm: Bounded Synthetic FHIR to Common
> Data Model Previews*. Version 0.0.1.9000. https://github.com/f-slg/fhircdm

## License and trademarks

Official [CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html), [FHIR-to-OMOP general mapping issues](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html), and [Vulcan coded mappings](https://hl7.org/fhir/uv/omop/en/codemappings.html) are reference material; no external vocabulary tables or IG content are included. Original package code is [MIT](LICENSE.md).

HL7® and FHIR® are registered trademarks of Health Level Seven International. Their use does not constitute endorsement by HL7.
