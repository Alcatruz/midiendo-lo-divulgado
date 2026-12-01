# Datos

Los archivos de datos no se publican en el repositorio. Las carpetas se conservan (con un `.gitkeep`) para que cada script encuentre lo que necesita en el mismo lugar. Lo que hay en `originales/` se pone a mano; lo que hay en `procesados/` lo escriben los scripts.

```
datos/
├── originales/
│   └── audiencias_lobby_2014_2025_from_wpcongress.rds
└── procesados/
    ├── corpus.rds                 01_corpus.R
    ├── gemini_respuestas.csv      02_clasificar_gemini.R
    ├── gpt4o_respuestas.csv       03_clasificar_gpt4o.R
    └── clasificaciones.rds        04_unir.R
```

## `originales/audiencias_lobby_2014_2025_from_wpcongress.rds`

Audiencias de lobby registradas en el Congreso Nacional de Chile entre 2014 y 2025. 15.948 filas, una por audiencia, y 31 columnas. El instrumento usa cinco.

| Columna | Qué es |
|---|---|
| `audiencia_id` | Identificador de la audiencia (por ejemplo, `A7151`) |
| `fecha` | Fecha de la audiencia |
| `sujeto_pasivo` | Parlamentario que recibió la audiencia |
| `lobbista_representado` | Persona u organización que pidió la audiencia, tal como quedó escrita |
| `materia` | Texto libre con la materia tratada. Es lo único que lee el modelo |

El resto de las columnas describe al parlamentario (`iddiputado`, `nmpartido`, `orienta`, `nmsexo`, `edad`, `nominate_num`), al lobbista (`tipo_grupo` y sus versiones estandarizadas), el tema de la audiencia (`cap_major_topic_*`, `boletin`) y la fecha (`year`, `month`, `week`). No se usan aquí.

## `procesados/corpus.rds`

15.895 filas, sin las 53 audiencias duplicadas.

| Columna | Qué es |
|---|---|
| `audiencia_id`, `fecha`, `sujeto_pasivo`, `lobbista_representado`, `materia` | Igual que en la base original |
| `palabras` | Número de palabras de la materia |

## `procesados/gemini_respuestas.csv` y `procesados/gpt4o_respuestas.csv`

Una fila por audiencia con lo que respondió cada modelo.

| Columna | Qué es |
|---|---|
| `audiencia_id` | Identificador de la audiencia |
| `nivel` | `OPACO`, `PARCIAL` o `TRANSPARENTE` |
| `alcance` | `COLECTIVO`, `INDIVIDUAL` o `INDETERMINADO` |
| `categoria_art5` | Tipo de decisión según el art. 5 de la Ley 20.730 (`1` a `4` o `NO_IDENTIFICABLE`) |
| `justificacion` | Justificación del modelo, en 20 palabras o menos. Si la respuesta no se pudo leer, el error |

## `procesados/clasificaciones.rds`

15.895 filas. La base que usan `05_validacion.R`, `06_figuras.R` y `07_pagina.R`.

| Columna | Qué es |
|---|---|
| `audiencia_id`, `fecha`, `materia`, `palabras` | Del corpus |
| `nivel_gemini`, `alcance_gemini`, `art5_gemini`, `justificacion_gemini` | Respuesta de Gemini 2.5 Flash Lite |
| `nivel_gpt4o`, `alcance_gpt4o`, `art5_gpt4o`, `justificacion_gpt4o` | Respuesta de GPT-4o |
