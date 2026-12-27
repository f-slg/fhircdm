stopifnot(Sys.readlink("/proc/self/ns/net")!=Sys.getenv("QA_HOST_NETNS"),
  identical(system2("id","-u",stdout=TRUE),Sys.getenv("QA_EXPECT_UID")),Sys.getenv("QA_EXPECT_UID")!="0")
library(fhircdm)
stopifnot(identical(packageDescription("fhircdm")$Package,"fhircdm"),
  identical(as.character(packageVersion("fhircdm")),"0.0.3.9000"),
  identical(packageDescription("fhircdm")$URL,"https://github.com/f-slg/fhircdm"))
loadNamespace("fhiromopflow")
stopifnot(setequal(getNamespaceExports("fhircdm"),getNamespaceExports("fhiromopflow")))
f <- function(pkg,name)getExportedValue(pkg,name)
p <- list(system="https://example.invalid/omop-preview/provenance",version="DEMO-V1",code="DEMO-EXTRACT")
spec <- list(c("omop_demo_resources","omop_synthetic_vocabulary","omop_preview","vocabulary","3"),
  c('omop_event_demo_resources','omop_synthetic_event_vocabulary','omop_preview_events','event_vocabulary','5'),
  c('omop_drug_demo_resources','omop_synthetic_drug_vocabulary','omop_preview_drugs','drug_vocabulary','6'))
for(s in spec){
  old_v <- f("fhiromopflow",s[2])();new_v <- f("fhircdm",s[2])()
  old_x <- f("fhiromopflow",s[1])();new_x <- f("fhircdm",s[1])()
  stopifnot(identical(old_x,new_x), identical(old_v$sha256,new_v$sha256),
    inherits(new_v,paste0("fhircdm_",s[4])),inherits(new_v,paste0("fhiromopflow_",s[4])))
  run <- function(pkg,v,x=new_x,strict=TRUE) f(pkg,s[3])(x,v,v$version,v$sha256,"demo-package-rename",p,strict=strict)
  a <- run("fhiromopflow",old_v);b <- run("fhircdm",new_v)
  stopifnot(a$accepted, identical(a,b),length(b$tables)==as.integer(s[5]),
    identical(a,run("fhircdm",old_v)),identical(b,run("fhiromopflow",new_v)),
    identical(b$manifest,run("fhircdm",new_v,rev(new_x))$manifest))
  bad <- new_x; bad[[1]]$id <- "not-synthetic"
  oa <- run("fhiromopflow",old_v,bad,FALSE)
  nb <- run("fhircdm",new_v,bad,FALSE)
  stopifnot(identical(oa,nb),!nb$accepted,is.null(nb$tables))
  error <- tryCatch(run("fhircdm",new_v,bad,TRUE),error=identity)
  stopifnot(inherits(error,"fhircdm_error"),inherits(error,"fhiromopflow_error"),identical(error$result,nb))
  cat("RENAME_PARITY",s[3],"tables",length(b$tables),"manifest",b$manifest$manifest_sha256,"all outputs identical and both dictionary forms accepted\n")
}
cat("PACKAGE_RENAME_PARITY PASS\n")
