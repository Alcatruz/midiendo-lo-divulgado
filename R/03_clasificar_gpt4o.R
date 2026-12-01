# =============================================================================
# 03_clasificar_gpt4o.R
# Repite la clasificación con GPT-4o (OpenAI), con el mismo prompt, para
# saber si el resultado depende del modelo. Es la base de la validación
# entre modelos de 05_validacion.R.
#
# Se corre desde la raíz del proyecto:
#   Rscript R/03_clasificar_gpt4o.R
#
# REQUIERE
#   - Una clave de la API de OpenAI en .Renviron (ver .Renviron.example).
#     Se obtiene en https://platform.openai.com/api-keys y requiere saldo.
#
# LEE
#   datos/procesados/corpus.rds            (de 01_corpus.R)
#   prompt/prompt_calidad_materia_v7.txt
#
# CÓMO SE LLAMA AL MODELO
#   - Modelo "gpt-4o", temperatura 0, por la API de chat completions,
#     con httr (sin paquetes adicionales).
#   - El prompt va como mensaje de sistema y la materia como mensaje de
#     usuario: "Clasifica la siguiente materia: Materia: <texto>".
#   - Si la API responde 429 (límite de solicitudes), se espera 30 segundos
#     y se reintenta una vez.
#
# ESCRIBE
#   datos/procesados/gpt4o_respuestas.csv
#     Mismas columnas que gemini_respuestas.csv. Se guarda cada 100 casos.
#     Al volver a correrlo se clasifican solo las audiencias que faltan o
#     que quedaron sin un nivel válido.
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(stringr)
  library(jsonlite)
  library(httr)
})

# -----------------------------------------------------------------------------
# 1. Clave, prompt y corpus
# -----------------------------------------------------------------------------
readRenviron(".Renviron")
OPENAI_API_KEY <- Sys.getenv("OPENAI_API_KEY")
if (OPENAI_API_KEY == "") stop("Falta OPENAI_API_KEY en .Renviron.")

PROMPT <- paste(readLines("prompt/prompt_calidad_materia_v7.txt",
                          warn = FALSE, encoding = "UTF-8"),
                collapse = "\n")

corpus <- readRDS("datos/procesados/corpus.rds")

SALIDA <- "datos/procesados/gpt4o_respuestas.csv"
NIVELES <- c("OPACO", "PARCIAL", "TRANSPARENTE")

# -----------------------------------------------------------------------------
# 2. Función que clasifica una materia
# -----------------------------------------------------------------------------
`%||%` <- function(a, b) if (is.null(a)) b else a

llamar_api <- function(materia) {
  cuerpo <- list(
    model = "gpt-4o",
    temperature = 0,
    messages = list(
      list(role = "system", content = PROMPT),
      list(role = "user",
           content = paste0("Clasifica la siguiente materia:\n\nMateria: ", materia))
    )
  )
  POST(
    url = "https://api.openai.com/v1/chat/completions",
    add_headers(Authorization = paste("Bearer", OPENAI_API_KEY),
                `Content-Type` = "application/json"),
    body = toJSON(cuerpo, auto_unbox = TRUE),
    encode = "raw"
  )
}

leer_json <- function(respuesta) {
  if (grepl("```", respuesta)) {
    json <- str_extract(respuesta, "\\{[^}]+\\}")
    if (!is.na(json)) respuesta <- json
  }
  fromJSON(respuesta)
}

clasificar_gpt4o <- function(materia) {
  vacio <- function(motivo) {
    tibble(nivel = NA_character_, alcance = NA_character_,
           categoria_art5 = NA_character_, justificacion = motivo)
  }

  resp <- llamar_api(materia)
  if (status_code(resp) == 429) {
    Sys.sleep(30)
    resp <- llamar_api(materia)
  }
  if (http_error(resp)) return(vacio(paste("HTTP ERROR:", status_code(resp))))

  respuesta <- content(resp, as = "parsed")$choices[[1]]$message$content

  tryCatch({
    r <- leer_json(respuesta)
    tibble(
      nivel          = r$nivel %||% NA_character_,
      alcance        = r$alcance %||% NA_character_,
      categoria_art5 = as.character(r$categoria_art5 %||% NA_character_),
      justificacion  = r$justificacion %||% NA_character_
    )
  }, error = function(e) vacio(paste("PARSE ERROR:", substr(conditionMessage(e), 1, 80))))
}

# Prueba con una materia antes de recorrer el corpus
print(clasificar_gpt4o("Proyecto de ley de regularización de procedimientos estéticos."))

# -----------------------------------------------------------------------------
# 3. Recorrer el corpus, guardando cada 100 casos
# -----------------------------------------------------------------------------
hechas <- if (file.exists(SALIDA)) {
  read_csv(SALIDA, col_types = cols(.default = col_character())) %>%
    filter(nivel %in% NIVELES)          # las que fallaron se vuelven a pedir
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
    clasificar_gpt4o(pendientes$materia[i])
  )

  if (i %% 100 == 0 || i == nrow(pendientes)) {
    hechas <- bind_rows(hechas, bind_rows(nuevas))
    nuevas <- list()
    write_csv(hechas, SALIDA)
    cat(sprintf("[%d/%d] guardadas %d audiencias\n", i, nrow(pendientes), nrow(hechas)))
  }

  Sys.sleep(1)
}

cat("\nRespuestas por nivel:\n")
print(count(hechas, nivel))
cat("Si quedan audiencias sin nivel, volver a correr el script.\n")
cat("Guardado:", SALIDA, "\n")
