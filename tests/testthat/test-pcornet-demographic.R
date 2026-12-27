.pcornet_demo <- function() {
 list(resources=list(list(resourceType="Patient",id="DEMO-A",birthDate="2000-02-29",gender="female",active=TRUE),
                     list(resourceType="Patient",id="DEMO-B",birthDate="1999-05",gender="male"),
                     list(resourceType="Patient",id="DEMO-C",birthDate="1998",gender="other"),
                     list(resourceType="Patient",id="DEMO-D",gender="unknown")),
      crosswalk=data.frame(source_scope=c(rep("demo-hospital-a",4),"demo-hospital-b"),
        source_id=c("DEMO-A","DEMO-B","DEMO-C","DEMO-D","DEMO-A"),
        PATID=paste0("PX-",sprintf("%016X",1:5)),stringsAsFactors=FALSE))
}
.pcornet_call <- function(d=.pcornet_demo(),scope="demo-hospital-a",pin=pcornet_schema()$sheet_sha256,...) {
 pcornet_preview_demographic(d$resources,d$crosswalk,scope,pin,synthetic=TRUE,...)
}
test_that("v7.0 DEMOGRAPHIC narrow projection preserves exact dates and no inference",{
 d<-.pcornet_demo();p<-.pcornet_call(d);tab<-p$tables$DEMOGRAPHIC
 expect_identical(names(tab),pcornet_schema()$columns$field)
 expect_equal(ncol(tab),24L);expect_equal(nrow(tab),4L)
 expect_identical(tab$PATID,paste0("PX-",sprintf("%016X",1:4)))
 expect_s3_class(tab$BIRTH_DATE,"Date")
 expect_identical(as.character(tab$BIRTH_DATE),c("2000-02-29",rep(NA_character_,3)))
 for(field in c("SEX","SEXUAL_ORIENTATION","GENDER_IDENTITY","HISPANIC","RACE","RACE_ETH_MISSING"))
   expect_identical(tab[[field]],rep("NI",4))
 for(field in setdiff(names(tab),c("PATID","BIRTH_DATE","SEX","SEXUAL_ORIENTATION","GENDER_IDENTITY",
                                   "HISPANIC","RACE","RACE_ETH_MISSING")))
   expect_true(all(is.na(tab[[field]])))
 expect_false(p$manifest$full_demographic_conformance)
 expect_true(all(c("partial_month_no_imputation","partial_year_no_imputation","not_provided")%in%p$ledger$reason))
 expect_false(any(grepl("DEMO-[ABCD]",as.character(unlist(p)),fixed=FALSE)))
 expect_false("source_id"%in%names(p$ledger))
 expect_match(p$manifest$output_fingerprint,"^sha256:[0-9a-f]{64}$")
 expect_identical(p$manifest$sheet_sha256,pcornet_schema()$sheet_sha256)
 d$resources<-rev(d$resources);d$crosswalk<-d$crosswalk[5:1,]
 expect_identical(.pcornet_call(d),p)
})
test_that("scope, pseudonyms, version, source field and calendar boundaries fail closed",{
 d<-.pcornet_demo()
 expect_error(pcornet_preview_demographic(d$resources,d$crosswalk,"demo-hospital-a",
  pcornet_schema()$sheet_sha256),"synthetic_only")
 expect_error(.pcornet_call(d,pin=paste0("sha256:",strrep("0",64))),"schema_pin_mismatch")
 expect_error(.pcornet_call(d,cdm_version="6.1"),"unsupported_version")
 expect_error(.pcornet_call(d,fhir_version="5.0.0"),"unsupported_version")
 expect_error(.pcornet_call(d,scope="real-hospital"),"synthetic_scope_required")
 expect_error(.pcornet_call(d,scope="demo-hospital-b"),"missing_scoped_crosswalk")
 d2<-d;d2$resources<-list(d$resources[[1]])
 b<-.pcornet_call(d2,scope="demo-hospital-b")
 expect_identical(b$tables$DEMOGRAPHIC$PATID,"PX-0000000000000005")
 d2<-d;d2$crosswalk$PATID[5]<-d2$crosswalk$PATID[1]
 expect_error(.pcornet_call(d2),"ambiguous_crosswalk")
 d2<-d;d2$crosswalk$source_scope[5]<-"demo-hospital-a"
 expect_error(.pcornet_call(d2),"ambiguous_crosswalk")
 d2<-d;d2$crosswalk$PATID[1]<-"DEMO-A"
 expect_error(.pcornet_call(d2),"invalid_crosswalk")
 d2<-d;d2$resources[[2]]<-d2$resources[[1]]
 expect_error(.pcornet_call(d2),"duplicate_patient")
 d2<-d;d2$resources<-d2$resources[-1]
 expect_error(.pcornet_call(d2),"crosswalk_scope_inventory_mismatch")
 d2<-d;d2$resources[[1]]$birthDate<-"1900-02-29"
 expect_error(.pcornet_call(d2),"invalid_birth_date")
 d2<-d;d2$resources[[1]]$birthDate<-"2020-13"
 expect_error(.pcornet_call(d2),"invalid_birth_month")
 d2<-d;d2$resources[[1]]$birthDate<-"0000"
 expect_error(.pcornet_call(d2),"invalid_birth_year")
 d2<-d;d2$resources[[1]]$birthDate<-"2020-02-01T12:00:00Z"
 expect_error(.pcornet_call(d2),"invalid_birth_date")
 d2<-d;d2$resources[[1]]$gender<-"Female"
 expect_error(.pcornet_call(d2),"invalid_administrative_gender")
 d2<-d;d2$resources[[1]]$active<-1
 expect_error(.pcornet_call(d2),"invalid_active")
 d2<-d;d2$resources[[1]]$name<-list(list(text="Fictional token withheld"))
 e<-tryCatch(.pcornet_call(d2),error=identity)
 expect_s3_class(e,"pcornet_preview_error")
 expect_identical(e$reason,"unsupported_or_missing_patient_field")
 expect_false(grepl("Fictional token withheld|DEMO-A",conditionMessage(e)))
})
test_that("in-memory SQLite schema shape, primary key and exact/null dates",{
 skip_if_not_installed("DBI");skip_if_not_installed("RSQLite")
 tab<-.pcornet_call()$tables$DEMOGRAPHIC
 con<-DBI::dbConnect(RSQLite::SQLite(),":memory:");on.exit(DBI::dbDisconnect(con))
 fields<-names(tab)
 def<-vapply(fields,function(f) {
  if(f=="PATID") return("PATID TEXT PRIMARY KEY NOT NULL")
  if(f=="BIRTH_DATE") return("BIRTH_DATE TEXT CHECK(BIRTH_DATE IS NULL OR length(BIRTH_DATE)=10)")
  paste(f,"TEXT")
 },"")
 DBI::dbExecute(con,paste0("CREATE TABLE DEMOGRAPHIC (",paste(def,collapse=","),")"))
 x<-tab;x$BIRTH_DATE<-as.character(x$BIRTH_DATE)
 DBI::dbWriteTable(con,"DEMOGRAPHIC",x,append=TRUE,row.names=FALSE)
 got<-DBI::dbGetQuery(con,"SELECT * FROM DEMOGRAPHIC ORDER BY PATID")
 expect_identical(got$PATID,x$PATID)
 expect_identical(got$BIRTH_DATE,x$BIRTH_DATE)
 expect_identical(got$SEX,x$SEX)
 expect_error(DBI::dbExecute(con,"INSERT INTO DEMOGRAPHIC (PATID) VALUES (?)",params=list(x$PATID[1])))
 expect_equal(DBI::dbGetQuery(con,"SELECT COUNT(*) n FROM DEMOGRAPHIC")$n,4L)
})
