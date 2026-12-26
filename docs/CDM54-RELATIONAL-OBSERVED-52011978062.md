# Independent observed CDM5.4.3 five-table relational gate

[CI 52011978062](https://github.com/f-slg/fhiromopflow/actions/runs/52011978062), job 160816244189, success. Exact QA source `baec8c75ca4b35d0dab522cd522a0d16acb1897e` from unchanged five-table runtime `67a122f9753efb798089138c65e3c6e3570b196f`, 0.0.2.9000. Only QA script and workflow added; no runtime, main, frozen five-package source, release or CRAN changes.

## Pinned official schema sources

[OHDSI CommonDataModel v5.4.3](https://github.com/OHDSI/CommonDataModel/releases/tag/v5.4.3), exact commit `746a15e0fb36a95ba6cc0993737f1273bbad92f2`. Upstream DESCRIPTION declares Apache License 2.0. These are public schema sources, not clinical vocabulary. They were downloaded before isolation and checked against pinned Git blob hashes, not redistributed or bundled:

| File | Git blob SHA1 | Observed SHA256 |
|---|---|---|
| [Field-level metadata CSV](https://github.com/OHDSI/CommonDataModel/blob/746a15e0fb36a95ba6cc0993737f1273bbad92f2/inst/csv/OMOP_CDMv5.4_Field_Level.csv) | `fdec16107fba2a45c3ec360ef84c0d837a43998b` | `2b763c7a2aeb309372c1564350939551531318e2078fd4443e03b2741e79b77c` |
| [Official DuckDB DDL](https://github.com/OHDSI/CommonDataModel/blob/746a15e0fb36a95ba6cc0993737f1273bbad92f2/inst/ddl/5.4/duckdb/OMOPCDM_duckdb_5.4_ddl.sql) | `f3a079baeea960efffa1288f3c391da9b225369d` | `40257d6a4fbb34adb080539f1aec323be24942df57937714f804f4219883920b` |

The gate parses all five table definitions from official DDL and independently compares exact column order/name, datatype (normalized TIMESTAMP→datetime and NUMERIC→float), and required flag against CSV metadata. Then compares actual preview table shapes/required values/R types and creates a stricter local SQLite subset derived from metadata; **does not execute the complete official DDL or instantiate a complete CDM**. Test-only toy concept registry is not the OHDSI standard CONCEPT table. No vocabulary download, DQD execution, research readiness or clinical conformance claim.

## Observed results

| Table | Columns matched | Required flags matched | Synthetic rows |
|---|---:|---:|---:|
| PERSON | 18 | 5 | 2 |
| VISIT_OCCURRENCE | 17 | 6 | 1 |
| MEASUREMENT | 23 | 5 | 1 |
| CONDITION_OCCURRENCE | 16 | 5 | 1 |
| PROCEDURE_OCCURRENCE | 16 | 5 | 1 |
| Total | **90** | **26** | **6** |

SQLite subset: 8 metadata-declared within-subset FKs; 27 lab-only concept FKs to the test registry, 11 unavailable external FKs explicitly NULL, 3 additional composite same-patient/visit constraints and typed/date/length checks. All PKs, required flags, column sequence and round-trip values passed. Transaction stores six rows, six scoped identity records and three explicit status ledger records with exact manifest, source, identity, vocabulary, target and normalized ledger hashes. Foreign key check returns no violations. Condition active/confirmed and Procedure completed, actual values and non-inferred quantity/end remain distinct. Original three-table API outputs unchanged.

Reordering reproduces hashes/manifest, replay returns unchanged in the test harness. Same input/scope and pinned dictionary with different explicit provenance selects different Type Concepts and generates a different manifest and target fingerprint; local same-scope reload is refused, leaving committed state unchanged. This is a QA transaction harness, not a persistence API shipped in the package.

10 independent negative transactions first inserted a valid new marker, then failed; all fully rolled back to the exact previous database state: duplicate primary key, orphan Person, wrong-patient Visit, required date NULL, invalid date, invalid datetime, invalid SQLite storage type, unregistered toy concept, absent provider table column and source-value byte length. Refuted Condition rejected at transformation stage with no tables or database mutation. All data fictitious. Build/install/relational gate ran unprivileged under verified distinct network namespace, loopback only, no IPv4/IPv6 routes.

No official complete schema, standard concept/vocabulary validity, clinical data quality, persistence runtime or production certification implied. The unchanged runtime's previous [690-test build/check](https://github.com/f-slg/fhiromopflow/actions/runs/52011265149) remains separate.
