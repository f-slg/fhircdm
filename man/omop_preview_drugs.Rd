\name{omop_preview_drugs}
\alias{omop_preview_drugs}
\alias{omop_drug_vocabulary}
\alias{omop_synthetic_drug_vocabulary}
\alias{omop_drug_demo_resources}
\title{Six-table synthetic R4 CDM 5.4 administration preview}
\usage{
omop_drug_vocabulary(event_vocabulary, mapping, version, synthetic = FALSE)
omop_synthetic_drug_vocabulary()
omop_drug_demo_resources()
omop_preview_drugs(resources, vocabulary, expected_vocabulary_version,
  expected_vocabulary_sha256, source_scope, provenance,
  fhir_version = "4.0.1", cdm_version = "5.4", strict = TRUE)
}
\arguments{
\item{event_vocabulary}{Previously pinned synthetic five-table dictionary.}
\item{mapping}{Toy dictionary with role, source_system, source_version,
source_code, concept_id, domain, unit_system and unit_code columns.
The drug role denotes a countable synthetic fixed-dose product with an
explicit unit contract; drug_type denotes a Type Concept.}
\item{version}{Synthetic DEMO-prefixed dictionary version.}
\item{synthetic}{Must explicitly be TRUE.}
\item{resources}{Bounded plain R list of synthetic resources; no JSON or real data.}
\item{vocabulary}{Synthetic drug dictionary.}
\item{expected_vocabulary_version}{Caller-pinned version.}
\item{expected_vocabulary_sha256}{Caller-pinned hash of the nested dictionary.}
\item{source_scope}{Demo-prefixed explicit scope.}
\item{provenance}{Exact synthetic system, version and code.}
\item{fhir_version}{Only 4.0.1.}
\item{cdm_version}{Only 5.4.}
\item{strict}{TRUE raises a structured refusal; FALSE returns diagnostics without tables.}
}
\description{Adds DRUG_EXPOSURE for a deliberately narrow completed actual
MedicationAdministration subset, preserving earlier three- and five-table APIs.
Requires a single versioned toy fixed-dose product coding, exact positive R
integer unit count, full explicit UTC start and end in effectivePeriod,
full birth date, exact Patient, and optional same-patient local Encounter
covering the interval. No inference from prescriptions, reports, dispensing,
instant timestamps, noncompleted status, dose rates, ingredient strengths,
conversions, drug duration beyond the recorded administration, days supply,
routes, refills or external references.}
\value{Synthetic vocabulary, demo resources, or accepted six-table preview
with scoped identities, ledger and manifest, or no tables on refusal.
Not complete OMOP, real terminology, official IG implementation or clinical validation.}
\examples{
v <- omop_synthetic_drug_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1",code="DEMO-EXTRACT")
r <- omop_preview_drugs(omop_drug_demo_resources(),v,v$version,v$sha256,
                        "demo-drug-example",p)
r$tables$DRUG_EXPOSURE
}
