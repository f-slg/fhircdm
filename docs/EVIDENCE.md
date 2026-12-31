# fhircdm: technical evidence and history

[Back to the README](../README.md) · [Español](EVIDENCIA.md) · [First version (MVP)](INITIAL-MVP-EVIDENCE.md)

> **Read this first.** This page keeps, in full, the README as it stood on 30 December 2026. It
> mixes the three-table prototype with separate experiments on other commits. **The six-table OMOP
> candidate and the PCORnet candidate are not in this branch**, so `omop_preview_drugs()`,
> `pcornet_schema()` and similar functions do not exist here. "Main" and the assertion counts refer
> to the commits cited, not to this revision. The code on this page was not run again when it was
> moved.

**Separate development evidence (not on main):** a bounded PCORnet CDM 7.0 DEMOGRAPHIC preview against 24 official columns passed 61 new tests and R CMD check. [Exact candidate and scope](https://github.com/f-slg/fhircdm/blob/6a6afcf936efbb2be2a1ef34db476c416e26bfb4/docs/PCORNET-V70-DEMOGRAPHIC.md) · [CI](https://github.com/f-slg/fhircdm/actions/runs/52030664230). OMOP 5.4 remains the only implemented adapter on main. No full PCORnet conformance.

Independent, synthetic-only R package for an offline preview from a deliberately restricted HL7® FHIR® R4 data contract into three OMOP CDM 5.4 table shapes. This is an **independent project**, not the official Vulcan FHIR-to-OMOP IG, an HL7/OHDSI product or endorsement, or a CRAN release. Former development name: `fhiromopflow`. The package has been renamed; historic evidence and immutable source pins retain their original context. Relevant FHIR name/trademark permission remains a release prerequisite.

## Scope and example

The official [HL7 Vulcan FHIR-to-OMOP STU1 v2.0.0 implementation guide](https://hl7.org/fhir/uv/omop/en/index.html) is R5-based. This prototype intentionally accepts only a plain, bounded **R4 4.0.1** R list of explicitly synthetic resources and uses selected [OHDSI OMOP CDM 5.4 reference table definitions](https://ohdsi.github.io/CommonDataModel/cdm54.html). It does not implement the guide, all FHIR resources, full OMOP schema, standard terminology, observation periods, clinical or research validation, database writes or real data. Zero remote vocabulary fetches; no source records retained externally.

Install the exact verified renamed development revision (not CRAN). This is not a release. [Rename compatibility CI](https://github.com/f-slg/fhircdm/actions/runs/52030059329): 340 assertions and R CMD check with zero errors, warnings or notes.

```r
remotes::install_github("f-slg/fhircdm", ref = "52a6d2ef03e44245c74f479b1035c68e5a531dce")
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
| VISIT_OCCURRENCE | Finished Encounter, explicit start/end full dates or date-times with an explicit UTC offset, exactly one versioned synthetic class mapping, same-scope local Patient, explicit caller-declared provenance Type Concept | Missing/reversed/mixed period, duplicate/conflicting sources, end day before start day, overlapping multi-day visits, external/versioned/unknown refs or unmapped class refuse. No inferred visits. |
| MEASUREMENT | Final Observation, single exact versioned synthetic coding, exact mapped Measurement role/domain and paired Unit concept, integer-valued R scalar, full date or date-time with an explicit UTC offset, local Patient, optional explicit same-patient Encounter, explicit caller provenance | Non-final/correction, ambiguity/unknown/unsupported code/unit, dataAbsentReason, other value types/comparator, decimals or assumed visit refuse. Date-only datetime NULL. No original JSON lexical precision claim. |

The current development code keeps the original offset and up to nine digits
after the seconds in visits and measurements. It compares the seconds and
nanoseconds separately. This rejects even a one-nanosecond reversal while
preserving trailing zeros and the local date. Leap seconds and longer
fractions fall outside this preview.

Source identity uses exact scope, R4 version, resource type and source ID, deterministic positive integer surrogate with collision refusal in the supplied snapshot. Identical canonical object repeats deduplicate; conflicting source objects for same key reject whole preview. Source codes, synthetic IDs, source system/version, unit and mapping metadata retained in ledger. No inference or cross-source/cross-call reconciliation. The manifest's object digest is over canonical accepted R objects; no claim of original source wire fidelity. Manifest v2 binds exact caller provenance coding and selected Type Concept IDs, ordered target tables and normalized mapping ledger (excluding input indices), and a manifest SHA-256 over its preceding fields. Duplicate count changes the ledger/manifest digests, but identical reordering does not. Hashes are deterministic for this serialization contract, not signatures or proof of clinical equivalence. Events earlier than a known full birth date reject; partial birth dates are never imputed or checked for this temporal rule. No broader temporal plausibility assessment. No partial result emitted when validation fails (`strict=FALSE` gives a rejection ledger).

## Historical verified development evidence (former package name)

- [340 package checks](https://github.com/f-slg/fhircdm/actions/runs/52007515476) passed on the exact runtime revision, including provenance-bound fingerprints, deterministic ordering and refusal of events preceding a known full date of birth.
- [Independent synthetic family integration](https://github.com/f-slg/fhircdm/actions/runs/52008085763) used the strict fhirviews reader and optional fhiretl projection, independently checked fingerprints, and demonstrated deterministic replay, relational foreign keys and transaction rollback in a synthetic SQLite test harness. Database persistence is not an exported package feature or a validated OMOP database.
- The package is independent of the [five prepared FHIR source packages](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md). No CRAN submission or clinical certification.

## Exact experimental candidates (separate from main)

The default branch remains the three-table OMOP prototype. The following are independent development source pins, not merged capabilities or releases. Both retain the original `omop_*` exports and historic class compatibility; use a separate R library/process per version.

| Candidate | Exact source and evidence | Bounded capabilities |
|---|---|---|
| Main renamed prototype | [`52a6d2e`](https://github.com/f-slg/fhircdm/tree/52a6d2ef03e44245c74f479b1035c68e5a531dce) · [CI 52030059329](https://github.com/f-slg/fhircdm/actions/runs/52030059329) | Three OMOP shapes, 340 assertions. |
| Six-table OMOP candidate 0.0.3.9000 | [`26580cd`](https://github.com/f-slg/fhircdm/tree/26580cdb901b7dd0202eab2d31550e70a3788236) · [CI 52030065349](https://github.com/f-slg/fhircdm/actions/runs/52030065349) | 1106 assertions and source check OK; exact compatibility of historical and renamed three-, five- and six-table interfaces. |
| PCORnet candidate 0.0.4.9000 | [`0a66fa6`](https://github.com/f-slg/fhircdm/tree/0a66fa65e572ab217c4df029e418a324745a6df1) · [CI 52030664230](https://github.com/f-slg/fhircdm/actions/runs/52030664230) · [Detailed proof](https://github.com/f-slg/fhircdm/blob/6a6afcf936efbb2be2a1ef34db476c416e26bfb4/docs/PCORNET-V70-DEMOGRAPHIC.md) | Existing OMOP six-table candidate preserved; separate 24-column DEMOGRAPHIC preview, 61 new expectations, R CMD check 0 errors/warnings/notes. |

### OMOP CDM 5.4: separate six-table candidate

```r
# Isolated R library, experimental source, not CRAN
remotes::install_github("f-slg/fhircdm", ref = "26580cdb901b7dd0202eab2d31550e70a3788236")
library(fhircdm)
v <- omop_synthetic_drug_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1",code="DEMO-EXTRACT")
x <- omop_preview_drugs(omop_drug_demo_resources(), v, v$version, v$sha256,
                        "demo-drug-example", p)
names(x$tables)
x$tables$DRUG_EXPOSURE
x$ledger
x$manifest
```

| Additional target | Narrow actual-source gate |
|---|---|
| CONDITION_OCCURRENCE | Active, confirmed R4 Condition; explicit full-date or exact UTC onset, single versioned synthetic concept and explicit same-patient local context. No inferred diagnosis or resolution. |
| PROCEDURE_OCCURRENCE | Completed Procedure, explicit performedDateTime, exact scoped local patient/optional encounter and toy vocabulary. No inferred quantity, duration or non-realized event. |
| DRUG_EXPOSURE | Completed MedicationAdministration, explicit UTC start/end period and one exact positive integer fixed-dose toy product count with matching unit. No prescription-to-exposure inference, conversion, days supply, refills, route, dose strength or real drug concepts. |

The target is CDM **5.4**; a later OMOP release requires a separate migration and validation. Toy concept IDs are not standardized vocabulary concepts. No actual OMOP database load or DQD result.

### PCORnet CDM v7.0: separate DEMOGRAPHIC prototype

[Official version 7.0 specification](https://pcornet.org/data/common-data-model/), revision 1 May 2025 (CC BY 4.0 specification with separate third-party IP terms). Exact observed public PDF SHA256 `792c3c675d5ae02a5ca26948f01c4e2143d104daaa796e1fc4d86a38484ac8f8`, workbook SHA256 `5cd5994efce9576d9cc049bc0d83c6423f79b9e6bdbf6b65771e360020f3477b`. Observed document bytes, not publisher signatures. All 24 field names/order/types, PATID primary key, unique/non-null constraints and NI membership in six selected categorical fields were replayed against official worksheet metadata; no external vocabulary is bundled.

```r
# Isolated development library; not interchangeable with main
remotes::install_github("f-slg/fhircdm", ref = "0a66fa65e572ab217c4df029e418a324745a6df1")
library(fhircdm)
s <- pcornet_schema("7.0")
resources <- list(list(resourceType = "Patient", id = "DEMO-A",
                       birthDate = "2000-02-29", gender = "female"))
crosswalk <- data.frame(source_scope = "demo-hospital", source_id = "DEMO-A",
                        PATID = "PX-0123456789ABCDEF")
x <- pcornet_preview_demographic(resources, crosswalk, "demo-hospital",
         expected_sheet_sha256 = s$sheet_sha256, synthetic = TRUE)
x$tables$DEMOGRAPHIC
x$ledger
x$manifest
```

- Caller-provided scoped pseudoidentifier only, duplicate keys/cross-scope ambiguity refused. No original source IDs or crosswalk returned. Scope is synthetic, not actual de-identification or durable cross-call identity registry.
- Exact full birth date retained; partial dates typed missing, no imputation. FHIR administrative gender is not sex assigned at birth or current identity. Race, ethnicity, orientation, language and biobank not inferred. Six selected categorical fields use official missing-information indicator; language and other unproven optional fields blank. No invented RAW values or clinical semantics.
- Unit tests included redacted failures, deterministic replay, two fictional hospital scopes with overlapping IDs, date validation and local SQLite primary key/NULL/date round-trip. No exported database write API, research validity or complete PCORnet data mart claim.

### Independent canonical six-project integration

[CI 52031657764](https://github.com/f-slg/fhirstack/blob/73822a6be6e7a4b105c7e419ef3f144c3c7cb3c9/benchmarks/SIX-PROJECT-FHIRCDM-CONSOLIDATION-OBSERVED.md) tested two isolated installations of the exact six development projects: fhirviews 8c5f, fhircore 429a, fhirbuild 7e722, fhiretl 1fc, fhirstack 49a8 and either fhircdm 26580 or 0a66. Both lanes constructed a seven-resource fictional R4 graph, nine known references, strict wire replay and two-row SQLite Patient projection with negative controls; six OMOP table shapes yielded seven records (2 PERSON + 1 per other table), with exact local FK and manifest checks. Lane B separately exercised a 2 × 24 PCORnet DEMOGRAPHIC preview, exact same-input replay, partial date missing and cross-scope/error boundaries. No legacy package namespace installed. This is a separate bounded family regression; neither the stable five-package freeze nor an all-model, production or research-ready CDM validation is replaced. No CRAN submission.

## CDM adapter roadmap
- Actual licensed caller-supplied standard vocabulary contract and reviewed crosswalk; separately governed mapping to real concepts, including domain/version/validity and terminology failure handling.
- Literal unique-key JSON with exact decimal lexical retention and explicit binary64 target caveats; version-aware correction/replay and persistent scoped identity registry.
- More OMOP target domains (Observation, Condition, Procedure, Drug, Specimen, Device), visit details and observation periods only with documented separate evidence.
- Expand beyond the pinned synthetic FHIR family integration; formal independent model/concept/domain/quality gates; DQD and OHDSI tooling checks against actual CDM only when an authorized environment and vocabulary are provided.
- Keep any real use off until security, ethics, data governance, naming permission and genuine clinical/research validation are complete.

Official [CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html), [FHIR-to-OMOP general mapping issues](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html), and [Vulcan coded mappings](https://hl7.org/fhir/uv/omop/en/codemappings.html) are reference material; no external vocabulary tables or IG content are included. Original package code is MIT.

## Multi-CDM direction (main versus independent experimental branches)

`fhircdm` is intended as a CDM-oriented package, with an explicitly versioned OMOP adapter first. Shared orchestration may carry exact FHIR source version, immutable source scope/identity, target adapter ID/version, vocabulary pin, provenance, typed tables, transformation loss ledger and manifest. Every target must define its own required fields, coding/dates, permissible meanings, identity and replay contract, and independent schema/relational/semantic tests. No universal one-to-one crosswalk or silent fallback. An unsupported target must be refused, not represented as a supported engine.

| Target | Status in this candidate |
|---|---|
| OMOP CDM 5.4 | Bounded synthetic three-table preview; reviewed shape subset, not complete CDM or real terminology. |
| [PCORnet CDM](https://pcornet.org/data/common-data-model/) | Not in main. Separate experiment 0.0.4.9000: bounded PCORnet 7.0 DEMOGRAPHIC verified as described above. |
| [Sentinel CDM](https://www.sentinelinitiative.org/methods-data-tools/sentinel-common-data-model/sentinel-common-data-model) | Planned independent adapter; not implemented or tested. |
| [i2b2 research warehouse](https://i2b2.org/) | Candidate future ontology/fact adapter; not implemented or tested. |

The exported `omop_*` function names and manifest contracts are preserved. New `fhircdm_*` error/vocabulary classes have former `fhiromopflow_*` aliases so existing class checks and pinned synthetic dictionaries remain compatible. The rename alone did not add model support or change the source hashes; the separate experimental adapter is distinct from main. See [adapter design](CDM-ADAPTER-ROADMAP.md).

HL7® and FHIR® are registered trademarks of Health Level Seven International. Their use does not constitute endorsement by HL7.
