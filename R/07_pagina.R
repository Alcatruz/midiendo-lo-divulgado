# =============================================================================
# 07_pagina.R
# Arma resultados/pagina.js, con los agregados que dibuja index.html.
# Solo lleva conteos y porcentajes, ninguna materia ni nombre.
#
# Se corre desde la raíz del proyecto, después de 05_validacion.R:
#   Rscript R/07_pagina.R
#
# LEE
#   datos/procesados/clasificaciones.rds        (de 04_unir.R)
#   resultados/tablas/*.csv                     (de 05_validacion.R)
#
# ESCRIBE
#   resultados/pagina.js
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(jsonlite)
})

NIVELES <- c("OPACO", "PARCIAL", "TRANSPARENTE")
leer <- function(f) read_csv(file.path("resultados/tablas", f), show_col_types = FALSE)

clasificaciones <- readRDS("datos/procesados/clasificaciones.rds") %>%
  filter(!is.na(nivel_gemini), !is.na(nivel_gpt4o))

# Histogramas de palabras (tramos de 2 palabras, hasta 100), por modelo y nivel
histogramas <- clasificaciones %>%
  select(palabras, Gemini = nivel_gemini, `GPT-4o` = nivel_gpt4o) %>%
  pivot_longer(-palabras, names_to = "modelo", values_to = "nivel") %>%
  filter(palabras <= 100) %>%
  mutate(desde = 2 * (palabras %/% 2)) %>%
  count(modelo, nivel, desde) %>%
  complete(modelo, nivel, desde = seq(0, 100, 2), fill = list(n = 0))

pagina <- list(
  n            = nrow(clasificaciones),
  distribucion = leer("distribucion.csv"),
  confiabilidad = leer("confiabilidad.csv"),
  matriz       = leer("matriz_confusion.csv"),
  medianas     = leer("palabras_categoria.csv"),
  acuerdo      = leer("acuerdo_longitud.csv"),
  histogramas  = histogramas
)

json <- toJSON(pagina, dataframe = "rows", auto_unbox = TRUE, digits = NA)
writeLines(paste0("window.INSTRUMENTO = ", json, ";"), "resultados/pagina.js",
           useBytes = TRUE)
cat("Guardado: resultados/pagina.js\n")
