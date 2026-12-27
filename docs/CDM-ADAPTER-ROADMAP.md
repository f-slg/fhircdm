# Target CDM adapters — design and release gates

This development package was renamed from fhiromopflow to fhircdm. Its first implemented target remains a bounded synthetic subset of OMOP CDM 5.4, via existing `omop_*` exports. No generic adapter dispatcher or other CDM adapter is implemented on this branch. No release or CRAN submission.

## Proposed interface boundary (not an API today)

1. Validate an explicit local FHIR version and scoped identity, with an immutable source object or wire digest and reference-closure decisions. Never infer cross-source patient matching.
2. Require an explicit target adapter ID and exact CDM release/schema manifest, target-specific field/domain/coding/dates requirements, vocabulary pin, caller provenance and mapping rule version. No implicit target switching or schema extension.
3. Target-specific transformation returns typed tables, exact source identities, mapping/loss/rejection ledger and deterministic manifest. Reject unknown target, unsupported choice or ambiguous mapping atomically. Preserve provenance even when target has no corresponding field; never treat missing source content as negative clinical fact.
4. Independent target-specific gates: exact official field/DDL shape; required fields; valid dates/identities; reference and domain consistency; target vocabulary licensing and version; deterministic replay and changed-content refusal; error/rollback checks in isolated synthetic tests. A local shape pass is not terminology, full CDM, clinical research or production validation.
5. Keep writing/transport and operational scheduling separate, and preserve versioned adapter-specific contracts. Existing OMOP manifest hashes and public `omop_*` APIs are unchanged by this rename. Former vocabulary and error class names retain compatibility aliases.

## Roadmap, no unsupported capability claim

- **OMOP CDM 5.4:** present bounded synthetic three-table preview only. [Official reference](https://ohdsi.github.io/CommonDataModel/cdm54.html). Actual real vocabularies, completeness and DQD remain untested/not available. 
- **PCORnet CDM 7.0:** next development target, not implemented in this candidate. Use [official PCORnet CDM](https://pcornet.org/data/common-data-model/) exact version/schema and distinct coding conventions, before any DEMOGRAPHIC or encounter mapping. No inference from OMOP.
- **Sentinel CDM:** future research/safety adapter evaluation. [Official Sentinel CDM](https://www.sentinelinitiative.org/methods-data-tools/sentinel-common-data-model/sentinel-common-data-model). Select a specific release and verify independent semantics; not implemented.
- **i2b2:** future research warehouse/ontology and fact adapter concept, not implemented. [Official project](https://i2b2.org/). Its ontology/fact model is a distinct target, not assumed equivalent to OMOP.

Use no real data without authorized governance/consent, no licensed vocab download or inferred concept substitutions. These independent projects have their own licenses, trademarks and participation requirements. No endorsement; written FHIR naming permission remains a prerequisite to any final release.
