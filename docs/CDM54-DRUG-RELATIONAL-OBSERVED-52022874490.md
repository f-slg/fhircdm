# Independent six-table SQLite relational subset — observed 52022874490

**PASS**, [run 52022874490](https://github.com/f-slg/fhiromopflow/actions/runs/52022874490), job160851069100; tested QA-only commit `cc6328cbe2ad55189bf43469d601f8531a94b8b9` based on exact developer candidate `70b9ad548009a273655557c5a59cdcc12c16075d`, version 0.0.3.9000. Ordinary source build/install, syntax parsed before build, verified no-egress unprivileged network namespace, no runtime code changes. No real health data, licensed terminology, database services or external validation. First [52022322153](https://github.com/f-slg/fhiromopflow/actions/runs/52022322153) pre-test official DDL download returned HTTP503; [52022598039](https://github.com/f-slg/fhiromopflow/actions/runs/52022598039) verified exact schema blobs and isolation, stopped before build at two malformed QA-script literals. The authorized narrow correction changed only the two quotes, not package code or controls.

## Exact official schema evidence and independent actual R output

OHDSI [CommonDataModel v5.4.3](https://github.com/OHDSI/CommonDataModel/releases/tag/v5.4.3) commit `746a15e0fb36a95ba6cc0993737f1273bbad92f2`, exact immutable field-level CSV Git blob `fdec16107fba2a45c3ec360ef84c0d837a43998b` and DuckDB DDL Git blob `f3a079baeea960efffa1288f3c391da9b225369d`. Verified with git hash-object before isolation; computed SHA256 logged. No vocabularies or metadata redistributed.

Compared official field metadata with independently parsed official DuckDB DDL, mapping TIMESTAMP→datetime, NUMERIC→float, TEXT→varchar(max). Verified field names/order, types and required flags. Actual R preview matches names, type mapping and nonmissing required values of all 6 shapes. Exact prior 3/5 API outputs and earlier five-table manifest preserved.

| Table | Columns | Required | Synthetic rows |
|---|---:|---:|---:|
| PERSON |18|5|2|
| VISIT_OCCURRENCE |17|6|1|
| MEASUREMENT |23|5|1|
| CONDITION_OCCURRENCE |16|5|1|
| PROCEDURE_OCCURRENCE |16|5|1|
| DRUG_EXPOSURE |23|6|2|
| Total |113|32|8|

Previous [five-table gate](https://github.com/f-slg/fhiromopflow/blob/bf0463aef0f19e141a578131b731ec1d9f9338b1/docs/CDM54-RELATIONAL-OBSERVED-52011978062.md) verified 90 columns/26 required; this extends the same approach with 23/6. Actual temporary file-backed SQLite tables built from metadata, explicitly dialect-neutral subset, not running full official DDL. Checked SQLite PRAGMA table_info flags and primary keys. Ten within-six FK constraints, 31 concept FKs to a lab-only toy registry (not standard CONCEPT), 13 missing optional external FK fields forced NULL, four additional same-patient composite visit constraints. Additional narrow drug CHECKs enforce exact positive integral unit count, explicit ordered UTC endpoints and date/verbati​m agreement, no inferred day supply/refills/route, valid toy drug/type role IDs. Such additional checks are lab contract, not general CDM5.4 requirements.

## Actual relational transaction and persistence proof

One accepted preview inserted eight rows, eight identity rows, five status-ledger rows and scope/manifest/source/target/vocabulary/ledger fingerprints in a transaction. Two distinct same-day completed synthetic drug administrations with exact counts 1 and 2; UTC start and verbatim end preserved, days supply/refills/route NULL. Exact DB roundtrip comparison, actual file close/reopen parity, foreign keys checked empty. Reordered R source still yields identical manifest/tables/identity, stored replay unchanged; second explicit provenance tuple with same input and dictionary shifts selected role IDs, target and manifest hashes, refused at the same scope. This harness provides local persistence proof only, not package ingestion API or general identity registry.

23 actual rollback probes: each transaction inserts a valid marker, then deliberately invalid data; actual error class/message matched, complete prior database snapshot unchanged, FK check empty. Ten inherited probes (duplicate PK, orphan person, wrong-patient visit, required null, impossible date, invalid time, wrong type, unknown toy concept, absent provider, excessive source length) plus 13 drug-specific probes: duplicate PK; orphan patient; wrong-patient visit; missing mandatory end; impossible end date; invalid end time; reversed period; conflicting verbatim end; zero/fractional count; wrong concept domain; unknown type concept; invented days supply. A not-done R administration refused without returning tables and left persisted snapshot unchanged. Temporary database removed after test, no data/artefact released.

## Scope limitations

Six selected CDM shapes and exact synthetic graph, not complete OMOP DDL/CDM, standard vocabularies or real drug-unit semantics. No DQD or clinical/profile validation. Toy concept IDs intentionally nonstandard; no pharmacokinetics, medication-order inference, real data or production transaction scheduling. Actual SQLite checks in QA harness, not a new package DB writer. All six table cases are local synthetic only. No main, released source, other packages or CRAN changed.
