# fhircdm 0.1.0

* Prepared first source candidate; not submitted or released on CRAN.
* Includes the separate three-, five- and six-table, explicitly synthetic-only OMOP CDM 5.4 preview interfaces. No real terminology or research-ready output.
* Adds the six-table DRUG_EXPOSURE preview for completed actual MedicationAdministration with explicit interval and count; no inference from medication orders or dispensing.
* Preserve the existing exported omop_* interfaces, exact manifest contracts and former class aliases. Other CDM adapters are not implemented.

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
