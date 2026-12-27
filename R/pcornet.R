# Independent development-only PCORnet DEMOGRAPHIC projection.
# No source IDs, raw source values or crosswalk are returned.
.pcor_columns <- c("PATID","BIRTH_DATE","BIRTH_TIME","SEX","SEXUAL_ORIENTATION",
 "GENDER_IDENTITY","HISPANIC","RACE","RACE_ETH_MISSING","RACE_ETH_AI_AN",
 "RACE_ETH_ASIAN","RACE_ETH_BLACK","RACE_ETH_HISPANIC","RACE_ETH_ME_NA",
 "RACE_ETH_NH_PI","RACE_ETH_WHITE","BIOBANK_FLAG","PAT_PREF_LANGUAGE_SPOKEN",
 "RAW_SEX","RAW_SEXUAL_ORIENTATION","RAW_GENDER_IDENTITY","RAW_HISPANIC",
 "RAW_RACE","RAW_PAT_PREF_LANGUAGE_SPOKEN")
.pcor_type <- c("Text(x)","Date","Text(5)",rep("Text(2)",6L),rep("Text(1)",8L),
 "Text(3)",rep("Text(x)",6L))
.pcor_stop <- function(code,index=NA_integer_) {
 e<-structure(list(message=paste0("pcornet_preview_",code),call=NULL,reason=code,
                    input_index=index),class=c("pcornet_preview_error","error","condition"))
 stop(e)
}
.pcor_string <- function(x,max=64L) {
 is.character(x)&&length(x)==1L&&!is.na(x)&&is.null(attributes(x))&&
   validUTF8(enc2utf8(x))&&nchar(x,type="bytes")<=max
}
.pcor_regex <- function(x,pattern,max=64L) .pcor_string(x,max)&&grepl(pattern,x,perl=TRUE)
.pcor_scope <- function(x) .pcor_regex(x,"^demo-[A-Za-z0-9.-]{1,40}$",45L)
.pcor_source <- function(x) .pcor_regex(x,"^DEMO-[A-Za-z0-9.-]{1,59}$",64L)
.pcor_patid <- function(x) .pcor_regex(x,"^PX-[0-9A-F]{16,64}$",67L)
.pcor_digest <- function(x) paste0("sha256:",digest::digest(as.character(
 jsonlite::toJSON(x,auto_unbox=TRUE,na="null",null="null",Date="ISO8601")),
 algo="sha256",serialize=FALSE))
# Caller pins the observed official public sheet. Data model fact subset, not raw sheet.
pcornet_schema <- function(version="7.0") {
 if(!identical(version,"7.0")) .pcor_stop("unsupported_version")
 out<-data.frame(field=.pcor_columns,rdbms_type=.pcor_type,
   primary_key=.pcor_columns=="PATID",stringsAsFactors=FALSE)
 list(cdm="PCORnet",version="7.0",revision="2025-05-01",table="DEMOGRAPHIC",
   source_pdf="https://pcornet.org/wp-content/uploads/2025/05/PCORnet_Common_Data_Model_v70_2025_05_01.pdf",
   source_sheet="https://pcornet.org/wp-content/uploads/2025/04/2025_05_01_PCORnet_Common_Data_Model_v7dot0_parseable.xlsx",
   pdf_sha256="sha256:792c3c675d5ae02a5ca26948f01c4e2143d104daaa796e1fc4d86a38484ac8f8",sheet_sha256="sha256:5cd5994efce9576d9cc049bc0d83c6423f79b9e6bdbf6b65771e360020f3477b",license="CC-BY-4.0 specification; separate third-party terms",
   columns=out,schema_fingerprint=.pcor_digest(out))
}
.pcor_birth <- function(x,index) {
 if(is.null(x)) return(list(date=as.Date(NA_character_),reason="not_provided"))
 if(!.pcor_regex(x,"^[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?$",10L))
   .pcor_stop("invalid_birth_date",index)
 y<-as.integer(substr(x,1L,4L))
 if(y<1L) .pcor_stop("invalid_birth_year",index)
 if(nchar(x)==4L) return(list(date=as.Date(NA_character_),reason="partial_year_no_imputation"))
 m<-as.integer(substr(x,6L,7L))
 if(m<1L||m>12L) .pcor_stop("invalid_birth_month",index)
 if(nchar(x)==7L) return(list(date=as.Date(NA_character_),reason="partial_month_no_imputation"))
 d<-as.integer(substr(x,9L,10L)); days<-c(31,28+(y%%4L==0L&&(y%%100L!=0L||y%%400L==0L)),31,30,31,30,31,31,30,31,30,31)
 if(d<1L||d>days[m]) .pcor_stop("invalid_birth_date",index)
 dt<-tryCatch(as.Date(x,"%Y-%m-%d"),error=function(e)as.Date(NA_character_))
 if(is.na(dt)||!identical(format(dt,"%Y-%m-%d"),x)) .pcor_stop("date_representation_unavailable",index)
 list(date=dt,reason="exact_full_date")
}
#' Preview the narrow PCORnet v7.0 DEMOGRAPHIC table from synthetic FHIR R4.
pcornet_preview_demographic <- function(resources,crosswalk,source_scope,expected_sheet_sha256,
                                         fhir_version="4.0.1",cdm_version="7.0",synthetic=FALSE) {
 if(!identical(synthetic,TRUE)) .pcor_stop("synthetic_only")
 if(!identical(fhir_version,"4.0.1")||!identical(cdm_version,"7.0")) .pcor_stop("unsupported_version")
 schema<-pcornet_schema(cdm_version)
 if(!identical(expected_sheet_sha256,schema$sheet_sha256)) .pcor_stop("schema_pin_mismatch")
 if(!.pcor_scope(source_scope)) .pcor_stop("synthetic_scope_required")
 if(!identical(class(crosswalk),"data.frame")||!identical(names(crosswalk),c("source_scope","source_id","PATID"))||
   nrow(crosswalk)<1L||nrow(crosswalk)>1000L||
   !all(vapply(crosswalk,function(x)is.character(x)&&is.null(attributes(x)),logical(1))))
    .pcor_stop("invalid_crosswalk")
 if(!all(vapply(crosswalk$source_scope,.pcor_scope,logical(1)))||
    !all(vapply(crosswalk$source_id,.pcor_source,logical(1)))||
    !all(vapply(crosswalk$PATID,.pcor_patid,logical(1))))
    .pcor_stop("invalid_crosswalk")
 key<-paste(crosswalk$source_scope,crosswalk$source_id,sep="|")
 if(anyDuplicated(key)||anyDuplicated(crosswalk$PATID)) .pcor_stop("ambiguous_crosswalk")
 if(!is.list(resources)||!is.null(attributes(resources))||length(resources)<1L||length(resources)>1000L)
   .pcor_stop("plain_bounded_resource_list_required")
 n<-length(resources); ids<-patids<-character(n); dates<-rep(as.Date(NA_character_),n); reasons<-character(n)
 gender_present<-active_present<-logical(n)
 for(i in seq_len(n)) {
  x<-resources[[i]]
  if(!is.list(x)||is.object(x)||!identical(names(attributes(x)),"names")||anyNA(names(x))||
    anyDuplicated(names(x))||!all(c("resourceType","id")%in%names(x))||
    !all(names(x)%in%c("resourceType","id","birthDate","gender","active")))
    .pcor_stop("unsupported_or_missing_patient_field",i)
  if(!identical(x$resourceType,"Patient")||!.pcor_source(x$id)) .pcor_stop("synthetic_patient_required",i)
  if("birthDate"%in%names(x)&&is.null(x$birthDate)) .pcor_stop("invalid_birth_date",i)
  if("gender"%in%names(x)&&(!.pcor_string(x$gender,7L)||!x$gender%in%c("male","female","other","unknown")))
     .pcor_stop("invalid_administrative_gender",i)
  if("active"%in%names(x)&&!identical(x$active,TRUE)&&!identical(x$active,FALSE))
    .pcor_stop("invalid_active",i)
  ids[i]<-x$id
  j<-match(paste(source_scope,x$id,sep="|"),key)
  if(is.na(j)) .pcor_stop("missing_scoped_crosswalk",i)
  patids[i]<-crosswalk$PATID[j]
  birth<-.pcor_birth(x$birthDate,i);dates[i]<-birth$date;reasons[i]<-birth$reason
  gender_present[i]<-"gender"%in%names(x);active_present[i]<-"active"%in%names(x)
 }
 if(anyDuplicated(ids)||anyDuplicated(patids)) .pcor_stop("duplicate_patient")
 if(!setequal(ids,crosswalk$source_id[crosswalk$source_scope==source_scope]))
   .pcor_stop("crosswalk_scope_inventory_mismatch")
 # Stable local projection. Caller is responsible for cross-call crosswalk persistence.
 ix<-order(patids,method="radix");patids<-patids[ix];dates<-dates[ix];reasons<-reasons[ix]
 gender_present<-gender_present[ix];active_present<-active_present[ix]
 columns<-stats::setNames(lapply(.pcor_columns,function(x)rep(NA_character_,n)),.pcor_columns)
 columns$PATID<-patids;columns$BIRTH_DATE<-dates
 for(field in c("SEX","SEXUAL_ORIENTATION","GENDER_IDENTITY","HISPANIC","RACE","RACE_ETH_MISSING"))
  columns[[field]]<-rep("NI",n)
 demographic<-as.data.frame(columns,stringsAsFactors=FALSE,check.names=FALSE)
 ledger<-do.call(rbind,lapply(seq_len(n),function(i) {
  data.frame(PATID=rep(patids[i],6L),
    field=c("PATID","BIRTH_DATE","SEX/GENDER_IDENTITY","RACE/HISPANIC/RACE_ETH",
            "active","other_optional_columns"),
    status=c("mapped",if(reasons[i]=="exact_full_date")"mapped" else "not_mapped","not_mapped","not_mapped","not_mapped","not_mapped"),
    reason=c("caller_scoped_pseudonym",reasons[i],
       if(gender_present[i])"administrative_gender_not_birth_sex_or_gender_identity" else "not_provided",
       "no_authorized_race_ethnicity_source",
       if(active_present[i])"active_not_enrollment_or_biobank" else "not_provided",
       "no_source_evidence_no_inference"),stringsAsFactors=FALSE)
 }))
 row.names(ledger)<-NULL
 provenance<-list(fhir_version=fhir_version,cdm="PCORnet",cdm_version=cdm_version,
     schema_revision=schema$revision,schema_fingerprint=schema$schema_fingerprint,
     sheet_sha256=schema$sheet_sha256,pdf_sha256=schema$pdf_sha256,
     source_scope=source_scope,synthetic=TRUE,identity="caller_crosswalk_within_supplied_snapshot",
     all_rows=n,full_demographic_conformance=FALSE)
 provenance$output_fingerprint<-.pcor_digest(list(provenance=provenance,table=demographic,ledger=ledger))
 list(tables=list(DEMOGRAPHIC=demographic),ledger=ledger,manifest=provenance)
}
