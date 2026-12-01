# Midiendo lo divulgado

Un instrumento para medir cuánto informan los registros de lobby. Cada registro se clasifica como opaco, parcial o transparente según si dice sobre qué decisión se quiere influir y qué se busca con ella, que es lo que exige el artículo 8 de la Ley 20.730. La clasificación la hace un modelo de lenguaje con un prompt de nueve ejemplos y se valida comparando dos modelos, Gemini 2.5 Flash Lite y GPT-4o. Se aplica a las 15.895 audiencias de lobby registradas en el Congreso Nacional de Chile entre 2014 y 2025.

**[Leer el paso a paso](https://alcatruz.github.io/midiendo-lo-divulgado/)**

La página está en `index.html` y se publica con GitHub Pages.

## Contenido

| Ruta | Qué es |
|---|---|
| `index.html` | La página con el paso a paso, el prompt y los resultados |
| `prompt/prompt_calidad_materia_v7.txt` | El prompt completo que reciben los dos modelos |
| `R/01_corpus.R` | Arma el corpus: quita duplicados y cuenta palabras |
| `R/02_clasificar_gemini.R` | Clasifica cada materia con Gemini 2.5 Flash Lite |
| `R/03_clasificar_gpt4o.R` | Repite la clasificación con GPT-4o |
| `R/04_unir.R` | Une las dos clasificaciones en una base |
| `R/05_validacion.R` | Distribución, acuerdo entre modelos (Kappa, Alpha, F1) y largo de los registros |
| `R/06_figuras.R` | Figuras en escala de grises |
| `R/07_pagina.R` | Arma `resultados/pagina.js`, los agregados que dibuja la página |
| `datos/` | Carpetas de datos, vacías en el repositorio (ver `datos/README.md`) |
| `resultados/tablas/` | Tablas que escribe `05_validacion.R` |
| `resultados/figuras/` | Figuras que escribe `06_figuras.R` |

## Cómo correrlo

Los scripts se corren desde la raíz del proyecto, en orden:

```sh
Rscript R/01_corpus.R
Rscript R/02_clasificar_gemini.R
Rscript R/03_clasificar_gpt4o.R
Rscript R/04_unir.R
Rscript R/05_validacion.R
Rscript R/06_figuras.R
Rscript R/07_pagina.R
```

Paquetes de R:

```r
install.packages(c("dplyr", "tidyr", "readr", "stringr", "jsonlite",
                   "httr", "gemini.R", "irr", "ggplot2", "scales"))
```

Solo `02` y `03` se conectan a internet. Necesitan claves de las API de Google y de OpenAI en un archivo `.Renviron` en la raíz del proyecto, que no se sube al repositorio. Hay un `.Renviron.example` para copiar. La de Gemini se obtiene en [Google AI Studio](https://aistudio.google.com/apikey) y la de OpenAI en [platform.openai.com](https://platform.openai.com/api-keys), que requiere saldo. Ambos scripts guardan cada 100 casos y, si se cortan, siguen desde donde quedaron.

## Datos

Los datos no están en el repositorio, pero las carpetas sí, con cada archivo en el lugar donde los scripts lo buscan. Para correr todo basta con poner la base original en `datos/originales/`. El detalle de cada archivo y sus columnas está en [`datos/README.md`](datos/README.md).

## Decisiones

- Se eliminan 53 audiencias que repiten fecha, parlamentario, lobbista y materia, y se conserva la primera. El corpus queda en 15.895.
- Las palabras se cuentan como secuencias de caracteres separadas por espacios.
- Los dos modelos reciben el mismo prompt, con temperatura 0, y leen cada materia por separado. Con Gemini el prompt y la materia van en un solo mensaje. Con GPT-4o el prompt va como mensaje de sistema y la materia como mensaje de usuario.
- Una respuesta de Gemini es válida si el nivel y el alcance están entre los permitidos. Tres audiencias quedaron sin respuesta válida (A7151, A6506 y A15104) y se codificaron a mano como opacas. GPT-4o las clasifica igual.
- El acuerdo entre modelos se calcula sobre las 15.895 audiencias. El F1 de cada categoría no depende de cuál modelo se tome como referencia.

## Resultados

| | |
|---|---|
| Opacos | 7.864 (49,5%) |
| Parciales | 6.406 (40,3%) |
| Transparentes | 1.625 (10,2%) |
| No cumplen el art. 8 (opacos + parciales) | 89,8% |
| Acuerdo simple entre Gemini y GPT-4o | 85,1% |
| Kappa de Cohen | 0,734 |
| Alpha de Krippendorff | 0,733 |
| F1 macro (opaco / parcial / transparente) | 0,773 (0,902 / 0,834 / 0,583) |

El acuerdo es alto en los opacos y bajo en los transparentes, por lo que la proporción de opacos es la cifra más sólida y la de transparentes conviene leerla como un mínimo.
