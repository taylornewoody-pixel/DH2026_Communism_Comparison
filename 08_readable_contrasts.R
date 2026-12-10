# A readable version of the republic comparison:
#   1. a table: for each topic, how much more/less of a speech it takes up in
#      one republic than another, with a margin of error and a plain-words verdict
#   2. a chart with the topic's distinctive words written next to it
#
# Run in the SAME R session, after the model (`fit`), `meta` and `K` exist
# (04_stm.R sections 1-4).  Install once:  install.packages("ggplot2")
#
# Numbers are in PERCENTAGE POINTS of a speech.
#   Example: +8 means the topic takes up 8 points more of an average speech
#   in the first republic named than in the second.

library(dplyr)
library(ggplot2)

set.seed(2026)

# Topic names: number + its 4 most distinctive (FREX) words
frex_words <- labelTopics(fit, n = 4)$frex
topic_labels <- paste0("T", seq_len(K), ": ", apply(frex_words, 1, paste, collapse = ", "))

# Difference between each republic and a reference republic, for every topic
get_contrasts <- function(ref) {
  m <- meta
  m$republic <- relevel(m$republic, ref = ref)
  eff <- estimateEffect(1:K ~ republic, fit, meta = m, uncertainty = "Global")
  tabs <- summary(eff, topics = 1:K)$tables
  bind_rows(lapply(seq_len(K), function(k) {
    tb <- tabs[[k]]
    tb <- tb[grepl("^republic", rownames(tb)), , drop = FALSE]
    tibble(topic = k, first = sub("^republic", "", rownames(tb)), second = ref,
           diff = tb[, "Estimate"], se = tb[, "Std. Error"])
  }))
}

res <- bind_rows(get_contrasts("R1"), get_contrasts("R3")) |>
  mutate(contrast = paste(first, "vs", second)) |>
  filter(contrast %in% c("R3 vs R1", "R4 vs R3", "R4 vs R1")) |>
  mutate(
    diff = 100 * diff,
    low = diff - 196 * se,    # approximate 95% margin of error
    high = diff + 196 * se,
    clear = low > 0 | high < 0,
    label = topic_labels[topic],
    verdict = case_when(
      !clear ~ "no clear difference",
      diff > 0 ~ paste("more in", first),
      TRUE ~ paste("more in", second)
    )
  )

# ---- 1. Table -----------------------------------------------------------------
table_out <- res |>
  arrange(contrast, desc(abs(diff))) |>
  transmute(contrast, topic = label,
            difference = round(diff, 1), low = round(low, 1), high = round(high, 1),
            verdict)

# Only the differences that are statistically clear, biggest first
print(filter(table_out, verdict != "no clear difference"), n = Inf, width = Inf)

# Everything, saved so it opens correctly in Excel
readr::write_excel_csv(table_out, "republic_contrasts.csv")

# ---- 2. Chart -----------------------------------------------------------------
font <- if (.Platform$OS.type == "windows") "Malgun Gothic" else "AppleGothic"

p <- ggplot(res, aes(x = diff, y = factor(label, levels = rev(topic_labels)),
                     color = clear)) +
  geom_vline(xintercept = 0, linetype = "dashed", color = "grey50") +
  geom_pointrange(aes(xmin = low, xmax = high), size = 0.4) +
  facet_wrap(~ contrast, nrow = 1) +
  scale_color_manual(values = c(`TRUE` = "#d95f02", `FALSE` = "grey65"),
                     labels = c(`TRUE` = "clear difference", `FALSE` = "overlaps zero"),
                     name = NULL) +
  labs(x = "Difference in topic share (percentage points; positive = more in the first republic named)",
       y = NULL, title = "Which topics differ between republics?") +
  theme_minimal(base_size = 11, base_family = font) +
  theme(legend.position = "bottom", panel.grid.minor = element_blank())

ggsave("republic_contrasts.png", p, width = 16, height = 7, dpi = 150)
print(p)  # if the Plots panel is too small, open republic_contrasts.png instead
