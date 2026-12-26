event_provenance <- function() list(system="https://example.invalid/omop-preview/provenance",
                                     version="DEMO-V1",code="DEMO-EXTRACT")
event_run <- function(x=omop_event_demo_resources(),v=omop_synthetic_event_vocabulary(),scope="demo-events",
                      version=v$version,hash=v$sha256,prov=event_provenance(),strict=FALSE,
                      fhir="4.0.1",cdm="5.4") {
  omop_preview_events(x,v,version,hash,scope,prov,fhir,cdm,strict)
}
event_refused <- function(x,reason) {
  expect_false(x$accepted);expect_null(x$tables);expect_null(x$identity);expect_null(x$manifest)
  expect_identical(x$reason,reason)
  expect_identical(tail(x$ledger$status,1L),"rejected")
  expect_true(all(x$ledger$status%in%c("not_emitted","rejected")))
}
test_that("event extension preserves original API and emits two narrow actual event rows", {
  v <- omop_synthetic_event_vocabulary()
  a <- event_run(v=v)
  old <- omop_preview(omop_demo_resources(),v$base,v$base$version,v$base$sha256,"demo-events",event_provenance())
  expect_true(a$accepted)
  expect_identical(names(a$tables),c("PERSON","VISIT_OCCURRENCE","MEASUREMENT","CONDITION_OCCURRENCE","PROCEDURE_OCCURRENCE"))
  expect_identical(a$tables[1:3],old$tables)
  expect_identical(a$manifest$base_preview_manifest_sha256,old$manifest$manifest_sha256)
  expect_identical(a$manifest$contract,"synthetic-r4-cdm54-events-preview-v1")
  expect_identical(unname(vapply(a$tables,nrow,integer(1))),rep(1L,5))
  expect_false(a$manifest$complete_cdm)
  expect_identical(a$manifest$clinical_validation,"not_performed")
  co <- a$tables$CONDITION_OCCURRENCE
  pr <- a$tables$PROCEDURE_OCCURRENCE
  p <- a$tables$PERSON
  vs <- a$tables$VISIT_OCCURRENCE
  expect_equal(ncol(co),16L);expect_equal(ncol(pr),16L)
  expect_identical(co$person_id,p$person_id);expect_identical(pr$person_id,p$person_id)
  expect_identical(co$visit_occurrence_id,vs$visit_occurrence_id)
  expect_identical(pr$visit_occurrence_id,vs$visit_occurrence_id)
  expect_identical(co$condition_start_date,as.Date("2026-01-01"))
  expect_true(is.na(co$condition_start_datetime)&&is.na(co$condition_end_date)&&is.na(co$condition_end_datetime))
  expect_true(is.na(co$condition_status_concept_id)&&is.na(co$condition_status_source_value))
  expect_identical(pr$procedure_datetime,"2026-01-01T11:00:00Z")
  expect_true(is.na(pr$procedure_end_date)&&is.na(pr$procedure_end_datetime)&&is.na(pr$quantity))
  expect_identical(co$condition_concept_id,2000000006L)
  expect_identical(pr$procedure_concept_id,2000000007L)
  expect_identical(co$condition_type_concept_id,2000000008L)
  expect_identical(pr$procedure_type_concept_id,2000000009L)
  expect_identical(co$condition_source_value,"DEMO-CONDITION")
  expect_identical(pr$procedure_source_value,"DEMO-PROCEDURE")
  expect_identical(a$ledger$source_value[a$ledger$field=="verificationStatus"],"confirmed")
  expect_identical(a$ledger$source_value[a$ledger$field=="clinicalStatus"],"active")
  expect_identical(a$ledger$source_value[a$ledger$field=="status"],"completed")
  expect_identical(a$manifest$provenance_coding,event_provenance())
  expect_match(a$manifest$target_tables_sha256,"^sha256:[0-9a-f]{64}$")
})
test_that("extended vocabulary is exact, domain-specific and separately pinned", {
  v <- omop_synthetic_event_vocabulary()
  expect_identical(v,omop_event_vocabulary(v$base,v$mapping[4:1,],v$version,synthetic=TRUE))
  expect_error(omop_event_vocabulary(v$base,v$mapping,v$version),class="fhiromopflow_error")
  m <- v$mapping;m$domain[m$role=="condition"] <- "Drug"
  expect_error(omop_event_vocabulary(v$base,m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping;m$concept_id[1] <- v$base$mapping$concept_id[1]
  expect_error(omop_event_vocabulary(v$base,m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping;m$source_version[1] <- ""
  expect_error(omop_event_vocabulary(v$base,m,v$version,TRUE),class="fhiromopflow_error")
  event_refused(event_run(hash=paste0("sha256:",strrep("0",64))),"event_vocabulary_pin_mismatch")
  event_refused(event_run(version="DEMO-OTHER"),"event_vocabulary_pin_mismatch")
  event_refused(event_run(v=v$base),"explicit_event_vocabulary_pin_required")
  tampered <- v;tampered$mapping$concept_id[1] <- 2000000029L
  event_refused(event_run(v=tampered),"event_vocabulary_pin_mismatch")
  m <- v$mapping[v$mapping$role!="condition_type",]
  missing <- omop_event_vocabulary(v$base,m,v$version,TRUE)
  event_refused(event_run(v=missing),"unmapped_or_ambiguous_event_concept")
})
test_that("five-table manifest and identity replay are deterministic and bind all events", {
  x <- omop_event_demo_resources();a <- event_run(x);b <- event_run(x[c(5,3,1,4,2)])
  expect_identical(a$tables,b$tables);expect_identical(a$identity,b$identity);expect_identical(a$manifest,b$manifest)
  same <- event_run(c(x,list(x[[4]],x[[5]])))
  expect_identical(a$tables,same$tables);expect_identical(a$identity,same$identity)
  expect_identical(same$manifest$exact_duplicate_records,2L)
  expect_identical(same$manifest$source_object_set_sha256,a$manifest$source_object_set_sha256)
  expect_false(identical(same$manifest$manifest_sha256,a$manifest$manifest_sha256))
  changed <- x[[4]];changed$onsetDateTime <- "2025-01-01"
  event_refused(event_run(c(x,list(changed))),"same_identity_content_conflict")
  x[[4]] <- changed
  alt <- event_run(x)
  expect_true(alt$accepted)
  expect_identical(alt$identity$omop_id,a$identity$omop_id)
  expect_false(identical(alt$manifest$target_tables_sha256,a$manifest$target_tables_sha256))
  expect_false(identical(alt$manifest$source_object_set_sha256,a$manifest$source_object_set_sha256))
  scopes <- event_run(x,scope="demo-events-other")
  expect_false(any(a$identity$omop_id%in%scopes$identity$omop_id))
  repeat_event <- x[[5]];repeat_event$id <- "DEMO-R2"
  expect_identical(nrow(event_run(c(x,list(repeat_event)))$tables$PROCEDURE_OCCURRENCE),2L)
  expect_identical(nrow(event_run(x[1:3])$tables$CONDITION_OCCURRENCE),0L)
  expect_identical(nrow(event_run(x[1:3])$tables$PROCEDURE_OCCURRENCE),0L)
})
test_that("event semantics and references reject without emitting any partial base or event tables", {
  check <- function(edit,reason) event_refused(event_run(edit(omop_event_demo_resources())),reason)
  check(function(x){x[[4]]$verificationStatus$coding[[1]]$code <- "provisional";x},"unsupported_condition_status")
  check(function(x){x[[4]]$verificationStatus$coding[[1]]$code <- "refuted";x},"unsupported_condition_status")
  check(function(x){x[[4]]$verificationStatus$coding[[1]]$code <- "entered-in-error";x},"unsupported_condition_status")
  check(function(x){x[[4]]$verificationStatus$coding[[1]]$system <- "https://example.invalid/wrong";x},"unsupported_condition_status")
  check(function(x){x[[4]]$clinicalStatus$coding[[1]]$code <- "resolved";x},"unsupported_condition_status")
  check(function(x){x[[4]]$verificationStatus$coding <- rep(x[[4]]$verificationStatus$coding,2L);x},"ambiguous_event_status")
  check(function(x){x[[4]]$verificationStatus <- NULL;x},"unsupported_or_missing_field")
  check(function(x){x[[4]]$onsetDateTime <- NULL;x[[4]]$recordedDate <- "2026-01-01";x},"unsupported_or_missing_field")
  check(function(x){x[[4]]$onsetDateTime <- NULL;x[[4]]$onsetAge <- list(value=20L);x},"unsupported_or_missing_field")
  check(function(x){x[[4]]$abatementDateTime <- "2026-01-02";x},"unsupported_or_missing_field")
  check(function(x){x[[4]]$onsetDateTime <- "2026-01";x},"explicit_full_date_or_utc_required")
  check(function(x){x[[4]]$onsetDateTime <- "2026-02-29";x},"explicit_full_date_or_utc_required")
  check(function(x){x[[4]]$onsetDateTime <- "1999-12-31";x},"event_before_known_birth")
  check(function(x){x[[4]]$code$coding[[1]]$code <- "DEMO-UNMAPPED";x},"unmapped_or_ambiguous_event_concept")
  check(function(x){x[[4]]$code <- x[[5]]$code;x},"unmapped_or_ambiguous_event_concept")
  check(function(x){x[[4]]$code$coding <- rep(x[[4]]$code$coding,2L);x},"ambiguous_event_coding")
  check(function(x){x[[4]]$code$coding[[1]]$version <- NULL;x},"unsupported_or_missing_field")
  check(function(x){x[[4]]$subject$reference <- "Patient/DEMO-MISSING";x},"dangling_patient_reference")
  check(function(x){x[[4]]$subject$reference <- "Patient/DEMO-P/_history/1";x},"unsupported_reference")
  check(function(x){x[[4]]$subject$reference <- "https://example.invalid/Patient/DEMO-P";x},"unsupported_reference")
  check(function(x){x[[4]]$encounter$reference <- "Encounter/DEMO-MISSING";x},"dangling_encounter_reference")
  check(function(x){p<-x[[1]];p$id<-"DEMO-P2";x[[4]]$subject$reference<-"Patient/DEMO-P2";c(x,list(p))},
        "encounter_patient_mismatch")
  check(function(x){x[[5]]$status <- "not-done";x},"unsupported_procedure_status")
  check(function(x){x[[5]]$status <- "in-progress";x},"unsupported_procedure_status")
  check(function(x){x[[5]]$status <- "entered-in-error";x},"unsupported_procedure_status")
  check(function(x){x[[5]]$performedDateTime <- NULL;x[[5]]$performedPeriod <- list(start="2026-01-01");x},"unsupported_or_missing_field")
  check(function(x){x[[5]]$performedDateTime <- "2026-01-01T12:00:00.001Z";x},"explicit_full_date_or_utc_required")
  check(function(x){x[[5]]$performedDateTime <- "2026-01-01T12:00:00-05:00";x},"explicit_full_date_or_utc_required")
  check(function(x){x[[5]]$performedDateTime <- "2026-01-02";x},"procedure_outside_explicit_visit")
  check(function(x){x[[2]]$period<-list(start="2026-01-01T08:00:00Z",end="2026-01-01T10:00:00Z");x},
        "procedure_outside_explicit_visit")
  check(function(x){x[[5]]$modifierExtension<-list(list(url="https://example.invalid/mod"));x},"unsupported_or_missing_field")
  check(function(x){x[[4]]$code$coding[[1]]$modifierExtension<-list();x},"unsupported_or_missing_field")
  check(function(x){x[[5]]$resourceType <- "MedicationRequest";x},"unsupported_resource_type")
  check(function(x){x[[3]]$valueQuantity$value <- 12.5;x},"exact_r_integer_measurement_required")
  check(function(x){x[[5]]<-c(x[[5]],list(status="completed"));x},"unsupported_resource_type")
  check(function(x){x[[2]]$period$end <- NULL;x},"unsupported_or_missing_field")
  p <- omop_event_demo_resources();p[[4]]$verificationStatus$coding[[1]]$code <- "refuted"
  expect_error(event_run(p,strict=TRUE),class="fhiromopflow_error")
})
test_that("absent optional encounter undated end and exact date-only procedure are preserved", {
  x <- omop_event_demo_resources();x[[4]]$encounter <- NULL;x[[5]]$encounter <- NULL
  x[[5]]$performedDateTime <- "2026-01-01"
  r <- event_run(x)
  expect_true(r$accepted)
  expect_true(is.na(r$tables$CONDITION_OCCURRENCE$visit_occurrence_id))
  expect_true(is.na(r$tables$PROCEDURE_OCCURRENCE$visit_occurrence_id))
  expect_true(is.na(r$tables$PROCEDURE_OCCURRENCE$procedure_datetime))
})
