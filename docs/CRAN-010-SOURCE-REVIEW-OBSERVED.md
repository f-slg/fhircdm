# fhircdm 0.1.0 — source preparation evidence (not submitted)

Exact candidate: `a3f0baef216bf36b6a7c3b0fe7fce508536330e0` on `candidate/fhircdm-cran-0.1.0` from six-table renamed experimental runtime `26580cdb901b7dd0202eab2d31550e70a3788236`. No main/tag/release/CRAN uploads; no changes to any other repository. The runtime R files and namespace are unchanged. Package version, NEWS, README, package metadata/documentation and conditional optional test runner were prepared for the ordinary source distribution. PCORnet and other CDM adapters are not included.

## Actual checks

[Candidate workflow 52035085506](https://github.com/f-slg/fhircdm/actions/runs/52035085506), local `R CMD check --as-cran --no-manual`, remote incoming checks disabled:

| Platform | Actual result | Job |
|---|---|---|
| Linux x86_64 R 4.6.2 | 0 errors, 0 warnings, 0 notes; 1106 pass | 160890492834 |
| Windows release R 4.6.2 | 0 errors, 0 warnings, 0 notes; 1106 pass | 160890492964 |
| macOS ARM64 release R 4.6.2 | 0 errors, 0 warnings, 0 notes; 1106 pass | 160890492555 |
| R-devel Linux (2026-12-25 r91158) | 0 errors, 0 warnings, 0 notes; 1106 pass | Separate exact checkout [52035156191](https://github.com/f-slg/fhircdm/actions/runs/52035156191), job 160890704601 |
| R 4.1.3 minimal Linux (no suggests) | Initial equivalent package source installed successfully, six-table smoke and examples passed, 0 errors, 0 warnings, 2 notes (intentional missing testthat and missing Pandoc). No claim 1106 tests were run in this lane. | Initial [52034882223](https://github.com/f-slg/fhircdm/actions/runs/52034882223), job 160889837836; final retry remained at R installation when recorded. |

First source candidate `aaf0c1a7672cd38e1460ff1e8019e12d8b57bbba` had sole missing-Pandoc NEWS NOTE on all three release OS. Final candidate differs **only** by adding Pandoc setup to an excluded workflow. Devel matrix job failed to install `testthat` through missing libuv headers required by its transitive dependency fs. Separate exact-source devel retry installed the missing system headers, then passed. Workflow job status must not be conflated with package check status. No actual CRAN check-farm or Winbuilder run.

## Source artifact and manual

[Artifact 17945669316](https://github.com/f-slg/fhircdm/actions/runs/52035085506/artifacts/17945669316), 114389-byte zip (SHA-256 `6eed79d328870dfbc421d7282d8e0ddf18ae8cb855454bf3b6c181b29deddf3f`), expires 2027-01-10 01:01:51 UTC (2027-01-09 20:01:51 Ecuador).

| file | size bytes | SHA-256 |
|---|---:|---|
| fhircdm_0.1.0.tar.gz | 24638 | 74e6a5eeca2a35164579dbb9b9bdc4b88286218eda8db039cd9bbce6ae9006d7 |
| fhircdm_0.1.0-manual.pdf | 91680 | 111fcd99d8d5979ae0b131c2ccc5aa091e8aa7337976ffebfdc82292d59f8334 |

Manual generated separately via `R CMD Rd2pdf --no-preview --force`, not included in source. Hash pertains to observed archive bytes, not a guaranteed reproducible gzip hash from another build (timestamps may differ). To rebuild from exact Git SHA locally, install declared CRAN dependencies and run `R CMD build .`, inspect `tar -tzf fhircdm_0.1.0.tar.gz`, compute SHA256 and record OS/R/toolchain, and run ordinary as-CRAN checks. No submission.

## Scope and formal review

Twelve exported helpers provide nontrivial identity, reference, exact vocabulary roles, refusal ledger, provenance and deterministic manifests over synthetic inputs. Three separate preview interfaces preserve the original contracts. The package is intentionally synthetic-only and **not** clinical or research-ready, full OMOP CDM/standard vocabulary, independent conformance, database writes, official IG, or PCORnet support. Source does not bundle licensed terminology or real patient data. This utility can be useful as a reproducible learning/mapping contract test harness; however CRAN is a publication-quality repository and acceptance of its constrained utility is for CRAN review. Verify copyright and author/maintainer authority, current and archived CRAN/Bioconductor case-insensitive name availability, appropriate trademark permission, and full remote incoming checks before any future authorized submission. No contact or submission performed.

Policy: https://cran.r-project.org/web/packages/policies.html
Checklist: https://cran.r-project.org/web/packages/submission_checklist.html
