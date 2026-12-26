# Observed five-table synthetic R4/CDM5.4 event preview

Final [CI 52011265149](https://github.com/f-slg/fhiromopflow/actions/runs/52011265149), job 160813974464, exact tested source `67a122f9753efb798089138c65e3c6e3570b196f`, version 0.0.2.9000. This is an isolated experimental branch from reviewed 39690016; no merge, release, CRAN submission, main/frozen five changes or real data.

Separate new APIs `omop_preview_events()`, `omop_event_vocabulary()`, `omop_synthetic_event_vocabulary()`, `omop_event_demo_resources()`. Original three-table API, vocabulary and implementation unchanged; old table rows verified identical. New manifest contract synthetic-r4-cdm54-events-preview-v1 records five ordered table outputs, canonical bounded input representation, identity, base and event dictionary fingerprints, caller provenance, selected Type Concepts, normalized status ledger and manifest hash.

Criteria: one explicit synthetic Condition (R4 active clinical and confirmed verification codes and known onsetDateTime) and one Procedure (R4 completed and performedDateTime) are added to base fixture, each with unique exact toy version/system/code and explicit Type Concept mapping in respective domain. Full date or exact UTC seconds only; no inferred end, diagnosis position, resolution, duration, quantity, medication exposure or visits. Optional visit is same-scope same-patient; procedure date/time must be within explicit visit period; Condition onset can predate encounter. Definite pre-birth event refused, no fabricated birth date.

| Observed gate | Result |
|---|---|
| Original three-table test suite | 340 assertions passed |
| Event extension tests | 350 assertions passed |
| Exact installed source / full ordinary check | 690 PASS, 0 FAIL/WARN/SKIP; R CMD build, install and R CMD check --no-manual Status OK, 0 errors, warnings or notes; examples OK |
| Isolation | Distinct unprivileged network namespace; loopback only; no IPv4/IPv6 routes |
| Local outputs | PERSON, VISIT_OCCURRENCE, MEASUREMENT unchanged; CONDITION_OCCURRENCE and PROCEDURE_OCCURRENCE one row per explicit fixture, typed optional omissions |
| Negative scope | Wrong domain/pin, unconfirmed/refuted/entered-in-error or resolved condition, not-done/in-progress/entered-in-error procedure, unknown/duplicate fields and modifiers, ambiguous code, unresolved/wrong-patient reference, malformed/partial/offset/sub-second dates, unsupported choices, event before birth, procedure outside visit, non-integer legacy quantity and same-identity conflicting replay atomically refused |

Identical replay deduplicates within the snapshot; distinct same-day event IDs remain distinct; reordering retains manifest/table identities. No persistent cross-run registry or source JSON wire claim. Earlier [52011064407](https://github.com/f-slg/fhiromopflow/actions/runs/52011064407) had 690 tests pass and one check NOTE (unqualified tail in rejection branch); corrected only via direct last-row indexing.

References: [OHDSI CDM 5.4 schema](https://ohdsi.github.io/CommonDataModel/cdm54.html), [Vulcan HL7 FHIR→OMOP 2.0.0 STU1 status and intent guidance](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html) (R5-based reference, not an implemented R4 IG). Synthetic vocab IDs are deliberately nonstandard; no OMOP standard vocabulary, clinical validation, database writes, full CDM/observation periods or research-ready conformance claim.
