# Word clouds for each topic, sized by FREX score (not raw frequency).
#
# FREX rewards words that are both frequent in the topic AND exclusive to it,
# so generic words (나라, 사람, 생각) stay small and the topic's own vocabulary
# stands out. Lift was not used because it over-rewards very rare words.
#
# Run in the SAME R session, after the model (`fit`) has been fitted.
# Install once:  install.packages("wordcloud")

library(wordcloud)

# FREX score for every word in every topic (same formula the stm package uses)
frex_scores <- function(fit, w = 0.5) {
  beta <- exp(fit$beta$logbeta[[1]])               # topics x words
  excl <- sweep(beta, 2, colSums(beta), "/")       # exclusivity of each word
  scores <- matrix(0, nrow(beta), ncol(beta))
  for (k in seq_len(nrow(beta))) {
    ecdf_freq <- ecdf(beta[k, ])(beta[k, ])
    ecdf_excl <- ecdf(excl[k, ])(excl[k, ])
    scores[k, ] <- 1 / (w / ecdf_excl + (1 - w) / ecdf_freq)
  }
  colnames(scores) <- fit$vocab
  scores
}
frex <- frex_scores(fit)

# One cloud. n = number of words shown; power = how strongly size follows score
# (raise it to make the top words stand out more).
frex_cloud <- function(k, n = 40, power = 4) {
  s <- sort(frex[k, ], decreasing = TRUE)[1:n]
  wordcloud(names(s), s^power, scale = c(4, 0.8), min.freq = 0,
            random.order = FALSE, rot.per = 0,
            colors = RColorBrewer::brewer.pal(8, "Dark2"))
}

# --- One topic on screen (run your Korean font lines from section 6 first) ---
frex_cloud(2)

# --- All topics saved as image files in a "wordclouds" folder ---
dir.create("wordclouds", showWarnings = FALSE)
font <- if (.Platform$OS.type == "windows") "Malgun Gothic" else "AppleGothic"
for (k in seq_len(ncol(fit$theta))) {
  png(sprintf("wordclouds/topic_%02d_frex.png", k), width = 1200, height = 900,
      res = 150, type = "cairo", family = font)
  set.seed(2026)
  frex_cloud(k)
  title(main = paste("Topic", k, "(FREX)"))
  dev.off()
}
