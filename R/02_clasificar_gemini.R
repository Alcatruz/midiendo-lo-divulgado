# =============================================================================
# 02_clasificar_gemini.R
# Clasifica la materia de cada audiencia con Gemini 2.5 Flash Lite, usando el
# prompt de prompt/prompt_calidad_materia_v7.txt (few-shot, nueve ejemplos).
#
# Se corre desde la raíz del proyecto:
#   Rscript R/02_clasificar_gemini.R
#
# REQUIERE
#   - Una clave de la API de Gemini en .Renviron (ver .Renviron.example).
#     Se obtiene en https://aistudio.google.com/apikey
#   - El paquete gemini.R (https://github.com/jhk0530/gemini.R), que hace la
#     llamada HTTP a la API de Google.
#
# LEE
#   datos/procesados/corpus.rds            (de 01_corpus.R)
#   prompt/prompt_calidad_materia_v7.txt
#
# CÓMO SE LLAMA AL MODELO
#   - Modelo "2.5-flash-lite", temperatura 0.
#   - El prompt completo va antes de cada materia, en un solo mensaje:
#       <prompt> --- Clasifica la siguiente materia: Materia: <texto>
#   - Cada materia se clasifica por separado. El modelo no ve las demás.
#   - El modelo responde un JSON con nivel, alcance, categoria_art5 y
#     justificacion. Si lo envuelve en ```json ... ```, se extrae el JSON.
#   - Una pausa de 2 segundos entre llamadas mantiene el ritmo bajo el límite
#     de solicitudes por minuto.
#
# ESCRIBE
#   datos/procesados/gemini_respuestas.csv
#     Una fila por audiencia. Se guarda cada 100 casos. Si el proceso se corta,
#     al volver a correrlo sigue desde la última audiencia guardada.
#     Las respuestas que no se pudieron leer quedan con nivel vacío y el error
#     en justificacion. No se vuelven a pedir: 04_unir.R las deja sin nivel
#     y se revisan a mano (en el corpus del artículo fueron tres).
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(stringr)
  library(jsonlite)
  library(gemini.R)
})

# -----------------------------------------------------------------------------
# 1. Clave, prompt y corpus
# -----------------------------------------------------------------------------
readRenviron(".Renviron")
if (Sys.getenv("GEMINI_API_KEY") == "") stop("Falta GEMINI_API_KEY en .Renviron.")
setAPI(Sys.getenv("GEMINI_API_KEY"))

PROMPT <- paste(readLines("prompt/prompt_calidad_materia_v7.txt",
                          warn = FALSE, encoding = "UTF-8"),
                collapse = "\n")

corpus <- readRDS("datos/procesados/corpus.rds")

SALIDA <- "datos/procesados/gemini_respuestas.csv"

# -----------------------------------------------------------------------------
# 2. Función que clasifica una materia
# -----------------------------------------------------------------------------
`%||%` <- function(a, b) if (is.null(a)) b else a

leer_json <- function(respuesta) {
  if (grepl("```", respuesta)) {
    json <- str_extract(respuesta, "\\{[^}]+\\}")
    if (!is.na(json)) respuesta <- json
  }
  fromJSON(respuesta)
}

clasificar_gemini <- function(materia) {
  prompt_completo <- paste0(
    PROMPT,
    "\n\n---\n\n",
    "Clasifica la siguiente materia:\n\n",
    "Materia: ", materia
  )

  tryCatch({
    respuesta <- gemini(prompt = prompt_completo,
                        model = "2.5-flash-lite",
                        temperature = 0)
    r <- leer_json(respuesta)
    tibble(
      nivel          = r$nivel %||% NA_character_,
      alcance        = r$alcance %||% NA_character_,
      categoria_art5 = as.character(r$categoria_art5 %||% NA_character_),
      justificacion  = r$justificacion %||% NA_character_
    )
  }, error = function(e) {
    tibble(nivel = NA_character_, alcance = NA_character_,
           categoria_art5 = NA_character_,
           justificacion = paste("ERROR:", substr(conditionMessage(e), 1, 100)))
  })
}

# Prueba con una materia antes de recorrer el corpus
print(clasificar_gemini("Proyecto de ley de regularización de procedimientos estéticos."))

# -----------------------------------------------------------------------------
# 3. Recorrer el corpus, guardando cada 100 casos
# -----------------------------------------------------------------------------
hechas <- if (file.exists(SALIDA)) {
  read_csv(SALIDA, col_types = cols(.default = col_character()))
} else {
  tibble(audiencia_id = character(), nivel = character(), alcance = character(),
         categoria_art5 = character(), justificacion = character())
}

pendientes <- corpus %>% filter(!audiencia_id %in% hechas$audiencia_id)
cat("Ya clasificadas:", nrow(hechas), "| pendientes:", nrow(pendientes), "\n")

nuevas <- list()
for (i in seq_len(nrow(pendientes))) {
  nuevas[[length(nuevas) + 1]] <- bind_cols(
    tibble(audiencia_id = pendientes$audiencia_id[i]),
    clasificar_gemini(pendientes$materia[i])
  )

  if (i %% 100 == 0 || i == nrow(pendientes)) {
    hechas <- bind_rows(hechas, bind_rows(nuevas))
    nuevas <- list()
    write_csv(hechas, SALIDA)
    cat(sprintf("[%d/%d] guardadas %d audiencias\n", i, nrow(pendientes), nrow(hechas)))
  }

  Sys.sleep(2)
}

cat("\nRespuestas por nivel:\n")
print(count(hechas, nivel))
cat("Guardado:", SALIDA, "\n")
