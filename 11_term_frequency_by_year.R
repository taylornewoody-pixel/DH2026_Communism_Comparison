# 11_term_frequency_by_year.R
# Year-by-year breakdown of the target words (counts, per 1,000 tokens, speeches).
# Run the whole file (Ctrl+Shift+Enter) from the folder that holds speeches_tokenized.csv.

library(readr)
library(dplyr)
library(tidyr)
library(stringr)
library(ggplot2)
library(forcats)   # install.packages("forcats") if missing

# ---- Settings ---------------------------------------------------------------
KEYWORDS <- c("공산주의", "공산주의자", "공산당", "반공", "괴뢰", "북괴", "좌익",
              "우익", "빨갱이", "불순분자", "자유민주주의", "국가보안법", "유신")

ONLY_FILTERED <- TRUE   # TRUE  = only the ~322 speeches with at least one target word
                        # FALSE = all speeches in the periods (about 827)
MIN_MENTIONS  <- 1      # used only when ONLY_FILTERED is TRUE
MIN_TOKENS    <- 20     # same cut as 04_stm.R
FONT          <- "Malgun Gothic"   # Windows Korean font

# ---- Load -------------------------------------------------------------------
d <- read_csv("speeches_tokenized.csv", show_col_types = FALSE) %>%
  mutate(year = as.integer(year))

# Same period rules as the other scripts: drop 1960-61 and anything outside the republics
d <- d %>% filter(year <= 1960 | (year >= 1962 & year <= 1979))

# Tokens are stored as one string per speech; split on whitespace
# (if your tokens use another separator, change "\\s+" below)
d$tok <- str_split(d$tokens, "\\s+")
d$n_tokens <- lengths(d$tok)
d <- d %>% filter(n_tokens >= MIN_TOKENS)

# Count each target word in each speech
for (k in KEYWORDS) d[[k]] <- vapply(d$tok, function(x) sum(x == k), numeric(1))
d$total_mentions <- rowSums(d[, KEYWORDS])

# Same rule as 04_stm.R: keyword found anywhere in the cleaned text (substring match)
pattern <- paste(KEYWORDS, collapse = "|")
d$n_keywords_text <- lengths(regmatches(d$text_clean, gregexpr(pattern, d$text_clean)))

if (ONLY_FILTERED) d <- d %>% filter(n_keywords_text >= MIN_MENTIONS)
cat("Speeches used:", nrow(d), "\n")

# ---- By-year table ----------------------------------------------------------
by_year <- d %>%
  group_by(year, leader) %>%
  summarise(speeches = n(),
            tokens   = sum(n_tokens),
            across(all_of(KEYWORDS), sum),
            .groups = "drop") %>%
  arrange(year)

# Long format: one row per year x term
long <- by_year %>%
  pivot_longer(all_of(KEYWORDS), names_to = "term", values_to = "count") %>%
  mutate(per_1000 = round(count / tokens * 1000, 2),
         term = factor(term, levels = KEYWORDS))

# Wide tables for reading / Excel
counts_wide <- long %>% select(year, leader, speeches, term, count) %>%
  pivot_wider(names_from = term, values_from = count)
per1000_wide <- long %>% select(year, leader, speeches, term, per_1000) %>%
  pivot_wider(names_from = term, values_from = per_1000)

print(as.data.frame(counts_wide))
cat("\n--- per 1,000 tokens ---\n")
print(as.data.frame(per1000_wide))

write_excel_csv(counts_wide,  "term_counts_by_year.csv")
write_excel_csv(per1000_wide, "term_per1000_by_year.csv")

# ---- Plot 1: heat map of every term (per 1,000 tokens) ----------------------
p_heat <- ggplot(long, aes(x = factor(year), y = fct_rev(term), fill = per_1000)) +
  geom_tile(color = "white") +
  geom_text(aes(label = ifelse(count > 0, count, "")), size = 2.8) +
  scale_fill_gradient(low = "#f7f7f7", high = "#b2182b", name = "Per 1,000\ntokens") +
  labs(title = "Target words by year",
       subtitle = "Colour = per 1,000 tokens; number in the cell = raw count",
       x = NULL, y = NULL) +
  theme_minimal(base_family = FONT) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5),
        panel.grid = element_blank())
ggsave("term_heatmap_by_year.png", p_heat, width = 12, height = 6, dpi = 200, bg = "white")

# ---- Plot 2: lines for the main terms (change the vector to pick others) -----
MAIN <- c("공산주의", "공산주의자", "공산당", "반공", "괴뢰", "북괴", "유신")
p_line <- long %>% filter(term %in% MAIN) %>%
  ggplot(aes(x = year, y = per_1000, color = term, group = term)) +
  geom_line(linewidth = 0.9) + geom_point(size = 1.6) +
  scale_x_continuous(breaks = seq(1948, 1979, 2)) +
  labs(title = "Main target words by year (per 1,000 tokens)",
       x = NULL, y = "Per 1,000 tokens", color = NULL) +
  theme_minimal(base_family = FONT) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5))
ggsave("term_lines_by_year.png", p_line, width = 12, height = 5, dpi = 200, bg = "white")

# ---- Optional: one term only ------------------------------------------------
# long %>% filter(term == "북괴") %>% select(year, leader, speeches, count, per_1000)
