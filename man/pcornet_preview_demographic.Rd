\name{pcornet_preview_demographic}
\alias{pcornet_preview_demographic}
\alias{pcornet_schema}
\title{Preview a synthetic PCORnet v7.0 DEMOGRAPHIC table}
\usage{
pcornet_schema(version = "7.0")
pcornet_preview_demographic(resources, crosswalk, source_scope,
  expected_sheet_sha256, fhir_version = "4.0.1",
  cdm_version = "7.0", synthetic = FALSE)
}
\arguments{
\item{version}{Exact PCORnet business version 7.0.}
\item{resources}{Plain list of 1 to 1000 fictional Patient objects; only
resourceType, id, birthDate, gender and active fields are accepted. IDs
must use the synthetic DEMO- prefix. No names, identifiers or real records.}
\item{crosswalk}{Plain data frame with character columns source_scope,
source_id and PATID; exact local one-to-one pseudonym crosswalk supplied
by caller. The scope must start with demo-; PATID must have PX- followed
by 16 to 64 uppercase hexadecimal characters. Package does not mint IDs.}
\item{source_scope}{Exact selected synthetic source scope. All matching
crosswalk rows must correspond to the snapshot.}
\item{expected_sheet_sha256}{Exact algorithm-prefixed public specification
worksheet SHA-256 from pcornet_schema; explicitly supplied by caller.}
\item{fhir_version}{Exactly 4.0.1.}
\item{cdm_version}{Exactly 7.0.}
\item{synthetic}{Must be TRUE to acknowledge fictional-only inputs.}
}
\description{Returns a bounded independent table-shape preview from a
minimal synthetic FHIR R4 Patient snapshot, with no network or database
writes. The 24 projected column names/order and RDBMS type metadata
are checked against the observed official May 1 2025 specification.
No clinical fitness, licensed vocabulary or complete PCORnet
data-mart conformance is claimed.}
\details{Only the caller's scoped pseudonym and valid full date of birth
are mapped. Partial or missing dates remain typed missing, never imputed.
Administrative gender is neither sex at birth nor current gender identity.
Six categorical attributes use the specification's missing-information
indicator; language, biobank, race indicators and raw fields stay missing.
The language convention for NI would imply English in analysis, so that
value is not invented. No raw IDs, crosswalk or raw source values are
emitted. Scope and pseudonym constraints are synthetic guards, not a
de-identification algorithm or proof of safe real-patient data.
Cross-call uniqueness and persistent private crosswalk remain caller
responsibility. Invalid input refuses the complete preview with redacted
reason and optional input index.}
\value{pcornet_schema returns reviewed source URI/hash, version,
field metadata, license note and schema fingerprint. Preview returns
a list with tables$DEMOGRAPHIC, a redacted mapping ledger and versioned
manifest with deterministic output fingerprint. Rows sorted by PATID.
Fingerprints are not signatures; no raw source or crosswalk hash is
returned.}
\references{
\url{https://pcornet.org/data/common-data-model/}
\url{https://pcornet.org/wp-content/uploads/2025/05/PCORnet_Common_Data_Model_v70_2025_05_01.pdf}
}
