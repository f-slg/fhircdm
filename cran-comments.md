# First source candidate (draft, not submitted)

This independent package offers bounded synthetic mapping exercises and deterministic rejection/provenance contracts between R4 objects and six selected OMOP CDM 5.4 table shapes. It does not support clinical data or clinical terminology and should not be used to produce research/clinical outputs. The three-, five- and six-table APIs deliberately expose distinct contracts; nontrivial reusable logic comprises exact dictionary roles/units, explicit local identity, reference and temporal checks, collision/conflicting-duplicate refusal, provenance and deterministic manifest fingerprints. No network, database writes, downloaded models or restricted vocabularies. Only digest and jsonlite are imports; testthat is optional. CRAN policy requires publication quality and non-trivial contribution; reviewer acceptance of this narrow synthetic scope is not guaranteed.

Actual R CMD check evidence will be linked in the review protocol; no claim until runs complete. Author confirms copyright/maintainer authority, package-name availability across current/archive CRAN and Bioconductor, trademark permission (not implied by disclaimer) and final remote incoming checks before any submission. No submission or Winbuilder upload authorized.

Policy: https://cran.r-project.org/web/packages/policies.html
Checklist: https://cran.r-project.org/web/packages/submission_checklist.html
