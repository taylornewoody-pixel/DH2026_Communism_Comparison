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

k_search <- searchK(
  stm_input$documents, stm_input$vocab, K = c(4, 6, 8, 10, 12),
  prevalence = ~ republic, data = meta, verbose = FALSE
)

# The numbers behind the plot (heldout, residual, semcoh, lbound for each K)
print(as.data.frame(lapply(k_search$results, unlist)), digits = 3)

# Save the plot as an image in your working folder
png("searchK.png", width = 1600, height = 1200, res = 150)
plot(k_search)
dev.off()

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
plot_contrast <- function(a, b, xmin = -1.4, xmax = 0.5) {
  par(mar = c(5, 2, 4, 2))   # keeps the margins from squeezing the plot
  plot(effects, covariate = "republic", topics = 1:K, model = fit,
       method = "difference", cov.value1 = a, cov.value2 = b,
       xlim = c(xmin, xmax),
       xlab = paste(a, "minus", b), labeltype = "frex", n = 4,
       main = paste("Topic prevalence:", a, "vs", b))
}
plot_contrast("R3", "R1")

# Numbers behind the plots for one topic (change 1 to the topic you want)
summary(effects, topics = 1)


# ---- 7. Speech per Topic ----------------------------------------
library(dplyr)
library(readr)

SHARE_CUTOFF <- 0.3   # a speech is listed under a topic if at least 30% of it belongs to that topic

kept_rows <- match(docnames(dfm_trimmed), docnames(dfm_all))
info <- speeches[kept_rows, c("artid", "leader", "republic", "date", "title")]

topic_lists <- bind_rows(lapply(seq_len(K), function(k) {
  info |>
    mutate(topic = k, share = round(fit$theta[, k], 3)) |>
    filter(share >= SHARE_CUTOFF)
})) |>
  select(topic, share, leader, republic, date, title, artid) |>
  arrange(topic, desc(share))

# How many speeches per topic and republic
table(topic_lists$topic, topic_lists$republic)

# Browse one topic in a table window (change 2 to the topic you want)
View(filter(topic_lists, topic == 4))

# Save everything in one file that opens correctly in Excel
write_excel_csv(topic_lists, "speeches_by_topic.csv")


#------ Counter for how much Communism is listed within each topic----------
kw <- intersect(KEYWORDS, colnames(dfm_trimmed))   # terms that survived rare-word trimming
setdiff(KEYWORDS, kw)                               # terms that were dropped (too rare)

kw_counts <- as.matrix(dfm_trimmed[, kw, drop = FALSE])   # speeches x terms
doc_len   <- as.numeric(ntoken(dfm_trimmed))

# Each speech's mentions are shared among topics in proportion to its topic shares
mentions <- t(fit$theta) %*% kw_counts                    # topics x terms
tokens_k <- as.numeric(t(fit$theta) %*% doc_len)          # each topic's size in tokens

summary_tab <- data.frame(
  topic = 1:K,
  mentions = round(rowSums(mentions), 1),
  per_1000_tokens = round(1000 * rowSums(mentions) / tokens_k, 2),
  share_of_all_mentions = round(rowSums(mentions) / sum(mentions), 3)
)
summary_tab
cbind(summary_tab, round(mentions, 1))   # same table with one column per term

# Alternative view: what % of each topic's own vocabulary is a communism term
beta <- exp(fit$beta$logbeta[[1]]); colnames(beta) <- fit$vocab
round(100 * beta[, kw, drop = FALSE], 2)

# Print the topic summary in the Console
print(summary_tab, row.names = FALSE)

# Print it with one column per term
full_tab <- cbind(summary_tab, round(mentions, 1))
print(full_tab, row.names = FALSE)

# Open it in a table window, sorted by density of communism terms
View(summary_tab[order(-summary_tab$per_1000_tokens), ])

# Save it so it opens correctly in Excel
readr::write_excel_csv(full_tab, "communism_terms_by_topic.csv")


#------ Checks how many speeches are in each year with the target words----------
library(readr); library(dplyr); library(stringr)

d <- read_csv("speeches_tokenized.csv", show_col_types = FALSE)
KEYWORDS <- c("공산주의","공산주의자","공산당","반공","괴뢰","북괴","좌익",
              "우익","빨갱이","불순분자","자유민주주의","국가보안법","유신")

d$tok <- str_split(d$tokens, "\\s+")
d$n_tokens <- lengths(d$tok)
d$mentions <- vapply(d$tok, function(x) sum(x %in% KEYWORDS), numeric(1))

d %>%
  filter(year >= 1957, year <= 1965) %>%
  group_by(year, leader) %>%
  summarise(all_speeches   = n(),
            over_20_tokens = sum(n_tokens >= 20),
            with_keyword   = sum(n_tokens >= 20 & mentions >= 1),
            .groups = "drop") %>%
  print(n = Inf)

-------------------------------------------
library(quanteda)

# add year next to republic, then repeat the same trimming steps as 04_stm.R
docvars(dfm_all, "year") <- speeches$year
dfm_trimmed <- dfm_trim(dfm_all, min_docfreq = 5, docfreq_type = "count")
dfm_trimmed <- dfm_trimmed[ntoken(dfm_trimmed) > 0, ]

stm_input <- convert(dfm_trimmed, to = "stm")
meta <- stm_input$meta
meta$republic <- factor(meta$republic, levels = c("R1", "R3", "R4"))

# check: these two numbers must match, or the years won't line up with the topics
nrow(meta)
nrow(fit$theta)
