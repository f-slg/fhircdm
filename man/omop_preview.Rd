\name{omop_preview}
\alias{omop_preview}
\title{Previsualize a bounded synthetic R4 source snapshot in CDM 5.4 shapes}
\usage{
omop_preview(resources, vocabulary, expected_vocabulary_version,
             expected_vocabulary_sha256, source_scope, provenance,
             fhir_version = "4.0.1", cdm_version = "5.4", strict = TRUE)
}
\arguments{
\item{resources}{A plain list of 1--1000 synthetic Patient, Encounter and
Observation R4 objects, with DEMO-prefixed identities.}
\item{vocabulary}{Validated local synthetic dictionary with unique field
names and exact \code{mapping}, \code{version}, \code{sha256} and
\code{synthetic} fields.}
\item{expected_vocabulary_version,expected_vocabulary_sha256}{Required exact
version and fingerprint of the caller-reviewed synthetic dictionary.}
\item{source_scope}{Explicit demo-prefixed local source namespace.}
\item{provenance}{One explicit synthetic coding with system, version and code
for the source Type Concept mapping.}
\item{fhir_version,cdm_version}{Exact supported versions; no automatic inference.}
\item{strict}{TRUE raises a structured refusal; FALSE returns a rejected result
with no table previews, no identity map and a rejection ledger.}
}
\description{A restricted offline synthetic table preview. Only exact local
references, explicit finished visits, final numeric measurements using
preparsed R integers, matched synthetic units and explicitly mapped provenance.
Unknown/ambiguous/unsupported fields or identity conflicts reject the entire
snapshot. For conflicting identities, the rejection points to the first input
that differs from the original. Events before a known full date of birth reject; partial birth dates
are not imputed or checked by this rule. Date-times need an explicit UTC offset:
the date column is the local day of the source and order uses the instant. The
datetime columns keep the source text, including the offset and up to nine
optional fractional digits. Fractions are compared as integer nanoseconds.
More precise input and leap seconds are outside this preview. A visit whose end day is
before its start day rejects. Two visits of one patient may share only a
start or end day; other overlaps reject.
Administrative gender is retained separately, not mapped to sex at birth.}
\value{List with accepted flag, PERSON/VISIT_OCCURRENCE/MEASUREMENT table previews,
scoped identity map, source mapping ledger and manifest binding caller provenance,
selected Type Concepts, ordered tables and normalized ledger digests. Rejected results return
NULL tables and identity map. No full CDM, real terminology, clinical validation
or source wire precision promise.}
\examples{
v <- omop_synthetic_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1", code="DEMO-EXTRACT")
omop_preview(omop_demo_resources(), v, v$version, v$sha256, "demo-example", p)$tables
}
