\name{omop_event_vocabulary}
\alias{omop_event_vocabulary}
\alias{omop_synthetic_event_vocabulary}
\title{Versioned synthetic event mapping extension}
\usage{
omop_event_vocabulary(base_vocabulary, mapping, version, synthetic = FALSE)
omop_synthetic_event_vocabulary()
}
\arguments{
\item{base_vocabulary}{Existing explicit synthetic vocabulary from
  \code{\link{omop_vocabulary}}; its fingerprint is revalidated.}
\item{mapping}{Plain data frame with columns role, source_system, source_version,
  source_code, concept_id and domain. Roles condition and procedure require
  corresponding domains; condition_type and procedure_type require Type Concept.
  Only synthetic example.invalid systems, DEMO codes and custom-range nonstandard
  identifiers are allowed.}
\item{version}{Explicit DEMO-prefixed dictionary version.}
\item{synthetic}{Must be explicitly TRUE.}
}
\description{Build an independent mapping extension for Condition and Procedure
previews. The legacy three-table dictionary is unchanged. No real vocabulary
or standard concept identifiers are imported.}
\value{A versioned synthetic event vocabulary with a SHA-256 fingerprint binding
the extension and base vocabulary fingerprint.}
\examples{
v <- omop_synthetic_event_vocabulary()
v$version
}
