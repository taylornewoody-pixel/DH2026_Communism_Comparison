# Step 4: Structural Topic Model (STM) on the tokenized speeches,
# organized by Korean republic (R1 = 제1공화국, R3 = 제3공화국, R4 = 제4공화국)
#
# Input:  speeches_tokenized.csv (from 03_tokenize.py) in your working directory
# Install once:
#   install.packages(c("readr", "dplyr", "quanteda", "stm"))
#
# Run section by section (highlight a whole section, then Ctrl+Enter).

library(readr)
library(dplyr)
library(quanteda)
library(stm)

# ---- 1. Load and assign each speech to a republic -----------------------------
# 1972 is split by date: the 유신헌법 was promulgated on 27 Dec 1972.
# Change this date if you prefer another boundary (e.g. 17 Oct 1972, 비상계엄).
YUSHIN_CUTOFF <- as.Date("1972-12-27")
MIN_TOKENS <- 20  # very short statements give a topic model almost nothing

# Only speeches that mention at least one of these terms go into the model.
# Edit the list freely. Matching is on the cleaned text, so inflected forms
# such as 공산주의자들은 still count as a mention of 공산주의.
KEYWORDS <- c(
  "공산주의", "공산주의자", "공산당", "반공", "괴뢰", "북괴", "좌익", "우익",
  "빨갱이", "불순분자", "자유민주주의", "국가보안법", "유신"
)
MIN_MENTIONS <- 1  # raise to 2 or 3 to require a stronger presence of the terms

speeches <- read_csv("speeches_tokenized.csv", show_col_types = FALSE) |>
  mutate(
    n_tokens = lengths(strsplit(tokens, " ")),
    date_parsed = as.Date(gsub("\\.", "-", date), format = "%Y-%m-%d"),
    republic = case_when(
      leader == "이승만" & year <= 1960 ~ "R1",
      leader == "박정희" & year >= 1962 & year <= 1971 ~ "R3",
      leader == "박정희" & year == 1972 & !is.na(date_parsed) &
        date_parsed < YUSHIN_CUTOFF ~ "R3",
      leader == "박정희" & year == 1972 & !is.na(date_parsed) &
        date_parsed >= YUSHIN_CUTOFF ~ "R4",
      leader == "박정희" & year >= 1973 ~ "R4",
      TRUE ~ NA_character_
    )
  )

cat("\nSpeeches per republic:\n")
print(table(speeches$republic, useNA = "ifany"))
cat("\nSpeeches outside the three periods (these will be dropped):\n")
print(speeches |> filter(is.na(republic)) |> count(leader, year))

# Count how many times each speech mentions the search terms
pattern <- paste(KEYWORDS, collapse = "|")
speeches$n_keywords <- lengths(regmatches(speeches$text_clean,
                                          gregexpr(pattern, speeches$text_clean)))
cat("\nSpeeches mentioning the search terms (at least", MIN_MENTIONS,
    "time(s)), per republic:\n")
print(table(speeches$republic[speeches$n_keywords >= MIN_MENTIONS], useNA = "ifany"))

n_short <- sum(speeches$n_tokens < MIN_TOKENS & !is.na(speeches$republic) &
                 speeches$n_keywords >= MIN_MENTIONS)
cat("\nAlso dropping", n_short, "matching speeches under", MIN_TOKENS, "tokens\n")
speeches <- filter(speeches, !is.na(republic), n_keywords >= MIN_MENTIONS,
                   n_tokens >= MIN_TOKENS)
cat("Speeches going into the model, per republic:\n")
print(table(speeches$republic))

# ---- 2. Document-term matrix --------------------------------------------------
# The tokens are already space-separated, so split on whitespace only
toks <- tokens(speeches$tokens, what = "fastestword")
dfm_all <- dfm(toks)
docvars(dfm_all, "republic") <- speeches$republic

# Drop very rare terms (appear in fewer than 5 speeches), then empty speeches
dfm_trimmed <- dfm_trim(dfm_all, min_docfreq = 5, docfreq_type = "count")
dfm_trimmed <- dfm_trimmed[ntoken(dfm_trimmed) > 0, ]
cat("Vocabulary:", nfeat(dfm_trimmed), "terms across", ndoc(dfm_trimmed), "speeches\n")

stm_input <- convert(dfm_trimmed, to = "stm")
meta <- stm_input$meta
meta$republic <- factor(meta$republic, levels = c("R1", "R3", "R4"))

# ---- 3. Choose the number of topics (K) ---------------------------------------
# Optional: your earlier searchK run (K = 8 to 20) pointed to roughly 10-15,
# and the covariates changed only slightly, so you can skip this and use K = 12.
# set.seed(2026)
# k_search <- searchK(
#   stm_input$documents, stm_input$vocab, K = c(8, 10, 12, 15),
#   prevalence = ~ republic, data = meta, verbose = FALSE
# )
# k_search$results

# ---- 4. Fit the model ---------------------------------------------------------
K <- 8  # with fewer speeches, try a smaller K (e.g. 6-8) and compare
set.seed(2026)
fit <- stm(
  stm_input$documents, stm_input$vocab, K = K,
  prevalence = ~ republic, data = meta,
  init.type = "Spectral", max.em.its = 100, verbose = FALSE
)

# ---- 5. Read the topics -------------------------------------------------------
# Top words per topic (Prob = most likely, FREX = most distinctive)
labelTopics(fit, n = 10)

# Example speeches for a topic. Change topics = 1 to the topic you want to read.
kept_rows <- match(docnames(dfm_trimmed), docnames(dfm_all))
texts_kept <- substr(speeches$text_clean[kept_rows], 1, 300)
thoughts <- findThoughts(fit, texts = texts_kept, n = 3, topics = 1)
plotQuote(thoughts$docs[[1]], width = 80)

# ---- 6. Differences between republics ----------------------------------------
effects <- estimateEffect(1:K ~ republic, fit, meta = meta, uncertainty = "Global")

# Fonts for Korean labels in plots
if (.Platform$OS.type == "windows") {
  windowsFonts(korean = windowsFont("Malgun Gothic"))
  par(family = "korean")
} else {
  par(family = "AppleGothic")  # macOS
}

# Positive values = topic is more prevalent in the FIRST period named.
plot_contrast <- function(a, b) {
  plot(effects, covariate = "republic", topics = 1:K, model = fit,
       method = "difference", cov.value1 = a, cov.value2 = b,
       xlab = paste(a, "minus", b), labeltype = "frex", n = 4,
       main = paste("Topic prevalence:", a, "vs", b))
}
plot_contrast("R3", "R1")  # Park's presidential system vs Rhee's First Republic
plot_contrast("R4", "R3")  # Yushin vs earlier Park period (same leader)
plot_contrast("R4", "R1")  # Yushin vs First Republic

# Numbers behind the plots for one topic (change 1 to the topic you want)
summary(effects, topics = 1)
