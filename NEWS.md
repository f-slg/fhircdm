# fhircdm 0.0.1.9000 (rename candidate)

* Accept one to nine fractional second digits in visits and measurements.
  Keep the written offset and trailing zeros. Compare visit times exactly
  even when the endpoints differ by a nanosecond.
* Point identity conflicts to the first changed record, skipping exact copies.
* Refuse duplicate or abbreviated dictionary fields and matrix columns.
* Refuse a visit when two UTC offsets give an end date before its start date.
* Large previews are faster: rows are bound once. Results and fingerprints do not change.

* Accept times with any UTC offset, such as +05:45. The date is the local day written in the source; order uses the instant.

* Rename the R package from the former development name fhiromopflow to fhircdm.
* Preserve all exported omop_* interfaces, canonical source/table/ledger and manifest contracts; retain former S3 classes as compatibility aliases.
* OMOP CDM 5.4 is the first bounded synthetic target. Additional target adapters are roadmap items, not implemented.
* Repository rename and any formal release are separate actions; no CRAN submission.

# Historical fhiromopflow 0.0.1.9000 (development candidate)

* Initial independent, synthetic-only R4-to-CDM5.4 PERSON/ VISIT_OCCURRENCE/
  MEASUREMENT shape preview and fail-closed mapping ledger.
* Explicit synthetic vocabulary mapping, scope, provenance and exact references;
  no real OMOP terminology, schema materialization, clinical validation or release.

* Bind caller provenance and selected Type Concepts to deterministic manifest v2
  table and normalized-ledger digests; reject events before exact birth dates.
