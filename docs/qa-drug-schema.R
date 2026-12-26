# Test-only compare to exact public OHDSI CommonDataModel v5.4.3 field metadata.
stopifnot(Sys.readlink("/proc/self/ns/net")!=Sys.getenv("QA_HOST_NETNS"),
          identical(system2("id","-u",stdout=TRUE),Sys.getenv("QA_EXPECT_UID")))
library(fhiromopflow)
m <- read.csv(Sys.getenv("QA_SCHEMA"),stringsAsFactors=FALSE,check.names=FALSE)
d <- m[tolower(m$cdmTableName)=="drug_exposure",,drop=FALSE]
v <- omop_synthetic_drug_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",version="DEMO-V1",code="DEMO-EXTRACT")
a <- omop_preview_drugs(omop_drug_demo_resources(),v,v$version,v$sha256,"demo-drug-shape",p)
x <- a$tables$DRUG_EXPOSURE
types <- vapply(x,function(z)if(inherits(z,"Date"))"date" else if(is.integer(z))"integer"
  else if(is.numeric(z))"float" else if(is.character(z))"character" else "unsupported","")
want <- tolower(d$cdmDatatype);want[grepl("^varchar",want)|want=="datetime"] <- "character"
required <- as.logical(d$isRequired)
stopifnot(nrow(d)==23L,sum(required)==6L,identical(names(x),d$cdmFieldName),
          identical(unname(types),want),!anyNA(x[d$cdmFieldName[required]]))
cat("OFFICIAL_SCHEMA_MATCH fields=",nrow(d)," required=",sum(required)," official_CDMTABLE=drug_exposure schema_only=true\n",sep="")
