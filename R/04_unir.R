# =============================================================================
# 04_unir.R
# Une el corpus con las clasificaciones de los dos modelos en una sola base.
#
# Se corre desde la raíz del proyecto:
#   Rscript R/04_unir.R
#
# LEE
#   datos/procesados/corpus.rds              (de 01_corpus.R)
#   datos/procesados/gemini_respuestas.csv   (de 02_clasificar_gemini.R)
#   datos/procesados/gpt4o_respuestas.csv    (de 03_clasificar_gpt4o.R)
#
# DECISIONES
#   - Una respuesta de Gemini se considera válida si el nivel es OPACO,
#     PARCIAL o TRANSPARENTE y el alcance es COLECTIVO, INDIVIDUAL o
#     INDETERMINADO. Las demás quedan sin nivel.
#   - Tres audiencias quedaron sin una respuesta válida de Gemini. Se
#     revisaron a mano y se codificaron como OPACO (ver REVISION_MANUAL).
#     GPT-4o las clasifica igual.
#   - Una respuesta de GPT-4o se considera válida si el nivel es OPACO,
#     PARCIAL o TRANSPARENTE.
#
# ESCRIBE
#   datos/procesados/clasificaciones.rds
#     Una fila por audiencia: audiencia_id, fecha, materia, palabras y, para
#     cada modelo, nivel, alcance, art5 y justificacion.
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
})

NIVELES   <- c("OPACO", "PARCIAL", "TRANSPARENTE")
ALCANCES  <- c("COLECTIVO", "INDIVIDUAL", "INDETERMINADO")

# Materias sin respuesta válida de Gemini, codificadas a mano
#   A7151   materia: "."
#   A6506   compraventa de un departamento y alzamiento de una hipoteca
#   A15104  postulación de un familiar a la Escuela Naval
REVISION_MANUAL <- tibble(
  audiencia_id = c("A7151", "A6506", "A15104"),
  nivel_manual = "OPACO"
)

corpus <- readRDS("datos/procesados/corpus.rds")
leer <- function(f) read_csv(f, col_types = cols(.default = col_character()))

# -----------------------------------------------------------------------------
# Gemini
# -----------------------------------------------------------------------------
gemini <- leer("datos/procesados/gemini_respuestas.csv") %>%
  distinct(audiencia_id, .keep_all = TRUE) %>%
  mutate(valida = nivel %in% NIVELES & alcance %in% ALCANCES)

cat("Gemini: respuestas válidas", sum(gemini$valida), "de", nrow(gemini), "\n")

gemini <- gemini %>%
  transmute(
    audiencia_id,
    nivel_gemini         = if_else(valida, nivel, NA_character_),
    alcance_gemini       = if_else(valida, alcance, NA_character_),
    art5_gemini          = if_else(valida, categoria_art5, NA_character_),
    justificacion_gemini = justificacion
  )

# -----------------------------------------------------------------------------
# GPT-4o
# -----------------------------------------------------------------------------
gpt4o <- leer("datos/procesados/gpt4o_respuestas.csv") %>%
  filter(nivel %in% NIVELES) %>%
  distinct(audiencia_id, .keep_all = TRUE) %>%
  transmute(
    audiencia_id,
    nivel_gpt4o         = nivel,
    alcance_gpt4o       = alcance,
    art5_gpt4o          = categoria_art5,
    justificacion_gpt4o = justificacion
  )

cat("GPT-4o: respuestas válidas", nrow(gpt4o), "\n")

# -----------------------------------------------------------------------------
# Unir
# -----------------------------------------------------------------------------
clasificaciones <- corpus %>%
  select(audiencia_id, fecha, materia, palabras) %>%
  left_join(gemini, by = "audiencia_id") %>%
  left_join(gpt4o, by = "audiencia_id") %>%
  left_join(REVISION_MANUAL, by = "audiencia_id") %>%
  mutate(nivel_gemini = coalesce(nivel_gemini, nivel_manual)) %>%
  select(-nivel_manual)

sin_gemini <- clasificaciones %>% filter(is.na(nivel_gemini))
sin_gpt4o  <- clasificaciones %>% filter(is.na(nivel_gpt4o))
cat("Sin nivel de Gemini:", nrow(sin_gemini), "| sin nivel de GPT-4o:", nrow(sin_gpt4o), "\n")
if (nrow(sin_gemini) > 0) print(select(sin_gemini, audiencia_id, materia))

saveRDS(clasificaciones, "datos/procesados/clasificaciones.rds")
cat("Guardado: datos/procesados/clasificaciones.rds (", nrow(clasificaciones), "audiencias )\n")
