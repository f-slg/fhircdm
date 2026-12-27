# Extension contract: keep the original three-table API and vocabulary immutable.
.omop_event_roles <- c(condition="Condition",procedure="Procedure",
                       condition_type="Type Concept",procedure_type="Type Concept")
.omop_event_columns <- c("role","source_system","source_version","source_code","concept_id","domain")

#' Construct a separate synthetic vocabulary extension for actual events.
omop_event_vocabulary <- function(base_vocabulary,mapping,version,synthetic=FALSE) {
  if(!identical(synthetic,TRUE)||!.omop_demo_code(version)||
     !inherits(base_vocabulary,c("fhircdm_vocabulary","fhiromopflow_vocabulary"))||
     !identical(base_vocabulary$synthetic,TRUE)) .omop_stop("synthetic_event_vocabulary_required")
  base <- omop_vocabulary(base_vocabulary$mapping,base_vocabulary$version,synthetic=TRUE)
  if(!identical(base$sha256,base_vocabulary$sha256)) .omop_stop("base_vocabulary_pin_mismatch")
  if(!identical(class(mapping),"data.frame")||nrow(mapping)<1L||nrow(mapping)>1000L||
     !identical(names(mapping),.omop_event_columns)) .omop_stop("invalid_event_vocabulary_shape")
  chars <- setdiff(names(mapping),"concept_id")
  if(!all(vapply(mapping[chars],function(x)is.character(x)&&is.null(attributes(x)),logical(1)))||
     !is.numeric(mapping$concept_id)||!is.null(attributes(mapping$concept_id))||
     anyNA(mapping$concept_id)||any(!is.finite(mapping$concept_id))||
     any(mapping$concept_id!=floor(mapping$concept_id))||
     any(mapping$concept_id<2000000000|mapping$concept_id>2147483647))
    .omop_stop("synthetic_custom_concept_ids_required")
  if(anyNA(mapping$role)||any(!mapping$role%in%names(.omop_event_roles))||
     anyNA(mapping$domain)||!identical(mapping$domain,unname(.omop_event_roles[mapping$role])))
    .omop_stop("wrong_event_vocabulary_domain")
  if(!all(vapply(mapping$source_system,.omop_demo_system,logical(1)))||
     !all(vapply(mapping$source_version,.omop_demo_code,logical(1)))||
     !all(vapply(mapping$source_code,.omop_demo_code,logical(1))))
    .omop_stop("synthetic_source_codes_required")
  keys <- paste(mapping$role,mapping$source_system,mapping$source_version,mapping$source_code,sep="|")
  if(anyDuplicated(keys)||anyDuplicated(c(base$mapping$concept_id,mapping$concept_id)))
    .omop_stop("ambiguous_event_vocabulary")
  canonical <- mapping[order(keys,method="radix"),.omop_event_columns,drop=FALSE]
  canonical$concept_id <- as.integer(canonical$concept_id)
  row.names(canonical) <- NULL
  fp <- paste0("sha256:",.omop_sha(.omop_json(list(contract="synthetic-event-mapping-v1",
    version=version,base_version=base$version,base_sha256=base$sha256,mapping=canonical))))
  structure(list(version=version,sha256=fp,synthetic=TRUE,base=base,mapping=canonical,
    scope="nonstandard synthetic custom concepts only; never OMOP vocabulary"),
    class=c("fhircdm_event_vocabulary","fhiromopflow_event_vocabulary"))
}

#' Synthetic event dictionary extension; no real OMOP concepts.
omop_synthetic_event_vocabulary <- function() {
  base <- "https://example.invalid/omop-preview/"
  m <- data.frame(role=c("condition","procedure","condition_type","procedure_type"),
    source_system=paste0(base,c("condition-code","procedure-code","provenance","provenance")),
    source_version=rep("DEMO-V1",4L),
    source_code=c("DEMO-CONDITION","DEMO-PROCEDURE","DEMO-EXTRACT","DEMO-EXTRACT"),
    concept_id=as.integer(2000000006:2000000009),
    domain=c("Condition","Procedure","Type Concept","Type Concept"),stringsAsFactors=FALSE)
  omop_event_vocabulary(omop_synthetic_vocabulary(),m,"DEMO-CDM54-EVENTS-V1",synthetic=TRUE)
}

#' Synthetic closed snapshot with one explicit Condition and one Procedure.
omop_event_demo_resources <- function() {
  base <- "https://example.invalid/omop-preview/"
  cc <- function(s,c) list(coding=list(list(system=s,code=c)))
  code <- function(s,c) list(coding=list(list(system=paste0(base,s),version="DEMO-V1",code=c)))
  c(omop_demo_resources(),list(
    list(resourceType="Condition",id="DEMO-C",
      clinicalStatus=cc("http://terminology.hl7.org/CodeSystem/condition-clinical","active"),
      verificationStatus=cc("http://terminology.hl7.org/CodeSystem/condition-ver-status","confirmed"),
      code=code("condition-code","DEMO-CONDITION"),subject=list(reference="Patient/DEMO-P"),
      encounter=list(reference="Encounter/DEMO-V"),onsetDateTime="2026-01-01"),
    list(resourceType="Procedure",id="DEMO-R",status="completed",
      code=code("procedure-code","DEMO-PROCEDURE"),subject=list(reference="Patient/DEMO-P"),
      encounter=list(reference="Encounter/DEMO-V"),performedDateTime="2026-01-01T11:00:00Z")))
}

.omop_event_templates <- function() list(
  CONDITION_OCCURRENCE=data.frame(condition_occurrence_id=integer(),person_id=integer(),
    condition_concept_id=integer(),condition_start_date=as.Date(character()),
    condition_start_datetime=character(),condition_end_date=as.Date(character()),
    condition_end_datetime=character(),condition_type_concept_id=integer(),
    condition_status_concept_id=integer(),stop_reason=character(),provider_id=integer(),
    visit_occurrence_id=integer(),visit_detail_id=integer(),condition_source_value=character(),
    condition_source_concept_id=integer(),condition_status_source_value=character(),stringsAsFactors=FALSE),
  PROCEDURE_OCCURRENCE=data.frame(procedure_occurrence_id=integer(),person_id=integer(),
    procedure_concept_id=integer(),procedure_date=as.Date(character()),procedure_datetime=character(),
    procedure_end_date=as.Date(character()),procedure_end_datetime=character(),
    procedure_type_concept_id=integer(),modifier_concept_id=integer(),quantity=integer(),
    provider_id=integer(),visit_occurrence_id=integer(),visit_detail_id=integer(),
    procedure_source_value=character(),procedure_source_concept_id=integer(),
    modifier_source_value=character(),stringsAsFactors=FALSE)
)
.omop_event_status <- function(x,system,code,abort) {
  .omop_object(x,"coding","coding",abort)
  if(!is.list(x$coding)||!is.null(attributes(x$coding))||length(x$coding)!=1L)
    abort("ambiguous_event_status")
  y <- x$coding[[1L]]
  .omop_object(y,c("system","code"),c("system","code"),abort)
  if(!identical(y$system,system)||!identical(y$code,code))
    abort("unsupported_condition_status")
  y
}
.omop_event_lookup <- function(v,role,coding,abort) {
  m <- v$mapping
  i <- which(m$role==role & m$source_system==coding$system &
               m$source_version==coding$version & m$source_code==coding$code)
  if(length(i)!=1L) abort("unmapped_or_ambiguous_event_concept")
  m$concept_id[[i]]
}

#' Preview five selected CDM 5.4 tables with a separate, pinned synthetic contract.
omop_preview_events <- function(resources,vocabulary,expected_vocabulary_version,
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
    if(!identical(fhir_version,"4.0.1")||!identical(cdm_version,"5.4"))
      abort("unsupported_version")
    if(!.omop_scalar(source_scope,64L)||!grepl("^demo-[A-Za-z0-9.-]+$",source_scope))
      abort("synthetic_scope_required")
    if(!inherits(vocabulary,c("fhircdm_event_vocabulary","fhiromopflow_event_vocabulary"))||
       !identical(vocabulary$synthetic,TRUE)||
       !.omop_scalar(expected_vocabulary_sha256,71L)||
       !grepl("^sha256:[0-9a-f]{64}$",expected_vocabulary_sha256))
      abort("explicit_event_vocabulary_pin_required")
    v <- omop_event_vocabulary(vocabulary$base,vocabulary$mapping,vocabulary$version,synthetic=TRUE)
    if(!identical(v$version,expected_vocabulary_version)||
       !identical(v$sha256,expected_vocabulary_sha256)||!identical(v$sha256,vocabulary$sha256))
      abort("event_vocabulary_pin_mismatch")
    prov <- .omop_coding(provenance,abort)
    if(!is.list(resources)||!is.null(attributes(resources))||length(resources)<1L||length(resources)>1000L)
      abort("plain_bounded_resource_list_required")
    types <- keys <- wires <- character(length(resources)); items <- vector("list",length(resources))
    valid_types <- c("Patient","Encounter","Observation","Condition","Procedure")
    for(i in seq_along(resources)) {
      cur_index <<- as.integer(i);cur_type <<- cur_id <<- NA_character_
      x <- resources[[i]]
      if(!is.list(x)||is.object(x)||!identical(names(attributes(x)),"names")||
         anyNA(names(x))||anyDuplicated(names(x))||
         !.omop_scalar(x[["resourceType"]])||!x[["resourceType"]]%in%valid_types)
        abort("unsupported_resource_type")
      type <- x[["resourceType"]];cur_type <<- type
      if(!.omop_demo_code(x[["id"]])) abort("synthetic_id_required")
      cur_id <<- x[["id"]]; types[[i]] <- type; keys[[i]] <- paste(type,cur_id,sep="/")
      if(!type%in%c("Condition","Procedure")) next
      condition <- type=="Condition"
      date_field <- if(condition)"onsetDateTime" else "performedDateTime"
      status_fields <- if(condition)c("clinicalStatus","verificationStatus") else "status"
      needed <- c("resourceType","id","subject","code",date_field,status_fields)
      .omop_object(x,c(needed,"encounter"),needed,abort)
      if(condition) {
        clinical <- .omop_event_status(x$clinicalStatus,
          "http://terminology.hl7.org/CodeSystem/condition-clinical","active",abort)
        verification <- .omop_event_status(x$verificationStatus,
          "http://terminology.hl7.org/CodeSystem/condition-ver-status","confirmed",abort)
        status <- list(clinicalStatus=clinical,verificationStatus=verification)
      } else {
        if(!identical(x$status,"completed")) abort("unsupported_procedure_status")
        status <- list(status=list(system="http://hl7.org/fhir/event-status",code="completed"))
      }
      subject <- .omop_reference(x$subject,"Patient",abort)
      encounter <- if("encounter"%in%names(x))
        .omop_reference(x$encounter,"Encounter",abort) else NA_character_
      .omop_object(x$code,"coding","coding",abort)
      if(!is.list(x$code$coding)||!is.null(attributes(x$code$coding))||length(x$code$coding)!=1L)
        abort("ambiguous_event_coding")
      coding <- .omop_coding(x$code$coding[[1L]],abort)
      when <- .omop_temporal(x[[date_field]],abort)
      role <- if(condition)"condition" else "procedure"
      items[[i]] <- list(subject=subject,encounter=encounter,coding=coding,when=when,status=status,
        concept=.omop_event_lookup(v,role,coding,abort),
        type_concept=.omop_event_lookup(v,paste0(role,"_type"),prov,abort),date_field=date_field)
      wires[[i]] <- .omop_json(.omop_canonical(x))
    }
    # Reuse unchanged base API, remap original input indices, never publish a partial result.
    base_idx <- which(!types%in%c("Condition","Procedure"))
    if(!length(base_idx)||!any(types[base_idx]=="Patient")) abort("dangling_patient_reference")
    base <- omop_preview(unname(resources[base_idx]),v$base,v$base$version,v$base$sha256,
                         source_scope,prov,fhir_version,cdm_version,strict=FALSE)
    if(nrow(base$ledger)) {
      base$ledger$input_index <- base_idx[base$ledger$input_index]
      ledger <<- base$ledger
    }
    if(!base$accepted) {
      terminal <- base$ledger[nrow(base$ledger),,drop=FALSE]
      cur_index <<- terminal$input_index;cur_type <<- terminal$resource_type;cur_id <<- terminal$source_id
      if(nrow(ledger)>0L) ledger <<- ledger[-nrow(ledger),,drop=FALSE]
      abort(base$reason)
    }
    # Base objects are canonicalized only after base API has validated them.
    for(i in base_idx) wires[[i]] <- .omop_json(.omop_canonical(resources[[i]]))
    new_idx <- which(types%in%c("Condition","Procedure"))
    for(key in unique(keys[new_idx][duplicated(keys[new_idx])])) {
      idx <- which(keys==key)
      if(length(unique(wires[idx]))!=1L) {
        cur_index <<- as.integer(idx[[2L]]);cur_type <<- types[[idx[[2L]]]]
        cur_id <<- resources[[idx[[2L]]]]$id
        abort("same_identity_content_conflict")
      }
    }
    unique_idx <- which(!duplicated(keys))
    ord <- unique_idx[order(keys[unique_idx],method="radix")]
    all_keys <- keys[ord]
    ids <- vapply(paste(source_scope,fhir_version,all_keys,sep="|"),.omop_key_id,integer(1))
    if(anyDuplicated(ids)) abort("surrogate_id_collision")
    names(ids) <- all_keys
    base_keys <- paste(base$identity$resource_type,base$identity$source_id,sep="/")
    if(!identical(unname(ids[base_keys]),base$identity$omop_id)) abort("internal_identity_mismatch")
    tables <- c(base$tables,.omop_event_templates())
    all_tables <- c(Patient="PERSON",Encounter="VISIT_OCCURRENCE",Observation="MEASUREMENT",
                    Condition="CONDITION_OCCURRENCE",Procedure="PROCEDURE_OCCURRENCE")
    identity <- data.frame(source_scope=source_scope,fhir_version=fhir_version,
      resource_type=types[ord],source_id=sub("^[^/]+/","",all_keys),
      omop_table=unname(all_tables[types[ord]]),omop_id=unname(ids),
      object_fingerprint=vapply(wires[ord],function(w)paste0("sha256:",.omop_sha(w)),""),
      stringsAsFactors=FALSE)
    for(i in ord[types[ord]%in%c("Condition","Procedure")]) {
      cur_index <<- as.integer(i);cur_type <<- types[[i]];cur_id <<- resources[[i]]$id
      condition <- cur_type=="Condition"; item <- items[[i]]
      id <- unname(ids[[keys[[i]]]]); table <- unname(all_tables[[cur_type]])
      if(!item$subject%in%all_keys) abort("dangling_patient_reference")
      person <- unname(ids[[item$subject]])
      pi <- match(person,tables$PERSON$person_id)
      if(is.na(pi)) abort("dangling_patient_reference")
      p <- tables$PERSON[pi,,drop=FALSE]
      # Only reject events definitely before the earliest possible known birth date;
      # do not invent a missing month/day in the resulting person row.
      earliest <- as.Date(sprintf("%04d-%02d-%02d",p$year_of_birth,
        if(is.na(p$month_of_birth))1L else p$month_of_birth,
        if(is.na(p$day_of_birth))1L else p$day_of_birth))
      if(is.na(earliest)||item$when$date<earliest) abort("event_before_known_birth")
      visit <- NA_integer_
      if(!is.na(item$encounter)) {
        if(!item$encounter%in%all_keys) abort("dangling_encounter_reference")
        visit <- unname(ids[[item$encounter]])
        vi <- match(visit,tables$VISIT_OCCURRENCE$visit_occurrence_id)
        if(is.na(vi)) abort("dangling_encounter_reference")
        vr <- tables$VISIT_OCCURRENCE[vi,,drop=FALSE]
        if(!identical(vr$person_id,person)) abort("encounter_patient_mismatch")
        # For this bounded completed procedure subset, explicit visit date must
        # encompass the performed date. Condition onset can precede a visit.
        if(!condition && (item$when$date<vr$visit_start_date||item$when$date>vr$visit_end_date||
           (item$when$timed&&!is.na(vr$visit_start_datetime)&&
             (item$when$text<vr$visit_start_datetime||item$when$text>vr$visit_end_datetime))))
          abort("procedure_outside_explicit_visit")
        add(table,id,"encounter","mapped","exact_local_same_patient_visit",value=item$encounter)
      } else add(table,id,"encounter","unknown","no_visit_inferred")
      add(table,id,"id","mapped","scoped_synthetic_surrogate",value=cur_id)
      add(table,id,"subject","mapped","exact_local_patient_reference",value=item$subject)
      add(table,id,"code.coding","mapped","synthetic_nonstandard_concept",
          item$coding$system,item$coding$version,item$coding$code,item$concept)
      add(table,id,"provenance","mapped","explicit_caller_synthetic_type_concept",
          prov$system,prov$version,prov$code,item$type_concept)
      for(n in names(item$status)) add(table,id,n,"retained","explicit_realized_status_gate",
                                  item$status[[n]]$system,NA_character_,item$status[[n]]$code)
      add(table,id,item$date_field,"mapped","explicit_date_or_utc",value=item$when$text)
      if(condition) {
        fields <- list(condition_occurrence_id=id,person_id=person,condition_concept_id=item$concept,
          condition_start_date=item$when$date,condition_start_datetime=item$when$datetime,
          condition_type_concept_id=item$type_concept,visit_occurrence_id=visit,
          condition_source_value=item$coding$code,condition_source_concept_id=0L)
        add(table,id,"condition_status_concept_id","unknown","no_diagnosis_position_inferred")
        add(table,id,"condition_end_date","unknown","no_resolution_inferred")
      } else {
        fields <- list(procedure_occurrence_id=id,person_id=person,procedure_concept_id=item$concept,
          procedure_date=item$when$date,procedure_datetime=item$when$datetime,
          procedure_type_concept_id=item$type_concept,visit_occurrence_id=visit,
          procedure_source_value=item$coding$code,procedure_source_concept_id=0L)
        add(table,id,"procedure_end_date","unknown","no_duration_inferred")
        add(table,id,"quantity","unknown","no_quantity_inferred")
      }
      tables[[table]] <- rbind(tables[[table]],.omop_row(tables[[table]][0L,,drop=FALSE],fields))
      count <- sum(keys==keys[[i]])
      if(count>1L) add(table,id,"replay","deduplicated","exact_same_scope_object",value=as.character(count))
    }
    selected <- c(base$manifest$selected_type_concepts,list(
      condition_type_concept_ids=sort(unique(tables$CONDITION_OCCURRENCE$condition_type_concept_id)),
      procedure_type_concept_ids=sort(unique(tables$PROCEDURE_OCCURRENCE$procedure_type_concept_id))))
    manifest <- list(contract="synthetic-r4-cdm54-events-preview-v1",fhir_version=fhir_version,
      cdm_version=cdm_version,source_scope=source_scope,input_records=length(resources),
      unique_resources=length(ord),exact_duplicate_records=length(resources)-length(ord),
      output_rows=sum(vapply(tables,nrow,integer(1))),vocabulary_version=v$version,
      vocabulary_sha256=v$sha256,base_vocabulary_sha256=v$base$sha256,synthetic_vocabulary=TRUE,
      source_representation="canonical bounded R objects; original wire unavailable",
      source_object_set_sha256=paste0("sha256:",.omop_sha(paste(wires[ord],collapse="\n"))),
      source_identity_sha256=hash_json(identity[setdiff(names(identity),"object_fingerprint")]),
      provenance_coding=prov,selected_type_concepts=selected,
      target_tables_sha256=hash_json(tables),
      normalized_ledger_sha256=hash_json(ledger[setdiff(names(ledger),"input_index")]),
      base_preview_manifest_sha256=base$manifest$manifest_sha256,
      remote_writes=FALSE,clinical_validation="not_performed",complete_cdm=FALSE)
    manifest$manifest_sha256 <- hash_json(manifest)
    list(accepted=TRUE,tables=tables,identity=identity,ledger=ledger,manifest=manifest,
      scope="only synthetic five-table CDM 5.4 preview; not real OMOP")
  }
  tryCatch(work(),fhircdm_error=function(e) {
    if(nrow(ledger)) ledger$status <<- rep("not_emitted",nrow(ledger))
    add(field="resource",status="rejected",reason=e$code)
    result <- list(accepted=FALSE,tables=NULL,identity=NULL,ledger=ledger,manifest=NULL,
                   reason=e$code,remote_writes=FALSE)
    if(strict) {e$result <- result; stop(e)}
    result
  })
}
