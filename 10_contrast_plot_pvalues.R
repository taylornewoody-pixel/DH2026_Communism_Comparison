# Republic-contrast plot with a p-value written above each dot.
#
# Replaces plot_contrast() from 04_stm.R. The stm package cannot print
# p-values on its own plot, so this draws the plot directly from the model's
# estimates. Topic labels go on the left axis, which also fixes the cut-off
# label problem.
#
# Run in the SAME R session, after `fit`, `meta` and `K` exist (04_stm.R, sections 1-4).
# Install once:  install.packages("dplyr")

library(dplyr)
library(stm)

# Font for Korean labels
if (.Platform$OS.type == "windows") {
  windowsFonts(korean = windowsFont("Malgun Gothic"))
  FONT <- "korean"
} else {
  FONT <- "AppleGothic"
}

# Topic names: number + its 4 most distinctive (FREX) words
frex_words <- labelTopics(fit, n = 4)$frex
topic_labels <- paste0("T", seq_len(K), ": ", apply(frex_words, 1, paste, collapse = ", "))

fmt_p <- function(p) ifelse(p < 0.001, "p < 0.001", paste0("p = ", formatC(p, format = "f", digits = 3)))

# Difference "a minus b" for every topic, with its p-value
contrast_table <- function(a, b) {
  m <- meta
  m$republic <- relevel(factor(m$republic), ref = b)   # b becomes the comparison group
  set.seed(2026)
  eff <- estimateEffect(1:K ~ republic, fit, meta = m, uncertainty = "Global")
  tabs <- summary(eff, topics = 1:K)$tables
  row <- paste0("republic", a)
  bind_rows(lapply(seq_len(K), function(k) {
    tb <- tabs[[k]]
    tibble(topic = k, diff = tb[row, "Estimate"], se = tb[row, "Std. Error"],
           p = tb[row, "Pr(>|t|)"])
  })) |>
    mutate(low = diff - 1.96 * se, high = diff + 1.96 * se)
}

# adjust = TRUE shows p-values corrected for testing many topics at once
# (Benjamini-Hochberg). Recommended when you report results.
plot_contrast_p <- function(a, b, xlim = NULL, adjust = FALSE, left_margin = 20) {
  d <- contrast_table(a, b)
  if (adjust) d$p <- p.adjust(d$p, method = "BH")
  d <- arrange(d, diff)               # smallest difference at the bottom
  y <- seq_len(nrow(d))
  if (is.null(xlim)) {
    r <- range(c(d$low, d$high, 0))
    xlim <- r + c(-1, 1) * 0.08 * diff(r)
  }

  op <- par(mar = c(5, left_margin, 4, 2), family = FONT)
  on.exit(par(op))
  plot(NA, xlim = xlim, ylim = c(0.5, nrow(d) + 0.8), yaxt = "n", ylab = "",
       xlab = paste0("Difference in topic share (", a, " minus ", b,
                     "); right of 0 = more in ", a),
       main = paste("Topic prevalence:", a, "vs", b,
                    if (adjust) "(p-values adjusted)" else ""))
  abline(v = 0, lty = 2, col = "grey50")
  segments(d$low, y, d$high, y)
  points(d$diff, y, pch = 19, col = ifelse(d$p < 0.05, "#d95f02", "grey40"))
  text(d$diff, y + 0.32, fmt_p(d$p), cex = 0.7)
  axis(2, at = y, labels = topic_labels[d$topic], las = 1, tick = FALSE, cex.axis = 0.8)
  legend("bottomright", bty = "n", cex = 0.8, pch = 19,
         col = c("#d95f02", "grey40"), legend = c("p < 0.05", "p >= 0.05"))
  invisible(d)
}

# --- Examples (run one at a time) ---
plot_contrast_p("R3", "R1")
plot_contrast_p("R4", "R3")
plot_contrast_p("R4", "R1")

# With corrected p-values:
# plot_contrast_p("R3", "R1", adjust = TRUE)

# Save a wide image if the Plots panel is too small:
# png("contrast_R3_R1.png", width = 2600, height = 1600, res = 200)
# plot_contrast_p("R3", "R1")
# dev.off()
