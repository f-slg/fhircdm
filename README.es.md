# fhircdm (desarrollo)

[English README](README.md) · [Integración con la familia FHIR en R](https://github.com/f-slg#fhir-stack-for-r)

Paquete R independiente y experimental para previsualizar la transformación de un subconjunto deliberadamente restringido de FHIR R4 a tres estructuras base de tablas OMOP CDM 5.4, con dos APIs experimentales separadas de cinco y seis tablas. Su finalidad es explorar una vía reproducible desde la interoperabilidad clínica hasta la investigación observacional, conservando decisiones de mapeo e identidad de origen. **No** es una implementación oficial de HL7 Vulcan, un producto de HL7 u OHDSI, un aval institucional ni un paquete publicado en CRAN. Nombre anterior de desarrollo: `fhiromopflow`; los enlaces y huellas de evidencia histórica conservan ese nombre. Los permisos de marca aplicables deben verificarse antes de una publicación formal.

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

Instalar la rama candidata desde el repositorio renombrado (no disponible en CRAN). Es una rama experimental, no una versión publicada.

```r
remotes::install_github("f-slg/fhircdm", ref = "experiment/fhircdm-six-table")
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
| VISIT_OCCURRENCE | Encounter finalizado, fechas completas o instantes UTC exactos, clase sintética versionada, referencia local a Patient y concepto de procedencia declarado. | Rechaza intervalos faltantes/invertidos/mixtos, solapamientos multiday, referencias externas o ambiguas y clases sin mapeo. No inventa visitas. |
| MEASUREMENT | Observation final, una codificación sintética versionada, concepto Measurement y unidad emparejada, entero R exacto, fecha válida, paciente local y encuentro opcional del mismo paciente. | Rechaza correcciones, estado no final, conceptos o unidades ambiguos, dataAbsentReason, comparadores, decimales y referencias incoherentes. No inventa encuentros o fecha/hora. |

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

## Hoja de ruta

1. Aceptar vocabularios estándar autorizados suministrados por el usuario y mapeos revisados, con validación de dominio, versión, vigencia y ambigüedad.
2. Manejar entrada JSON literal, precisión decimal, correcciones y repetición entre ejecuciones con identidad persistente.
3. Ampliar a otros dominios OMOP (Specimen, Device y Observation) y profundizar los subconjuntos sintéticos Condition, Procedure y Drug y períodos de observación con reglas y pruebas específicas, sin asumir correspondencia uno a uno.
4. Extender la integración sintética ya verificada con la familia FHIR y probar controles independientes de calidad, incluidos [OHDSI Data Quality Dashboard](https://ohdsi.github.io/DataQualityDashboard/) y [HADES](https://ohdsi.github.io/Hades/), únicamente con un CDM y vocabulario autorizados.
5. Completar seguridad, gobernanza, ética, titularidad y validación independiente antes de utilizar datos reales.

## Referencias y licencia

[OMOP CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html) · [FHIR to OMOP STU1](https://hl7.org/fhir/uv/omop/en/index.html) · [Reglas generales](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html) · [Mapeo de conceptos](https://hl7.org/fhir/uv/omop/en/codemappings.html).

Código original con licencia MIT; las especificaciones y vocabularios externos conservan sus términos respectivos. HL7® y FHIR® son marcas registradas de Health Level Seven International. El proyecto no está avalado ni certificado por HL7 u OHDSI.

## Candidatas experimentales de cinco y seis tablas

Las API `omop_preview_events()` y `omop_preview_drugs()` son extensiones separadas; no alteran la API inicial. Condition requiere estado activo y confirmado, inicio explícito y referencia local. Procedure requiere estado completed y fecha/hora explícita. MedicationAdministration requiere completed, período UTC exacto de inicio/fin, producto sintético de dosis fija con cantidad entera positiva y unidad pactada, nacimiento completo y paciente local; el encuentro opcional debe corresponder al mismo paciente y contener el período. No infiere exposición desde órdenes, dispensaciones o declaraciones. Rechaza datos ambiguos, estados no realizados y campos no soportados; ningún dato real ni vocabulario clínico estándar.

```r
v <- omop_synthetic_drug_vocabulary()
p <- list(system="https://example.invalid/omop-preview/provenance",
          version="DEMO-V1",code="DEMO-EXTRACT")
x <- omop_preview_drugs(omop_drug_demo_resources(),v,v$version,v$sha256,
                         "demo-example",p)
x$tables$DRUG_EXPOSURE
```

Evidencia histórica con nombre anterior: [1106 comprobaciones](https://github.com/f-slg/fhircdm/actions/runs/52019222823) y [prueba independiente SQLite](https://github.com/f-slg/fhircdm/actions/runs/52022874490). No son resultados de validación de la revisión renombrada.

## Dirección multi-CDM (experimental)

OMOP CDM 5.4 es el primer adaptador experimental. La arquitectura común deberá preservar versión FHIR, identidad y ámbito de origen explícitos, ID y versión del adaptador destino, diccionario/huella de vocabulario, procedencia, tablas tipadas, bitácora de mapeo y de pérdidas y manifiesto. Cada destino necesita reglas y validación independiente; sin traducción universal ni equivalencia clínica implícita.

| Destino | Estado |
|---|---|
| OMOP CDM 5.4 | Subconjunto sintético de seis tablas. No CDM completo ni vocabulario real. |
| [PCORnet CDM](https://pcornet.org/data/common-data-model/) | PCORnet CDM 7.0: previsualización sintética acotada de DEMOGRAPHIC. |
| [Sentinel CDM](https://www.sentinelinitiative.org/methods-data-tools/sentinel-common-data-model/sentinel-common-data-model) | Planificado, no implementado ni probado. |
| [i2b2](https://i2b2.org/) | Posible adaptador de hechos/ontología; no implementado ni probado. |

Los nombres exportados `omop_*` y los contratos de manifiesto se mantienen. Las clases `fhircdm_*` conservan los alias `fhiromopflow_*` para compatibilidad. El cambio de nombre no añade capacidades o equivalencias. Ver [diseño de adaptadores](docs/CDM-ADAPTER-ROADMAP.md).

## PCORnet CDM v7.0 (rama experimental)

Nuevo adaptador independiente de la API OMOP, para datos ficticios mínimos de Patient. Contrato exacto de 24 columnas DEMOGRAPHIC según la [especificación oficial del 1 de mayo de 2025](https://pcornet.org/data/common-data-model/). PATID proviene de una tabla de seudónimos explícita del usuario con alcance local. Fecha completa sin imputación; fechas parciales quedan ausentes. No se infiere sexo asignado al nacer, identidad de género, raza, etnia, idioma ni biobanco. No se devuelve el documento de correspondencias ni identificadores originales. No es una base PCORnet completa, validación clínica ni desidentificación de datos reales. [Ejemplo y límites](README.md#pcornet-cdm-v70-synthetic-demographic-preview).
