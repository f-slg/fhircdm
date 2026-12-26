# Synthetic integration only; run from isolated, explicitly pinned QA workflow.
# No data source accepts caller paths; all records originate in package demo.
stopifnot(requireNamespace("fhiromopflow",quietly=TRUE),
          requireNamespace("fhirviews",quietly=TRUE),
          requireNamespace("DBI",quietly=TRUE),
          requireNamespace("RSQLite",quietly=TRUE),
          requireNamespace("digest",quietly=TRUE),
          requireNamespace("jsonlite",quietly=TRUE))
enc <- function(x) as.character(jsonlite::toJSON(x,auto_unbox=TRUE,
             null="null",na="null",digits=NA,Date="ISO8601"))
sha <- function(x) paste0("sha256:",digest::digest(enc(x),algo="sha256",serialize=FALSE))
resources <- fhiromopflow::omop_demo_resources()
lines <- vapply(resources,enc,character(1L))
strict <- fhirviews::fhir_resources_strict(lines,source="text")
plain <- lapply(seq_along(strict),function(i) strict[[i]])
stopifnot(identical(plain,resources),is.integer(plain[[3L]]$valueQuantity$value))
broken <- lines
broken[[1L]] <- '{"resourceType":"Patient","id":"DEMO-P","id":"DEMO-P2","birthDate":"2000"}'
err <- tryCatch(fhirviews::fhir_resources_strict(broken,source="text"),error=identity)
stopifnot(inherits(err,"fhirviews_error_json_strict"))
v <- fhiromopflow::omop_synthetic_vocabulary()
prov <- list(system="https://example.invalid/omop-preview/provenance",
             version="DEMO-V1",code="DEMO-EXTRACT")
preview <- function(r=plain,vocab=v,provenance=prov,scope="demo-integration")
  fhiromopflow::omop_preview(r,vocab,vocab$version,vocab$sha256,scope,provenance,strict=FALSE)
out <- preview()
stopifnot(isTRUE(out$accepted),identical(vapply(out$tables,nrow,integer(1L)),
  c(PERSON=1L,VISIT_OCCURRENCE=1L,MEASUREMENT=1L)),
  out$manifest$synthetic_vocabulary,!out$manifest$remote_writes,
  !out$manifest$complete_cdm,identical(out$manifest$clinical_validation,"not_performed"))
p <- out$tables$PERSON; vi <- out$tables$VISIT_OCCURRENCE; me <- out$tables$MEASUREMENT
stopifnot(identical(p$person_id,vi$person_id),identical(p$person_id,me$person_id),
          identical(vi$visit_occurrence_id,me$visit_occurrence_id),
          is.na(vi$visit_start_datetime),identical(me$value_as_number,12),
          identical(p$gender_concept_id,0L))
reorder <- preview(plain[c(3L,1L,2L)])
repeatrow <- preview(c(plain,list(plain[[1L]])))
stopifnot(identical(out$tables,reorder$tables),identical(out$identity,reorder$identity),
          identical(out$manifest,reorder$manifest),identical(out$tables,repeatrow$tables),
          identical(out$identity,repeatrow$identity),
          repeatrow$manifest$exact_duplicate_records==1L,
          identical(out$manifest$source_object_set_sha256,repeatrow$manifest$source_object_set_sha256))
bad <- plain; bad[[3L]]$subject$reference <- "Patient/DEMO-MISSING"
refused <- preview(bad)
stopifnot(!refused$accepted,is.null(refused$tables),is.null(refused$manifest),
          identical(refused$reason,"dangling_patient_reference"))
bad <- plain; bad[[3L]]$valueQuantity$value <- 12.5
stopifnot(!preview(bad)$accepted)
bad <- plain; bad[[1L]]$birthDate <- "2001"
stopifnot(!preview(c(plain,list(bad[[1L]])))$accepted)
# Demonstrate same objects and same expanded vocabulary but different valid provenance.
m <- v$mapping
alt <- m[m$role %in% c("visit_type","measurement_type"),,drop=FALSE]
alt$source_code <- "DEMO-ALT"; alt$concept_id <- c(2000000010L,2000000011L)
v2 <- fhiromopflow::omop_vocabulary(rbind(m,alt),"DEMO-CDM54-V2",TRUE)
prov2 <- prov; prov2$code <- "DEMO-ALT"
a <- preview(vocab=v2); b <- preview(vocab=v2,provenance=prov2)
stopifnot(a$accepted,b$accepted,identical(a$identity,b$identity),
          identical(a$manifest$source_object_set_sha256,b$manifest$source_object_set_sha256),
          identical(a$manifest$vocabulary_sha256,b$manifest$vocabulary_sha256),
          !identical(a$tables,b$tables))
# Independently verify the corrected v2 manifest and provenance discrimination.
for (x in list(out,a,b,reorder,repeatrow)) {
  stopifnot(identical(x$manifest$contract,"synthetic-r4-cdm54-preview-v2"),
    identical(x$manifest$target_tables_sha256,sha(x$tables)),
    identical(x$manifest$normalized_ledger_sha256,sha(x$ledger[setdiff(names(x$ledger),"input_index")])),
    identical(x$manifest$manifest_sha256,sha(x$manifest[setdiff(names(x$manifest),"manifest_sha256")])))
}
stopifnot(identical(a$manifest$provenance_coding,prov),
          identical(b$manifest$provenance_coding,prov2),
          !identical(a$manifest$selected_type_concepts,b$manifest$selected_type_concepts),
          !identical(a$manifest$target_tables_sha256,b$manifest$target_tables_sha256),
          !identical(a$manifest$manifest_sha256,b$manifest$manifest_sha256),
          identical(out$manifest$target_tables_sha256,repeatrow$manifest$target_tables_sha256),
          !identical(out$manifest$manifest_sha256,repeatrow$manifest$manifest_sha256))
# No real OHDSI schema: three synthetic demo tables with full row-json payload.
run_db <- function() {
  con <- DBI::dbConnect(RSQLite::SQLite(),":memory:")
  on.exit(DBI::dbDisconnect(con),add=TRUE)
  DBI::dbExecute(con,"PRAGMA foreign_keys=ON")
  stopifnot(DBI::dbGetQuery(con,"PRAGMA foreign_keys")[[1]][1]==1L)
  ddl <- c(
    "CREATE TABLE demo_person (id INTEGER PRIMARY KEY, payload TEXT NOT NULL)",
    "CREATE TABLE demo_visit (id INTEGER PRIMARY KEY, person_id INTEGER NOT NULL REFERENCES demo_person(id), payload TEXT NOT NULL, UNIQUE(id,person_id))",
    "CREATE TABLE demo_measurement (id INTEGER PRIMARY KEY, person_id INTEGER NOT NULL REFERENCES demo_person(id), visit_id INTEGER, payload TEXT NOT NULL, FOREIGN KEY(visit_id,person_id) REFERENCES demo_visit(id,person_id))",
    "CREATE TABLE demo_identity (source_scope TEXT NOT NULL, fhir_version TEXT NOT NULL, resource_type TEXT NOT NULL, source_id TEXT NOT NULL, omop_id INTEGER NOT NULL UNIQUE, PRIMARY KEY(source_scope,fhir_version,resource_type,source_id))",
    "CREATE TABLE demo_checkpoint (slot INTEGER PRIMARY KEY CHECK(slot=1), manifest TEXT NOT NULL, replay_key TEXT NOT NULL)")
  for(sql in ddl) DBI::dbExecute(con,sql)
  get <- function() lapply(c("demo_person","demo_visit","demo_measurement","demo_identity","demo_checkpoint"),
      function(t) DBI::dbReadTable(con,t))
  payload <- function(d,i=1L) enc(d[i,,drop=FALSE])
  persist <- function(x,provenance,inject=FALSE) {
    stopifnot(isTRUE(x$accepted),x$manifest$synthetic_vocabulary)
    # Additional local key binds exact manifest, table content, identity and caller provenance.
    key <- sha(list(manifest=x$manifest,tables=x$tables,identity=x$identity,provenance=provenance))
    cp <- DBI::dbGetQuery(con,"SELECT manifest,replay_key FROM demo_checkpoint WHERE slot=1")
    if(nrow(cp)==1L && identical(cp$replay_key,key)) {
      stopifnot(identical(cp$manifest,enc(x$manifest)))
      return("unchanged")
    }
    DBI::dbWithTransaction(con,{
      for(i in seq_len(nrow(x$identity))) {
        id <- x$identity[i,,drop=FALSE]
        old <- DBI::dbGetQuery(con,"SELECT source_scope,fhir_version,resource_type,source_id FROM demo_identity WHERE omop_id=?",
          params=list(id$omop_id))
        if(nrow(old)==0L) DBI::dbExecute(con,
          "INSERT INTO demo_identity(source_scope,fhir_version,resource_type,source_id,omop_id) VALUES(?,?,?,?,?)",
          params=unname(as.list(id[c("source_scope","fhir_version","resource_type","source_id","omop_id")])))
        else {
          expected <- id[c("source_scope","fhir_version","resource_type","source_id")]
          row.names(expected) <- NULL
          stopifnot(identical(old,expected))
        }
      }
      for(t in c("demo_measurement","demo_visit","demo_person"))
        DBI::dbExecute(con,paste("DELETE FROM",t))
      P <- x$tables$PERSON; V <- x$tables$VISIT_OCCURRENCE; M <- x$tables$MEASUREMENT
      for(i in seq_len(nrow(P))) DBI::dbExecute(con,"INSERT INTO demo_person VALUES(?,?)",
        params=list(P$person_id[i],payload(P,i)))
      for(i in seq_len(nrow(V))) DBI::dbExecute(con,"INSERT INTO demo_visit VALUES(?,?,?)",
        params=list(V$visit_occurrence_id[i],V$person_id[i],payload(V,i)))
      for(i in seq_len(nrow(M))) DBI::dbExecute(con,"INSERT INTO demo_measurement VALUES(?,?,?,?)",
        params=list(M$measurement_id[i],if(inject) -1L else M$person_id[i],M$visit_occurrence_id[i],payload(M,i)))
      stopifnot(nrow(DBI::dbGetQuery(con,"PRAGMA foreign_key_check"))==0L)
      DBI::dbExecute(con,"DELETE FROM demo_checkpoint")
      DBI::dbExecute(con,"INSERT INTO demo_checkpoint VALUES(1,?,?)",params=list(enc(x$manifest),key))
    })
    "committed"
  }
  stopifnot(identical(persist(a,prov),"committed"))
  before <- get()
  stopifnot(identical(vapply(before,nrow,integer(1L)),c(1L,1L,1L,3L,1L)),
            identical(before[[1L]]$payload,payload(a$tables$PERSON)),
            identical(before[[2L]]$payload,payload(a$tables$VISIT_OCCURRENCE)),
            identical(before[[3L]]$payload,payload(a$tables$MEASUREMENT)),
            identical(persist(a,prov),"unchanged"),identical(before,get()))
  err <- tryCatch(persist(refused,prov),error=identity)
  stopifnot(inherits(err,"error"),identical(before,get()))
  err <- tryCatch(persist(b,prov2,inject=TRUE),error=identity)
  stopifnot(inherits(err,"error"),grepl("FOREIGN KEY",conditionMessage(err),fixed=TRUE),
            identical(before,get()))
  stopifnot(identical(persist(b,prov2),"committed"),!identical(before,get()),
            identical(persist(b,prov2),"unchanged"),
            nrow(DBI::dbGetQuery(con,"PRAGMA foreign_key_check"))==0L)
  # Optional identity projection on the same synthetic source; no OMOP writes by ETL.
  if(identical(Sys.getenv("OMOP_QA_ETL"),"true")) {
    stopifnot(requireNamespace("fhiretl",quietly=TRUE))
    file <- tempfile(fileext=".ndjson")
    on.exit(unlink(file),add=TRUE)
    writeLines(lines,file,useBytes=TRUE)
    view <- '{"resourceType":"ViewDefinition","name":"synthetic_patients","status":"active","resource":"Patient","select":[{"column":[{"name":"id","path":"getResourceKey()","type":"id"}]}]}'
    run <- fhiretl::etl_run(file,view,con,"demo_source_patient")
    stopifnot(identical(run$status,"committed"),
      nrow(DBI::dbReadTable(con,"demo_source_patient"))==nrow(out$tables$PERSON),
      identical(DBI::dbReadTable(con,"demo_source_patient")$id,out$tables$PERSON$person_source_value),
      identical(fhiretl::etl_run(file,view,con,"demo_source_patient")$status,"unchanged"))
  }
}
run_db()
cat("PASS synthetic strict reader, three-table preview, exact local replay, foreign-key rollback. Not OMOP conformance.\n")
