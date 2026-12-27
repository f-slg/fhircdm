# fhircdm rename compatibility — verified candidates

**Both candidates PASS**. The canonical repository is `f-slg/fhircdm`, renamed from `f-slg/fhiromopflow` with history retained. This documentation-only branch leaves both exact tested heads unchanged for maintainer review.

| Scope | Exact renamed source | Exact previous source | CI / job | Testthat | Ordinary R CMD check |
|---|---|---|---|---|---|
| Initial 3-table candidate 0.0.1.9000 | `52a6d2ef03e44245c74f479b1035c68e5a531dce` | `8e59a166d365df5c92c8ce3d866669cbed300a1b` | [52030059329](https://github.com/f-slg/fhircdm/actions/runs/52030059329) / 160874102292 | 340 PASS, 0 fail/warn/skip | Status OK |
| Experimental 6-table candidate 0.0.3.9000 | `26580cdb901b7dd0202eab2d31550e70a3788236` | `70b9ad548009a273655557c5a59cdcc12c16075d` | [52030065349](https://github.com/f-slg/fhircdm/actions/runs/52030065349) / 160874122872 | 1106 PASS, 0 fail/warn/skip | Status OK |

Both actual source builds and installs verified the renamed `Package: fhircdm`, canonical URL, exact version and actual `library(fhircdm)`. Previous package installed alongside from exact prior commit, not inferred from current code. Both use verified distinct unprivileged network namespace, only lo, no IPv4/IPv6 routes. Source package checks `R CMD check --no-manual`, 0 errors/warnings/notes; not `--as-cran`, CRAN acceptance, other OS or release.

## Compatibility evidence

Exact namespace exports identical within each respective old/new scope. All accepted R output results (tables, identities, ledger, manifest and scope) bit-for-bit equal as R objects. Old and new vocab dictionaries use identical versioned fingerprint. Former serialized dictionary compatible with renamed API; new dictionary with former API. Reordered input preserves exact manifest. Whole-preview rejection diagnostics and absence of tables on error unchanged. New structured condition inherits both fhircdm_error and fhiromopflow_error. New named vocabulary S3 classes retain former fhiromopflow_* aliases, intentionally preserving existing `inherits` checks. Old `library(fhiromopflow)` itself is **not** an alias of the renamed package; users now explicitly install/load fhircdm. No API-level forced migration or altered historical manifest recipe.

Observed identical old/new manifest SHA256 under fixed synthetic input and scope `demo-package-rename`:

| API | Tables | Hash |
|---|---:|---|
| omop_preview |3| `sha256:cba20add2bd9d61680abdc77cca13d571e640687b0edb6f06ab26e309dc8a60d` |
| omop_preview_events |5| `sha256:5066ef7e5a87b8481bf5ec4a5530f214b574f96b8a7673619337cd452f17dd36` |
| omop_preview_drugs |6| `sha256:df54070f6a251d9d64b9c7b130c928edb8231d4542bbcdc3c7f53a9c54799951` |

Both branch READMEs in Spanish and English explain scopes and canonical installation, package help/NEWS/workflows use new name, historical evidence remains attributed to original development source. OMOP CDM 5.4 remains only implemented, synthetic bounded target. PCORnet CDM 7.0 next planned development, Sentinel/i2b2 candidate future independent adapters, not implemented or tested on either rename candidate. No unsupported capabilities or real vocabulary/clinical/full CDM/DQD assertion. No main promotion, formal release, CRAN submission or external contact performed by this QA.

Branches tested:
- [candidate/fhircdm-rename](https://github.com/f-slg/fhircdm/tree/52a6d2ef03e44245c74f479b1035c68e5a531dce)
- [experiment/fhircdm-six-table](https://github.com/f-slg/fhircdm/tree/26580cdb901b7dd0202eab2d31550e70a3788236)
- [multi-target design](https://github.com/f-slg/fhircdm/blob/52a6d2ef03e44245c74f479b1035c68e5a531dce/docs/CDM-ADAPTER-ROADMAP.md)
