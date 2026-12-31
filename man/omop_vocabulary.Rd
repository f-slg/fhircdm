\name{omop_vocabulary}
\alias{omop_vocabulary}
\alias{omop_synthetic_vocabulary}
\title{Prepare a versioned explicitly synthetic vocabulary fixture}
\usage{
omop_vocabulary(mapping, version, synthetic = FALSE)
omop_synthetic_vocabulary()
}
\arguments{
\item{mapping}{Data frame with exact ordered columns role, source_system,
source_version, source_code, concept_id, domain, unit_system, unit_code.
Each column must be a vector with one value per row.
Only explicitly local example.invalid source systems, DEMO-prefixed codes
and synthetic custom-range concept IDs are accepted.}
\item{version}{Explicit DEMO-prefixed dictionary version.}
\item{synthetic}{Must explicitly be TRUE.}
}
\description{Validates a bounded test-only dictionary with role-specific domain
and exact measurement-to-unit association. Duplicate mapping keys or concept
identities, wrong domain, unapproved source codes or unresolved units reject.
No real OMOP standard concepts, terminology download or clinical inference.}
\value{The canonicalized synthetic dictionary, version, SHA-256 fingerprint
and explicit synthetic scope. The helper returns a wholly fictitious example.}
\examples{
v <- omop_synthetic_vocabulary()
v$version
v$sha256
}
