# fhircdm: evidencia técnica e historial

[Volver al README](../README.es.md) · [English](EVIDENCE.md) · [Primera versión (MVP), en inglés](INITIAL-MVP-EVIDENCE.md)

> **Lee esto primero.** Esta página conserva íntegro el README tal como estaba el 30 de diciembre de
> 2026. Mezcla el prototipo de tres tablas con experimentos separados en otros commits. **El
> candidato OMOP de seis tablas y el de PCORnet no están en esta rama**, así que
> `omop_preview_drugs()`, `pcornet_schema()` y funciones similares no existen aquí. «Main» y los
> recuentos de comprobaciones se refieren a los commits citados, no a esta revisión. El código de
> esta página no se volvió a ejecutar al moverlo.

**Evidencia de desarrollo separada (no en main):** una vista previa acotada PCORnet CDM 7.0 DEMOGRAPHIC, contrastada con 24 columnas oficiales, aprobó 61 pruebas nuevas y R CMD check. [Candidato exacto y alcance](https://github.com/f-slg/fhircdm/blob/6a6afcf936efbb2be2a1ef34db476c416e26bfb4/docs/PCORNET-V70-DEMOGRAPHIC.md) · [CI](https://github.com/f-slg/fhircdm/actions/runs/52030664230). OMOP 5.4 sigue siendo el único adaptador implementado en main. No implica conformidad PCORnet integral.

[Integración con la familia FHIR en R](https://github.com/f-slg#fhir-stack-for-r)

Paquete R independiente y experimental para previsualizar la transformación de un subconjunto deliberadamente restringido de HL7® FHIR® R4 a tres estructuras de tablas de OMOP CDM 5.4. Su finalidad es explorar una vía reproducible desde la interoperabilidad clínica hasta la investigación observacional, conservando decisiones de mapeo e identidad de origen. **No** es una implementación oficial de HL7 Vulcan, un producto de HL7 u OHDSI, un aval institucional ni un paquete publicado en CRAN. Nombre anterior de desarrollo: `fhiromopflow`; los resultados y huellas de evidencia histórica conservan su contexto original. Los permisos de marca aplicables deben verificarse antes de una publicación formal.

## Arquitectura y límites

```mermaid
flowchart LR
    A["Recursos FHIR R4 sintéticos"] --> B["Validación del contrato de entrada"]
    V["Vocabulario sintético versionado"] --> C["Transformación explícita"]
    B --> C
    C --> D["PERSON · VISIT_OCCURRENCE · MEASUREMENT"]
    C --> E["Identidad · bitácora · manifiesto SHA-256"]
    B --> F["Rechazo seguro si hay ambigüedad"]
```

La [guía FHIR → OMOP de HL7 Vulcan, STU1 v2.0.0](https://hl7.org/fhir/uv/omop/en/index.html) está basada en FHIR R5. Este prototipo acepta **solo una lista R acotada de recursos R4 4.0.1 explícitamente sintéticos**. Utiliza ciertas estructuras del [OMOP CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html), pero no implementa toda la guía ni un CDM completo. No incorpora vocabularios clínicos reales, no descarga terminologías, no escribe en bases de datos ni admite datos reales.

## Instalación y ejemplo reproducible

Instalar la revisión exacta verificada del repositorio renombrado (no disponible en CRAN). Es una revisión de desarrollo, no una versión publicada. [CI del cambio de nombre](https://github.com/f-slg/fhircdm/actions/runs/52030059329): 340 comprobaciones y R CMD check sin errores, advertencias ni notas.

```r
remotes::install_github("f-slg/fhircdm", ref = "52a6d2ef03e44245c74f479b1035c68e5a531dce")
library(fhircdm)

v <- omop_synthetic_vocabulary()
procedencia <- list(
  system = "https://example.invalid/omop-preview/provenance",
  version = "DEMO-V1",
  code = "DEMO-EXTRACT"
)

resultado <- omop_preview(
  omop_demo_resources(), v,
  expected_vocabulary_version = v$version,
  expected_vocabulary_sha256 = v$sha256,
  source_scope = "demo-example",
  provenance = procedencia
)

resultado$tables$PERSON
resultado$tables$VISIT_OCCURRENCE
resultado$tables$MEASUREMENT
resultado$identity
resultado$ledger
resultado$manifest
```

El caso ficticio genera una fila de PERSON, una visita finalizada y una medición final de valor entero. Los identificadores del vocabulario de demostración están expresamente marcados como no estándar: **no corresponden a conceptos OMOP reales**. No se deben cargar estas filas en una base OMOP estándar ni extraer conclusiones clínicas o de investigación de este ejemplo.

## Cobertura inicial

| Tabla destino | Contrato sintético explícito | Rechazos y omisiones |
|---|---|---|
| PERSON | Patient con identificador, año y fecha de nacimiento parcial o completa válida. | Rechaza año ausente, fechas inválidas, campos desconocidos. No infiere sexo biológico del género administrativo ni raza/etnia; usa el centinela 0 documentado para conceptos demográficos desconocidos. |
| VISIT_OCCURRENCE | Encounter finalizado, fechas completas o fecha y hora con desfase UTC explícito, clase sintética versionada, referencia local a Patient y concepto de procedencia declarado. | Rechaza intervalos faltantes/invertidos/mixtos, día final anterior al inicial, solapamientos multiday, referencias externas o ambiguas y clases sin mapeo. No inventa visitas. |
| MEASUREMENT | Observation final, una codificación sintética versionada, concepto Measurement y unidad emparejada, entero R exacto, fecha válida, paciente local y encuentro opcional del mismo paciente. | Rechaza correcciones, estado no final, conceptos o unidades ambiguos, dataAbsentReason, comparadores, decimales y referencias incoherentes. No inventa encuentros o fecha/hora. |

En las visitas y mediciones, el código en desarrollo conserva el desfase UTC
y hasta nueve cifras decimales en los segundos. Compara por separado los
segundos y los nanosegundos. Así detecta intervalos invertidos incluso por
un nanosegundo y conserva los ceros finales y la fecha local. Los segundos
intercalares y las fracciones más largas quedan fuera de esta vista previa.

## Identidad, trazabilidad y reproducción

- La identidad combina ámbito de origen, versión R4, tipo e identificador original; los identificadores sustitutos son deterministas y se rechazan colisiones dentro de la colección de entrada.
- Repeticiones de un objeto canónico idéntico se deduplican. Dos versiones contradictorias para una misma clave provocan rechazo de toda la previsualización, sin tablas parciales.
- La bitácora preserva códigos de origen, metadatos de sistema y versión, unidades, conceptos sintéticos elegidos y decisión de mapeo.
- El manifiesto v2 vincula la codificación de procedencia, los conceptos de tipo seleccionados y las huellas SHA-256 de tablas objetivo y bitácora normalizada, además de las huellas de origen y vocabulario. Cambios de procedencia cambian la identificación del resultado.
- Una fecha de evento anterior a una fecha de nacimiento completa se rechaza. Las fechas parciales nunca se imputan ni se someten a esa regla temporal. No se pretende una evaluación integral de plausibilidad clínica.
- En caso de error no se emite una transformación parcial. El modo `strict = FALSE` permite inspeccionar la bitácora de rechazo.
- La huella de origen se calcula sobre los objetos R canónicos, no sobre bytes del JSON original; no se afirma preservación lexical arbitraria de decimales, firma digital ni equivalencia clínica.

## Evidencia histórica reproducible (nombre anterior)

| Prueba | Resultado |
|---|---|
| [R CMD check y pruebas del paquete](https://github.com/f-slg/fhircdm/actions/runs/52007515476) | 340 comprobaciones aprobadas, 0 errores, 0 advertencias y 0 notas del check en la revisión exacta. |
| [Integración sintética con fhirviews/fhiretl](https://github.com/f-slg/fhircdm/actions/runs/52008085763) | Lectura estricta, tres tablas, huellas recalculadas, claves foráneas, repetición sin duplicados y rollback transaccional en un arnés de prueba SQLite. |

La escritura en base de datos probada por el arnés no es una función exportada del paquete ni una validación de un CDM OMOP real. No se han publicado versiones ni enviado el paquete a CRAN. Este proyecto es independiente del [conjunto de cinco paquetes FHIR preparado por separado](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md).

## Candidatos experimentales exactos (separados de main)

La rama principal conserva el prototipo OMOP de tres tablas. Los siguientes commits son fuentes de desarrollo verificadas por separado, no funcionalidades fusionadas ni publicadas. Se mantienen las interfaces `omop_*` y compatibilidad con clases históricas. Usa una biblioteca R y proceso aislados por versión.

| Candidato | Fuente exacta y evidencia | Alcance acotado |
|---|---|---|
| Prototipo de main renombrado | [`52a6d2e`](https://github.com/f-slg/fhircdm/tree/52a6d2ef03e44245c74f479b1035c68e5a531dce) · [CI 52030059329](https://github.com/f-slg/fhircdm/actions/runs/52030059329) | Tres estructuras OMOP, 340 comprobaciones. |
| OMOP seis tablas 0.0.3.9000 | [`26580cd`](https://github.com/f-slg/fhircdm/tree/26580cdb901b7dd0202eab2d31550e70a3788236) · [CI 52030065349](https://github.com/f-slg/fhircdm/actions/runs/52030065349) | 1106 comprobaciones y check OK; paridad de resultados/contratos entre APIs históricas y renombradas de tres, cinco y seis tablas. |
| PCORnet 0.0.4.9000 | [`0a66fa6`](https://github.com/f-slg/fhircdm/tree/0a66fa65e572ab217c4df029e418a324745a6df1) · [CI 52030664230](https://github.com/f-slg/fhircdm/actions/runs/52030664230) · [Evidencia](https://github.com/f-slg/fhircdm/blob/6a6afcf936efbb2be2a1ef34db476c416e26bfb4/docs/PCORNET-V70-DEMOGRAPHIC.md) | Mantiene seis tablas OMOP y añade proyección DEMOGRAPHIC de 24 columnas; 61 comprobaciones más, 0 errores/advertencias/notas en R CMD check. |

### OMOP CDM 5.4: candidato separado de seis tablas

```r
# Biblioteca R aislada, fuente experimental, no CRAN
remotes::install_github("f-slg/fhircdm", ref = "26580cdb901b7dd0202eab2d31550e70a3788236")
library(fhircdm)
v <- omop_synthetic_drug_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1",code="DEMO-EXTRACT")
x <- omop_preview_drugs(omop_drug_demo_resources(), v, v$version, v$sha256,
                        "demo-drug-example", p)
names(x$tables)
x$tables$DRUG_EXPOSURE
x$ledger
x$manifest
```

| Tabla adicional | Contrato acotado |
|---|---|
| CONDITION_OCCURRENCE | Condition R4 activo y confirmado, inicio explícito (fecha completa o UTC exacto), concepto sintético versionado y contexto local coherente. Sin inferencia diagnóstica ni de resolución. |
| PROCEDURE_OCCURRENCE | Procedure completado, performedDateTime explícito, referencia local al paciente/encuentro opcional y diccionario ficticio. No se inventa cantidad/duración ni eventos no realizados. |
| DRUG_EXPOSURE | MedicationAdministration completada, periodo UTC explícito inicio/fin, un conteo entero positivo de producto ficticio de dosis fija y unidad coincidente. Sin inferencia de exposición desde prescripción, conversiones, días de suministro, recargas, vía ni conceptos reales. |

Destino CDM **5.4**, no otras versiones sin migración y validación independiente. Las identificaciones de conceptos sintéticos no son vocabulario estándar. Sin carga de una base OMOP real ni resultado DQD.

### PCORnet CDM v7.0: prototipo DEMOGRAPHIC separado

[Especificación oficial 7.0](https://pcornet.org/data/common-data-model/), revisión del 1 de mayo de 2025 (CC BY 4.0 para la especificación; términos de terceros separados). PDF observado SHA256 `792c3c675d5ae02a5ca26948f01c4e2143d104daaa796e1fc4d86a38484ac8f8`, planilla SHA256 `5cd5994efce9576d9cc049bc0d83c6423f79b9e6bdbf6b65771e360020f3477b`. Huellas de bytes observados, no firmas del publicador. Se contrastaron las 24 columnas, orden, tipo de datos, PATID clave primaria no nula/única y código de falta de información NI en seis atributos. No se distribuye vocabulario externo.

```r
# Biblioteca de desarrollo aislada, distinta de main
remotes::install_github("f-slg/fhircdm", ref = "0a66fa65e572ab217c4df029e418a324745a6df1")
library(fhircdm)
s <- pcornet_schema("7.0")
resources <- list(list(resourceType = "Patient", id = "DEMO-A",
                       birthDate = "2000-02-29", gender = "female"))
crosswalk <- data.frame(source_scope = "demo-hospital", source_id = "DEMO-A",
                        PATID = "PX-0123456789ABCDEF")
x <- pcornet_preview_demographic(resources, crosswalk, "demo-hospital",
         expected_sheet_sha256 = s$sheet_sha256, synthetic = TRUE)
x$tables$DEMOGRAPHIC
x$ledger
x$manifest
```

- PATID aportado por el usuario con ámbito explícito. Se rechazan duplicados y ambigüedad entre instituciones. No se devuelve el documento de correspondencias ni IDs originales. Ámbito ficticio, no desidentificación real ni registro persistente entre llamadas.
- Fecha completa exacta; fecha parcial permanece ausente sin imputación. Género administrativo no equivale a sexo asignado al nacer ni identidad de género. Sin inferir raza, etnia, orientación, idioma ni biobanco. Se emplea NI donde la especificación lo permite en los seis atributos revisados, y se dejan ausentes idioma y demás campos sin evidencia. Sin valores RAW inventados.
- Comprobaciones de rechazo sin datos originales, repetición determinista, dos instituciones ficticias con IDs coincidentes, fechas y SQLite local (clave primaria/fecha/NULL). Sin API de escritura, validez de investigación ni conformidad con toda la base PCORnet.

### Integración canónica independiente de seis proyectos

[CI 52031657764](https://github.com/f-slg/fhirstack/blob/73822a6be6e7a4b105c7e419ef3f144c3c7cb3c9/benchmarks/SIX-PROJECT-FHIRCDM-CONSOLIDATION-OBSERVED.md) aprobó dos instalaciones aisladas con fhirviews 8c5f, fhircore 429a, fhirbuild 7e722, fhiretl 1fc, fhirstack 49a8 y fhircdm exacto 26580 o 0a66. Ambos escenarios usaron un grafo ficticio R4 de siete recursos y nueve referencias conocidas, lectura estricta y proyección SQLite de dos pacientes con controles negativos; seis estructuras OMOP con siete filas (2 PERSON + 1 en cada otra tabla), claves locales y manifiesto comprobados. El escenario B incorporó por separado DEMOGRAPHIC PCORnet de 2 × 24, repetición idéntica, fecha parcial ausente y rechazos por alcance/ambigüedad. No se instaló el nombre anterior del paquete. Regresión acotada de desarrollo, no sustituye la congelación estable de cinco paquetes ni demuestra validez de investigación, conformidad clínica o productividad. Sin envío a CRAN.

## Hoja de ruta

1. Aceptar vocabularios estándar autorizados suministrados por el usuario y mapeos revisados, con validación de dominio, versión, vigencia y ambigüedad.
2. Manejar entrada JSON literal, precisión decimal, correcciones y repetición entre ejecuciones con identidad persistente.
3. Ampliar a otros dominios OMOP (Condition, Procedure, Drug, Specimen, Device y Observation) y períodos de observación con reglas y pruebas específicas, sin asumir correspondencia uno a uno.
4. Extender la integración sintética ya verificada con la familia FHIR y probar controles independientes de calidad, incluidos [OHDSI Data Quality Dashboard](https://ohdsi.github.io/DataQualityDashboard/) y [HADES](https://ohdsi.github.io/Hades/), únicamente con un CDM y vocabulario autorizados.
5. Completar seguridad, gobernanza, ética, titularidad y validación independiente antes de utilizar datos reales.

## Referencias y licencia

[OMOP CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html) · [FHIR to OMOP STU1](https://hl7.org/fhir/uv/omop/en/index.html) · [Reglas generales](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html) · [Mapeo de conceptos](https://hl7.org/fhir/uv/omop/en/codemappings.html).

Código original con licencia MIT; las especificaciones y vocabularios externos conservan sus términos respectivos. HL7® y FHIR® son marcas registradas de Health Level Seven International. El proyecto no está avalado ni certificado por HL7 u OHDSI.

## Dirección multi-CDM (main frente a ramas experimentales)

OMOP CDM 5.4 es el primer adaptador experimental. La arquitectura común deberá preservar versión FHIR, identidad y ámbito de origen explícitos, ID y versión del adaptador destino, diccionario/huella de vocabulario, procedencia, tablas tipadas, bitácora de mapeo y de pérdidas y manifiesto. Cada destino necesita reglas y validación independiente; sin traducción universal ni equivalencia clínica implícita.

| Destino | Estado |
|---|---|
| OMOP CDM 5.4 | Subconjunto sintético de tres tablas. No CDM completo ni vocabulario real. |
| [PCORnet CDM](https://pcornet.org/data/common-data-model/) | No está en main. Experimento separado 0.0.4.9000: DEMOGRAPHIC de PCORnet 7.0 acotado y verificado como se explica arriba. |
| [Sentinel CDM](https://www.sentinelinitiative.org/methods-data-tools/sentinel-common-data-model/sentinel-common-data-model) | Planificado, no implementado ni probado. |
| [i2b2](https://i2b2.org/) | Posible adaptador de hechos/ontología; no implementado ni probado. |

Los nombres exportados `omop_*` y los contratos de manifiesto se mantienen. Las clases `fhircdm_*` conservan los alias `fhiromopflow_*` para compatibilidad. El cambio de nombre por sí solo no añade capacidades ni equivalencias; el adaptador experimental separado no está fusionado en main. Ver [diseño de adaptadores](CDM-ADAPTER-ROADMAP.md).
