# =============================================================================
# 06_figuras.R
# Figuras 1 a 3 del artículo, en escala de grises.
#
#   Figura 1. Clasificación de GPT-4o según la categoría asignada por Gemini
#   Figura 2. Número de palabras por registro según categoría y modelo
#   Figura 3. Acuerdo entre modelos según el largo del registro y la categoría
#
# Se corre desde la raíz del proyecto, después de 05_validacion.R:
#   Rscript R/06_figuras.R
#
# LEE
#   datos/procesados/clasificaciones.rds        (de 04_unir.R)
#   resultados/tablas/matriz_confusion.csv      (de 05_validacion.R)
#   resultados/tablas/palabras_categoria.csv
#   resultados/tablas/acuerdo_longitud.csv
#
# ESCRIBE
#   resultados/figuras/figura1_matriz_confusion.png
#   resultados/figuras/figura2_palabras_categoria.png
#   resultados/figuras/figura3_acuerdo_longitud.png
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(ggplot2)
  library(scales)
})

NIVELES <- c("OPACO", "PARCIAL", "TRANSPARENTE")
DIR <- "resultados/figuras"
dir.create(DIR, showWarnings = FALSE, recursive = TRUE)

GRISES   <- c(OPACO = "grey15", PARCIAL = "grey50", TRANSPARENTE = "grey75")
LINEAS   <- c(OPACO = "solid", PARCIAL = "dashed", TRANSPARENTE = "dotted")
FORMAS   <- c(OPACO = 16, PARCIAL = 17, TRANSPARENTE = 15)

tema <- theme_minimal(base_size = 12) +
  theme(
    plot.background  = element_rect(fill = "white", color = NA),
    axis.title       = element_text(face = "bold", size = 11),
    axis.text        = element_text(face = "bold", size = 10),
    legend.title     = element_text(face = "bold", size = 10),
    strip.text       = element_text(face = "bold", size = 11),
    strip.background = element_rect(fill = "grey95", color = NA),
    panel.grid.minor = element_blank()
  )

leer <- function(f) read_csv(file.path("resultados/tablas", f), show_col_types = FALSE)

# -----------------------------------------------------------------------------
# Figura 1. Matriz de confusión
# -----------------------------------------------------------------------------
matriz <- leer("matriz_confusion.csv") %>%
  mutate(gemini = factor(gemini, NIVELES), gpt4o = factor(gpt4o, NIVELES))

fig1 <- ggplot(matriz, aes(x = gemini, y = gpt4o, fill = pct_columna)) +
  geom_tile(color = "white", linewidth = 1.5) +
  geom_text(aes(label = sprintf("%.1f%%\n(n=%s)", pct_columna, comma(n)),
                color = pct_columna > 60),
            size = 3.8, fontface = "bold", lineheight = 0.95) +
  scale_fill_gradient(low = "grey95", high = "grey30", limits = c(0, 100),
                      name = "% del total\nde Gemini") +
  scale_color_manual(values = c(`TRUE` = "white", `FALSE` = "grey10"), guide = "none") +
  labs(x = "Gemini 2.5 Flash Lite", y = "GPT-4o") +
  tema +
  theme(panel.grid = element_blank())

ggsave(file.path(DIR, "figura1_matriz_confusion.png"), fig1,
       width = 7, height = 5.2, dpi = 300)

# -----------------------------------------------------------------------------
# Figura 2. Palabras por categoría y modelo
# -----------------------------------------------------------------------------
clasificaciones <- readRDS("datos/procesados/clasificaciones.rds")

palabras <- clasificaciones %>%
  filter(!is.na(nivel_gemini), !is.na(nivel_gpt4o)) %>%
  select(palabras, `Gemini 2.5 Flash Lite` = nivel_gemini, `GPT-4o` = nivel_gpt4o) %>%
  pivot_longer(-palabras, names_to = "modelo", values_to = "nivel") %>%
  mutate(nivel = factor(nivel, NIVELES))

medianas <- leer("palabras_categoria.csv") %>%
  mutate(modelo = recode(modelo, Gemini = "Gemini 2.5 Flash Lite"),
         nivel = factor(nivel, NIVELES))

# El eje se corta en 100 palabras para que se vea la forma de cada
# distribución. Las medianas se calculan con todos los registros.
fig2 <- ggplot(filter(palabras, palabras <= 100), aes(x = palabras, fill = nivel)) +
  geom_histogram(binwidth = 2, boundary = 0, closed = "left",
                 color = "white", linewidth = 0.2) +
  geom_vline(data = medianas, aes(xintercept = mediana),
             linetype = "dashed", linewidth = 0.8) +
  geom_text(data = medianas, aes(x = mediana + 2, y = Inf, label = paste("Md =", mediana)),
            hjust = 0, vjust = 1.5, size = 3.2, fontface = "bold", inherit.aes = FALSE) +
  facet_grid(nivel ~ modelo, scales = "free_y") +
  scale_fill_manual(values = GRISES, guide = "none") +
  scale_x_continuous(breaks = seq(0, 100, 20)) +
  labs(x = "Número de palabras", y = "Frecuencia") +
  tema +
  theme(panel.grid.major.x = element_blank())

ggsave(file.path(DIR, "figura2_palabras_categoria.png"), fig2,
       width = 9, height = 7, dpi = 300)

# -----------------------------------------------------------------------------
# Figura 3. Acuerdo según el largo del registro
# -----------------------------------------------------------------------------
acuerdo <- leer("acuerdo_longitud.csv") %>%
  mutate(tramo = factor(tramo, c("1-5", "6-10", "11-20", "21-35", "36-50", "51+")),
         nivel_gemini = factor(nivel_gemini, NIVELES))

fig3 <- ggplot(acuerdo, aes(x = tramo, y = pct_acuerdo, group = nivel_gemini,
                            color = nivel_gemini, linetype = nivel_gemini,
                            shape = nivel_gemini)) +
  geom_hline(yintercept = 80, linetype = "dashed", color = "grey70", linewidth = 0.7) +
  geom_line(linewidth = 1.1) +
  geom_point(aes(size = n)) +
  annotate("text", x = 6.35, y = 82, label = "80%", size = 3.2,
           color = "grey50", fontface = "bold") +
  scale_color_manual(values = GRISES, name = "Categoría\nde Gemini") +
  scale_linetype_manual(values = LINEAS, name = "Categoría\nde Gemini") +
  scale_shape_manual(values = FORMAS, name = "Categoría\nde Gemini") +
  scale_size_continuous(range = c(2, 8), labels = comma, name = "Registros") +
  scale_y_continuous(limits = c(0, 105), labels = percent_format(scale = 1)) +
  labs(x = "Número de palabras de la materia",
       y = "% de acuerdo entre Gemini y GPT-4o") +
  tema

ggsave(file.path(DIR, "figura3_acuerdo_longitud.png"), fig3,
       width = 8, height = 5, dpi = 300)

cat("Figuras guardadas en", DIR, "\n")
