#' A fictional closed R4 input snapshot for the synthetic vocabulary example.
omop_demo_resources <- function() {
  base <- "https://example.invalid/omop-preview/"
  list(
    list(resourceType="Patient",id="DEMO-P",gender="female",birthDate="2000-02-29"),
    list(resourceType="Encounter",id="DEMO-V",status="finished",
         class=list(system=paste0(base,"visit-class"),version="DEMO-V1",code="DEMO-VISIT"),
         subject=list(reference="Patient/DEMO-P"),
         period=list(start="2026-01-01",end="2026-01-01")),
    list(resourceType="Observation",id="DEMO-M",status="final",
         code=list(coding=list(list(system=paste0(base,"lab-code"),version="DEMO-V1",code="DEMO-LAB"))),
         subject=list(reference="Patient/DEMO-P"),encounter=list(reference="Encounter/DEMO-V"),
         effectiveDateTime="2026-01-01T12:00:00Z",
         valueQuantity=list(value=12L,unit="DEMO-UNIT",system=paste0(base,"unit"),code="DEMO-UNIT"))
  )
}
