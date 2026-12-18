# Word clouds sized by FREX score and COLORED by which republic uses each word
# more, within that topic.
#
# Run in the SAME R session, after:
#   - the model has been fitted (04_stm.R, sections 1-4), and
#   - the `library(wordcloud)`, `frex_scores` function and
#     `frex <- frex_scores(fit)` lines from 06_wordclouds.R have been run.

library(wordcloud)

REPUBLICS <- levels(meta$republic)  # R1, R3, R4
COLORS <- c(R1 = "#1b9e77", R3 = "#d95f02", R4 = "#7570b3")
SIMILAR <- "grey60"

# Word counts for every speech (speeches x words), and speech lengths
X <- as.matrix(dfm_trimmed)
ntok <- rowSums(X)

# For topic k: how often each word is used in each republic, counting each
# speech in proportion to how much of it belongs to the topic. Rates are
# divided by each republic's own (topic-weighted) size, so the small R4 group
# is not drowned out by the large R1 group.
word_colors <- function(k, ratio = 1.5) {
  w <- fit$theta[, k]
  rates <- sapply(REPUBLICS, function(r) {
    in_r <- meta$republic == r
    colSums(X[in_r, , drop = FALSE] * w[in_r]) / sum(ntok[in_r] * w[in_r])
  })                                             # words x republics
  rownames(rates) <- colnames(X)
  ranked <- t(apply(rates, 1, sort, decreasing = TRUE))
  top <- REPUBLICS[apply(rates, 1, which.max)]
  # A word only gets a republic's color if that republic uses it at least
  # `ratio` times as often as the next-highest republic; otherwise grey.
  clear <- !is.na(ranked[, 1]) & ranked[, 1] > 0 & ranked[, 1] >= ratio * ranked[, 2]
  cols <- ifelse(clear, COLORS[top], SIMILAR)
  names(cols) <- rownames(rates)
  cols
}

frex_cloud_by_republic <- function(k, n = 40, power = 4, ratio = 1.5) {
  s <- sort(frex[k, ], decreasing = TRUE)[1:n]
  cols <- word_colors(k, ratio)[names(s)]
  wordcloud(names(s), s^power, scale = c(4, 0.8), min.freq = 0,
            random.order = FALSE, rot.per = 0,
            colors = unname(cols), ordered.colors = TRUE)
  legend("bottomleft", bty = "n", cex = 0.8,
         legend = c("R1 (제1공화국)", "R3 (제3공화국)", "R4 (제4공화국)", "Used similarly"),
         fill = c(COLORS, SIMILAR))
}

# --- One topic on screen (run your Korean font lines from section 6 first) ---
frex_cloud_by_republic(4)

# --- All topics saved as image files in a "wordclouds_by_republic" folder ---
dir.create("wordclouds_by_republic", showWarnings = FALSE)
font <- if (.Platform$OS.type == "windows") "Malgun Gothic" else "AppleGothic"
for (k in seq_len(ncol(fit$theta))) {
  png(sprintf("wordclouds_by_republic/topic_%02d.png", k), width = 1200,
      height = 900, res = 150, type = "cairo", family = font)
  set.seed(2026)
  frex_cloud_by_republic(k)
  title(main = paste("Topic", k, "- color = republic using the word more"))
  dev.off()
}
