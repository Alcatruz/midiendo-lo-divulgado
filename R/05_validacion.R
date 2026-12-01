# =============================================================================
# 05_validacion.R
# Resultados del instrumento y su validación.
#
#   1. Distribución de las tres categorías en el corpus (Gemini).
#   2. Acuerdo entre Gemini y GPT-4o: acuerdo simple, Kappa de Cohen, Alpha
#      de Krippendorff y F1 por categoría (Tabla 2 del artículo).
#   3. Matriz de confusión entre los dos modelos (Figura 1).
#   4. Validez de constructo: palabras por registro según categoría y modelo
#      (Figura 2). Un registro transparente debiese ser más largo que uno
#      opaco, aunque el largo no está en las instrucciones del modelo.
#   5. Acuerdo según el largo del registro y la categoría de Gemini (Figura 3).
#
# Se corre desde la raíz del proyecto:
#   Rscript R/05_validacion.R
#
# LEE
#   datos/procesados/clasificaciones.rds     (de 04_unir.R)
#
# ESCRIBE (resultados/tablas/)
#   distribucion.csv          n y porcentaje por categoría, según Gemini
#   confiabilidad.csv         métricas de acuerdo entre modelos (Tabla 2)
#   matriz_confusion.csv      conteos Gemini x GPT-4o y % de cada columna
#   palabras_categoria.csv    mediana de palabras por categoría y modelo
#   acuerdo_longitud.csv      acuerdo por tramo de palabras y categoría
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(irr)
})

NIVELES <- c("OPACO", "PARCIAL", "TRANSPARENTE")
DIR <- "resultados/tablas"
dir.create(DIR, showWarnings = FALSE, recursive = TRUE)

clasificaciones <- readRDS("datos/procesados/clasificaciones.rds")

# Solo audiencias con nivel en ambos modelos
comp <- clasificaciones %>%
  filter(!is.na(nivel_gemini), !is.na(nivel_gpt4o)) %>%
  mutate(
    gemini = factor(nivel_gemini, levels = NIVELES),
    gpt4o  = factor(nivel_gpt4o,  levels = NIVELES)
  )

cat("Audiencias con nivel en ambos modelos:", nrow(comp), "\n\n")

# -----------------------------------------------------------------------------
# 1. Distribución (Gemini)
# -----------------------------------------------------------------------------
distribucion <- comp %>%
  count(nivel = gemini) %>%
  mutate(porcentaje = round(100 * n / sum(n), 1))

print(distribucion)
cat("No cumple el estándar del art. 8 (opaco + parcial):",
    round(100 * mean(comp$gemini != "TRANSPARENTE"), 1), "%\n\n")
write_csv(distribucion, file.path(DIR, "distribucion.csv"))

# -----------------------------------------------------------------------------
# 2. Acuerdo entre modelos
# -----------------------------------------------------------------------------
tabla <- table(gemini = comp$gemini, gpt4o = comp$gpt4o)

kappa <- kappa2(data.frame(comp$gemini, comp$gpt4o), weight = "unweighted")$value
alpha <- kripp.alpha(rbind(as.integer(comp$gemini), as.integer(comp$gpt4o)),
                     method = "nominal")$value

# F1 por categoría: media armónica de precisión y exhaustividad, tomando a
# Gemini como referencia (el F1 no cambia si se invierten los papeles)
f1 <- sapply(NIVELES, function(k) {
  vp <- tabla[k, k]
  precision      <- vp / sum(tabla[, k])
  exhaustividad  <- vp / sum(tabla[k, ])
  2 * precision * exhaustividad / (precision + exhaustividad)
})

confiabilidad <- tibble(
  metrica = c("N", "Acuerdo simple (%)", "Kappa de Cohen", "Alpha de Krippendorff",
              "F1 macro", paste("F1", NIVELES)),
  valor = c(nrow(comp),
            round(100 * mean(comp$gemini == comp$gpt4o), 1),
            round(kappa, 3), round(alpha, 3),
            round(mean(f1), 3), round(f1, 3))
)

print(confiabilidad, n = Inf)
write_csv(confiabilidad, file.path(DIR, "confiabilidad.csv"))

# -----------------------------------------------------------------------------
# 3. Matriz de confusión
# -----------------------------------------------------------------------------
matriz <- as.data.frame(tabla, responseName = "n") %>%
  group_by(gemini) %>%
  mutate(pct_columna = round(100 * n / sum(n), 1)) %>%
  ungroup()

cat("\nMatriz de confusión (filas GPT-4o, columnas Gemini):\n")
print(t(tabla))
cat("\nOpacos según Gemini que GPT-4o también clasifica como opacos:",
    matriz$pct_columna[matriz$gemini == "OPACO" & matriz$gpt4o == "OPACO"], "%\n\n")
write_csv(matriz, file.path(DIR, "matriz_confusion.csv"))

# -----------------------------------------------------------------------------
# 4. Palabras por categoría y modelo
# -----------------------------------------------------------------------------
palabras_categoria <- comp %>%
  select(palabras, Gemini = gemini, `GPT-4o` = gpt4o) %>%
  pivot_longer(-palabras, names_to = "modelo", values_to = "nivel") %>%
  group_by(modelo, nivel) %>%
  summarise(n = n(), mediana = median(palabras), media = round(mean(palabras), 1),
            .groups = "drop")

print(palabras_categoria)
write_csv(palabras_categoria, file.path(DIR, "palabras_categoria.csv"))

# -----------------------------------------------------------------------------
# 5. Acuerdo según el largo del registro
# -----------------------------------------------------------------------------
TRAMOS <- c(0, 5, 10, 20, 35, 50, Inf)
ETIQUETAS <- c("1-5", "6-10", "11-20", "21-35", "36-50", "51+")

acuerdo_longitud <- comp %>%
  mutate(tramo = cut(palabras, breaks = TRAMOS, labels = ETIQUETAS, right = TRUE)) %>%
  filter(!is.na(tramo)) %>%
  group_by(tramo, nivel_gemini = gemini) %>%
  summarise(n = n(), pct_acuerdo = round(100 * mean(gemini == gpt4o), 1),
            .groups = "drop")

cat("\nAcuerdo por tramo de palabras y categoría de Gemini:\n")
print(pivot_wider(acuerdo_longitud, id_cols = tramo,
                  names_from = nivel_gemini, values_from = pct_acuerdo))
write_csv(acuerdo_longitud, file.path(DIR, "acuerdo_longitud.csv"))

cat("\nTablas guardadas en", DIR, "\n")
