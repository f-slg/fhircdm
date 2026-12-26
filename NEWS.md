# fhiromopflow 0.0.2.9000 (experimental branch)

* Separate synthetic Condition/Procedure event preview API, explicit status and dates, five-table manifest. Original three-table API retained unchanged.

# fhiromopflow 0.0.1.9000 (development candidate)

* Initial independent, synthetic-only R4-to-CDM5.4 PERSON/ VISIT_OCCURRENCE/
  MEASUREMENT shape preview and fail-closed mapping ledger.
* Explicit synthetic vocabulary mapping, scope, provenance and exact references;
  no real OMOP terminology, schema materialization, clinical validation or release.

* Bind caller provenance and selected Type Concepts to deterministic manifest v2
  table and normalized-ledger digests; reject events before exact birth dates.
