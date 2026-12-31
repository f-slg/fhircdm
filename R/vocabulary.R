# New package/class names; the former classes remain deliberate compatibility aliases.
# Closed synthetic vocabulary contract. These custom-range fixture IDs are
# deliberately not standard OMOP concepts. No vocabulary fetch or claims.
.omop_stop <- function(code,index=NA_integer_,type=NA_character_) {
  stop(structure(list(message="Synthetic OMOP preview rejected; no tables emitted.",
                      call=NULL,code=code,index=as.integer(index),resource_type=type),
                 class=c("fhircdm_error","fhiromopflow_error","error","condition")))
}
.omop_scalar <- function(x,max=128L) is.character(x)&&length(x)==1L&&
  is.null(attributes(x))&&!is.na(x)&&isTRUE(validUTF8(x))&&nzchar(x)&&
  nchar(x,type="bytes")<=max&&!grepl("[[:cntrl:]]",x)
.omop_demo_code <- function(x) .omop_scalar(x,50L)&&grepl("^DEMO-[A-Za-z0-9.-]{1,45}$",x)
.omop_demo_system <- function(x) .omop_scalar(x,128L)&&
  grepl("^https://example[.]invalid/[A-Za-z0-9/._-]+$",x)
.omop_sha <- function(x) digest::digest(enc2utf8(x),algo="sha256",serialize=FALSE)
.omop_json <- function(x) as.character(jsonlite::toJSON(x,auto_unbox=TRUE,
                                                       null="null",na="null",digits=NA))
.omop_roles <- c(visit="Visit",measurement="Measurement",unit="Unit",
                 visit_type="Type Concept",measurement_type="Type Concept")
.omop_vocab_columns <- c("role","source_system","source_version","source_code",
                        "concept_id","domain","unit_system","unit_code")

#' Construct a locally supplied versioned synthetic mapping dictionary.
omop_vocabulary <- function(mapping, version, synthetic = FALSE) {
  if(!identical(synthetic,TRUE)||!.omop_demo_code(version))
    .omop_stop("synthetic_vocabulary_required")
  if(!is.data.frame(mapping)||nrow(mapping)<1L||nrow(mapping)>1000L||
     !identical(names(mapping),.omop_vocab_columns)||
     any(vapply(mapping,function(x)!is.null(dim(x))||length(x)!=nrow(mapping),logical(1))))
    .omop_stop("invalid_vocabulary_shape")
  char_cols <- setdiff(names(mapping),"concept_id")
  if(!all(vapply(mapping[char_cols],function(x)is.character(x)&&!is.object(x),logical(1)))||
     !is.numeric(mapping$concept_id)||is.object(mapping$concept_id)||anyNA(mapping$concept_id)||
     any(!is.finite(mapping$concept_id))||
     any(mapping$concept_id!=floor(mapping$concept_id))||
     any(mapping$concept_id<2000000000|mapping$concept_id>2147483647))
    .omop_stop("synthetic_custom_concept_ids_required")
  if(anyNA(mapping$role)||any(!mapping$role%in%names(.omop_roles))||
     anyNA(mapping$domain)||
     !identical(mapping$domain,unname(.omop_roles[mapping$role])))
    .omop_stop("wrong_vocabulary_domain")
  if(!all(vapply(mapping$source_system,.omop_demo_system,logical(1)))||
     !all(vapply(mapping$source_code,.omop_demo_code,logical(1)))||
     anyNA(mapping$source_version)) .omop_stop("synthetic_source_codes_required")
  unit <- mapping$role=="unit"
  # FHIR Quantity has no version member; unit mapping is pinned by dictionary
  # version and unique exact system/code. Other source codings require version.
  if(any(mapping$source_version[unit]!="")||
     !all(vapply(mapping$source_version[!unit],.omop_demo_code,logical(1))))
    .omop_stop("source_version_contract")
  keys <- paste(mapping$role,mapping$source_system,mapping$source_version,mapping$source_code,sep="|")
  if(anyDuplicated(keys)||anyDuplicated(mapping$concept_id))
    .omop_stop("ambiguous_vocabulary")
  is_measure <- mapping$role=="measurement"
  if(any(!is.na(mapping$unit_system[!is_measure]))||any(!is.na(mapping$unit_code[!is_measure]))||
     !all(vapply(mapping$unit_system[is_measure],.omop_demo_system,logical(1)))||
     !all(vapply(mapping$unit_code[is_measure],.omop_demo_code,logical(1))))
    .omop_stop("invalid_measurement_unit_contract")
  for(i in which(is_measure)) {
    match_unit <- which(unit & mapping$source_system==mapping$unit_system[[i]]&
                         mapping$source_code==mapping$unit_code[[i]])
    if(length(match_unit)!=1L) .omop_stop("unresolved_measurement_unit")
  }
  canonical <- mapping[order(keys,method="radix"),.omop_vocab_columns,drop=FALSE]
  canonical$concept_id <- as.integer(canonical$concept_id)
  row.names(canonical) <- NULL
  fingerprint <- paste0("sha256:",.omop_sha(.omop_json(list(contract="synthetic-mapping-v1",
                 version=version,mapping=canonical))))
  structure(list(version=version,sha256=fingerprint,synthetic=TRUE,
                 scope="nonstandard synthetic custom concepts only; never OMOP vocabulary",
                 mapping=canonical),class=c("fhircdm_vocabulary","fhiromopflow_vocabulary"))
}

#' Example toy dictionary, not real OMOP vocabulary or standard mappings.
omop_synthetic_vocabulary <- function() {
  base <- "https://example.invalid/omop-preview/"
  mapping <- data.frame(role=c("visit","measurement","unit","visit_type","measurement_type"),
    source_system=paste0(base,c("visit-class","lab-code","unit","provenance","provenance")),
    source_version=c("DEMO-V1","DEMO-V1","","DEMO-V1","DEMO-V1"),
    source_code=c("DEMO-VISIT","DEMO-LAB","DEMO-UNIT","DEMO-EXTRACT","DEMO-EXTRACT"),
    concept_id=as.integer(2000000001:2000000005),
    domain=c("Visit","Measurement","Unit","Type Concept","Type Concept"),
    unit_system=c(NA_character_,paste0(base,"unit"),NA_character_,NA_character_,NA_character_),
    unit_code=c(NA_character_,"DEMO-UNIT",NA_character_,NA_character_,NA_character_),
    stringsAsFactors=FALSE)
  omop_vocabulary(mapping,"DEMO-CDM54-V1",synthetic=TRUE)
}
