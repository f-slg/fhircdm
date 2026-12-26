# QA-only independent schema and relational gate. Does not implement a CDM.
suppressPackageStartupMessages({library(fhiromopflow);library(DBI);library(RSQLite)})
stopifnot(as.character(packageVersion("fhiromopflow"))=="0.0.3.9000",
          Sys.readlink("/proc/self/ns/net")!=Sys.getenv("QA_HOST_NETNS"),
          identical(system2("id","-u",stdout=TRUE),Sys.getenv("QA_EXPECT_UID")),
          Sys.getenv("QA_EXPECT_UID")!="0")
args <- commandArgs(TRUE)
stopifnot(length(args)==2L)
meta <- read.csv(args[[1L]],colClasses="character",check.names=FALSE,
                 na.strings="NA",comment.char="",fill=FALSE)
ddl <- paste(readLines(args[[2L]],warn=FALSE),collapse="\n")
targets <- c("person","visit_occurrence","measurement","condition_occurrence","procedure_occurrence","drug_exposure")
expected_count <- c(18L,17L,23L,16L,16L,23L)
metadata <- lapply(targets,function(t) meta[meta$cdmTableName==t,,drop=FALSE])
names(metadata) <- targets
stopifnot(identical(unname(vapply(metadata,nrow,integer(1))),expected_count),
          all(vapply(metadata,function(m)!anyDuplicated(m$cdmFieldName),logical(1))))
# Compare independently maintained official DDL column order/type/required flags
# to official metadata, not hand-copied names.
ddl_fields <- function(t) {
  start <- regexpr(paste0("CREATE TABLE @cdmDatabaseSchema\\.",t," \\("),ddl,perl=TRUE)
  stopifnot(start[[1L]]>0L)
  rest <- substring(ddl,start[[1L]]+attr(start,"match.length"))
  body <- sub(";[\\s\\S]*$","",rest,perl=TRUE)
  body <- sub("\\)[[:space:]]*$","",body)
  lines <- trimws(strsplit(body,"\n",fixed=TRUE)[[1L]])
  lines <- sub(",$","",lines[nzchar(lines)])
  parsed <- strcapture("^([a-z_][a-z0-9_]*)[[:space:]]+([^[:space:]]+)[[:space:]]+(NOT NULL|NULL)$",
                       lines,proto=list(field=character(),type=character(),required=character()))
  stopifnot(nrow(parsed)>0L,!anyNA(parsed))
  parsed$type <- tolower(parsed$type)
  parsed$type[parsed$type=="timestamp"] <- "datetime"
  parsed$type[parsed$type=="numeric"] <- "float"
  parsed$type[parsed$type=="text"] <- "varchar(max)"
  parsed$required <- parsed$required=="NOT NULL"
  parsed
}
for(t in targets) {
  m <- metadata[[t]]; d <- ddl_fields(t)
  stopifnot(identical(d$field,m$cdmFieldName),identical(d$type,tolower(m$cdmDatatype)),
            identical(d$required,m$isRequired=="TRUE"))
  cat("OFFICIAL_SCHEMA,",t,",",nrow(m),",",sum(m$isRequired=="TRUE"),",PASS\n",sep="")
}
# Extend the existing toy dictionary with an alternate explicit provenance
# tuple. Both flows share the same pinned source and dictionary but differ
# in selected role concepts and manifest. No real vocabulary.
old_d <- omop_synthetic_drug_vocabulary()
old_v <- old_d$event
alt_system <- "https://example.invalid/omop-preview/provenance"
alt_code <- "DEMO-SECOND"
bm <- old_v$base$mapping
ex <- bm[bm$role%in%c("visit_type","measurement_type"),,drop=FALSE]
ex$source_code <- alt_code; ex$concept_id <- as.integer(2000000021:2000000022)
base_v <- omop_vocabulary(rbind(bm,ex),"DEMO-CDM54-QA-V1",synthetic=TRUE)
em <- old_v$mapping
ex2 <- em[em$role%in%c("condition_type","procedure_type"),,drop=FALSE]
ex2$source_code <- alt_code;ex2$concept_id <- as.integer(2000000023:2000000024)
event_v <- omop_event_vocabulary(base_v,rbind(em,ex2),"DEMO-CDM54-QA-EVENTS-V1",synthetic=TRUE)
dm <- old_d$mapping
ex3 <- dm[dm$role=="drug_type",,drop=FALSE];ex3$source_code <- alt_code;ex3$concept_id <- 2000000025L
v <- omop_drug_vocabulary(event_v,rbind(dm,ex3),"DEMO-CDM54-QA-DRUG-V1",synthetic=TRUE)
p1 <- list(system=alt_system,version="DEMO-V1",code="DEMO-EXTRACT")
p2 <- p1;p2$code <- alt_code
scope <- "demo-relational"
resources <- omop_drug_demo_resources()
second <- resources[[6L]];second$id <- "DEMO-A2";second$dosage$dose$value <- 2L
second$effectivePeriod <- list(start="2026-01-01T12:10:00Z",end="2026-01-01T12:20:00Z")
extra <- resources[[1L]];extra$id <- "DEMO-P2";extra$birthDate <- "2001"
resources <- c(resources,list(extra,second))
run <- function(x=resources,p=p1,strict=TRUE)
  omop_preview_drugs(x,v,v$version,v$sha256,scope,p,strict=strict)
a <- run(); reordered <- run(rev(resources)); different <- run(p=p2)
stopifnot(a$accepted,identical(a$manifest,reordered$manifest),identical(a$tables,reordered$tables),
  identical(a$identity,reordered$identity),
  identical(a$manifest$source_object_set_sha256,different$manifest$source_object_set_sha256),
  identical(a$manifest$vocabulary_sha256,different$manifest$vocabulary_sha256),
  !identical(a$manifest$manifest_sha256,different$manifest$manifest_sha256),
  !identical(a$manifest$target_tables_sha256,different$manifest$target_tables_sha256))
# Verify both earlier APIs still produce identical rows and manifest.
basic <- omop_preview(resources[c(1L,2L,3L,7L)],base_v,base_v$version,base_v$sha256,scope,p1)
five <- omop_preview_events(resources[c(1:5,7L)],event_v,event_v$version,event_v$sha256,scope,p1)
stopifnot(identical(a$tables[1:3],basic$tables),length(basic$tables)==3L,
  identical(a$tables[1:5],five$tables),length(five$tables)==5L,
  identical(a$manifest$event_preview_manifest_sha256,five$manifest$manifest_sha256))
cat("OLD_API_REPLAY_PROVENANCE,PASS\n")
stopifnot(identical(tolower(names(a$tables)),targets),
          identical(unname(vapply(a$tables,nrow,integer(1))),c(2L,1L,1L,1L,1L,2L)))
for(t in targets) {
  m <- metadata[[t]]; tab <- a$tables[[toupper(t)]]
  stopifnot(identical(names(tab),m$cdmFieldName),
            !anyNA(tab[,m$cdmFieldName[m$isRequired=="TRUE"],drop=FALSE]))
  for(i in seq_len(nrow(m))) {
    k <- tolower(m$cdmDatatype[[i]]);x <- tab[[m$cdmFieldName[[i]]]]
    good <- if(k=="integer")is.integer(x) else if(k=="float")is.numeric(x) else
      if(k=="date")inherits(x,"Date") else if(k=="datetime"||grepl("^varchar",k))is.character(x) else FALSE
    stopifnot(isTRUE(good))
  }
  cat("PREVIEW_SHAPE,",t,",",nrow(tab),",PASS\n",sep="")
}
# The six clinical tables below are a dialect-neutral subset generated from
# the pinned metadata. Not the complete official DDL or a standard vocabulary.
local({
  dbfile <- tempfile("synthetic-omop-",fileext=".sqlite")
  con <- dbConnect(SQLite(),dbfile)
  on.exit({if(dbIsValid(con))dbDisconnect(con);unlink(dbfile)},add=TRUE)
  dbExecute(con,"PRAGMA foreign_keys=ON")
  stopifnot(dbGetQuery(con,"PRAGMA foreign_keys")[[1L]]==1L)
  q <- function(x) as.character(dbQuoteIdentifier(con,x))
  sql_exec <- function(sql) invisible(dbExecute(con,sql))
  # Separate toy concept registry, NOT OMOP CONCEPT table. 0 only sentinel.
  sql_exec("CREATE TABLE qa_toy_concept (concept_id INTEGER PRIMARY KEY, domain TEXT NOT NULL)")
  toy <- rbind(data.frame(concept_id=0L,domain="unknown-sentinel"),
              base_v$mapping[,c("concept_id","domain")],event_v$mapping[,c("concept_id","domain")],v$mapping[,c("concept_id","domain")])
  dbAppendTable(con,"qa_toy_concept",toy)
  local_fks <- external_nullable <- concept_fks <- 0L
  for(t in targets) {
    m <- metadata[[t]]
    defs <- character();constraints <- character()
    for(i in seq_len(nrow(m))) {
      name <- m$cdmFieldName[[i]]; col <- q(name); kind <- tolower(m$cdmDatatype[[i]])
      typ <- if(kind=="integer")"INTEGER" else if(kind=="float")"REAL" else "TEXT"
      req <- if(m$isRequired[[i]]=="TRUE")" NOT NULL" else ""
      rule <- switch(kind,
        integer=paste0("typeof(",col,")='integer' AND ",col," BETWEEN -2147483648 AND 2147483647"),
        float=paste0("typeof(",col,") IN ('real','integer') AND abs(",col,") < 1.0e308"),
        date=paste0("typeof(",col,")='text' AND length(",col,")=10 AND date(",col,",'+0 days') IS NOT NULL AND date(",col,",'+0 days')=",col),
        datetime=paste0("typeof(",col,")='text' AND length(",col,")=20 AND strftime('%Y-%m-%dT%H:%M:%SZ',",col,") IS NOT NULL AND strftime('%Y-%m-%dT%H:%M:%SZ',",col,")=",col),
        if(kind=="varchar(max)") paste0("typeof(",col,")=\x27text\x27") else if(grepl("^varchar\\([0-9]+\\)$",kind))
          paste0("typeof(",col,")='text' AND length(CAST(",col," AS BLOB))<=",gsub("[^0-9]","",kind)) else stop("unsupported official datatype"))
      defs <- c(defs,paste0(col," ",typ,req," CHECK (",col," IS NULL OR (",rule,"))"))
      if(m$isForeignKey[[i]]=="TRUE") {
        parent <- tolower(m$fkTableName[[i]]); parent_field <- tolower(m$fkFieldName[[i]])
        stopifnot(!is.na(parent),!is.na(parent_field))
        if(parent%in%targets) {
          constraints <- c(constraints,paste0("FOREIGN KEY (",col,") REFERENCES ",q(parent),"(",q(parent_field),")"))
          local_fks <- local_fks+1L
        } else if(parent=="concept") {
          constraints <- c(constraints,paste0("FOREIGN KEY (",col,") REFERENCES qa_toy_concept(concept_id)"))
          concept_fks <- concept_fks+1L
          x <- a$tables[[toupper(t)]][[name]]; x <- x[!is.na(x)&x!=0L]
          if(length(x)&&!is.na(m$fkDomain[[i]])) stopifnot(all(toy$domain[match(x,toy$concept_id)]==m$fkDomain[[i]]))
        } else {
          # This subset intentionally lacks provider, care site, visit detail, etc.
          stopifnot(m$isRequired[[i]]!="TRUE")
          constraints <- c(constraints,paste0("CHECK (",col," IS NULL)"))
          external_nullable <- external_nullable+1L
        }
      }
    }
    pk <- m$cdmFieldName[m$isPrimaryKey=="TRUE"]
    stopifnot(length(pk)==1L)
    constraints <- c(constraints,paste0("PRIMARY KEY (",q(pk),")"))
    if(t=="visit_occurrence") constraints <- c(constraints,"UNIQUE (visit_occurrence_id,person_id)",
                                               "CHECK (visit_start_date<=visit_end_date)")
    if(t%in%c("measurement","condition_occurrence","procedure_occurrence","drug_exposure"))
      constraints <- c(constraints,"FOREIGN KEY (visit_occurrence_id,person_id) REFERENCES visit_occurrence(visit_occurrence_id,person_id)")
    if(t=="drug_exposure") constraints <- c(constraints,
      "CHECK (quantity IS NOT NULL AND quantity>0 AND quantity=CAST(quantity AS INTEGER))",
      "CHECK (drug_exposure_start_datetime IS NOT NULL AND drug_exposure_end_datetime IS NOT NULL AND drug_exposure_start_datetime<=drug_exposure_end_datetime)",
      "CHECK (drug_exposure_start_date=substr(drug_exposure_start_datetime,1,10) AND drug_exposure_end_date=substr(drug_exposure_end_datetime,1,10))",
      "CHECK (verbatim_end_date IS NOT NULL AND verbatim_end_date=drug_exposure_end_date)",
      "CHECK (days_supply IS NULL AND refills IS NULL AND route_concept_id IS NULL AND route_source_value IS NULL)",
      paste0("CHECK (drug_concept_id IN (",paste(dm$concept_id[dm$role==\x27drug\x27],collapse=","),"))"),
      paste0("CHECK (drug_type_concept_id IN (",paste(c(dm$concept_id[dm$role==\x27drug_type\x27],ex3$concept_id),collapse=","),"))"))
    sql_exec(paste0("CREATE TABLE ",q(t)," (",paste(c(defs,constraints),collapse=","),")"))
    info <- dbGetQuery(con,paste0("PRAGMA table_info(",q(t),")"))
    stopifnot(identical(info$name,m$cdmFieldName),
              identical(as.logical(info$notnull),m$isRequired=="TRUE"),
              identical(info$name[info$pk==1],pk))
  }
  cat("SQLITE_CONSTRAINT_COUNTS,",local_fks,",",concept_fks,",",external_nullable,",4_composite_same_patient\n",sep="")
  sql_exec("CREATE TABLE qa_run (source_scope TEXT PRIMARY KEY, manifest_sha256 TEXT NOT NULL, source_object_set_sha256 TEXT NOT NULL, source_identity_sha256 TEXT NOT NULL, vocabulary_sha256 TEXT NOT NULL, target_tables_sha256 TEXT NOT NULL, normalized_ledger_sha256 TEXT NOT NULL)")
  sql_exec("CREATE TABLE qa_identity (source_scope TEXT NOT NULL, fhir_version TEXT NOT NULL, resource_type TEXT NOT NULL, source_id TEXT NOT NULL, omop_table TEXT NOT NULL, omop_id INTEGER UNIQUE NOT NULL, object_fingerprint TEXT NOT NULL, PRIMARY KEY(source_scope,fhir_version,resource_type,source_id), FOREIGN KEY(source_scope) REFERENCES qa_run(source_scope))")
  sql_exec("CREATE TABLE qa_status (source_scope TEXT NOT NULL, omop_id INTEGER NOT NULL, resource_type TEXT NOT NULL, field TEXT NOT NULL, source_system TEXT NOT NULL, source_value TEXT NOT NULL, FOREIGN KEY(source_scope) REFERENCES qa_run(source_scope), FOREIGN KEY(omop_id) REFERENCES qa_identity(omop_id))")
  as_storage <- function(x) {
    for(n in names(x)) if(inherits(x[[n]],"Date")) x[[n]] <- as.character(x[[n]])
    x
  }
  append <- function(t,x) invisible(dbAppendTable(con,t,as_storage(x)))
  store <- function(x) {
    stopifnot(x$accepted,identical(x$manifest$source_scope,scope))
    dbWithTransaction(con,{
      old <- dbGetQuery(con,"SELECT manifest_sha256 FROM qa_run WHERE source_scope=?",params=list(scope))
      if(nrow(old)) {
        if(!identical(old$manifest_sha256,x$manifest$manifest_sha256)) stop("manifest conflict")
        "unchanged"
      } else {
        fields <- c("source_scope","manifest_sha256","source_object_set_sha256","source_identity_sha256",
                    "vocabulary_sha256","target_tables_sha256","normalized_ledger_sha256")
        append("qa_run",as.data.frame(x$manifest[fields],stringsAsFactors=FALSE))
        for(t in targets) append(t,x$tables[[toupper(t)]])
        append("qa_identity",x$identity)
        status <- x$ledger[x$ledger$field%in%c("clinicalStatus","verificationStatus","status"),
                           c("omop_id","resource_type","field","source_system","source_value"),drop=FALSE]
        status$source_scope <- scope;append("qa_status",status[,c("source_scope","omop_id","resource_type","field","source_system","source_value")])
        stopifnot(nrow(dbGetQuery(con,"PRAGMA foreign_key_check"))==0L)
        "committed"
      }
    })
  }
  stopifnot(identical(store(a),"committed"))
  counts <- vapply(targets,function(t)dbGetQuery(con,paste0("SELECT COUNT(*) AS n FROM ",q(t)))$n[[1]],integer(1))
  stopifnot(identical(unname(counts),c(2L,1L,1L,1L,1L,2L)))
  for(t in targets) {
    got <- dbReadTable(con,t); wanted <- as_storage(a$tables[[toupper(t)]])
    pk <- metadata[[t]]$cdmFieldName[metadata[[t]]$isPrimaryKey=="TRUE"]
    got <- got[order(got[[pk]]),,drop=FALSE];wanted <- wanted[order(wanted[[pk]]),,drop=FALSE]
    row.names(got) <- row.names(wanted) <- NULL
    stopifnot(isTRUE(all.equal(got,wanted,check.attributes=FALSE)))
  }
  snap <- function() lapply(c(targets,"qa_run","qa_identity","qa_status","qa_toy_concept"),
    function(t) dbReadTable(con,t))
  original <- snap()
  dbDisconnect(con);stopifnot(file.exists(dbfile),file.info(dbfile)$size>0L)
  con <- dbConnect(SQLite(),dbfile);dbExecute(con,"PRAGMA foreign_keys=ON")
  stopifnot(identical(snap(),original),dbGetQuery(con,"PRAGMA foreign_keys")[[1L]]==1L)
  cat("FILE_REOPEN_PARITY,PASS\n")
  stopifnot(identical(store(reordered),"unchanged"),identical(snap(),original))
  conflict <- tryCatch(store(different),error=identity)
  stopifnot(inherits(conflict,"error"),identical(conditionMessage(conflict),"manifest conflict"),
            identical(snap(),original))
  # Explicit relational/status joins and exact provenance/fingerprint storage.
  for(t in c("measurement","condition_occurrence","procedure_occurrence","drug_exposure")) {
    pk <- metadata[[t]]$cdmFieldName[metadata[[t]]$isPrimaryKey=="TRUE"]
    z <- dbGetQuery(con,paste0("SELECT a.",q(pk)," FROM ",q(t)," a JOIN person p ON a.person_id=p.person_id ",
      "JOIN visit_occurrence v ON a.visit_occurrence_id=v.visit_occurrence_id AND v.person_id=p.person_id ",
      "JOIN qa_identity i ON a.",q(pk),"=i.omop_id WHERE i.source_scope=?",collapse=""),params=list(scope))
    stopifnot(nrow(z)==if(t=="drug_exposure")2L else 1L)
  }
  status <- dbGetQuery(con,"SELECT field,source_value FROM qa_status ORDER BY field")
  stopifnot(identical(status$field,c("clinicalStatus","status","status","status","verificationStatus")),
            identical(status$source_value,c("active","completed","completed","completed","confirmed")))
  stored <- dbReadTable(con,"qa_run")
  for(n in setdiff(names(stored),"source_scope")) stopifnot(identical(stored[[n]],a$manifest[[n]]))
  stopifnot(identical(dbGetQuery(con,"SELECT condition_start_date FROM condition_occurrence")[[1]],"2026-01-01"),
            identical(dbGetQuery(con,"SELECT procedure_datetime FROM procedure_occurrence")[[1]],"2026-01-01T11:00:00Z"),
            is.na(dbGetQuery(con,"SELECT quantity FROM procedure_occurrence")[[1]]))
  stopifnot(identical(dbGetQuery(con,"SELECT quantity FROM drug_exposure ORDER BY quantity")$quantity,c(1,2)),
    identical(dbGetQuery(con,"SELECT drug_exposure_start_datetime FROM drug_exposure ORDER BY quantity")[[1]],c("2026-01-01T11:10:00Z","2026-01-01T12:10:00Z")),
    identical(dbGetQuery(con,"SELECT verbatim_end_date FROM drug_exposure ORDER BY quantity")[[1]],rep("2026-01-01",2)),
    all(is.na(dbGetQuery(con,"SELECT days_supply,refills,route_concept_id FROM drug_exposure"))))
  cat("TRANSACTION,committed_8_rows,identity_8,status_5,replay_unchanged,changed_manifest_refused,PASS\n")
  # Every negative transaction inserts a valid new marker first, then a
  # deliberately invalid row. Verify complete rollback, not merely refusal.
  marker <- a$tables$PERSON[1L,,drop=FALSE]
  marker$person_id <- 2147483647L
  stopifnot(!marker$person_id%in%a$tables$PERSON$person_id)
  reject <- function(label,expr,pattern) {
    e <- tryCatch(dbWithTransaction(con,{append("person",marker);force(expr)}),error=identity)
    stopifnot(inherits(e,"error"),grepl(pattern,conditionMessage(e),ignore.case=TRUE),
              identical(snap(),original),nrow(dbGetQuery(con,"PRAGMA foreign_key_check"))==0L)
    cat("ROLLBACK,",label,",PASS\n",sep="")
  }
  co <- a$tables$CONDITION_OCCURRENCE; pr <- a$tables$PROCEDURE_OCCURRENCE
  reject("duplicate_primary_key",append("condition_occurrence",co),"unique|primary")
  bad <- co;bad$condition_occurrence_id <- 2147483646L;bad$person_id <- 2147483645L
  reject("orphan_person",append("condition_occurrence",bad),"foreign key")
  wrong <- pr;wrong$procedure_occurrence_id <- 2147483646L
  wrong$person_id <- setdiff(a$tables$PERSON$person_id,pr$person_id)[[1L]]
  reject("wrong_patient_visit",append("procedure_occurrence",wrong),"foreign key")
  missing <- co;missing$condition_occurrence_id <- 2147483646L;missing$condition_start_date <- as.Date(NA)
  reject("required_date_null",append("condition_occurrence",missing),"not null")
  bad_date <- as_storage(pr);bad_date$procedure_occurrence_id <- 2147483646L;bad_date$procedure_date <- "2026-02-30"
  reject("invalid_date",append("procedure_occurrence",bad_date),"check constraint")
  bad_time <- pr;bad_time$procedure_occurrence_id <- 2147483646L;bad_time$procedure_datetime <- "2026-01-01T25:00:00Z"
  reject("invalid_datetime",append("procedure_occurrence",bad_time),"check constraint")
  bad_type <- pr;bad_type$procedure_occurrence_id <- 2147483646L;bad_type$quantity <- "not-integer"
  reject("invalid_storage_type",append("procedure_occurrence",bad_type),"check constraint")
  unknown_concept <- co;unknown_concept$condition_occurrence_id <- 2147483646L;unknown_concept$condition_concept_id <- 12345L
  reject("unregistered_toy_concept",append("condition_occurrence",unknown_concept),"foreign key")
  missing_external <- pr;missing_external$procedure_occurrence_id <- 2147483646L;missing_external$provider_id <- 1L
  reject("absent_provider_table",append("procedure_occurrence",missing_external),"check constraint")
  too_long <- co;too_long$condition_occurrence_id <- 2147483646L;too_long$condition_source_value <- strrep("X",51)
  reject("source_length",append("condition_occurrence",too_long),"check constraint")
  # Additional independent drug table probes; each transaction must rollback marker.
  drug <- a$tables$DRUG_EXPOSURE[1L,,drop=FALSE]
  reject("drug_duplicate_primary_key",append("drug_exposure",drug),"unique|primary")
  fresh <- drug;fresh$drug_exposure_id <- 2147483646L
  bad <- fresh;bad$person_id <- 2147483645L
  reject("drug_orphan_person",append("drug_exposure",bad),"foreign key")
  bad <- fresh;bad$person_id <- setdiff(a$tables$PERSON$person_id,drug$person_id)[[1L]]
  reject("drug_wrong_patient_visit",append("drug_exposure",bad),"foreign key")
  bad <- fresh;bad$drug_exposure_end_date <- as.Date(NA)
  reject("drug_required_end_null",append("drug_exposure",bad),"not null")
  bad <- as_storage(fresh);bad$drug_exposure_end_date <- "2026-02-30"
  reject("drug_invalid_end_date",append("drug_exposure",bad),"check constraint")
  bad <- fresh;bad$drug_exposure_end_datetime <- "2026-01-01T25:00:00Z"
  reject("drug_invalid_end_datetime",append("drug_exposure",bad),"check constraint")
  bad <- fresh;bad$drug_exposure_end_datetime <- "2026-01-01T00:00:00Z"
  reject("drug_reversed_period",append("drug_exposure",bad),"check constraint")
  bad <- fresh;bad$verbatim_end_date <- as.Date("2026-01-02")
  reject("drug_verbatim_end_disagrees",append("drug_exposure",bad),"check constraint")
  bad <- fresh;bad$quantity <- 0
  reject("drug_zero_count",append("drug_exposure",bad),"check constraint")
  bad <- fresh;bad$quantity <- 0.5
  reject("drug_fractional_count",append("drug_exposure",bad),"check constraint")
  bad <- fresh;bad$drug_concept_id <- a$tables$MEASUREMENT$measurement_concept_id
  reject("drug_wrong_domain",append("drug_exposure",bad),"check constraint")
  bad <- fresh;bad$drug_type_concept_id <- 12345L
  reject("drug_unknown_type_concept",append("drug_exposure",bad),"check constraint|foreign key")
  bad <- fresh;bad$days_supply <- 1L
  reject("drug_inferred_days_supply",append("drug_exposure",bad),"check constraint")
  amended <- resources;amended[[6L]]$status <- "not-done"
  no <- run(amended,strict=FALSE)
  stopifnot(!no$accepted,is.null(no$tables),identical(snap(),original))
  cat("STATUS_REFUSAL_NO_DB_MUTATION,PASS\n")
  stopifnot(nrow(dbGetQuery(con,"PRAGMA foreign_key_check"))==0L)
  cat("FINAL_LOCAL_RELATIONAL_GATE,6_tables,113_columns,8_rows,23_rollbacks,PASS\n")
})
