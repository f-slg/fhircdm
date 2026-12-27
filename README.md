# fhircdm (development)

Independent, synthetic-only R package for an offline preview from a deliberately restricted FHIR R4 data contract into three OMOP CDM 5.4 base table shapes; separate experimental five- and six-table preview APIs extend this bounded scope. This is an **independent project**, not the official Vulcan FHIR-to-OMOP IG, an HL7/OHDSI product or endorsement, or a CRAN release. Former development name: `fhiromopflow`. This candidate renames the R package; historic evidence and immutable source pins retain their original name. Relevant FHIR name/trademark permission remains a release prerequisite.

## Scope and example

The official [HL7 Vulcan FHIR-to-OMOP STU1 v2.0.0 implementation guide](https://hl7.org/fhir/uv/omop/en/index.html) is R5-based. This prototype intentionally accepts only a plain, bounded **R4 4.0.1** R list of explicitly synthetic resources and uses selected [OHDSI OMOP CDM 5.4 reference table definitions](https://ohdsi.github.io/CommonDataModel/cdm54.html). It does not implement the guide, all FHIR resources, full OMOP schema, standard terminology, observation periods, clinical or research validation, database writes or real data. Zero remote vocabulary fetches; no source records retained externally.

Install this rename candidate from the renamed repository (not CRAN). The branch is experimental; it is not a release.

```r
remotes::install_github("f-slg/fhircdm", ref = "experiment/fhircdm-six-table")
library(fhircdm)
v <- omop_synthetic_vocabulary()
provenance <- list(system="https://example.invalid/omop-preview/provenance",
                   version="DEMO-V1", code="DEMO-EXTRACT")
result <- omop_preview(omop_demo_resources(), v,
  expected_vocabulary_version = v$version,
  expected_vocabulary_sha256 = v$sha256,
  source_scope = "demo-example", provenance = provenance)
result$tables$PERSON
result$tables$VISIT_OCCURRENCE
result$tables$MEASUREMENT
result$identity
result$ledger
result$manifest
```

Fictional example results: one PERSON, one finished VISIT_OCCURRENCE and one final integer-valued MEASUREMENT. The vocabulary fixture uses custom-range test IDs explicitly marked nonstandard; these **are not real OMOP concept mappings**. Do not import these previews into an OMOP standard database or use for clinical/research conclusions. Even a structurally valid row is not OMOP vocabulary/semantic conformance.

| Target | Explicit synthetic source contract | Refusal / omissions |
|---|---|---|
| PERSON | Patient ID, birth year or valid partial/full DOB | Missing year, invalid dates, unknown fields refuse. Administrative gender retained as source ledger only, not mapped to biological sex; OMOP required unknown gender/race/ethnicity concept IDs use documented 0 sentinel. No fabricated date/time. |
| VISIT_OCCURRENCE | Finished Encounter, explicit start/end full dates or exact UTC seconds, exactly one versioned synthetic class mapping, same-scope local Patient, explicit caller-declared provenance Type Concept | Missing/reversed/mixed period, duplicate/conflicting sources, overlapping multi-day visits, external/versioned/unknown refs or unmapped class refuse. No inferred visits. |
| MEASUREMENT | Final Observation, single exact versioned synthetic coding, exact mapped Measurement role/domain and paired Unit concept, integer-valued R scalar, date/full UTC, local Patient, optional explicit same-patient Encounter, explicit caller provenance | Non-final/correction, ambiguity/unknown/unsupported code/unit, dataAbsentReason, other value types/comparator, decimals or assumed visit refuse. Date-only datetime NULL. No original JSON lexical precision claim. |

Source identity uses exact scope, R4 version, resource type and source ID, deterministic positive integer surrogate with collision refusal in the supplied snapshot. Identical canonical object repeats deduplicate; conflicting source objects for same key reject whole preview. Source codes, synthetic IDs, source system/version, unit and mapping metadata retained in ledger. No inference or cross-source/cross-call reconciliation. The manifest's object digest is over canonical accepted R objects; no claim of original source wire fidelity. Manifest v2 binds exact caller provenance coding and selected Type Concept IDs, ordered target tables and normalized mapping ledger (excluding input indices), and a manifest SHA-256 over its preceding fields. Duplicate count changes the ledger/manifest digests, but identical reordering does not. Hashes are deterministic for this serialization contract, not signatures or proof of clinical equivalence. Events earlier than a known full birth date reject; partial birth dates are never imputed or checked for this temporal rule. No broader temporal plausibility assessment. No partial result emitted when validation fails (`strict=FALSE` gives a rejection ledger).

## Historical verified development evidence (former package name)

- [340 package checks](https://github.com/f-slg/fhircdm/actions/runs/52007515476) passed on the exact runtime revision, including provenance-bound fingerprints, deterministic ordering and refusal of events preceding a known full date of birth.
- [Independent synthetic family integration](https://github.com/f-slg/fhircdm/actions/runs/52008085763) used the strict fhirviews reader and optional fhiretl projection, independently checked fingerprints, and demonstrated deterministic replay, relational foreign keys and transaction rollback in a synthetic SQLite test harness. Database persistence is not an exported package feature or a validated OMOP database.
- The package is independent of the [five prepared FHIR source packages](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md). No CRAN submission or clinical certification.

## CDM adapter roadmap
- Actual licensed caller-supplied standard vocabulary contract and reviewed crosswalk; separately governed mapping to real concepts, including domain/version/validity and terminology failure handling.
- Literal unique-key JSON with exact decimal lexical retention and explicit binary64 target caveats; version-aware correction/replay and persistent scoped identity registry.
- More OMOP target domains (Observation, Specimen, Device); deepen the existing synthetic Condition, Procedure and Drug coverage, visit details and observation periods only with documented separate evidence.
- Expand beyond the pinned synthetic FHIR family integration; formal independent model/concept/domain/quality gates; DQD and OHDSI tooling checks against actual CDM only when an authorized environment and vocabulary are provided.
- Keep any real use off until security, ethics, data governance, naming permission and genuine clinical/research validation are complete.

Official [CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html), [FHIR-to-OMOP general mapping issues](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html), and [Vulcan coded mappings](https://hl7.org/fhir/uv/omop/en/codemappings.html) are reference material; no external vocabulary tables or IG content are included. Original package code is MIT.

## Separate five-table synthetic event preview (experimental 0.0.2.9000)

This isolated development branch adds a separately named API and versioned
manifest. The three-table `omop_preview()` and original vocabulary remain
unchanged. The additional two CDM 5.4 shapes are CONDITION_OCCURRENCE and
PROCEDURE_OCCURRENCE. No MedicationRequest-to-exposure inference, no real
concept mappings, no complete CDM, no database writes or clinical claims.

```r
library(fhircdm)
v <- omop_synthetic_event_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1",code="DEMO-EXTRACT")
x <- omop_preview_events(omop_event_demo_resources(),v,v$version,v$sha256,
                         "demo-events",p)
x$tables$CONDITION_OCCURRENCE
x$tables$PROCEDURE_OCCURRENCE
```

| New resource | Narrow gate | Explicitly not inferred |
|---|---|---|
| Condition | Active clinical status and confirmed verification (exact R4 code systems), one versioned toy Condition coding, explicit onsetDateTime full date/exact UTC, exact local Patient and optional same-patient Encounter. | No onset from recorded date, resolution, diagnostic position, or provisional/refuted/entered-in-error event. |
| Procedure | Completed status only, one versioned toy Procedure coding, explicit performedDateTime full date/exact UTC, exact local Patient and optional same-patient Encounter with performed date/time in visit. | No performedPeriod/other choices, non-realized events, duration or quantity. |

Source status is retained separately in the ledger, never conflated with CDM
condition status (diagnostic position). Event before the earliest possible
known birth date is refused; active condition onset may predate its explicit
encounter. Exact duplicate objects deduplicate; conflicting same IDs and
wrong-domain mappings reject the entire five-table preview, including otherwise
valid base rows. Distinct same-day event IDs stay distinct. All source objects,
scoped identities, dictionary pins, provenance, five ordered table outputs
and normalized status ledger are bound in the new manifest. No original JSON
wire retention or full FHIR field/clinical conformance claim. See
[OHDSI CDM5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html) and
[HL7 Vulcan STU1 R5 status/intent guidance](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html);
the R4 subset is deliberately narrower.

## Separate six-table candidate: actual synthetic medication administration

`omop_preview_drugs()` adds DRUG_EXPOSURE without changing the previous
three- or five-table APIs. This is **not** a general drug exposure mapping.
Only completed R4 MedicationAdministration with explicit effectivePeriod
(start/end UTC seconds), single toy countable fixed-dose product, exact positive
R integer dose count, matching dictionary unit and full birth date; an optional
local Encounter must be the same patient and enclose the reported interval.
No MedicationRequest, MedicationStatement, MedicationDispense, actually not-done
or stopped events, no effectiveDateTime inference, no medication references,
route, strength or unit conversion. Required start/end describe the recorded
administration interval only, not pharmacokinetics or duration of treatment.
No invented days supply, refills, provider, stop reason or clinical facts.
Unknown fields and ambiguous codes are refused. Output remains an offline
bounded synthetic preview; all six tables, scoped identities, exact source object
set, nested vocabulary and provenance, target/ledger and prior five-table
manifest are fingerprinted separately. No original JSON wire claim.

```r
library(fhircdm)
v <- omop_synthetic_drug_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1",code="DEMO-EXTRACT")
r <- omop_preview_drugs(omop_drug_demo_resources(),v,v$version,v$sha256,
                        "demo-drug-example",p)
r$tables$DRUG_EXPOSURE
```

Reference definitions: [FHIR R4 MedicationAdministration](https://hl7.org/fhir/R4/medicationadministration.html),
[OMOP CDM 5.4 DRUG_EXPOSURE](https://ohdsi.github.io/CommonDataModel/cdm54.html#drug_exposure)
and [Vulcan STU1 R5 mapping principles](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html).
The published guide's MedicationMapV4 maps MedicationStatement, not this
MedicationAdministration subset. The toy dictionary contract only models exact
counts of an explicitly identified fixed-dose product (no strength conversion,
fractional dose or real OMOP vocabulary). The 23-column DRUG_EXPOSURE shape
follows official OHDSI CommonDataModel v5.4.3 field-level and DuckDB DDL at
`746a15e0fb36a95ba6cc0993737f1273bbad92f2`. This does not establish
clinical correctness, real drug concept mappings, DQD or full CDM conformance.


Historical six-table evidence under former name: [1106 assertions](https://github.com/f-slg/fhircdm/actions/runs/52019222823), [independent SQLite file-backed relational gate](https://github.com/f-slg/fhircdm/actions/runs/52022874490). These exact old runtime results are not tests of the new renamed source.

## Multi-CDM direction (experimental)

`fhircdm` is intended as a CDM-oriented package, with an explicitly versioned OMOP adapter first. Shared orchestration may carry exact FHIR source version, immutable source scope/identity, target adapter ID/version, vocabulary pin, provenance, typed tables, transformation loss ledger and manifest. Every target must define its own required fields, coding/dates, permissible meanings, identity and replay contract, and independent schema/relational/semantic tests. No universal one-to-one crosswalk or silent fallback. An unsupported target must be refused, not represented as a supported engine.

| Target | Status in this candidate |
|---|---|
| OMOP CDM 5.4 | Bounded synthetic six-table preview; reviewed shape subset, not complete CDM or real terminology. |
| [PCORnet CDM](https://pcornet.org/data/common-data-model/) | Separate narrow PCORnet CDM 7.0 DEMOGRAPHIC table preview, no full conformance. |
| [Sentinel CDM](https://www.sentinelinitiative.org/methods-data-tools/sentinel-common-data-model/sentinel-common-data-model) | Planned independent adapter; not implemented or tested. |
| [i2b2 research warehouse](https://i2b2.org/) | Candidate future ontology/fact adapter; not implemented or tested. |

The exported `omop_*` function names and manifest contracts are preserved. New `fhircdm_*` error/vocabulary classes have former `fhiromopflow_*` aliases so existing class checks and pinned synthetic dictionaries remain compatible. The earlier rename candidate did not add model support; this branch adds a separate adapter without changing the OMOP contracts. See [adapter design](docs/CDM-ADAPTER-ROADMAP.md).

## PCORnet CDM v7.0: synthetic demographic preview

The [official May 1, 2025 PCORnet specification](https://pcornet.org/data/common-data-model/) provides the exact 24 DEMOGRAPHIC fields and the local pseudonymous PATID contract. The experimental adapter uses an explicit caller crosswalk and never derives birth-assigned sex, current gender identity, ethnicity, race, preferred language or biological specimens from administrative FHIR attributes. Full dates only; partial dates remain missing. Scope is a toy namespace and does not prove that data are de-identified. No raw IDs, crosswalk or raw source values returned. No complete PCORnet data mart, external vocabulary, database write API or clinical claim. See [source pins and limitations](docs/PCORNET-V70-DEMOGRAPHIC.md).

```r
library(fhircdm)
s <- pcornet_schema()
r <- list(list(resourceType="Patient", id="DEMO-A",
               birthDate="2000-02-29", gender="female"))
crosswalk <- data.frame(source_scope="demo-hospital", source_id="DEMO-A",
                        PATID="PX-0123456789ABCDEF")
p <- pcornet_preview_demographic(r, crosswalk, "demo-hospital",
                                 s$sheet_sha256, synthetic=TRUE)
p$tables$DEMOGRAPHIC
p$ledger
p$manifest
```
