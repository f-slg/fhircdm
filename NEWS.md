# fhircdm 0.0.4.9000 (experimental PCORnet branch)

* Adds an independent PCORnet CDM 7.0 DEMOGRAPHIC preview for fictional
  Patient input only, explicit local pseudonym crosswalk, no demographic
  inference, exact schema metadata and redacted ledger. All OMOP APIs unchanged.
* No clinical or full PCORnet conformance/release claim.

# fhircdm 0.0.3.9000 (rename candidate)

* Rename the R package from the former development name fhiromopflow to fhircdm.
* Preserve all exported omop_* interfaces, canonical source/table/ledger and manifest contracts; retain former S3 classes as compatibility aliases.
* OMOP CDM 5.4 is the first bounded synthetic target. Additional target adapters are roadmap items, not implemented.
* Repository rename and any formal release are separate actions; no CRAN submission.

# Historical fhiromopflow 0.0.2.9000 (experimental branch)

* Separate synthetic Condition/Procedure event preview API, explicit status and dates, five-table manifest. Original three-table API retained unchanged.

# Historical fhiromopflow 0.0.1.9000 (development candidate)

* Initial independent, synthetic-only R4-to-CDM5.4 PERSON/ VISIT_OCCURRENCE/
  MEASUREMENT shape preview and fail-closed mapping ledger.
* Explicit synthetic vocabulary mapping, scope, provenance and exact references;
  no real OMOP terminology, schema materialization, clinical validation or release.

* Bind caller provenance and selected Type Concepts to deterministic manifest v2
  table and normalized-ledger digests; reject events before exact birth dates.
