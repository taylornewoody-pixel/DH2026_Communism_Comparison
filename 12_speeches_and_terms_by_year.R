# 12_speeches_and_terms_by_year.R
# For every year: number of speeches (at each filtering stage), number of tokens,
# number of unique terms, and number of target-word mentions.
# Run the whole file from the folder that holds speeches_tokenized.csv.

library(readr)
library(dplyr)
library(tidyr)
library(stringr)
library(ggplot2)

KEYWORDS <- c("공산주의", "공산주의자", "공산당", "반공", "괴뢰", "북괴", "좌익",
              "우익", "빨갱이", "불순분자", "자유민주주의", "국가보안법", "유신")
MIN_TOKENS <- 20
FONT <- "Malgun Gothic"

d <- read_csv("speeches_tokenized.csv", show_col_types = FALSE) %>%
  mutate(year = as.integer(year))

# Tokens are one string per speech, split on whitespace
d$tok       <- str_split(d$tokens, "\\s+")
d$n_tokens  <- lengths(d$tok)
d$mentions  <- vapply(d$tok, function(x) sum(x %in% KEYWORDS), numeric(1))

# Same rule as 04_stm.R: keyword found anywhere in the cleaned text (substring match)
pattern <- paste(KEYWORDS, collapse = "|")
d$n_keywords_text <- lengths(regmatches(d$text_clean, gregexpr(pattern, d$text_clean)))

# Flags for each stage
d$ok_length <- d$n_tokens >= MIN_TOKENS
d$has_term  <- d$n_keywords_text >= 1
d$final     <- d$ok_length & d$has_term &
               (d$year <= 1960 | (d$year >= 1962 & d$year <= 1979))

# ---- 1. Speeches and tokens per year ---------------------------------------
by_year <- d %>%
  group_by(year, leader) %>%
  summarise(
    all_speeches   = n(),
    over_20_tokens = sum(ok_length),
    final_speeches = sum(final),
    tokens_all     = sum(n_tokens),
    tokens_final   = sum(n_tokens[final]),
    target_mentions = sum(mentions[final]),
    .groups = "drop"
  )

# ---- 2. Unique terms per year (vocabulary size) -----------------------------
vocab <- d %>%
  filter(final) %>%
  select(year, tok) %>%
  unnest(tok) %>%
  group_by(year) %>%
  summarise(unique_terms = n_distinct(tok), .groups = "drop")

by_year <- by_year %>%
  left_join(vocab, by = "year") %>%
  mutate(unique_terms = replace_na(unique_terms, 0L),
         avg_tokens_per_speech = round(tokens_final / pmax(final_speeches, 1), 1)) %>%
  arrange(year)

print(as.data.frame(by_year))

# Totals row to check against your slides (833 / 827 / 322)
cat("\nTotals: all =", sum(by_year$all_speeches),
    "| >=20 tokens =", sum(by_year$over_20_tokens),
    "| final =", sum(by_year$final_speeches), "\n")

write_excel_csv(by_year, "speeches_and_terms_by_year.csv")

# ---- 3. Plots (white background) --------------------------------------------
cols <- c("이승만" = "#1f4e79", "박정희" = "#7a1f7a")

p1 <- ggplot(by_year, aes(x = factor(year), y = final_speeches, fill = leader)) +
  geom_col() +
  geom_text(aes(label = final_speeches), vjust = -0.3, size = 3, family = FONT) +
  scale_fill_manual(values = cols, name = NULL) +
  labs(title = "Speeches per year (final analysis set)", x = NULL, y = "Speeches") +
  theme_minimal(base_family = FONT) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5))
ggsave("speeches_per_year.png", p1, width = 12, height = 5, dpi = 200, bg = "white")

p2 <- ggplot(by_year, aes(x = factor(year), y = tokens_final, fill = leader)) +
  geom_col() +
  scale_fill_manual(values = cols, name = NULL) +
  labs(title = "Total terms (tokens) per year (final analysis set)",
       x = NULL, y = "Tokens") +
  theme_minimal(base_family = FONT) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5))
ggsave("tokens_per_year.png", p2, width = 12, height = 5, dpi = 200, bg = "white")

# ---- 4. Which speeches does the token rule miss? (should explain any gap) ----
missed <- d %>% filter(final, mentions == 0) %>%
  select(artid, leader, year, title, n_keywords_text)
cat("\nIn the final set but with no exact target-word token:", nrow(missed), "\n")
print(as.data.frame(missed))
