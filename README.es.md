# fhircdm (desarrollo) <img src="man/figures/logo.png" align="right" height="120" alt="Logotipo hexagonal de fhircdm" />

**Muestra cómo quedarían unos pocos recursos HL7® FHIR® R4 ficticios en tres tablas de OMOP CDM 5.4, y explica cada decisión.**

[English](README.md) · [Evidencia técnica](docs/EVIDENCIA.md) · [Diseño de adaptadores](docs/CDM-ADAPTER-ROADMAP.md) · [Novedades](NEWS.md) · [Licencia MIT](LICENSE.md)

> **Versión de desarrollo 0.0.1.9000. No está en CRAN.** Solo acepta datos y
> códigos ficticios: los identificadores deben empezar por `DEMO-`. No sirve
> para cargar una base OMOP real ni para investigar. Este documento describe el
> código de esta misma revisión.

## Índice

- [Qué problema resuelve](#qué-problema-resuelve)
- [OMOP CDM 5.4 desde cero](#omop-cdm-54-desde-cero)
- [Qué cubre y qué no](#qué-cubre-y-qué-no)
- [Instalación](#instalación)
- [Primeros pasos](#primeros-pasos)
- [Recorrido completo](#recorrido-completo)
- [Reglas de conversión](#reglas-de-conversión)
- [Referencia de funciones](#referencia-de-funciones)
- [Cómo funciona y lugar en la familia](#cómo-funciona-y-lugar-en-la-familia)
- [Formatos de entrada y salida](#formatos-de-entrada-y-salida)
- [Errores frecuentes](#errores-frecuentes)
- [Preguntas frecuentes](#preguntas-frecuentes)
- [Seguridad y privacidad](#seguridad-y-privacidad)
- [Límites conocidos](#límites-conocidos)
- [Estado, versiones y evidencia](#estado-versiones-y-evidencia)
- [Desarrollo y contribuciones](#desarrollo-y-contribuciones)
- [Cómo citar](#cómo-citar)
- [Licencia y marcas](#licencia-y-marcas)

## Qué problema resuelve

Un hospital guarda sus datos en FHIR, pensado para intercambiar fichas entre
sistemas. Un equipo de investigación los quiere en OMOP, pensado para comparar
muchos pacientes con las mismas tablas. Pasar de uno a otro obliga a tomar
decisiones que suelen quedar escondidas:

- FHIR dice `gender: female`. ¿Es el sexo al nacer? No necesariamente.
- El paciente solo tiene año de nacimiento. ¿Se inventa el mes?
- Dos fichas con el mismo identificador se contradicen. ¿Cuál vale?
- Un código local no tiene equivalencia. ¿Se deja pasar?

`fhircdm` es un banco de pruebas pequeño para ver esas decisiones con datos
inventados. No adivina: anota lo que hizo en una bitácora y, ante una duda,
rechaza el conjunto entero.

**Úsalo para** aprender cómo se relacionan FHIR y OMOP, enseñar, o discutir
reglas de conversión con ejemplos reproducibles.

**No lo uses para** convertir datos reales, crear una base OMOP, buscar
conceptos estándar, hacer estudios ni demostrar conformidad.

## OMOP CDM 5.4 desde cero

**OMOP CDM** es un modelo común de datos: un conjunto de tablas SQL con
nombres, columnas y significados acordados. Lo mantiene la comunidad
[OHDSI](https://ohdsi.org/). Si dos hospitales guardan sus datos en esas
tablas, la misma consulta sirve en ambos. **5.4** es la versión del modelo.

Tiene 39 tablas. Las centrales giran alrededor de la persona:

```mermaid
flowchart LR
  P["PERSON: quién"] --> V["VISIT_OCCURRENCE: cuándo fue atendida"]
  P --> M["MEASUREMENT: qué se midió"]
  V --> M
  C["CONCEPT: diccionario de códigos"] -.-> P
  C -.-> V
  C -.-> M
```

La idea clave es el **concepto**. En vez de guardar el código de cada hospital,
OMOP usa un número común, el `concept_id`, tomado de vocabularios estándar. El
código original se conserva aparte.

| Término | Qué significa |
|---|---|
| **`concept_id`** | Número que identifica un significado: una unidad, una prueba, un tipo de visita. |
| **Concepto `0`** | «Sin concepto correspondiente». No significa cero ni «normal». |
| **Dominio** | Área a la que pertenece un concepto: Visit, Measurement, Unit... |
| **`*_type_concept_id`** | De dónde salió el dato: historia clínica, factura, encuesta. |
| **`*_source_value`** | El texto o código original. |
| **Conceptos locales** | Los que inventa cada institución. Se numeran desde 2 000 000 000. |
| **Clave sustituta** | Número interno que reemplaza al identificador original. |

Y los términos de FHIR que aparecen aquí:

| Término | Qué significa |
|---|---|
| **Recurso** | Una ficha: `Patient` (paciente), `Encounter` (atención) u `Observation` (resultado). |
| **Referencia** | Enlace entre fichas, como `"Patient/DEMO-P"`. |
| **Coding** | Un código con su sistema y su versión. |
| **Vocabulario** | En este paquete, la tabla que asigna cada código ficticio a un `concept_id` ficticio. |
| **Ámbito** (`source_scope`) | Nombre del origen. Evita confundir dos pacientes `1` de hospitales distintos. |

## Qué cubre y qué no

De las 39 tablas de OMOP CDM 5.4, esta rama produce **tres, y no completas**.
Las columnas tienen los nombres y el orden oficiales; se comprobó para este
documento con el [archivo de campos de OHDSI](https://github.com/OHDSI/CommonDataModel/blob/main/inst/csv/OMOP_CDMv5.4_Field_Level.csv).
Lo que no se puede saber queda vacío (`NA`).

| Tabla | Recurso de origen | Columnas que puede rellenar | Siempre vacías |
|---|---|---|---|
| `PERSON` | `Patient` | 11 de 18: identificador, año, mes y día de nacimiento, identificador de origen y seis conceptos demográficos fijados en `0` | Hora de nacimiento, textos de género, raza y etnia, lugar, profesional y centro |
| `VISIT_OCCURRENCE` | `Encounter` finalizado | 10 de 17: identificador, persona, fechas, fecha y hora, clase, procedencia y código de origen | Profesional, centro, ingreso, alta y visita anterior |
| `MEASUREMENT` | `Observation` final con número entero | 14 de 23: identificador, persona, fecha, fecha y hora, concepto, valor, unidad, visita, procedencia y textos de origen | Hora suelta, operador, rangos, valor codificado, profesional, detalle de visita y evento |

**Las otras 36 no existen aquí:**

| Grupo | Tablas que faltan |
|---|---|
| Datos clínicos | `OBSERVATION_PERIOD`, `VISIT_DETAIL`, `CONDITION_OCCURRENCE`, `DRUG_EXPOSURE`, `PROCEDURE_OCCURRENCE`, `DEVICE_EXPOSURE`, `OBSERVATION`, `DEATH`, `NOTE`, `NOTE_NLP`, `SPECIMEN`, `FACT_RELATIONSHIP` |
| Sistema de salud y costos | `LOCATION`, `CARE_SITE`, `PROVIDER`, `PAYER_PLAN_PERIOD`, `COST` |
| Derivadas y metadatos | `DRUG_ERA`, `DOSE_ERA`, `CONDITION_ERA`, `EPISODE`, `EPISODE_EVENT`, `METADATA`, `CDM_SOURCE` |
| Vocabulario | `CONCEPT`, `VOCABULARY`, `DOMAIN`, `CONCEPT_CLASS`, `CONCEPT_RELATIONSHIP`, `RELATIONSHIP`, `CONCEPT_SYNONYM`, `CONCEPT_ANCESTOR`, `SOURCE_TO_CONCEPT_MAP`, `DRUG_STRENGTH` |
| Resultados | `COHORT`, `COHORT_DEFINITION` |

No hay diagnósticos, medicamentos ni procedimientos. Existen experimentos con
esas tres tablas y con PCORnet en otros commits, que **no están en esta
rama**. Los describe [docs/EVIDENCIA.md](docs/EVIDENCIA.md).

Tampoco se implementa la [guía oficial de HL7 Vulcan para pasar de FHIR a OMOP](https://hl7.org/fhir/uv/omop/en/index.html),
que se basa en FHIR R5. Este paquete es independiente y parte de R4 4.0.1.

## Instalación

Necesitas **R 4.1.0 o posterior** y dos paquetes de CRAN: `digest` y
`jsonlite`. `fhircdm` no tiene código compilado. En Windows y macOS, CRAN suele
ofrecer las dependencias ya compiladas. En Linux puede hacer falta un
compilador.

Instala la revisión exacta con la que se probó este documento:

<!-- no-run -->
```r
install.packages(c("remotes", "digest", "jsonlite"))
remotes::install_github("f-slg/fhircdm",
                        ref = "5f1212e9e067aae4b076e709cfcd60110ee93aad")
```

Varias revisiones comparten el número 0.0.1.9000. Las anteriores al
31 de diciembre de 2026 tienen reglas distintas para las fechas y las
atenciones. Para repetir un trabajo, instala siempre con `ref`.

Comprueba que quedó bien. Deben aparecer cuatro funciones:

```r
library(fhircdm)
sort(getNamespaceExports("fhircdm"))
#> [1] "omop_demo_resources"       "omop_preview"
#> [3] "omop_synthetic_vocabulary" "omop_vocabulary"
```

## Primeros pasos

El paquete trae un paciente, una atención y una medición, todos inventados.

```r
library(fhircdm)

recursos    <- omop_demo_resources()
vocabulario <- omop_synthetic_vocabulary()
procedencia <- list(
  system  = "https://example.invalid/omop-preview/provenance",
  version = "DEMO-V1",
  code    = "DEMO-EXTRACT"
)

resultado <- omop_preview(
  recursos, vocabulario,
  expected_vocabulary_version = vocabulario$version,
  expected_vocabulary_sha256  = vocabulario$sha256,
  source_scope = "demo-hospital",
  provenance   = procedencia
)

resultado$accepted
#> [1] TRUE
sapply(resultado$tables, dim)
#>      PERSON VISIT_OCCURRENCE MEASUREMENT
#> [1,]      1                1           1
#> [2,]     18               17          23
```

`accepted` indica que todo se aceptó. Cada tabla tiene una fila y sus 18, 17 y
23 columnas oficiales. Muchas están vacías, así que mira solo las que tienen
algo:

```r
con_datos <- function(tabla) tabla[, colSums(!is.na(tabla)) > 0, drop = FALSE]

str(con_datos(resultado$tables$PERSON))
#> 'data.frame':	1 obs. of  11 variables:
#>  $ person_id                  : int 2049938453
#>  $ gender_concept_id          : int 0
#>  $ year_of_birth              : int 2000
#>  $ month_of_birth             : int 2
#>  $ day_of_birth               : int 29
#>  $ race_concept_id            : int 0
#>  $ ethnicity_concept_id       : int 0
#>  $ person_source_value        : chr "DEMO-P"
#>  $ gender_source_concept_id   : int 0
#>  $ race_source_concept_id     : int 0
#>  $ ethnicity_source_concept_id: int 0
```

Los ceros de género, raza y etnia significan «sin concepto correspondiente».
El recurso decía `gender: female`, pero el paquete no lo convierte en sexo al
nacer. La bitácora lo explica:

```r
bitacora <- resultado$ledger
bitacora[bitacora$resource_type == "Patient",
         c("field", "status", "reason", "source_value")]
#>             field   status                                 reason
#> 16             id   mapped             scoped_synthetic_surrogate
#> 17      birthDate   mapped                  known_components_only
#> 18         gender withheld administrative_gender_not_sex_at_birth
#> 19 race_ethnicity  unknown            no_source_data_no_inference
#>    source_value
#> 16       DEMO-P
#> 17   2000-02-29
#> 18       female
#> 19         <NA>
```

## Recorrido completo

Vas a leer recursos desde JSON, usar un vocabulario propio, revisar las tablas
y ver un rechazo. Los bloques se ejecutan en orden, en la misma sesión.

### 1. Lee los recursos

`omop_preview()` recibe una **lista de R**, no un archivo. Usa
`simplifyVector = FALSE` para que `jsonlite` no transforme las listas.

```r
json <- '[
  {"resourceType": "Patient", "id": "DEMO-ANA", "birthDate": "1984-03", "gender": "female"},
  {"resourceType": "Patient", "id": "DEMO-LUIS", "birthDate": "1990-07-15"},
  {"resourceType": "Encounter", "id": "DEMO-V1", "status": "finished",
   "class": {"system": "https://example.invalid/demo/visit", "version": "DEMO-1", "code": "DEMO-CONSULTA"},
   "subject": {"reference": "Patient/DEMO-ANA"},
   "period": {"start": "2026-01-05T09:00:00-05:00", "end": "2026-01-05T09:30:00-05:00"}},
  {"resourceType": "Observation", "id": "DEMO-G1", "status": "final",
   "code": {"coding": [{"system": "https://example.invalid/demo/lab", "version": "DEMO-1", "code": "DEMO-GLUCOSA"}]},
   "subject": {"reference": "Patient/DEMO-ANA"},
   "encounter": {"reference": "Encounter/DEMO-V1"},
   "effectiveDateTime": "2026-01-05T09:10:00-05:00",
   "valueQuantity": {"value": 92, "unit": "DEMO-MGDL", "system": "https://example.invalid/demo/unit", "code": "DEMO-MGDL"}},
  {"resourceType": "Observation", "id": "DEMO-G2", "status": "final",
   "code": {"coding": [{"system": "https://example.invalid/demo/lab", "version": "DEMO-1", "code": "DEMO-GLUCOSA"}]},
   "subject": {"reference": "Patient/DEMO-LUIS"},
   "effectiveDateTime": "2026-01-06",
   "valueQuantity": {"value": 131, "unit": "DEMO-MGDL", "system": "https://example.invalid/demo/unit", "code": "DEMO-MGDL"}}
]'
mis_recursos <- jsonlite::fromJSON(json, simplifyVector = FALSE)
length(mis_recursos)
#> [1] 5
```

### 2. Prepara el vocabulario

Cada fila dice: «este código de este sistema equivale a este concepto». Los
números son inventados y deben estar entre 2 000 000 000 y 2 147 483 647.

```r
base <- "https://example.invalid/demo/"
mapa <- data.frame(
  role           = c("visit", "measurement", "unit", "visit_type", "measurement_type"),
  source_system  = paste0(base, c("visit", "lab", "unit", "origin", "origin")),
  source_version = c("DEMO-1", "DEMO-1", "", "DEMO-1", "DEMO-1"),
  source_code    = c("DEMO-CONSULTA", "DEMO-GLUCOSA", "DEMO-MGDL", "DEMO-HCE", "DEMO-HCE"),
  concept_id     = 2000000101:2000000105,
  domain         = c("Visit", "Measurement", "Unit", "Type Concept", "Type Concept"),
  unit_system    = c(NA, paste0(base, "unit"), NA, NA, NA),
  unit_code      = c(NA, "DEMO-MGDL", NA, NA, NA)
)
mi_vocabulario <- omop_vocabulary(mapa, version = "DEMO-MAPA-1", synthetic = TRUE)
mi_vocabulario$sha256
#> [1] "sha256:35dfa4ed9a10992f43f967d33da3f77e6dee542b2401fc9a347b404a0c9d394d"
```

Esa huella identifica el vocabulario que revisaste. Anótala: si alguien cambia
una fila, la huella será otra y la conversión se detendrá.

### 3. Convierte

```r
convertir <- function(recursos, ...) {
  omop_preview(
    recursos, mi_vocabulario,
    expected_vocabulary_version = "DEMO-MAPA-1",
    expected_vocabulary_sha256  = mi_vocabulario$sha256,
    source_scope = "demo-hospital",
    provenance   = list(system = paste0(base, "origin"), version = "DEMO-1",
                        code = "DEMO-HCE"),
    ...
  )
}
r <- convertir(mis_recursos)
sapply(r$tables, nrow)
#>           PERSON VISIT_OCCURRENCE      MEASUREMENT
#>                2                1                2
```

En un trabajo reproducible, escribe la huella como texto en lugar de tomarla
del mismo objeto. Solo así comprueba algo.

### 4. Revisa las tablas

```r
r$tables$PERSON[, c("person_id", "year_of_birth", "month_of_birth",
                    "day_of_birth", "person_source_value")]
#>    person_id year_of_birth month_of_birth day_of_birth person_source_value
#> 1 2029990047          1984              3           NA            DEMO-ANA
#> 2  577949588          1990              7           15           DEMO-LUIS
```

De Ana solo se conocen el año y el mes. El día queda vacío.

```r
r$tables$VISIT_OCCURRENCE[, c("visit_occurrence_id", "person_id",
                              "visit_concept_id", "visit_start_datetime")]
#>   visit_occurrence_id  person_id visit_concept_id      visit_start_datetime
#> 1            19395425 2029990047       2000000101 2026-01-05T09:00:00-05:00

r$tables$MEASUREMENT[, c("person_id", "visit_occurrence_id", "measurement_date",
                         "value_as_number", "unit_concept_id")]
#>    person_id visit_occurrence_id measurement_date value_as_number
#> 1 2029990047            19395425       2026-01-05              92
#> 2  577949588                  NA       2026-01-06             131
#>   unit_concept_id
#> 1      2000000103
#> 2      2000000103
```

La medición de Luis no menciona ninguna atención. El paquete deja vacío
`visit_occurrence_id`; no busca una visita cercana.

### 5. Sigue el rastro

`identity` une cada número nuevo con su ficha de origen:

```r
r$identity[, c("resource_type", "source_id", "omop_table", "omop_id")]
#>   resource_type source_id       omop_table    omop_id
#> 1     Encounter   DEMO-V1 VISIT_OCCURRENCE   19395425
#> 2   Observation   DEMO-G1      MEASUREMENT   56129513
#> 3   Observation   DEMO-G2      MEASUREMENT 1057532216
#> 4       Patient  DEMO-ANA           PERSON 2029990047
#> 5       Patient DEMO-LUIS           PERSON  577949588
```

`ledger` guarda una línea por decisión. Filtra las que no son conversiones
directas:

```r
r$ledger[r$ledger$status != "mapped", c("source_id", "field", "status", "reason")]
#>    source_id              field   status
#> 15   DEMO-G1 valueQuantity.unit retained
#> 20   DEMO-G2          encounter  unknown
#> 24   DEMO-G2 valueQuantity.unit retained
#> 27  DEMO-ANA             gender withheld
#> 28  DEMO-ANA     race_ethnicity  unknown
#> 31 DEMO-LUIS             gender withheld
#> 32 DEMO-LUIS     race_ethnicity  unknown
#>                                    reason
#> 15                    original_unit_label
#> 20                      no_visit_inferred
#> 24                    original_unit_label
#> 27 administrative_gender_not_sex_at_birth
#> 28            no_source_data_no_inference
#> 31 administrative_gender_not_sex_at_birth
#> 32            no_source_data_no_inference
```

`manifest` resume la conversión y sus huellas:

```r
r$manifest[c("input_records", "output_rows", "vocabulary_version",
             "clinical_validation", "complete_cdm")] |> str()
#> List of 5
#>  $ input_records      : int 5
#>  $ output_rows        : int 5
#>  $ vocabulary_version : chr "DEMO-MAPA-1"
#>  $ clinical_validation: chr "not_performed"
#>  $ complete_cdm       : logi FALSE
```

### 6. Provoca un rechazo

Cambia la glucosa a un número con decimales. Por defecto, la función lanza un
error. Con `strict = FALSE` devuelve un resultado rechazado que puedes
inspeccionar:

```r
con_decimal <- mis_recursos
con_decimal[[4]]$valueQuantity$value <- 92.5

malo <- convertir(con_decimal, strict = FALSE)
malo$accepted
#> [1] FALSE
malo$reason
#> [1] "exact_r_integer_measurement_required"
is.null(malo$tables)
#> [1] TRUE
malo$ledger[, c("input_index", "resource_type", "source_id", "status")]
#>   input_index resource_type source_id   status
#> 1           4   Observation   DEMO-G1 rejected
```

`input_index` dice que el problema está en el cuarto recurso. Un solo recurso
inválido rechaza todo el conjunto: nunca hay tablas parciales.

## Reglas de conversión

### Qué campos se aceptan

Solo se admiten los campos de esta tabla. **Cualquier otro campo causa un
rechazo**, aunque FHIR lo permita. Así nada se pierde en silencio.

| Recurso | Obligatorios | Opcionales |
|---|---|---|
| `Patient` | `resourceType`, `id`, `birthDate` | `gender` |
| `Encounter` | `resourceType`, `id`, `status` = `finished`, `class`, `subject`, `period` con `start` y `end` | Ninguno |
| `Observation` | `resourceType`, `id`, `status` = `final`, `code` con una sola codificación, `subject`, `effectiveDateTime`, `valueQuantity` con `value`, `unit`, `system` y `code` | `encounter` |

Los identificadores y códigos empiezan por `DEMO-` y siguen con letras,
números, puntos o guiones, hasta 50 caracteres en total. Los sistemas empiezan
por `https://example.invalid/`.

### Persona

- El año de nacimiento es obligatorio. El mes y el día se copian solo si
  existen.
- `gender` se anota en la bitácora con el estado `withheld`. No llega a
  `PERSON`.
- Raza y etnia quedan en `0`. No se deducen de nada.

### Fechas y horas

- Se acepta una fecha completa (`2026-01-05`) o fecha y hora con desfase UTC
  (`2026-01-05T09:10:00-05:00` o terminada en `Z`).
- La columna de fecha es el **día local escrito** en el origen. El orden entre
  dos horas usa el instante real.
- Se conservan el texto original y hasta nueve cifras decimales en los
  segundos.
- Si solo hay fecha, la columna de fecha y hora queda vacía.
- Se rechazan los segundos intercalares y los eventos anteriores a una fecha
  de nacimiento completa. Con fecha de nacimiento parcial, esa regla no se
  aplica.

### Atenciones

- Inicio y fin deben ser ambos fechas o ambos fecha y hora.
- El fin no puede ser anterior al inicio, ni en instante ni en día local.
- Dos atenciones de una persona pueden compartir solo su primer o último día.
  Otros solapamientos se rechazan.

### Mediciones

- El valor debe ser un entero de R. `92` en JSON sirve; `92.0` y `92.5`, no.
- La unidad debe ser exactamente la que el vocabulario asigna a esa prueba. No
  hay conversión de unidades.
- `unit` y `code` deben ser iguales.

### Repeticiones e identidad

- Dos recursos idénticos cuentan como uno y se anota la repetición.
- Dos recursos con la misma identidad y distinto contenido rechazan todo.
- Los números se calculan a partir del ámbito, la versión de FHIR, el tipo y
  el identificador. La misma entrada da siempre los mismos números; otro
  ámbito da otros.
- Si dos identidades dieran el mismo número, se rechaza el conjunto. Esa
  comprobación solo abarca una llamada.

```r
repetido <- convertir(c(mis_recursos, mis_recursos[1]))
repetido$manifest$exact_duplicate_records
#> [1] 1
identical(repetido$tables, r$tables)
#> [1] TRUE

contradictorio <- mis_recursos[1]
contradictorio[[1]]$birthDate <- "1985"
convertir(c(mis_recursos, contradictorio), strict = FALSE)$reason
#> [1] "same_identity_content_conflict"
```

## Referencia de funciones

| Función | Qué hace |
|---|---|
| [`omop_preview()`](#omop_preview) | Convierte recursos ficticios en tres tablas |
| [`omop_vocabulary()`](#omop_vocabulary) | Comprueba tu vocabulario ficticio y calcula su huella |
| [`omop_synthetic_vocabulary()`](#omop_synthetic_vocabulary) | Devuelve el vocabulario de ejemplo |
| [`omop_demo_resources()`](#omop_demo_resources) | Devuelve los tres recursos de ejemplo |

### `omop_preview()`

<!-- no-run -->
```r
omop_preview(resources, vocabulary, expected_vocabulary_version,
             expected_vocabulary_sha256, source_scope, provenance,
             fhir_version = "4.0.1", cdm_version = "5.4", strict = TRUE)
```

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `resources` | Lista simple, sin nombres, de 1 a 1000 recursos | Obligatorio |
| `vocabulary` | Resultado de `omop_vocabulary()` o `omop_synthetic_vocabulary()` | Obligatorio |
| `expected_vocabulary_version` | Versión que esperas, como texto | Obligatorio |
| `expected_vocabulary_sha256` | Huella que esperas: `sha256:` y 64 caracteres | Obligatorio |
| `source_scope` | Nombre del origen: empieza por `demo-`, hasta 64 caracteres | Obligatorio |
| `provenance` | Lista con `system`, `version` y `code`. Debe existir en el vocabulario como `visit_type` si hay atenciones y como `measurement_type` si hay mediciones | Obligatorio |
| `fhir_version` | Solo `"4.0.1"` | `"4.0.1"` |
| `cdm_version` | Solo `"5.4"` | `"5.4"` |
| `strict` | `TRUE` lanza un error; `FALSE` devuelve el rechazo | `TRUE` |

**Devuelve** una lista:

| Elemento | Si se acepta | Si se rechaza con `strict = FALSE` |
|---|---|---|
| `accepted` | `TRUE` | `FALSE` |
| `tables` | `PERSON`, `VISIT_OCCURRENCE` y `MEASUREMENT` | `NULL` |
| `identity` | Relación entre origen y números nuevos | `NULL` |
| `ledger` | Bitácora de decisiones | Bitácora; la última línea explica el rechazo |
| `manifest` | Resumen y huellas | `NULL` |
| `scope` | Recordatorio del alcance | No aparece |
| `reason` | No aparece | Código del motivo |
| `remote_writes` | Dentro de `manifest`, `FALSE` | `FALSE` |

Con `strict = TRUE`, el error es de clase `fhircdm_error`. Lleva `code`,
`index`, `resource_type` y `result`, que es el mismo resultado rechazado.

### `omop_vocabulary()`

<!-- no-run -->
```r
omop_vocabulary(mapping, version, synthetic = FALSE)
```

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `mapping` | `data.frame` de 1 a 1000 filas con ocho columnas exactas y en orden | Obligatorio |
| `version` | Texto que empiece por `DEMO-` | Obligatorio |
| `synthetic` | Debe ser `TRUE`, para declarar que los datos son inventados | `FALSE`, que se rechaza |

Las columnas de `mapping`:

| Columna | Contenido |
|---|---|
| `role` | `visit`, `measurement`, `unit`, `visit_type` o `measurement_type` |
| `source_system` | Sistema del código, en `https://example.invalid/` |
| `source_version` | Versión `DEMO-...`; en las unidades, texto vacío `""` |
| `source_code` | Código `DEMO-...` |
| `concept_id` | Número ficticio, sin repetir, desde 2 000 000 000 |
| `domain` | `Visit`, `Measurement`, `Unit` o `Type Concept`, según `role` |
| `unit_system`, `unit_code` | Unidad de una medición. En los demás casos, `NA` |

**Devuelve** un objeto con `version`, `sha256`, `synthetic`, `scope` y
`mapping`. El orden de las filas no cambia la huella:

```r
al_reves <- omop_vocabulary(mapa[5:1, ], "DEMO-MAPA-1", synthetic = TRUE)
identical(al_reves$sha256, mi_vocabulario$sha256)
#> [1] TRUE
```

### `omop_synthetic_vocabulary()`

No tiene argumentos. Devuelve un vocabulario inventado de cinco filas, que
corresponde a `omop_demo_resources()`:

```r
omop_synthetic_vocabulary()$mapping[, c("role", "source_code", "concept_id", "domain")]
#>               role  source_code concept_id       domain
#> 1 measurement_type DEMO-EXTRACT 2000000005 Type Concept
#> 2      measurement     DEMO-LAB 2000000002  Measurement
#> 3             unit    DEMO-UNIT 2000000003         Unit
#> 4       visit_type DEMO-EXTRACT 2000000004 Type Concept
#> 5            visit   DEMO-VISIT 2000000001        Visit
```

### `omop_demo_resources()`

No tiene argumentos. Devuelve una lista con un `Patient`, un `Encounter` y una
`Observation` ficticios:

```r
vapply(omop_demo_resources(), function(x) paste(x$resourceType, x$id), "")
#> [1] "Patient DEMO-P"     "Encounter DEMO-V"   "Observation DEMO-M"
```

## Cómo funciona y lugar en la familia

```mermaid
flowchart LR
  A["Recursos R4 ficticios"] --> B["Revisión estricta"]
  V["Vocabulario ficticio con huella"] --> C["Conversión"]
  B -- "Todo correcto" --> C
  B -- "Una duda" --> X["Rechazo de todo el conjunto"]
  C --> D["PERSON, VISIT_OCCURRENCE, MEASUREMENT"]
  C --> E["Identidades, bitácora y manifiesto"]
```

| Paquete | Para qué sirve |
|---|---|
| [fhircore](https://github.com/f-slg/fhircore) | Piezas comunes de versión, identidad y referencias |
| [fhirbuild](https://github.com/f-slg/fhirbuild) | Construir recursos FHIR desde tablas |
| [fhirviews](https://github.com/f-slg/fhirviews) | Convertir recursos FHIR en tablas y consultar servidores |
| [fhiretl](https://github.com/f-slg/fhiretl) | Cargar esas tablas en SQLite con procedencia |
| [fhirstack](https://github.com/f-slg/fhirstack) | Comprobar que las versiones de la familia son compatibles |
| **fhircdm** | Vista previa sintética de FHIR a OMOP |
| [fhirsafe](https://github.com/f-slg/fhirsafe) | Seudonimizar recursos y medir el riesgo de reidentificación |

`fhircdm` funciona solo: no necesita ninguno de los otros.

## Formatos de entrada y salida

**Entrada.** Un recurso FHIR R4 como lista de R. En JSON:

```json
{"resourceType": "Patient", "id": "DEMO-LUIS", "birthDate": "1990-07-15"}
```

**Salida.** Tres `data.frame`. `VISIT_OCCURRENCE` y `MEASUREMENT` guardan las
fechas como `Date`. Las columnas `*_datetime` son **texto**, para no perder el
desfase original. Los identificadores son enteros.

**Bitácora.** Una fila por decisión, con estas columnas:

| Columna | Contenido |
|---|---|
| `input_index` | Posición del recurso en tu lista |
| `resource_type`, `source_id` | Recurso de origen |
| `omop_table`, `omop_id` | Fila de destino |
| `field` | Campo al que se refiere |
| `status` | Resultado, según la tabla siguiente |
| `reason` | Motivo |
| `source_system`, `source_version`, `source_value` | Valor original |
| `target_concept_id` | Concepto elegido |

| Estado | Significado |
|---|---|
| `mapped` | Convertido |
| `retained` | Valor original anotado |
| `withheld` | No se pasó a la tabla de forma deliberada. En `gender` aparece siempre, incluso si el recurso no lo traía |
| `unknown` | No había dato y no se dedujo |
| `deduplicated` | Había copias idénticas |
| `not_emitted` | Se había preparado, pero hubo un rechazo |
| `rejected` | Motivo del rechazo |

**Manifiesto.** Incluye versiones, recuentos, huellas del vocabulario, del
origen, de las tablas y de la bitácora, la procedencia y tres recordatorios:
`remote_writes = FALSE`, `clinical_validation = "not_performed"` y
`complete_cdm = FALSE`. Las huellas detectan diferencias. No son una firma ni
prueban equivalencia clínica.

## Errores frecuentes

El mensaje literal es siempre el mismo y no contiene datos:

```r
error <- tryCatch(convertir(con_decimal), fhircdm_error = identity)
conditionMessage(error)
#> [1] "Synthetic OMOP preview rejected; no tables emitted."
error$code
#> [1] "exact_r_integer_measurement_required"
c(error$index, error$resource_type)
#> [1] "4"           "Observation"
```

Lo útil es `error$code`. Todos los códigos de estas tablas se provocaron de
verdad para escribirlas.

**En los recursos:**

| Código | Causa | Solución |
|---|---|---|
| `plain_bounded_resource_list_required` | No es una lista simple, está vacía o pasa de 1000 | Usa `fromJSON(..., simplifyVector = FALSE)` y divide en conjuntos con todos sus enlaces |
| `unsupported_resource_type` | Recurso distinto de los tres admitidos | Retíralo |
| `synthetic_id_required` | `id` sin `DEMO-` | Usa solo datos inventados |
| `unsupported_or_missing_field` | Falta un campo o sobra uno | Compara con [los campos admitidos](#qué-campos-se-aceptan) |
| `missing_or_invalid_birth_year`, `invalid_birth_month`, `invalid_birth_date` | Fecha de nacimiento imposible o mal escrita | Usa `AAAA`, `AAAA-MM` o `AAAA-MM-DD` |
| `invalid_administrative_gender` | `gender` fuera de `male`, `female`, `other`, `unknown` | Corrige u omite el campo |
| `unsupported_encounter_status` | La atención no está `finished` | Deja fuera las que no terminaron |
| `inconsistent_visit_period` | Fin anterior al inicio, o mezcla de fecha y fecha con hora | Revisa el periodo |
| `overlapping_visit_periods` | Dos atenciones de la persona se solapan | Revisa sus fechas |
| `unsupported_observation_status` | El resultado no está `final` | Deja fuera los demás |
| `ambiguous_observation_coding` | Ninguna codificación o más de una | Deja exactamente una |
| `synthetic_coding_required` | Sistema, versión o código no ficticio | Usa `https://example.invalid/` y `DEMO-` |
| `explicit_full_date_or_utc_required` | Fecha incompleta u hora sin desfase | Añade `Z` o `-05:00` |
| `exact_r_integer_measurement_required` | El valor tiene decimales o es de tipo `double` | Usa un entero, como `92L` |
| `explicit_synthetic_unit_required` | Unidad no ficticia, o `unit` distinto de `code` | Iguálalos |
| `measurement_unit_mismatch` | Unidad distinta de la del vocabulario | Corrige la unidad o el vocabulario |
| `unmapped_or_ambiguous_concept` | El código o la procedencia no están en el vocabulario | Añade la fila que falta |
| `unsupported_reference` | Referencia absoluta, con versión o de otro tipo | Usa `Patient/DEMO-...` |
| `dangling_patient_reference`, `dangling_encounter_reference` | El recurso enlazado no está en la lista | Inclúyelo |
| `encounter_patient_mismatch` | La atención y la medición son de personas distintas | Corrige el enlace |
| `event_before_full_birth_date` | Evento anterior al nacimiento | Revisa las fechas |
| `same_identity_content_conflict` | Dos versiones de la misma ficha | Decide cuál vale y deja una |

**En los argumentos y el vocabulario:**

| Código | Causa | Solución |
|---|---|---|
| `invalid_strict_mode` | `strict` no es `TRUE` ni `FALSE` | Corrígelo |
| `unsupported_version` | Otra versión de FHIR u OMOP | Usa `4.0.1` y `5.4` |
| `synthetic_scope_required` | `source_scope` sin `demo-` | Por ejemplo, `demo-hospital` |
| `explicit_vocabulary_pin_required` | El vocabulario no viene de `omop_vocabulary()` o la huella está mal escrita | Vuelve a crearlo |
| `vocabulary_pin_mismatch` | La versión o la huella no coinciden | Revisa qué cambió antes de aceptar la nueva |
| `synthetic_vocabulary_required` | Falta `synthetic = TRUE` o la versión no empieza por `DEMO-` | Añádelo |
| `invalid_vocabulary_shape` | Columnas distintas o en otro orden | Usa las ocho columnas exactas |
| `synthetic_custom_concept_ids_required` | Número fuera del intervalo, o columna de texto con otro tipo | Usa 2 000 000 000 o más |
| `wrong_vocabulary_domain` | `domain` no corresponde a `role` | Consulta [la tabla de columnas](#omop_vocabulary) |
| `synthetic_source_codes_required` | Sistema o código no ficticio | Usa `https://example.invalid/` y `DEMO-` |
| `source_version_contract` | Versión en una unidad, o ausente en lo demás | Deja `""` solo en las unidades |
| `ambiguous_vocabulary` | Clave o `concept_id` repetidos | Quita la repetición |
| `invalid_measurement_unit_contract` | Medición sin unidad, o unidad en otro tipo de fila | Rellena `unit_*` solo en mediciones |
| `unresolved_measurement_unit` | La unidad de una medición no tiene su propia fila | Añade la fila `unit` |

El código contiene tres comprobaciones internas más que no se pudieron
provocar: `surrogate_id_collision`, `internal_schema_mismatch` e
`internal_foreign_key_mismatch`. Si ves una de las dos últimas,
[informa del problema](https://github.com/f-slg/fhircdm/issues).

## Preguntas frecuentes

**¿Puedo quitar la restricción `DEMO-` para usar mis datos?** No está previsto.
Faltan vocabularios reales, validación y gobernanza. La restricción existe para
evitar ese uso.

**¿Los `concept_id` son de OMOP?** No. Son números inventados del intervalo que
OMOP reserva para conceptos locales. En [Athena](https://athena.ohdsi.org/) no
los encontrarás.

**¿Puedo cargar las tablas en una base OMOP?** No debes. Faltan 36 tablas, los
conceptos son falsos y las horas son texto.

**¿Lee archivos o servidores?** No. Tú lees el JSON y le das una lista.

**¿Escribe algo?** No. Solo devuelve objetos de R.

**¿Por qué rechaza todo por un solo error?** Para que nadie use por accidente
un conjunto incompleto sin saberlo.

**¿Puedo juntar dos llamadas?** Con cuidado. Los números no chocan dentro de
una llamada, pero entre llamadas nadie lo comprueba. Tampoco se detectan
solapamientos entre ellas.

**¿Y PCORnet, Sentinel o i2b2?** No están en esta rama. Consulta
[el diseño de adaptadores](docs/CDM-ADAPTER-ROADMAP.md).

**¿Qué es `fhiromopflow`?** El nombre anterior del paquete. Las clases viejas
se mantienen como alias.

## Seguridad y privacidad

- No usa la red, no descarga vocabularios y no escribe archivos.
- La obligación de usar `DEMO-` es una barrera contra errores. **No detecta
  datos reales disfrazados** ni los anonimiza.
- `identity` y `ledger` contienen los identificadores originales, y la
  bitácora también fechas y valores.
- Los números sustitutos se calculan sin clave secreta. Quien conozca el
  ámbito y el identificador puede repetirlos. **No son seudónimos seguros.**
- El mensaje de error no contiene datos, pero `error$result$ledger` sí incluye
  identificadores y valores.

El paquete no garantiza anonimato, cumplimiento legal ni validez clínica. No
publiques datos reales en las incidencias.

## Límites conocidos

- Tres de 39 tablas, ninguna completa.
- Como máximo, 1000 recursos por llamada.
- Solo enteros en las mediciones. Sin decimales, textos, comparadores (`<`,
  `>`) ni componentes.
- Solo atenciones terminadas y resultados finales. No trata correcciones.
- Sin vocabularios reales, sin `OBSERVATION_PERIOD` y sin detalle de visitas.
- No ejecuta el [Data Quality Dashboard](https://ohdsi.github.io/DataQualityDashboard/) de OHDSI.
- Trabaja con objetos de R ya leídos. No ve el texto JSON original y no puede
  certificar que sea fiel a él.
- No recuerda nada entre llamadas y no une personas de orígenes distintos.
- La coherencia temporal se limita a las reglas descritas.

## Estado, versiones y evidencia

| Qué | Estado |
|---|---|
| Esta revisión | 0.0.1.9000, en desarrollo |
| CRAN | No publicada |
| Destino implementado | OMOP CDM 5.4, tres tablas |
| Datos usados | Solo ficticios |
| Este documento | Ejemplos ejecutados con R 4.5.2 en Linux |
| Windows y macOS | Sin comprobar; los flujos de GitHub usan Linux |

Los resultados de CI, los commits exactos y los experimentos separados (seis
tablas de OMOP y PCORnet) están en **[docs/EVIDENCIA.md](docs/EVIDENCIA.md)**.
La primera versión se describe en
[docs/INITIAL-MVP-EVIDENCE.md](docs/INITIAL-MVP-EVIDENCE.md), en inglés. Esa
evidencia pertenece a otras revisiones.

Los cambios están en [NEWS.md](NEWS.md).

## Desarrollo y contribuciones

Desde una copia del repositorio, con `testthat` instalado:

```sh
R CMD build .
R CMD check --no-manual fhircdm_0.0.1.9000.tar.gz
```

Para informar de un problema o proponer un cambio, abre una
[incidencia](https://github.com/f-slg/fhircdm/issues) con un ejemplo inventado y
el `code` del error. Acompaña cada regla nueva de una prueba de éxito y otra de
rechazo.

## Cómo citar

El repositorio no tiene archivo `CITATION.cff`. Indica la versión y el commit:

> Salas Guerrero, Ronald Fabricio. *fhircdm: Bounded Synthetic FHIR to Common
> Data Model Previews*. Versión 0.0.1.9000. https://github.com/f-slg/fhircdm

## Licencia y marcas

[OMOP CDM 5.4](https://ohdsi.github.io/CommonDataModel/cdm54.html) · [FHIR to OMOP STU1](https://hl7.org/fhir/uv/omop/en/index.html) · [Reglas generales](https://hl7.org/fhir/uv/omop/en/F2OGeneralIssues.html) · [Mapeo de conceptos](https://hl7.org/fhir/uv/omop/en/codemappings.html).

Código original con [licencia MIT](LICENSE.md); las especificaciones y vocabularios externos conservan sus términos respectivos. HL7® y FHIR® son marcas registradas de Health Level Seven International. El proyecto no está avalado ni certificado por HL7 u OHDSI.
