# New narrowly bounded actual Drug Administration preview, preserving both old APIs.
.omop_drug_columns <- c("role","source_system","source_version","source_code",
                        "concept_id","domain","unit_system","unit_code")
omop_drug_vocabulary <- function(event_vocabulary,mapping,version,synthetic=FALSE) {
  if(!identical(synthetic,TRUE)||!.omop_demo_code(version)||
      !inherits(event_vocabulary,c("fhircdm_event_vocabulary","fhiromopflow_event_vocabulary")))
    .omop_stop("synthetic_drug_vocabulary_required")
  ev <- omop_event_vocabulary(event_vocabulary$base,event_vocabulary$mapping,event_vocabulary$version,TRUE)
  if(!identical(ev$sha256,event_vocabulary$sha256)) .omop_stop("event_vocabulary_pin_mismatch")
  if(!identical(class(mapping),"data.frame")||nrow(mapping)<1L||nrow(mapping)>1000L||
     !identical(names(mapping),.omop_drug_columns)) .omop_stop("invalid_drug_vocabulary_shape")
  chars <- setdiff(names(mapping),"concept_id")
  if(!all(vapply(mapping[chars],function(x)is.character(x)&&is.null(attributes(x)),logical(1)))||
     !is.numeric(mapping$concept_id)||!is.null(attributes(mapping$concept_id))||
     anyNA(mapping$concept_id)||any(!is.finite(mapping$concept_id))||
     any(mapping$concept_id!=floor(mapping$concept_id))||
     any(mapping$concept_id<2000000000|mapping$concept_id>2147483647))
    .omop_stop("synthetic_custom_concept_ids_required")
  roles <- c(drug="Drug",drug_type="Type Concept")
  if(anyNA(mapping$role)||any(!mapping$role%in%names(roles))||
     anyNA(mapping$domain)||!identical(mapping$domain,unname(roles[mapping$role])))
    .omop_stop("wrong_drug_vocabulary_domain")
  if(!all(vapply(mapping$source_system,.omop_demo_system,logical(1)))||
     !all(vapply(mapping$source_version,.omop_demo_code,logical(1)))||
     !all(vapply(mapping$source_code,.omop_demo_code,logical(1))))
    .omop_stop("synthetic_source_codes_required")
  # Each synthetic Drug product explicitly represents a countable fixed-dose unit.
  # No ingredient strength, volume, mass, conversion, or clinical dose interpretation.
  product <- mapping$role=="drug"
  if(any(!is.na(mapping$unit_system[!product]))||any(!is.na(mapping$unit_code[!product]))||
     !all(vapply(mapping$unit_system[product],.omop_demo_system,logical(1)))||
     !all(vapply(mapping$unit_code[product],.omop_demo_code,logical(1))))
    .omop_stop("fixed_dose_unit_contract_required")
  keys <- paste(mapping$role,mapping$source_system,mapping$source_version,mapping$source_code,sep="|")
  if(anyDuplicated(keys)||anyDuplicated(c(ev$base$mapping$concept_id,ev$mapping$concept_id,mapping$concept_id)))
    .omop_stop("ambiguous_drug_vocabulary")
  canonical <- mapping[order(keys,method="radix"),.omop_drug_columns,drop=FALSE]
  canonical$concept_id <- as.integer(canonical$concept_id)
  row.names(canonical) <- NULL
  fp <- paste0("sha256:",.omop_sha(.omop_json(list(contract="synthetic-fixed-dose-drug-v1",
    version=version,event_version=ev$version,event_sha256=ev$sha256,mapping=canonical))))
  structure(list(version=version,sha256=fp,synthetic=TRUE,event=ev,mapping=canonical,
     scope="nonstandard toy product/unit-count concepts; never OMOP vocabulary"),class=c("fhircdm_drug_vocabulary","fhiromopflow_drug_vocabulary"))
}
omop_synthetic_drug_vocabulary <- function() {
  system <- "https://example.invalid/omop-preview/"
  m <- data.frame(role=c("drug","drug_type"),source_system=paste0(system,c("drug-product","provenance")),
    source_version=rep("DEMO-V1",2),source_code=c("DEMO-FIXED-DOSE","DEMO-EXTRACT"),
    concept_id=as.integer(2000000010:2000000011),domain=c("Drug","Type Concept"),
    unit_system=c(paste0(system,"count-unit"),NA_character_),unit_code=c("DEMO-COUNT",NA_character_),
    stringsAsFactors=FALSE)
  omop_drug_vocabulary(omop_synthetic_event_vocabulary(),m,"DEMO-CDM54-DRUG-V1",TRUE)
}
omop_drug_demo_resources <- function() {
  old <- omop_event_demo_resources()
  c(old,list(list(resourceType="MedicationAdministration",id="DEMO-A",status="completed",
    medicationCodeableConcept=list(coding=list(list(system="https://example.invalid/omop-preview/drug-product",
      version="DEMO-V1",code="DEMO-FIXED-DOSE"))),
    subject=list(reference="Patient/DEMO-P"),context=list(reference="Encounter/DEMO-V"),
    effectivePeriod=list(start="2026-01-01T11:10:00Z",end="2026-01-01T11:20:00Z"),
    dosage=list(dose=list(value=1L,system="https://example.invalid/omop-preview/count-unit",
      unit="DEMO-COUNT",code="DEMO-COUNT")))))
}
.omop_drug_template <- function() data.frame(
  drug_exposure_id=integer(),person_id=integer(),drug_concept_id=integer(),
  drug_exposure_start_date=as.Date(character()),drug_exposure_start_datetime=character(),
  drug_exposure_end_date=as.Date(character()),drug_exposure_end_datetime=character(),
  verbatim_end_date=as.Date(character()),drug_type_concept_id=integer(),stop_reason=character(),
  refills=integer(),quantity=numeric(),days_supply=integer(),sig=character(),route_concept_id=integer(),
  lot_number=character(),provider_id=integer(),visit_occurrence_id=integer(),visit_detail_id=integer(),
  drug_source_value=character(),drug_source_concept_id=integer(),route_source_value=character(),
  dose_unit_source_value=character(),stringsAsFactors=FALSE)

omop_preview_drugs <- function(resources,vocabulary,expected_vocabulary_version,
                                expected_vocabulary_sha256,source_scope,provenance,
                                fhir_version="4.0.1",cdm_version="5.4",strict=TRUE) {
  if(!identical(strict,TRUE)&&!identical(strict,FALSE)) .omop_stop("invalid_strict_mode")
  ledger <- data.frame(input_index=integer(),resource_type=character(),source_id=character(),
    omop_table=character(),omop_id=integer(),field=character(),status=character(),reason=character(),
    source_system=character(),source_version=character(),source_value=character(),
    target_concept_id=integer(),stringsAsFactors=FALSE)
  cur_index <- NA_integer_; cur_type <- cur_id <- NA_character_
  abort <- function(code) .omop_stop(code,cur_index,cur_type)
  add <- function(table=NA_character_,id=NA_integer_,field,status,reason,
                  system=NA_character_,version=NA_character_,value=NA_character_,concept=NA_integer_) {
    ledger <<- rbind(ledger,data.frame(input_index=cur_index,resource_type=cur_type,source_id=cur_id,
      omop_table=table,omop_id=id,field=field,status=status,reason=reason,source_system=system,
      source_version=version,source_value=value,target_concept_id=concept,stringsAsFactors=FALSE))
  }
  hash_json <- function(x) paste0("sha256:",.omop_sha(.omop_json(x)))
  work <- function() {
    if(!identical(fhir_version,"4.0.1")||!identical(cdm_version,"5.4")) abort("unsupported_version")
    if(!.omop_scalar(source_scope,64L)||!grepl("^demo-[A-Za-z0-9.-]+$",source_scope)) abort("synthetic_scope_required")
    if(!inherits(vocabulary,c("fhircdm_drug_vocabulary","fhiromopflow_drug_vocabulary"))||!identical(vocabulary$synthetic,TRUE)||
       !.omop_scalar(expected_vocabulary_sha256,71L)||!grepl("^sha256:[0-9a-f]{64}$",expected_vocabulary_sha256))
      abort("explicit_drug_vocabulary_pin_required")
    v <- omop_drug_vocabulary(vocabulary$event,vocabulary$mapping,vocabulary$version,TRUE)
    if(!identical(v$version,expected_vocabulary_version)||!identical(v$sha256,expected_vocabulary_sha256)||
       !identical(v$sha256,vocabulary$sha256)) abort("drug_vocabulary_pin_mismatch")
    prov <- .omop_coding(provenance,abort)
    if(!is.list(resources)||!is.null(attributes(resources))||length(resources)<1L||length(resources)>1000L)
      abort("plain_bounded_resource_list_required")
    types <- keys <- wires <- character(length(resources)); items <- vector("list",length(resources))
    allowed <- c("Patient","Encounter","Observation","Condition","Procedure","MedicationAdministration")
    for(i in seq_along(resources)) {
      cur_index <<- as.integer(i);cur_type <<- cur_id <<- NA_character_
      x <- resources[[i]]
      if(!is.list(x)||is.object(x)||!identical(names(attributes(x)),"names")||anyNA(names(x))||
         anyDuplicated(names(x))||!.omop_scalar(x[["resourceType"]])||!x[["resourceType"]]%in%allowed)
        abort("unsupported_resource_type")
      cur_type <<- x[["resourceType"]]
      if(!.omop_demo_code(x[["id"]])) abort("synthetic_id_required")
      cur_id <<- x[["id"]];types[[i]] <- cur_type;keys[[i]] <- paste(cur_type,cur_id,sep="/")
      if(cur_type!="MedicationAdministration") next
      required <- c("resourceType","id","status","medicationCodeableConcept","subject","effectivePeriod","dosage")
      .omop_object(x,c(required,"context"),required,abort)
      if(!identical(x$status,"completed")) abort("unsupported_administration_status")
      subject <- .omop_reference(x$subject,"Patient",abort)
      encounter <- if("context"%in%names(x)) .omop_reference(x$context,"Encounter",abort) else NA_character_
      .omop_object(x$medicationCodeableConcept,"coding","coding",abort)
      cc <- x$medicationCodeableConcept$coding
      if(!is.list(cc)||!is.null(attributes(cc))||length(cc)!=1L) abort("ambiguous_medication_coding")
      coding <- .omop_coding(cc[[1L]],abort)
      .omop_object(x$effectivePeriod,c("start","end"),c("start","end"),abort)
      start <- .omop_temporal(x$effectivePeriod$start,abort);end <- .omop_temporal(x$effectivePeriod$end,abort)
      if(!start$timed||!end$timed||start$text>end$text) abort("explicit_complete_utc_administration_period_required")
      .omop_object(x$dosage,"dose","dose",abort)
      dose <- x$dosage$dose
      .omop_object(dose,c("value","unit","system","code"),c("value","unit","system","code"),abort)
      if(!is.integer(dose$value)||length(dose$value)!=1L||is.na(dose$value)||
         !is.null(attributes(dose$value))||dose$value<=0L) abort("positive_exact_integer_dose_count_required")
      if(!.omop_demo_system(dose$system)||!.omop_demo_code(dose$unit)||!identical(dose$unit,dose$code))
        abort("explicit_synthetic_unit_required")
      product <- .omop_lookup(v,"drug",coding,abort)
      prov_map <- .omop_lookup(v,"drug_type",prov,abort)
      if(!identical(product$unit_system[[1L]],dose$system)||!identical(product$unit_code[[1L]],dose$code))
        abort("drug_unit_mismatch")
      items[[i]] <- list(coding=coding,subject=subject,encounter=encounter,start=start,end=end,
        dose=dose,concept=product$concept_id[[1L]],type_concept=prov_map$concept_id[[1L]])
      wires[[i]] <- .omop_json(.omop_canonical(x))
    }
    base_idx <- which(types!="MedicationAdministration")
    if(!length(base_idx)||!any(types[base_idx]=="Patient")) abort("dangling_patient_reference")
    e <- v$event
    old <- omop_preview_events(unname(resources[base_idx]),e,e$version,e$sha256,source_scope,prov,fhir_version,cdm_version,FALSE)
    if(nrow(old$ledger)) {old$ledger$input_index <- base_idx[old$ledger$input_index];ledger <<- old$ledger}
    if(!old$accepted) {
      terminal <- old$ledger[nrow(old$ledger),,drop=FALSE]
      cur_index <<- terminal$input_index;cur_type <<- terminal$resource_type;cur_id <<- terminal$source_id
      if(nrow(ledger)) ledger <<- ledger[-nrow(ledger),,drop=FALSE]
      abort(old$reason)
    }
    for(i in base_idx) wires[[i]] <- .omop_json(.omop_canonical(resources[[i]]))
    for(key in unique(keys[duplicated(keys)])) {
      idx <- which(keys==key)
      if(length(unique(wires[idx]))!=1L) {
        j <- idx[[2L]];cur_index <<- as.integer(j);cur_type <<- types[[j]];cur_id <<- resources[[j]]$id
        abort("same_identity_content_conflict")
      }
    }
    unique_idx <- which(!duplicated(keys));ord <- unique_idx[order(keys[unique_idx],method="radix")]
    all_keys <- keys[ord];ids <- vapply(paste(source_scope,fhir_version,all_keys,sep="|"),.omop_key_id,integer(1))
    if(anyDuplicated(ids)) abort("surrogate_id_collision")
    names(ids) <- all_keys
    old_keys <- paste(old$identity$resource_type,old$identity$source_id,sep="/")
    if(!identical(unname(ids[old_keys]),old$identity$omop_id)) abort("internal_identity_mismatch")
    tables <- c(old$tables,list(DRUG_EXPOSURE=.omop_drug_template()))
    all_tables <- c(Patient="PERSON",Encounter="VISIT_OCCURRENCE",Observation="MEASUREMENT",
      Condition="CONDITION_OCCURRENCE",Procedure="PROCEDURE_OCCURRENCE",MedicationAdministration="DRUG_EXPOSURE")
    identity <- data.frame(source_scope=source_scope,fhir_version=fhir_version,resource_type=types[ord],
      source_id=sub("^[^/]+/","",all_keys),omop_table=unname(all_tables[types[ord]]),omop_id=unname(ids),
      object_fingerprint=vapply(wires[ord],function(w)paste0("sha256:",.omop_sha(w)),""),stringsAsFactors=FALSE)
    for(i in ord[types[ord]=="MedicationAdministration"]) {
      cur_index <<- as.integer(i);cur_type <<- types[[i]];cur_id <<- resources[[i]]$id
      x <- items[[i]];id <- unname(ids[[keys[[i]]]]);table <- "DRUG_EXPOSURE"
      if(!x$subject%in%all_keys) abort("dangling_patient_reference")
      person <- unname(ids[[x$subject]])
      p <- tables$PERSON[match(person,tables$PERSON$person_id),,drop=FALSE]
      if(anyNA(c(p$person_id,p$year_of_birth,p$month_of_birth,p$day_of_birth))) abort("complete_birth_date_required_for_drug")
      birth <- as.Date(sprintf("%04d-%02d-%02d",p$year_of_birth,p$month_of_birth,p$day_of_birth))
      if(x$start$date<birth) abort("administration_before_birth")
      visit <- NA_integer_
      if(!is.na(x$encounter)) {
        if(!x$encounter%in%all_keys) abort("dangling_encounter_reference")
        visit <- unname(ids[[x$encounter]])
        vr <- tables$VISIT_OCCURRENCE[match(visit,tables$VISIT_OCCURRENCE$visit_occurrence_id),,drop=FALSE]
        if(is.na(vr$person_id)||!identical(vr$person_id,person)) abort("encounter_patient_mismatch")
        if(x$start$date<vr$visit_start_date||x$end$date>vr$visit_end_date||
          (!is.na(vr$visit_start_datetime)&&(x$start$text<vr$visit_start_datetime||x$end$text>vr$visit_end_datetime)))
          abort("administration_outside_explicit_visit")
        add(table,id,"context","mapped","exact_local_same_patient_visit",value=x$encounter)
      } else add(table,id,"context","unknown","no_visit_inferred")
      add(table,id,"id","mapped","scoped_synthetic_surrogate",value=cur_id)
      add(table,id,"subject","mapped","exact_local_patient_reference",value=x$subject)
      add(table,id,"medicationCodeableConcept.coding","mapped","synthetic_fixed_dose_product_not_standard",
        x$coding$system,x$coding$version,x$coding$code,x$concept)
      add(table,id,"status","retained","explicit_completed_administration_gate",
        "http://terminology.hl7.org/CodeSystem/medication-admin-status",value="completed")
      add(table,id,"provenance","mapped","explicit_caller_synthetic_administration_type_concept",prov$system,prov$version,prov$code,x$type_concept)
      add(table,id,"effectivePeriod.start","mapped","explicit_utc_administration_start",value=x$start$text)
      add(table,id,"effectivePeriod.end","mapped","explicit_utc_administration_end_not_pharmacokinetics",value=x$end$text)
      add(table,id,"dosage.dose","mapped","exact_synthetic_fixed_dose_unit_count",x$dose$system,value=x$dose$code)
      add(table,id,"quantity","mapped","positive_integer_count_no_conversion",value=as.character(x$dose$value))
      add(table,id,"days_supply","unknown","no_supply_or_refill_inferred")
      fields <- list(drug_exposure_id=id,person_id=person,drug_concept_id=x$concept,
        drug_exposure_start_date=x$start$date,drug_exposure_start_datetime=x$start$datetime,
        drug_exposure_end_date=x$end$date,drug_exposure_end_datetime=x$end$datetime,
        verbatim_end_date=x$end$date,drug_type_concept_id=x$type_concept,quantity=as.numeric(x$dose$value),
        visit_occurrence_id=visit,drug_source_value=x$coding$code,drug_source_concept_id=0L,
        dose_unit_source_value=x$dose$code)
      tables[[table]] <- rbind(tables[[table]],.omop_row(.omop_drug_template(),fields))
      count <- sum(keys==keys[[i]])
      if(count>1L) add(table,id,"replay","deduplicated","exact_same_scope_object",value=as.character(count))
    }
    manifest <- list(contract="synthetic-r4-cdm54-drug-preview-v1",fhir_version=fhir_version,
      cdm_version=cdm_version,source_scope=source_scope,input_records=length(resources),
      unique_resources=length(ord),exact_duplicate_records=length(resources)-length(ord),
      output_rows=sum(vapply(tables,nrow,integer(1))),vocabulary_version=v$version,vocabulary_sha256=v$sha256,
      event_vocabulary_sha256=v$event$sha256,synthetic_vocabulary=TRUE,
      source_representation="canonical bounded R objects; original wire unavailable",
      source_object_set_sha256=paste0("sha256:",.omop_sha(paste(wires[ord],collapse="\n"))),
      source_identity_sha256=hash_json(identity[setdiff(names(identity),"object_fingerprint")]),
      provenance_coding=prov,selected_type_concepts=c(old$manifest$selected_type_concepts,list(
        drug_type_concept_ids=sort(unique(tables$DRUG_EXPOSURE$drug_type_concept_id)))),
      target_tables_sha256=hash_json(tables),normalized_ledger_sha256=hash_json(ledger[setdiff(names(ledger),"input_index")]),
      event_preview_manifest_sha256=old$manifest$manifest_sha256,remote_writes=FALSE,
      clinical_validation="not_performed",complete_cdm=FALSE)
    manifest$manifest_sha256 <- hash_json(manifest)
    list(accepted=TRUE,tables=tables,identity=identity,ledger=ledger,manifest=manifest,
      scope="only synthetic six-table CDM 5.4 preview; not real OMOP")
  }
  tryCatch(work(),fhircdm_error=function(e) {
    if(nrow(ledger)) ledger$status <<- rep("not_emitted",nrow(ledger))
    add(field="resource",status="rejected",reason=e$code)
    result <- list(accepted=FALSE,tables=NULL,identity=NULL,ledger=ledger,manifest=NULL,reason=e$code,remote_writes=FALSE)
    if(strict) {e$result <- result;stop(e)}
    result
  })
}
