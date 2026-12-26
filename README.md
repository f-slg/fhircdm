# fhiromopflow (development)

Independent, synthetic-only R package for an offline preview from a deliberately restricted FHIR R4 data contract into three OMOP CDM 5.4 table shapes. This is an **independent project**, not the official Vulcan FHIR-to-OMOP IG, an HL7/OHDSI product or endorsement, or a CRAN release. The name is a working development name; relevant FHIR name/trademark permission remains a release prerequisite.

## Scope and example

The official [HL7 Vulcan FHIR-to-OMOP STU1 v2.0.0 implementation guide](https://hl7.org/fhir/uv/omop/en/index.html) is R5-based. This prototype intentionally accepts only a plain, bounded **R4 4.0.1** R list of explicitly synthetic resources and uses selected [OHDSI OMOP CDM 5.4 reference table definitions](https://ohdsi.github.io/CommonDataModel/cdm54.html). It does not implement the guide, all FHIR resources, full OMOP schema, standard terminology, observation periods, clinical or research validation, database writes or real data. Zero remote vocabulary fetches; no source records retained externally.

Install the verified development snapshot (not CRAN):

```r
remotes::install_github("f-slg/fhiromopflow", ref = "39690016dd69f0585a9307ac4c3a598504b225b5")
library(fhiromopflow)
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

## Verified development evidence

- [340 package checks](https://github.com/f-slg/fhiromopflow/actions/runs/52007515476) passed on the exact runtime revision, including provenance-bound fingerprints, deterministic ordering and refusal of events preceding a known full date of birth.
- [Independent synthetic family integration](https://github.com/f-slg/fhiromopflow/actions/runs/52008085763) used the strict fhirviews reader and optional fhiretl projection, independently checked fingerprints, and demonstrated deterministic replay, relational foreign keys and transaction rollback in a synthetic SQLite test harness. Database persistence is not an exported package feature or a validated OMOP database.
- The package is independent of the [five prepared FHIR source packages](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md). No CRAN submission or clinical certification.

## Roadmap
- Actual licensed caller-supplied standard vocabulary contract and reviewed crosswalk; separately governed mapping to real concepts, including domain/version/validity and terminology failure handling.
- Literal unique-key JSON with exact decimal lexical retention and explicit binary64 target caveats; version-aware correction/replay and persistent scoped identity registry.
- More OMOP target domains (Observation, Condition, Procedure, Drug, Specimen, Device), visit details and observation periods only with documented separate evidence.
- Expand beyond the pinned synthetic FHIR family integration; formal independent model/concept/domain/quality gates; DQD and OHDSI tooling checks against actual CDM only when an authorized environment and vocabulary are provided.
- Keep any real use off until security, ethics, data governance, naming permission and genuine clinical/research validation are complete.

Official [CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html), [FHIR-to-OMOP general mapping issues](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html), and [Vulcan coded mappings](https://hl7.org/fhir/uv/omop/en/codemappings.html) are reference material; no external vocabulary tables or IG content are included. Original package code is MIT.
