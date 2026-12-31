# Only the three named CDM 5.4 table shapes. Optional unpopulated fields
# are typed missing, not guessed. Datetime previews keep the ISO text and
# UTC offset of the source.
.omop_templates <- function() list(
  PERSON=data.frame(person_id=integer(),gender_concept_id=integer(),year_of_birth=integer(),
    month_of_birth=integer(),day_of_birth=integer(),birth_datetime=character(),
    race_concept_id=integer(),ethnicity_concept_id=integer(),location_id=integer(),
    provider_id=integer(),care_site_id=integer(),person_source_value=character(),
    gender_source_value=character(),gender_source_concept_id=integer(),
    race_source_value=character(),race_source_concept_id=integer(),
    ethnicity_source_value=character(),ethnicity_source_concept_id=integer(),stringsAsFactors=FALSE),
  VISIT_OCCURRENCE=data.frame(visit_occurrence_id=integer(),person_id=integer(),visit_concept_id=integer(),
    visit_start_date=as.Date(character()),visit_start_datetime=character(),
    visit_end_date=as.Date(character()),visit_end_datetime=character(),visit_type_concept_id=integer(),
    provider_id=integer(),care_site_id=integer(),visit_source_value=character(),visit_source_concept_id=integer(),
    admitted_from_concept_id=integer(),admitted_from_source_value=character(),
    discharged_to_concept_id=integer(),discharged_to_source_value=character(),
    preceding_visit_occurrence_id=integer(),stringsAsFactors=FALSE),
  MEASUREMENT=data.frame(measurement_id=integer(),person_id=integer(),measurement_concept_id=integer(),
    measurement_date=as.Date(character()),measurement_datetime=character(),measurement_time=character(),
    measurement_type_concept_id=integer(),operator_concept_id=integer(),value_as_number=numeric(),
    value_as_concept_id=integer(),unit_concept_id=integer(),range_low=numeric(),range_high=numeric(),
    provider_id=integer(),visit_occurrence_id=integer(),visit_detail_id=integer(),
    measurement_source_value=character(),measurement_source_concept_id=integer(),
    unit_source_value=character(),unit_source_concept_id=integer(),value_source_value=character(),
    measurement_event_id=integer(),meas_event_field_concept_id=integer(),stringsAsFactors=FALSE)
)
.omop_table <- function(template,rows) {
  # The rows of one table always have the same fields, so bind by column.
  if(!length(rows)) return(template)
  if(!all(names(rows[[1L]])%in%names(template))) .omop_stop("internal_schema_mismatch")
  out <- template[rep(NA_integer_,length(rows)),,drop=FALSE]
  for(n in names(rows[[1L]])) out[[n]] <- do.call(c,lapply(rows,`[[`,n))
  row.names(out) <- NULL
  out
}

.omop_object <- function(x,allowed,required,abort) {
  if(!is.list(x)||is.object(x)||!identical(names(attributes(x)),"names")||
     length(x)<1L||length(x)>32L||anyNA(names(x))||anyDuplicated(names(x))||
     !all(names(x)%in%allowed)||!all(required%in%names(x)))
    abort("unsupported_or_missing_field")
}
.omop_coding <- function(x,abort) {
  .omop_object(x,c("system","version","code"),c("system","version","code"),abort)
  if(!.omop_demo_system(x$system)||!.omop_demo_code(x$version)||!.omop_demo_code(x$code))
    abort("synthetic_coding_required")
  list(system=x$system,version=x$version,code=x$code)
}
.omop_lookup <- function(v,role,coding,abort) {
  m <- v$mapping
  i <- which(m$role==role & m$source_system==coding$system &
             m$source_version==coding$version & m$source_code==coding$code)
  if(length(i)!=1L) abort("unmapped_or_ambiguous_concept")
  m[i,,drop=FALSE]
}
.omop_reference <- function(x,target,abort) {
  .omop_object(x,"reference","reference",abort)
  if(!.omop_scalar(x$reference,75L)||!startsWith(x$reference,paste0(target,"/")))
    abort("unsupported_reference")
  id <- substring(x$reference,nchar(target)+2L)
  if(!.omop_demo_code(id)) abort("unsupported_reference")
  x$reference
}
.omop_valid_date <- function(x) {
  .omop_scalar(x,10L)&&grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$",x)&&
    !startsWith(x,"0000")&&isTRUE(tryCatch(identical(format(as.Date(x,"%Y-%m-%d"),"%Y-%m-%d"),x),
                                         error=function(e)FALSE))
}
.omop_birth <- function(x,abort) {
  if(!.omop_scalar(x,10L)||!grepl("^[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?$",x)||
     startsWith(x,"0000")) abort("missing_or_invalid_birth_year")
  year <- as.integer(substr(x,1L,4L)); month <- day <- NA_integer_
  if(nchar(x)>=7L) {
    month <- as.integer(substr(x,6L,7L))
    if(month<1L||month>12L) abort("invalid_birth_month")
  }
  if(nchar(x)==10L) {
    if(!.omop_valid_date(x)) abort("invalid_birth_date")
    day <- as.integer(substr(x,9L,10L))
  }
  list(year=year,month=month,day=day)
}
.omop_temporal <- function(x,abort) {
  if(.omop_valid_date(x)) return(list(date=as.Date(x),datetime=NA_character_,text=x,timed=FALSE,
                                        instant=as.numeric(as.Date(x)),nanos=0L))
  pattern <- paste0("^[0-9]{4}-[0-9]{2}-[0-9]{2}T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]",
                    "([.][0-9]{1,9})?(Z|[+-](0[0-9]|1[0-3]):[0-5][0-9]|[+-]14:00)$")
  if(!.omop_scalar(x,35L)||!grepl(pattern,x)||
     !.omop_valid_date(substr(x,1L,10L))) abort("explicit_full_date_or_utc_required")
  # The date is the local day written in the source; order uses the instant.
  # Keep sub-second digits separate from epoch seconds to avoid rounding.
  zone <- if(endsWith(x,"Z")) "Z" else substring(x,nchar(x)-5L)
  fraction <- substr(x,21L,nchar(x)-nchar(zone))
  nanos <- as.integer(substr(paste0(fraction,"000000000"),1L,9L))
  shift <- if(zone=="Z") 0 else (if(startsWith(zone,"-")) -60 else 60)*
    (60*as.integer(substr(zone,2L,3L))+as.integer(substr(zone,5L,6L)))
  instant <- as.numeric(as.POSIXct(substr(x,1L,19L),format="%Y-%m-%dT%H:%M:%S",tz="UTC"))-shift
  list(date=as.Date(substr(x,1L,10L)),datetime=x,text=x,timed=TRUE,instant=instant,nanos=nanos)
}
.omop_key_id <- function(key) {
  # Positive 31-bit deterministic surrogate from scoped source key. Reject
  # collisions across the whole supplied snapshot; no global registry claim.
  h <- .omop_sha(key)
  a <- strtoi(substr(h,1L,4L),16L); b <- strtoi(substr(h,5L,8L),16L)
  as.integer((as.double(a)*65536 + b)%%2147483646 + 1)
}
.omop_canonical <- function(x) {
  if(!is.list(x)) return(x)
  if(!is.null(names(x))) x <- x[order(names(x),method="radix")]
  lapply(x,.omop_canonical)
}

#' Build a fail-closed synthetic FHIR R4 to OMOP CDM 5.4 preview.
omop_preview <- function(resources,vocabulary,expected_vocabulary_version,
                          expected_vocabulary_sha256,source_scope,provenance,
                          fhir_version="4.0.1",cdm_version="5.4",strict=TRUE) {
  if(!identical(strict,TRUE)&&!identical(strict,FALSE)) .omop_stop("invalid_strict_mode")
  template <- data.frame(input_index=integer(),resource_type=character(),source_id=character(),
                       omop_table=character(),omop_id=integer(),field=character(),
                       status=character(),reason=character(),source_system=character(),
                       source_version=character(),source_value=character(),
                       target_concept_id=integer(),stringsAsFactors=FALSE)
  entries <- list()
  current_type <- NA_character_; current_index <- NA_integer_; current_id <- NA_character_
  abort <- function(code) .omop_stop(code,current_index,current_type)
  add <- function(table=NA_character_,id=NA_integer_,field,status,reason,system=NA_character_,
                  version=NA_character_,value=NA_character_,concept=NA_integer_) {
    entries[[length(entries)+1L]] <<- list(input_index=current_index,resource_type=current_type,
      source_id=current_id,omop_table=table,omop_id=id,field=field,status=status,
      reason=reason,source_system=system,source_version=version,source_value=value,
      target_concept_id=concept)
  }
  work <- function() {
    if(!identical(fhir_version,"4.0.1")||!identical(cdm_version,"5.4"))
      abort("unsupported_version")
    if(!.omop_scalar(source_scope,64L)||!grepl("^demo-[A-Za-z0-9.-]+$",source_scope))
      abort("synthetic_scope_required")
    if(!inherits(vocabulary,c("fhircdm_vocabulary","fhiromopflow_vocabulary"))||
       !is.list(vocabulary)||anyDuplicated(names(vocabulary))||
       !all(c("mapping","version","sha256","synthetic")%in%names(vocabulary))||
       !identical(vocabulary[["synthetic"]],TRUE)||
       !.omop_scalar(expected_vocabulary_sha256,71L)||
       !grepl("^sha256:[0-9a-f]{64}$",expected_vocabulary_sha256))
      abort("explicit_vocabulary_pin_required")
    v <- omop_vocabulary(vocabulary[["mapping"]],vocabulary[["version"]],synthetic=TRUE)
    if(!identical(v$version,expected_vocabulary_version)||
       !identical(v$sha256,expected_vocabulary_sha256)||
       !identical(v$sha256,vocabulary[["sha256"]])) abort("vocabulary_pin_mismatch")
    prov <- .omop_coding(provenance,abort)
    if(!is.list(resources)||!is.null(attributes(resources))||length(resources)<1L||length(resources)>1000L)
      abort("plain_bounded_resource_list_required")
    parsed <- vector("list",length(resources))
    keys <- hashes <- wires <- character(length(resources))
    for(i in seq_along(resources)) {
      current_index <<- as.integer(i); current_type <<- current_id <<- NA_character_
      x <- resources[[i]]
      if(!is.list(x)||is.null(names(x))||anyDuplicated(names(x))||
         !.omop_scalar(x[["resourceType"]])||
         !x[["resourceType"]]%in%c("Patient","Encounter","Observation"))
        abort("unsupported_resource_type")
      current_type <<- x[["resourceType"]]
      type <- current_type
      if(!.omop_demo_code(x[["id"]])) abort("synthetic_id_required")
      current_id <<- x[["id"]]
      prefix <- c("resourceType","id")
      if(type=="Patient") {
        .omop_object(x,c(prefix,"birthDate","gender"),c(prefix,"birthDate"),abort)
        birth <- .omop_birth(x$birthDate,abort)
        gender <- if("gender"%in%names(x)) x[["gender"]] else NA_character_
        # Explicit JSON null, non-scalar, and attributes not silently omitted.
        if("gender"%in%names(x)&&(!.omop_scalar(x[["gender"]])||
           !x[["gender"]]%in%c("male","female","other","unknown")))
          abort("invalid_administrative_gender")
        item <- list(birth=birth,gender=gender,birth_source=x$birthDate)
      } else if(type=="Encounter") {
        wanted <- c(prefix,"status","class","subject","period")
        .omop_object(x,wanted,wanted,abort)
        if(!identical(x$status,"finished")) abort("unsupported_encounter_status")
        subject <- .omop_reference(x$subject,"Patient",abort)
        coding <- .omop_coding(x$class,abort)
        .omop_object(x$period,c("start","end"),c("start","end"),abort)
        start <- .omop_temporal(x$period$start,abort); end <- .omop_temporal(x$period$end,abort)
        # With two UTC offsets, ordered instants can still give reversed local dates.
        if(!identical(start$timed,end$timed)||start$date>end$date||start$instant>end$instant||
           (start$instant==end$instant && start$nanos>end$nanos))
          abort("inconsistent_visit_period")
        mapped <- .omop_lookup(v,"visit",coding,abort)
        provenance_map <- .omop_lookup(v,"visit_type",prov,abort)
        item <- list(subject=subject,coding=coding,start=start,end=end,
                     concept=mapped$concept_id[[1L]],type_concept=provenance_map$concept_id[[1L]])
      } else {
        required <- c(prefix,"status","code","subject","effectiveDateTime","valueQuantity")
        .omop_object(x,c(required,"encounter"),required,abort)
        if(!identical(x$status,"final")) abort("unsupported_observation_status")
        subject <- .omop_reference(x$subject,"Patient",abort)
        encounter <- if("encounter"%in%names(x))
          .omop_reference(x[["encounter"]],"Encounter",abort) else NA_character_
        .omop_object(x$code,"coding","coding",abort)
        if(!is.list(x$code$coding)||!is.null(attributes(x$code$coding))||length(x$code$coding)!=1L)
          abort("ambiguous_observation_coding")
        coding <- .omop_coding(x$code$coding[[1L]],abort)
        when <- .omop_temporal(x$effectiveDateTime,abort)
        .omop_object(x$valueQuantity,c("value","unit","system","code"),c("value","unit","system","code"),abort)
        q <- x$valueQuantity
        # Exact pre-parsed R integer subset. No claims about original FHIR
        # lexical decimals or binary64 restoration from an R double.
        if(!is.integer(q$value)||length(q$value)!=1L||is.na(q$value)||!is.null(attributes(q$value)))
          abort("exact_r_integer_measurement_required")
        if(!.omop_demo_system(q$system)||!.omop_demo_code(q$code)||
           !.omop_demo_code(q$unit)||!identical(q$unit,q$code)) abort("explicit_synthetic_unit_required")
        mapped <- .omop_lookup(v,"measurement",coding,abort)
        if(!identical(mapped$unit_system[[1L]],q$system)||!identical(mapped$unit_code[[1L]],q$code))
          abort("measurement_unit_mismatch")
        unit <- .omop_lookup(v,"unit",list(system=q$system,version="",code=q$code),abort)
        provenance_map <- .omop_lookup(v,"measurement_type",prov,abort)
        item <- list(subject=subject,encounter=encounter,coding=coding,when=when,
          concept=mapped$concept_id[[1L]],type_concept=provenance_map$concept_id[[1L]],
          unit_concept=unit$concept_id[[1L]],quantity=q)
      }
      keys[[i]] <- paste(type,x$id,sep="/")
      parsed[[i]] <- item
      wires[[i]] <- .omop_json(.omop_canonical(x))
      hashes[[i]] <- paste0("sha256:",.omop_sha(wires[[i]]))
    }
    # Exact equal same-scope replays deduplicate within this snapshot. Changed
    # content for one logical identity is a conflict, never last-write-wins.
    first_index <- match(keys,keys)
    conflicts <- which(wires!=wires[first_index])
    if(length(conflicts)) {
      current_index <<- conflicts[[1L]]
      key <- keys[[current_index]]
      current_type <<- sub("/.*$","",key)
      current_id <<- sub("^[^/]+/","",key)
      abort("same_identity_content_conflict")
    }
    counts <- tabulate(first_index,nbins=length(keys))
    unique_indices <- which(counts>0L)
    ord <- unique_indices[order(keys[unique_indices],method="radix")]
    unique_keys <- keys[ord]
    scoped_keys <- paste(source_scope,fhir_version,unique_keys,sep="|")
    ids <- vapply(scoped_keys,.omop_key_id,integer(1))
    if(anyDuplicated(ids)) abort("surrogate_id_collision")
    names(ids) <- unique_keys
    tables <- .omop_templates()
    rows <- lapply(tables,function(x)list())
    identity <- data.frame(source_scope=source_scope,fhir_version=fhir_version,
      resource_type=sub("/.*$","",unique_keys),source_id=sub("^[^/]+/","",unique_keys),
      omop_table=unname(c(Patient="PERSON",Encounter="VISIT_OCCURRENCE",Observation="MEASUREMENT")[
        sub("/.*$","",unique_keys)]),omop_id=unname(ids),
      object_fingerprint=hashes[ord],stringsAsFactors=FALSE)
    # Resolve only exact in-snapshot references; no inference or remote fetch.
    for(i in ord) {
      current_index <<- as.integer(i); current_type <<- sub("/.*$","",keys[[i]])
      current_id <<- sub("^[^/]+/","",keys[[i]])
      type <- current_type; id <- unname(ids[[keys[[i]]]])
      item <- parsed[[i]]
      table <- identity$omop_table[match(keys[[i]],unique_keys)]
      add(table,id,"id","mapped","scoped_synthetic_surrogate",value=current_id)
      if(type=="Patient") {
        fields <- list(person_id=id,gender_concept_id=0L,year_of_birth=item$birth$year,
          month_of_birth=item$birth$month,day_of_birth=item$birth$day,race_concept_id=0L,
          ethnicity_concept_id=0L,person_source_value=current_id,
          gender_source_concept_id=0L,race_source_concept_id=0L,ethnicity_source_concept_id=0L)
        add(table,id,"birthDate","mapped","known_components_only",value=item$birth_source)
        add(table,id,"gender","withheld","administrative_gender_not_sex_at_birth",value=item$gender,concept=0L)
        add(table,id,"race_ethnicity","unknown","no_source_data_no_inference",concept=0L)
      } else {
        if(!item$subject %in% unique_keys) abort("dangling_patient_reference")
        person <- unname(ids[[item$subject]])
        # Only exact full birth dates participate; never impute partial dates.
        birth_source <- parsed[[match(item$subject,keys)]]$birth_source
        event_date <- if(type=="Encounter") item$start$date else item$when$date
        if(nchar(birth_source)==10L && event_date < as.Date(birth_source))
          abort("event_before_full_birth_date")
        add(table,id,"subject","mapped","exact_local_patient_reference",value=item$subject)
        add(table,id,if(type=="Encounter")"class" else "code.coding","mapped","synthetic_nonstandard_concept",
          item$coding$system,item$coding$version,item$coding$code,item$concept)
        add(table,id,"provenance","mapped","explicit_caller_synthetic_type_concept",
          prov$system,prov$version,prov$code,item$type_concept)
        if(type=="Encounter") {
          fields <- list(visit_occurrence_id=id,person_id=person,visit_concept_id=item$concept,
            visit_start_date=item$start$date,visit_start_datetime=item$start$datetime,
            visit_end_date=item$end$date,visit_end_datetime=item$end$datetime,visit_type_concept_id=item$type_concept,
            visit_source_value=item$coding$code,visit_source_concept_id=0L)
          add(table,id,"period.start","mapped","explicit_date_or_utc",value=item$start$text)
          add(table,id,"period.end","mapped","explicit_date_or_utc",value=item$end$text)
        } else {
          visit <- NA_integer_
          if(!is.na(item$encounter)) {
            match_i <- match(item$encounter,keys)
            if(is.na(match_i)||!item$encounter%in%unique_keys) abort("dangling_encounter_reference")
            if(!identical(parsed[[match_i]]$subject,item$subject)) abort("encounter_patient_mismatch")
            visit <- unname(ids[[item$encounter]])
            add(table,id,"encounter","mapped","exact_local_same_patient_visit",value=item$encounter)
          } else add(table,id,"encounter","unknown","no_visit_inferred")
          fields <- list(measurement_id=id,person_id=person,measurement_concept_id=item$concept,
            measurement_date=item$when$date,measurement_datetime=item$when$datetime,
            measurement_type_concept_id=item$type_concept,value_as_number=as.numeric(item$quantity$value),
            unit_concept_id=item$unit_concept,visit_occurrence_id=visit,
            measurement_source_value=item$coding$code,measurement_source_concept_id=0L,
            unit_source_value=item$quantity$code,unit_source_concept_id=0L,
            value_source_value=as.character(item$quantity$value))
          add(table,id,"effectiveDateTime","mapped","explicit_date_or_utc",value=item$when$text)
          add(table,id,"valueQuantity.value","mapped","exact_preparsed_integer_not_original_wire",
              value=as.character(item$quantity$value))
          add(table,id,"valueQuantity.code","mapped","exact_reviewed_synthetic_unit_pair",
              item$quantity$system,NA_character_,item$quantity$code,item$unit_concept)
          add(table,id,"valueQuantity.unit","retained","original_unit_label",value=item$quantity$unit)
        }
      }
      rows[[table]][[length(rows[[table]])+1L]] <- fields
      count <- counts[[i]]
      if(count>1L) add(table,id,"replay","deduplicated","exact_same_scope_object",value=as.character(count))
    }
    for(n in names(tables)) tables[[n]] <- .omop_table(tables[[n]],rows[[n]])
    ledger <- .omop_table(template,entries)
    # Explicitly reject overlapping multi-day visits for the same person.
    # As in CDM 5.4, two visits may share only a start or end day.
    visits <- tables$VISIT_OCCURRENCE
    visit_keys <- unique_keys[startsWith(unique_keys,"Encounter/")]
    first <- as.numeric(visits$visit_start_date); last <- as.numeric(visits$visit_end_date)
    for(i in seq_len(max(nrow(visits)-1L,0L))) {
      j <- seq.int(i+1L,nrow(visits))
      lo <- pmax(first[[i]],first[j]); hi <- pmin(last[[i]],last[j])
      interior <- lo==hi & ((lo>first[[i]] & lo<last[[i]]) | (lo>first[j] & lo<last[j]))
      hit <- j[visits$person_id[j]==visits$person_id[[i]] & (lo<hi | interior)]
      if(length(hit)) {
        key <- visit_keys[[hit[[1L]]]]
        current_type <<- "Encounter"; current_id <<- sub("^[^/]+/","",key)
        current_index <<- as.integer(match(key,keys))
        abort("overlapping_visit_periods")
      }
    }
    if(any(!visits$person_id%in%tables$PERSON$person_id)||
       any(!tables$MEASUREMENT$person_id%in%tables$PERSON$person_id)||
       any(!is.na(tables$MEASUREMENT$visit_occurrence_id)&
           !tables$MEASUREMENT$visit_occurrence_id%in%visits$visit_occurrence_id))
      abort("internal_foreign_key_mismatch")
    # Canonical output/identity order stable across input order. Ledger retains
    # input index for traceability; a reordered invocation changes indices only.
    # Hash the ordered target tables and normalized ledger. Input indices are
    # trace pointers, not semantic output; duplicate counts remain bound.
    hash_json <- function(x) paste0("sha256:",.omop_sha(.omop_json(x)))
    selected <- list(visit_type_concept_ids=sort(unique(visits$visit_type_concept_id)),
      measurement_type_concept_ids=sort(unique(tables$MEASUREMENT$measurement_type_concept_id)))
    manifest <- list(contract="synthetic-r4-cdm54-preview-v2",fhir_version=fhir_version,cdm_version=cdm_version,
        source_scope=source_scope,input_records=length(resources),unique_resources=length(ord),
        exact_duplicate_records=length(resources)-length(ord),output_rows=sum(vapply(tables,nrow,integer(1))),
        vocabulary_version=v$version,vocabulary_sha256=v$sha256,
        synthetic_vocabulary=TRUE,source_representation="canonical bounded R objects; original wire unavailable",
        source_object_set_sha256=paste0("sha256:",.omop_sha(paste(wires[ord],collapse="\n"))),
        source_identity_sha256=paste0("sha256:",.omop_sha(.omop_json(identity[setdiff(names(identity),"object_fingerprint")]))),
        provenance_coding=prov,selected_type_concepts=selected,
        target_tables_sha256=hash_json(tables),
        normalized_ledger_sha256=hash_json(ledger[setdiff(names(ledger),"input_index")]),
        remote_writes=FALSE,clinical_validation="not_performed",complete_cdm=FALSE)
    manifest$manifest_sha256 <- hash_json(manifest)
    list(accepted=TRUE,tables=tables,identity=identity,ledger=ledger,manifest=manifest,
      scope="only synthetic PERSON/VISIT_OCCURRENCE/MEASUREMENT preview shapes; not real OMOP")
  }
  tryCatch(work(),fhircdm_error=function(e) {
    entries <<- lapply(entries,function(x){x$status <- "not_emitted"; x})
    add(field="resource",status="rejected",reason=e$code)
    ledger <- .omop_table(template,entries)
    result <- list(accepted=FALSE,tables=NULL,identity=NULL,ledger=ledger,manifest=NULL,
                   reason=e$code,remote_writes=FALSE)
    if(strict) {
      e$result <- result
      stop(e)
    }
    result
  })
}
