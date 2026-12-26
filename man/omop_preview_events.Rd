\name{omop_preview_events}
\alias{omop_preview_events}
\title{Five-table synthetic R4 to OMOP CDM 5.4 preview}
\usage{
omop_preview_events(resources, vocabulary, expected_vocabulary_version,
  expected_vocabulary_sha256, source_scope, provenance,
  fhir_version = "4.0.1", cdm_version = "5.4", strict = TRUE)
}
\arguments{
\item{resources}{Bounded plain R list of synthetic resources, not JSON or real data.}
\item{vocabulary}{Synthetic event vocabulary from \code{\link{omop_event_vocabulary}}.}
\item{expected_vocabulary_version}{Caller-pinned event dictionary version.}
\item{expected_vocabulary_sha256}{Caller-pinned SHA-256 of the event and base dictionary.}
\item{source_scope}{Explicit demo-prefixed scope.}
\item{provenance}{Explicit synthetic system, version and code for type concept mapping.}
\item{fhir_version}{Only 4.0.1.}
\item{cdm_version}{Only 5.4.}
\item{strict}{On refusal, TRUE raises a structured error; FALSE returns rejection
  diagnostics without tables.}
}
\description{Separate experimental extension leaving \code{\link{omop_preview}}
unchanged. Adds CONDITION_OCCURRENCE for active, confirmed Condition with
explicit onsetDateTime and PROCEDURE_OCCURRENCE for completed Procedure with
explicit performedDateTime. Only full dates or exact UTC seconds, a single
reviewed toy coding and exact local Patient references; optional explicit
same-patient Encounter only. No inferred onset, resolution, duration,
quantity, diagnostic position, event or visit. Unknown fields and unsupported
status/choices are refused atomically.}
\value{Accepted preview of five table shapes, scoped identities, mapping/status
ledger and versioned manifest, or no tables on refusal. This does not implement
the HL7 implementation guide, real vocabularies, all CDM tables or clinical
or research validation.}
\examples{
v <- omop_synthetic_event_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1",code="DEMO-EXTRACT")
r <- omop_preview_events(omop_event_demo_resources(),v,v$version,v$sha256,
                         "demo-example",p)
r$tables$CONDITION_OCCURRENCE
r$tables$PROCEDURE_OCCURRENCE
}
