\name{fhircdm-package}
\alias{fhircdm-package}
\alias{fhircdm}
\docType{package}
\title{Bounded Synthetic FHIR Common Data Model Previews}
\description{Independent experimental offline FHIR R4 to OMOP CDM 5.4
previews for explicitly synthetic bounded R objects. Separate interfaces
cover three, five or six selected table structures for learning and testing
mapping pipeline contracts. The former development
name was fhiromopflow. Existing \code{omop_*} APIs and manifest contracts
are preserved. Additional CDM targets are planned, not implemented.}
\details{Requires explicit local identity scope, exact references, versioned
synthetic vocabulary and provenance. No clinical data, network access,
real terminology, database writes, complete CDM or clinical validation.
This package is not an official implementation guide or an endorsed product.
Former error and vocabulary class names remain compatibility aliases.}
\seealso{\code{\link{omop_preview}}, \code{\link{omop_vocabulary}}, \code{\link{omop_preview_events}}, \code{\link{omop_preview_drugs}}}
