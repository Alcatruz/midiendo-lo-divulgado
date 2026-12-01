# =============================================================================
# 01_corpus.R
# Arma el corpus a clasificar: una fila por audiencia de lobby del Congreso,
# con su materia y el número de palabras de esa materia.
#
# Se corre desde la raíz del proyecto:
#   Rscript R/01_corpus.R
#
# LEE
#   datos/originales/audiencias_lobby_2014_2025_from_wpcongress.rds
#     15.948 audiencias de lobby registradas por diputados y senadores entre
#     2014 y 2025, una fila por audiencia (audiencia_id, fecha, sujeto_pasivo,
#     lobbista_representado, materia, entre otras).
#
# DECISIONES
#   - Se eliminan las audiencias duplicadas, entendidas como las que repiten
#     fecha, parlamentario, lobbista y materia. Se conserva la primera que
#     aparece en la base. Son 53, por lo que el corpus queda en 15.895.
#   - Las palabras se cuentan como secuencias de caracteres separadas por
#     espacios.
#
# ESCRIBE
#   datos/procesados/corpus.rds
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(stringr)
})

ORIGEN <- "datos/originales/audiencias_lobby_2014_2025_from_wpcongress.rds"
if (!file.exists(ORIGEN)) {
  stop("No se encuentra ", ORIGEN, ". Correr desde la raíz del proyecto.")
}

audiencias <- readRDS(ORIGEN)
cat("Audiencias en la base original:", nrow(audiencias), "\n")

# -----------------------------------------------------------------------------
# Duplicados
# -----------------------------------------------------------------------------
corpus <- audiencias %>%
  distinct(fecha, sujeto_pasivo, lobbista_representado, materia,
           .keep_all = TRUE)

cat("Duplicados eliminados:", nrow(audiencias) - nrow(corpus), "\n")

# -----------------------------------------------------------------------------
# Variables que usa el instrumento
# -----------------------------------------------------------------------------
corpus <- corpus %>%
  transmute(
    audiencia_id,
    fecha,
    sujeto_pasivo,
    lobbista_representado,
    materia,
    palabras = str_count(materia, "\\S+")
  )

cat("Audiencias en el corpus:", nrow(corpus), "\n")
cat("Mediana de palabras de la materia:", median(corpus$palabras), "\n")

# Nombres de lobbistas: crudos y normalizados (mayúsculas y espacios)
normalizar <- function(x) str_squish(str_to_upper(x))
cat("Nombres de lobbistas distintos:", n_distinct(corpus$lobbista_representado),
    "| normalizados:", n_distinct(normalizar(corpus$lobbista_representado)), "\n")

saveRDS(corpus, "datos/procesados/corpus.rds")
cat("Guardado: datos/procesados/corpus.rds\n")
