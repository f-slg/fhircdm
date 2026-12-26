drug_prov <- function() list(system="https://example.invalid/omop-preview/provenance",version="DEMO-V1",code="DEMO-EXTRACT")
drug_run <- function(x=omop_drug_demo_resources(),v=omop_synthetic_drug_vocabulary(),scope="demo-drug",
  ver=v$version,hash=v$sha256,p=drug_prov(),strict=FALSE,fhir="4.0.1",cdm="5.4")
  omop_preview_drugs(x,v,ver,hash,scope,p,fhir,cdm,strict)
drug_refused <- function(x,reason) {
  expect_false(x$accepted);expect_null(x$tables);expect_null(x$identity);expect_null(x$manifest)
  expect_identical(x$reason,reason);expect_identical(tail(x$ledger$status,1L),"rejected")
  expect_true(all(x$ledger$status%in%c("not_emitted","rejected")))
}
test_that("six table preview preserves earlier APIs and exact CDM5.4 drug shape",{
  v <- omop_synthetic_drug_vocabulary();x <- omop_drug_demo_resources();a <- drug_run(x,v)
  old <- omop_preview_events(x[1:5],v$event,v$event$version,v$event$sha256,"demo-drug",drug_prov())
  expect_true(a$accepted);expect_identical(a$tables[1:5],old$tables)
  expect_identical(a$manifest$event_preview_manifest_sha256,old$manifest$manifest_sha256)
  expect_identical(a$manifest$contract,"synthetic-r4-cdm54-drug-preview-v1")
  expect_identical(unname(vapply(a$tables,nrow,integer(1))),rep(1L,6))
  expect_false(a$manifest$complete_cdm);expect_false(a$manifest$remote_writes)
  expect_identical(a$manifest$clinical_validation,"not_performed")
  d <- a$tables$DRUG_EXPOSURE
  # Exact field order, as in OMOP CommonDataModel v5.4.3 field-level and DuckDB DDL.
  expect_identical(names(d),c("drug_exposure_id","person_id","drug_concept_id","drug_exposure_start_date",
    "drug_exposure_start_datetime","drug_exposure_end_date","drug_exposure_end_datetime","verbatim_end_date",
    "drug_type_concept_id","stop_reason","refills","quantity","days_supply","sig","route_concept_id",
    "lot_number","provider_id","visit_occurrence_id","visit_detail_id","drug_source_value",
    "drug_source_concept_id","route_source_value","dose_unit_source_value"))
  required <- c("drug_exposure_id","person_id","drug_concept_id","drug_exposure_start_date","drug_exposure_end_date","drug_type_concept_id")
  expect_false(anyNA(d[required]));expect_identical(d$person_id,a$tables$PERSON$person_id)
  expect_identical(d$visit_occurrence_id,a$tables$VISIT_OCCURRENCE$visit_occurrence_id)
  expect_identical(d$drug_concept_id,2000000010L);expect_identical(d$drug_type_concept_id,2000000011L)
  expect_identical(d$drug_exposure_start_datetime,"2026-01-01T11:10:00Z")
  expect_identical(d$drug_exposure_end_datetime,"2026-01-01T11:20:00Z")
  expect_identical(d$verbatim_end_date,as.Date("2026-01-01"))
  expect_identical(d$quantity,1);expect_identical(d$dose_unit_source_value,"DEMO-COUNT")
  expect_identical(d$drug_source_value,"DEMO-FIXED-DOSE")
  expect_true(all(is.na(d[c("days_supply","refills","sig","stop_reason","route_concept_id","route_source_value","provider_id","lot_number","visit_detail_id")])))
  expect_identical(a$ledger$source_value[a$ledger$field=="status" & a$ledger$resource_type=="MedicationAdministration"],"completed")
  expect_identical(a$manifest$provenance_coding,drug_prov())
  expect_identical(a$manifest$selected_type_concepts$drug_type_concept_ids,2000000011L)
  expect_identical(drug_run(x[1:5],v)$tables$DRUG_EXPOSURE,d[0,,drop=FALSE])
})
test_that("vocabulary is pinned, count-specific and nonstandard",{
  v <- omop_synthetic_drug_vocabulary();m <- v$mapping
  expect_identical(v,omop_drug_vocabulary(v$event,m[2:1,],v$version,TRUE))
  expect_error(omop_drug_vocabulary(v$event,m,v$version),class="fhiromopflow_error")
  m$domain[m$role=="drug"] <- "Measurement"
  expect_error(omop_drug_vocabulary(v$event,m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping;m$concept_id[1] <- v$event$mapping$concept_id[1]
  expect_error(omop_drug_vocabulary(v$event,m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping;m$unit_code[m$role=="drug"] <- NA_character_
  expect_error(omop_drug_vocabulary(v$event,m,v$version,TRUE),class="fhiromopflow_error")
  drug_refused(drug_run(hash=paste0("sha256:",strrep("0",64))),"drug_vocabulary_pin_mismatch")
  drug_refused(drug_run(ver="DEMO-OTHER"),"drug_vocabulary_pin_mismatch")
  tampered <- v;tampered$mapping$concept_id[1] <- 2000000080L
  drug_refused(drug_run(v=tampered),"drug_vocabulary_pin_mismatch")
  drug_refused(drug_run(v=v$event),"explicit_drug_vocabulary_pin_required")
})
test_that("actual administration gates reject orders, unknown, noncomplete, alternate choices",{
  for(s in c("in-progress","not-done","on-hold","stopped","entered-in-error","unknown","refused","active")) {
    x <- omop_drug_demo_resources();x[[6]]$status <- s
    drug_refused(drug_run(x),"unsupported_administration_status")
  }
  for(type in c("MedicationRequest","MedicationStatement","MedicationDispense","Medication")) {
    x <- omop_drug_demo_resources();x[[6]]$resourceType <- type
    drug_refused(drug_run(x),"unsupported_resource_type")
  }
  for(field in c("status","medicationCodeableConcept","effectivePeriod","dosage","subject")) {
    x <- omop_drug_demo_resources();x[[6]][[field]] <- NULL
    drug_refused(drug_run(x),"unsupported_or_missing_field")
  }
  for(field in c("modifierExtension","medicationReference","effectiveDateTime","statusReason","request","performer","reasonCode")) {
    x <- omop_drug_demo_resources();x[[6]][[field]] <- list()
    drug_refused(drug_run(x),"unsupported_or_missing_field")
  }
  x <- omop_drug_demo_resources();x[[6]]$medicationCodeableConcept$coding <- rep(x[[6]]$medicationCodeableConcept$coding,2)
  drug_refused(drug_run(x),"ambiguous_medication_coding")
  x <- omop_drug_demo_resources();x[[6]]$medicationCodeableConcept$coding[[1]]$code <- "DEMO-UNKNOWN"
  drug_refused(drug_run(x),"unmapped_or_ambiguous_concept")
})
test_that("explicit count, dates and references fail closed",{
  for(q in list(0L,-1L,1.5,1,NA_integer_,c(1L,2L),"1")) {
    x <- omop_drug_demo_resources();x[[6]]$dosage$dose$value <- q
    drug_refused(drug_run(x),"positive_exact_integer_dose_count_required")
  }
  x <- omop_drug_demo_resources();x[[6]]$dosage$dose$unit <- "DEMO-WRONG"
  drug_refused(drug_run(x),"explicit_synthetic_unit_required")
  x <- omop_drug_demo_resources();x[[6]]$dosage$dose$system <- "https://example.invalid/wrong"
  drug_refused(drug_run(x),"drug_unit_mismatch")
  x <- omop_drug_demo_resources();x[[6]]$dosage$rateRatio <- list()
  drug_refused(drug_run(x),"unsupported_or_missing_field")
  x <- omop_drug_demo_resources();x[[6]]$effectivePeriod$end <- NULL
  drug_refused(drug_run(x),"unsupported_or_missing_field")
  x <- omop_drug_demo_resources();x[[6]]$effectivePeriod$end <- "2026-01-01T11:00:00Z"
  drug_refused(drug_run(x),"explicit_complete_utc_administration_period_required")
  x <- omop_drug_demo_resources();x[[6]]$effectivePeriod$start <- "2026-01-01"
  drug_refused(drug_run(x),"explicit_complete_utc_administration_period_required")
  x <- omop_drug_demo_resources();x[[6]]$effectivePeriod$start <- "2026-02-30T11:10:00Z"
  drug_refused(drug_run(x),"explicit_full_date_or_utc_required")
  x <- omop_drug_demo_resources();x[[1]]$birthDate <- "2000"
  drug_refused(drug_run(x),"complete_birth_date_required_for_drug")
  x <- omop_drug_demo_resources();x[[6]]$effectivePeriod <- list(start="2000-02-28T00:00:00Z",end="2000-02-28T01:00:00Z")
  drug_refused(drug_run(x),"administration_before_birth")
  x <- omop_drug_demo_resources();x[[6]]$effectivePeriod$end <- "2026-01-02T00:00:00Z"
  drug_refused(drug_run(x),"administration_outside_explicit_visit")
  x <- omop_drug_demo_resources();x[[6]]$subject$reference <- "Patient/DEMO-MISSING"
  drug_refused(drug_run(x),"dangling_patient_reference")
  x <- omop_drug_demo_resources();x[[6]]$context$reference <- "Encounter/DEMO-MISSING"
  drug_refused(drug_run(x),"dangling_encounter_reference")
  x <- omop_drug_demo_resources();p <- x[[1]];p$id <- "DEMO-P2";x[[6]]$subject$reference <- "Patient/DEMO-P2"
  drug_refused(drug_run(c(x,list(p))),"encounter_patient_mismatch")
  x <- omop_drug_demo_resources();x[[6]]$context <- NULL
  expect_true(drug_run(x)$accepted);expect_true(is.na(drug_run(x)$tables$DRUG_EXPOSURE$visit_occurrence_id))
})
test_that("replay, provenance fingerprint, independent events, and atomic failure",{
  x <- omop_drug_demo_resources();a <- drug_run(x);b <- drug_run(rev(x))
  expect_identical(a$tables,b$tables);expect_identical(a$manifest,b$manifest);expect_identical(a$identity,b$identity)
  replay <- drug_run(c(x,list(x[[6]])))
  expect_identical(a$tables,replay$tables);expect_identical(a$identity,replay$identity)
  expect_identical(replay$manifest$exact_duplicate_records,1L)
  other <- x[[6]];other$id <- "DEMO-A2"
  distinct <- drug_run(c(x,list(other)));expect_equal(nrow(distinct$tables$DRUG_EXPOSURE),2L)
  expect_false(anyDuplicated(distinct$identity$omop_id)>0L)
  changed <- x[[6]];changed$dosage$dose$value <- 2L
  drug_refused(drug_run(c(x,list(changed))),"same_identity_content_conflict")
  changed_x <- x;changed_x[[6]] <- changed
  expect_false(identical(a$manifest$target_tables_sha256,drug_run(changed_x)$manifest$target_tables_sha256))
  expect_false(identical(a$manifest$source_object_set_sha256,drug_run(changed_x)$manifest$source_object_set_sha256))
  expect_false(identical(a$identity$omop_id,drug_run(x,scope="demo-other")$identity$omop_id))
  error <- tryCatch(drug_run(c(x,list(changed)),strict=TRUE),error=identity)
  expect_s3_class(error,"fhiromopflow_error");drug_refused(error$result,"same_identity_content_conflict")
  # Prior accepted R result unchanged by subsequent refusal; no db writes API.
  expect_identical(a,drug_run(x))
  drug_refused(drug_run(x,fhir="5.0.0"),"unsupported_version")
})
