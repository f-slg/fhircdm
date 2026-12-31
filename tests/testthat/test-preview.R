demo_provenance <- function() list(system="https://example.invalid/omop-preview/provenance",
                                    version="DEMO-V1",code="DEMO-EXTRACT")
run_demo <- function(resources=omop_demo_resources(),v=omop_synthetic_vocabulary(),
                     scope="demo-A",strict=FALSE,version=v$version,hash=v$sha256,
                     prov=demo_provenance(),fhir="4.0.1",cdm="5.4") {
  omop_preview(resources,v,version,hash,scope,prov,fhir,cdm,strict=strict)
}
expect_refused <- function(x,reason) {
  expect_false(x$accepted)
  expect_null(x$tables)
  expect_null(x$identity)
  expect_identical(x$reason,reason)
  expect_identical(tail(x$ledger$status,1L),"rejected")
  expect_true(all(x$ledger$status%in%c("not_emitted","rejected")))
}
test_that("versioned toy mapping dictionary is deterministic, nonstandard, and domain-bound", {
  v <- omop_synthetic_vocabulary()
  expect_s3_class(v,"fhiromopflow_vocabulary")
  expect_match(v$sha256,"^sha256:[0-9a-f]{64}$")
  expect_true(all(v$mapping$concept_id>=2000000000))
  expect_identical(v,omop_vocabulary(v$mapping[5:1,],v$version,synthetic=TRUE))
  expect_error(omop_vocabulary(v$mapping,v$version),class="fhiromopflow_error")
  m <- v$mapping; m$domain[m$role=="measurement"] <- "Drug"
  expect_error(omop_vocabulary(m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping; m$concept_id[1L] <- 12345L
  expect_error(omop_vocabulary(m,v$version,TRUE),class="fhiromopflow_error")
  m <- rbind(v$mapping,v$mapping[1L,])
  expect_error(omop_vocabulary(m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping[v$mapping$role!="unit",]
  expect_error(omop_vocabulary(m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping; m$source_system[1L] <- "http://loinc.org"
  expect_error(omop_vocabulary(m,v$version,TRUE),class="fhiromopflow_error")
  m <- v$mapping; m$source_version[m$role=="unit"] <- "DEMO-V1"
  expect_error(omop_vocabulary(m,v$version,TRUE),class="fhiromopflow_error")
})
test_that("synthetic preview emits correct table shapes and explicit local references, no inferred demographics", {
  out <- run_demo()
  expect_true(out$accepted)
  expect_named(out$tables,c("PERSON","VISIT_OCCURRENCE","MEASUREMENT"))
  expect_identical(vapply(out$tables,nrow,integer(1)),c(PERSON=1L,VISIT_OCCURRENCE=1L,MEASUREMENT=1L))
  p <- out$tables$PERSON; v <- out$tables$VISIT_OCCURRENCE; m <- out$tables$MEASUREMENT
  expect_equal(ncol(p),18L); expect_equal(ncol(v),17L); expect_equal(ncol(m),23L)
  expect_identical(p$year_of_birth,2000L); expect_identical(p$month_of_birth,2L); expect_identical(p$day_of_birth,29L)
  expect_true(is.na(p$birth_datetime))
  expect_identical(p$gender_concept_id,0L)
  expect_identical(p$race_concept_id,0L); expect_identical(p$ethnicity_concept_id,0L)
  expect_true(is.na(p$gender_source_value))
  expect_identical(out$ledger$source_value[out$ledger$field=="gender"],"female")
  expect_identical(out$ledger$status[out$ledger$field=="gender"],"withheld")
  expect_identical(v$person_id,p$person_id); expect_identical(m$person_id,p$person_id)
  expect_identical(m$visit_occurrence_id,v$visit_occurrence_id)
  expect_identical(v$visit_start_date,as.Date("2026-01-01"))
  expect_identical(v$visit_end_date,as.Date("2026-01-01"))
  expect_true(is.na(v$visit_start_datetime)&&is.na(v$visit_end_datetime))
  expect_identical(m$measurement_date,as.Date("2026-01-01"))
  expect_identical(m$measurement_datetime,"2026-01-01T12:00:00Z")
  expect_identical(m$value_as_number,12)
  expect_identical(m$value_source_value,"12")
  expect_identical(m$measurement_source_value,"DEMO-LAB")
  expect_identical(m$unit_source_value,"DEMO-UNIT")
  expect_identical(m$measurement_concept_id,2000000002L)
  expect_identical(m$unit_concept_id,2000000003L)
  expect_identical(v$visit_type_concept_id,2000000004L)
  expect_identical(m$measurement_type_concept_id,2000000005L)
  expect_true(is.na(m$operator_concept_id)&&is.na(m$value_as_concept_id))
  expect_identical(out$manifest$input_records,3L)
  expect_identical(out$manifest$output_rows,3L)
  expect_false(out$manifest$complete_cdm)
  expect_identical(out$manifest$clinical_validation,"not_performed")
})
test_that("deterministic identity and object set are invariant to ordering, exact duplicates dedup, conflicts fail", {
  x <- omop_demo_resources()
  a <- run_demo(x)
  b <- run_demo(x[c(3,1,2)])
  expect_identical(a$tables,b$tables)
  expect_identical(a$identity,b$identity)
  expect_identical(a$manifest,b$manifest)
  same <- run_demo(c(x,list(x[[1]])))
  expect_identical(same$tables,a$tables)
  expect_identical(same$identity,a$identity)
  expect_identical(same$manifest$exact_duplicate_records,1L)
  expect_identical(same$manifest$source_object_set_sha256,a$manifest$source_object_set_sha256)
  changed <- x[[1]]; changed$birthDate <- "2001"
  expect_refused(run_demo(c(x,list(changed))),"same_identity_content_conflict")
  other <- run_demo(x,scope="demo-B")
  expect_false(any(a$identity$omop_id%in%other$identity$omop_id))
  expect_identical(other$identity$source_id,a$identity$source_id)
  x[[1]]$birthDate <- "2001"
  partial <- run_demo(x)
  expect_identical(partial$tables$PERSON$year_of_birth,2001L)
  expect_true(is.na(partial$tables$PERSON$month_of_birth))
  expect_true(is.na(partial$tables$PERSON$day_of_birth))
  expect_identical(partial$identity$omop_id,a$identity$omop_id)
  expect_false(identical(partial$manifest$source_object_set_sha256,a$manifest$source_object_set_sha256))
  expect_identical(partial$manifest$source_identity_sha256,a$manifest$source_identity_sha256)
})
test_that("explicit provenance and dictionary pins fail closed before emitting a table", {
  v <- omop_synthetic_vocabulary()
  expect_refused(run_demo(hash=paste0("sha256:",strrep("0",64))),"vocabulary_pin_mismatch")
  expect_refused(run_demo(version="DEMO-DIFFERENT"),"vocabulary_pin_mismatch")
  tampered <- v; tampered$mapping$concept_id[1L] <- 2000000020L
  expect_refused(run_demo(v=tampered),"vocabulary_pin_mismatch")
  expect_refused(run_demo(scope="hospital-A"),"synthetic_scope_required")
  expect_refused(run_demo(fhir="5.0.0"),"unsupported_version")
  expect_refused(run_demo(cdm="5.5"),"unsupported_version")
  p <- demo_provenance(); p$code <- "DEMO-WRONG"
  expect_refused(run_demo(prov=p),"unmapped_or_ambiguous_concept")
  expect_error(run_demo(prov=p,strict=TRUE),class="fhiromopflow_error")
})
test_that("source ambiguity, unknown fields, dates and omitted refs reject the entire snapshot", {
  check <- function(edit,reason) expect_refused(run_demo(edit(omop_demo_resources())),reason)
  check(function(x){x[[1]]$birthDate <- NULL;x},"unsupported_or_missing_field")
  check(function(x){x[[1]]$birthDate <- "2021-02-29";x},"invalid_birth_date")
  check(function(x){x[[1]]$birthDate <- "2000-13";x},"invalid_birth_month")
  check(function(x){x[[1]]$gender <- list();x},"invalid_administrative_gender")
  check(function(x){x[[1]]$name <- list(list(family="Not accepted"));x},"unsupported_or_missing_field")
  check(function(x){x[[2]]$status <- "in-progress";x},"unsupported_encounter_status")
  check(function(x){x[[2]]$period$end <- NULL;x},"unsupported_or_missing_field")
  check(function(x){x[[2]]$period$end <- "2025-12-31";x},"inconsistent_visit_period")
  check(function(x){x[[2]]$subject$reference <- "https://example.invalid/Patient/DEMO-P";x},"unsupported_reference")
  check(function(x){x[[2]]$subject$reference <- "Patient/DEMO-NO";x},"dangling_patient_reference")
  check(function(x){x[[2]]$class$code <- "DEMO-WRONG";x},"unmapped_or_ambiguous_concept")
  check(function(x){x[[2]]$class$version <- NULL;x},"unsupported_or_missing_field")
  check(function(x){x[[3]]$status <- "preliminary";x},"unsupported_observation_status")
  check(function(x){x[[3]]$status <- "amended";x},"unsupported_observation_status")
  check(function(x){x[[3]]$dataAbsentReason <- list(text="Synthetic");x},"unsupported_or_missing_field")
  check(function(x){x[[3]]$code$coding <- rep(x[[3]]$code$coding,2L);x},"ambiguous_observation_coding")
  check(function(x){x[[3]]$code$coding[[1]]$code <- "DEMO-UNKNOWN";x},"unmapped_or_ambiguous_concept")
  check(function(x){x[[3]]$valueQuantity$value <- 12.5;x},"exact_r_integer_measurement_required")
  check(function(x){x[[3]]$valueQuantity$value <- Inf;x},"exact_r_integer_measurement_required")
  check(function(x){x[[3]]$valueQuantity$code <- "DEMO-OTHER";x[[3]]$valueQuantity$unit <- "DEMO-OTHER";x},"measurement_unit_mismatch")
  check(function(x){x[[3]]$valueQuantity$unit <- "DEMO-OTHER";x},"explicit_synthetic_unit_required")
  check(function(x){x[[3]]$valueQuantity$comparator <- "<";x},"unsupported_or_missing_field")
  check(function(x){x[[3]]$effectiveDateTime <- "2026-01";x},"explicit_full_date_or_utc_required")
  for(bad in c("2026-01-01T12:00:00","2026-01-01T12:00:00+15:00","2026-01-01T12:00:00+0545","2026-01-01T12:00:00+05:60"))
    check(function(x){x[[3]]$effectiveDateTime <- bad;x},"explicit_full_date_or_utc_required")
  check(function(x){x[[3]]$subject$reference <- "Patient/DEMO-NO";x},"dangling_patient_reference")
  check(function(x){x[[3]]$encounter$reference <- "Encounter/DEMO-NO";x},"dangling_encounter_reference")
  check(function(x){x[[3]]$subject$reference <- "Patient/DEMO-P/_history/1";x},"unsupported_reference")
  check(function(x){x[[3]]$modifierExtension <- list(list(url="https://example.invalid"));x},"unsupported_or_missing_field")
  check(function(x){x[[3]]$resourceType <- "Condition";x},"unsupported_resource_type")
  check(function(x){x[[3]]$id <- "patient-123";x},"synthetic_id_required")
  check(function(x){p<-x[[1]];p$id<-"DEMO-P2";x[[3]]$subject$reference<-"Patient/DEMO-P2";c(x,list(p))},
        "encounter_patient_mismatch")
  check(function(x){x[[2]]$period$start<-"2026-01-01";x[[2]]$period$end<-"2026-01-04";y<-x[[2]];
                    y$id<-"DEMO-V2";y$period$start<-"2026-01-02";y$period$end<-"2026-01-03";c(x,list(y))},
        "overlapping_visit_periods")
})
test_that("absent optional visit and date-only measurement remain missing, never inferred", {
  x <- omop_demo_resources()
  x[[3]]$encounter <- NULL
  x[[3]]$effectiveDateTime <- "2026-01-01"
  got <- run_demo(x)
  expect_true(got$accepted)
  expect_true(is.na(got$tables$MEASUREMENT$visit_occurrence_id))
  expect_true(is.na(got$tables$MEASUREMENT$measurement_datetime))
  expect_identical(got$tables$MEASUREMENT$measurement_date,as.Date("2026-01-01"))
  expect_true("no_visit_inferred"%in%got$ledger$reason)
})

test_that("manifest binds caller provenance and selected type concept outputs", {
  v <- omop_synthetic_vocabulary()
  alt <- v$mapping[v$mapping$role %in% c("visit_type","measurement_type"),]
  alt$source_code <- "DEMO-ALTERNATE"
  alt$concept_id <- c(2000000010L,2000000011L)
  v <- omop_vocabulary(rbind(v$mapping,alt),v$version,TRUE)
  p <- demo_provenance(); p$code <- "DEMO-ALTERNATE"
  a <- run_demo(v=v); b <- run_demo(v=v,prov=p)
  expect_true(a$accepted && b$accepted)
  expect_identical(a$manifest$source_object_set_sha256,b$manifest$source_object_set_sha256)
  expect_identical(a$manifest$vocabulary_sha256,b$manifest$vocabulary_sha256)
  expect_identical(b$manifest$provenance_coding,p)
  expect_identical(b$manifest$selected_type_concepts$visit_type_concept_ids,
                   b$tables$VISIT_OCCURRENCE$visit_type_concept_id)
  expect_identical(b$manifest$selected_type_concepts$measurement_type_concept_ids,
                   b$tables$MEASUREMENT$measurement_type_concept_id)
  expect_false(identical(a$tables,b$tables))
  for(field in c("target_tables_sha256","normalized_ledger_sha256","manifest_sha256")) {
    expect_match(a$manifest[[field]],"^sha256:[0-9a-f]{64}$")
    expect_false(identical(a$manifest[[field]],b$manifest[[field]]))
  }
  x <- omop_demo_resources()
  expect_identical(b$manifest,run_demo(x[c(3,1,2)],v=v,prov=p)$manifest)
  dup <- run_demo(c(x,list(x[[1]])),v=v,prov=p)
  expect_identical(dup$manifest$target_tables_sha256,b$manifest$target_tables_sha256)
  expect_false(identical(dup$manifest$normalized_ledger_sha256,b$manifest$normalized_ledger_sha256))
})

test_that("events before exact birth date refuse, partial birth dates are not imputed", {
  x <- omop_demo_resources()
  x[[2]]$period$start <- x[[2]]$period$end <- "1999-12-31"
  expect_refused(run_demo(x),"event_before_full_birth_date")
  x <- omop_demo_resources()
  x[[3]]$effectiveDateTime <- "2000-02-28T23:59:59Z"
  expect_refused(run_demo(x),"event_before_full_birth_date")
  x[[3]]$effectiveDateTime <- "2000-02-29"
  expect_true(run_demo(x)$accepted)
  x[[1]]$birthDate <- "2000-02"
  x[[3]]$effectiveDateTime <- "2000-01-01"
  expect_true(run_demo(x)$accepted)
  expect_true(is.na(run_demo(x)$tables$PERSON$day_of_birth))
})

test_that("the local day of any country is kept and order uses the instant", {
  x <- omop_demo_resources()
  # The local day decides, although it is still the day before in UTC.
  x[[3]]$effectiveDateTime <- "2000-02-29T08:00:00+09:00"
  b <- run_demo(x)
  expect_true(b$accepted)
  expect_identical(b$tables$MEASUREMENT$measurement_date,as.Date("2000-02-29"))
  expect_identical(b$tables$MEASUREMENT$measurement_datetime,"2000-02-29T08:00:00+09:00")
  x <- omop_demo_resources()
  x[[2]]$period <- list(start="2026-01-01T10:00:00+05:45",end="2026-01-01T06:00:00Z")
  expect_true(run_demo(x)$accepted)
  x[[2]]$period <- list(start="2026-01-01T10:00:00-05:00",end="2026-01-01T12:00:00Z")
  expect_false(run_demo(x)$accepted)
})

test_that("a visit whose local dates are reversed by two offsets is refused", {
  x <- omop_demo_resources()
  # The instants are in order, but the end day would be before the start day.
  x[[2]]$period <- list(start="2026-01-02T01:00:00+14:00",end="2026-01-01T23:00:00Z")
  expect_refused(run_demo(x),"inconsistent_visit_period")
  x[[2]]$period$end <- "2026-01-02T00:00:00Z"
  out <- run_demo(x)
  expect_true(out$accepted)
  expect_identical(out$tables$VISIT_OCCURRENCE$visit_start_date,as.Date("2026-01-02"))
  expect_identical(out$tables$VISIT_OCCURRENCE$visit_end_date,as.Date("2026-01-02"))
})

test_that("visits may share a start or end day, but not another day, as in CDM 5.4", {
  two <- function(a,b) {
    x <- omop_demo_resources()
    y <- x[[2]]; y$id <- "DEMO-V2"
    x[[2]]$period <- list(start=a[[1]],end=a[[2]])
    y$period <- list(start=b[[1]],end=b[[2]])
    x[[3]]$encounter <- NULL
    run_demo(c(x,list(y)))
  }
  stay <- c("2026-01-01","2026-01-03")
  expect_true(two(stay,c("2026-01-03","2026-01-05"))$accepted)
  expect_true(two(stay,c("2026-01-03","2026-01-03"))$accepted)
  expect_true(two(stay,c("2026-01-04","2026-01-05"))$accepted)
  inside <- two(stay,c("2026-01-02","2026-01-02"))
  expect_refused(inside,"overlapping_visit_periods")
  expect_identical(tail(inside$ledger$source_id,1L),"DEMO-V2")
  expect_identical(tail(inside$ledger$input_index,1L),4L)
  expect_refused(two(stay,c("2026-01-02","2026-01-05")),"overlapping_visit_periods")
})

test_that("tables with several rows keep the CDM 5.4 column types", {
  x <- omop_demo_resources()
  y <- x[[3]]; y$id <- "DEMO-M2"; y$encounter <- NULL
  y$effectiveDateTime <- "2026-01-02"; y$valueQuantity$value <- 100000L
  out <- run_demo(c(x,list(y)))
  one <- run_demo(x)$tables$MEASUREMENT
  m <- out$tables$MEASUREMENT
  expect_identical(nrow(m),2L)
  expect_identical(vapply(m,class,""),vapply(one,class,""))
  expect_identical(sort(m$value_source_value),c("100000","12"))
  expect_identical(sum(is.na(m$measurement_datetime)),1L)
  expect_identical(sum(is.na(m$visit_occurrence_id)),1L)
  expect_identical(attr(m,"row.names"),1:2)
  # The fingerprints of 0.0.1.9000 do not change.
  expect_identical(out$manifest$contract,"synthetic-r4-cdm54-preview-v2")
  expect_identical(run_demo(x)$manifest$manifest_sha256,
    "sha256:659fb5e5268e29261e466ee306a1994eef7fe7c34e0475542f9dc85afea2b4c9")
})

test_that("a repeated copy is not blamed for a later identity conflict", {
  x <- omop_demo_resources()
  changed <- x[[1L]]
  changed$birthDate <- "2001"
  x <- c(x,x[1L],list(changed))
  out <- run_demo(x)
  expect_refused(out,"same_identity_content_conflict")
  expect_identical(out$ledger$input_index,5L)
  err <- tryCatch(run_demo(x,strict=TRUE),fhircdm_error=identity)
  expect_identical(err$index,5L)
  expect_identical(err$result,out)
})

test_that("the dictionary requires unique exact fields and one-dimensional columns", {
  v <- omop_synthetic_vocabulary()
  for(field in c("mapping","sha256","version","synthetic")) {
    bad <- v
    names(bad)[names(bad)==field] <- paste0(field,"Backup")
    expect_refused(run_demo(v=bad,version=v$version,hash=v$sha256),"explicit_vocabulary_pin_required")
    dup <- structure(c(v,v[field]),class=class(v))
    expect_refused(run_demo(v=dup),"explicit_vocabulary_pin_required")
  }
  bad <- v
  bad$mapping$concept_id <- matrix(v$mapping$concept_id,ncol=1L)
  expect_refused(run_demo(v=bad),"invalid_vocabulary_shape")
})

test_that("fractions and offsets survive with exact ordering at nanosecond precision", {
  x <- omop_demo_resources()
  x[[2L]]$period <- list(start="2026-01-01T06:00:00.123456789+05:45",
                         end="2026-01-01T00:15:00.123456789Z")
  x[[3L]]$effectiveDateTime <- "2026-01-01T23:59:59.1200-05:00"
  out <- run_demo(x)
  expect_true(out$accepted)
  expect_identical(out$tables$VISIT_OCCURRENCE$visit_start_datetime,x[[2L]]$period$start)
  expect_identical(out$tables$VISIT_OCCURRENCE$visit_end_datetime,x[[2L]]$period$end)
  expect_identical(out$tables$MEASUREMENT$measurement_datetime,x[[3L]]$effectiveDateTime)
  expect_identical(out$tables$MEASUREMENT$measurement_date,as.Date("2026-01-01"))
  expect_identical(out$manifest,run_demo(rev(x))$manifest)
  x[[2L]]$period$end <- "2026-01-01T00:15:00.123456788Z"
  expect_refused(run_demo(x),"inconsistent_visit_period")
  x[[2L]]$period <- list(start="2026-01-01T01:00:00.1+01:00",end="2026-01-01T00:00:00.100Z")
  expect_true(run_demo(x)$accepted)
  x[[2L]]$period$end <- "2026-01-01T00:00:00Z"
  expect_refused(run_demo(x),"inconsistent_visit_period")
  x[[2L]]$period$end <- "2026-01-01T00:00:01Z"
  expect_true(run_demo(x)$accepted)
  for(bad in c(".Z",".001",".1234567890Z",",5Z",".2+14:01",".1+04:60")) {
    x[[3L]]$effectiveDateTime <- paste0("2026-01-01T12:00:00",bad)
    expect_refused(run_demo(x),"explicit_full_date_or_utc_required")
  }
})
