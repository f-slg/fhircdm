library(fhircdm)
args<-commandArgs(TRUE);stopifnot(length(args)==1L)
official<-jsonlite::read_json(args[1L],simplifyVector=TRUE)
s<-pcornet_schema()
stopifnot(identical(s$columns,official$columns[,names(s$columns),drop=FALSE]),
 s$sheet_sha256==official$sheet_sha256,s$pdf_sha256==official$pdf_sha256)
testthat::test_file("tests/testthat/test-pcornet-demographic.R",stop_on_failure=TRUE,reporter="summary")
cat("EXACT_PCORNET_SCHEMA_PASS fields=",nrow(s$columns)," fingerprint=",s$schema_fingerprint,"\n",sep="")
