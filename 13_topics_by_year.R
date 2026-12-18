# 13_topics_by_year.R
# How topic prevalence changes from year to year.
# Run AFTER 04_stm.R in the same R session (needs the objects `fit`, `meta`, `K`).
# If `fit` is not in memory, load it first:  fit <- readRDS("fit_all_speeches.rds")
# and rebuild `meta` by running the data-prep part of 04_stm.R.

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

FONT <- "Malgun Gothic"
MIN_SPEECHES <- 3     # years with fewer speeches are greyed out / flagged

stopifnot(exists("fit"), exists("meta"))
K <- ncol(fit$theta)

# Make sure meta has a numeric year
if (!"year" %in% names(meta)) stop("meta has no 'year' column - add it before running")
meta$year <- as.integer(as.character(meta$year))

# ---- 1. Average topic share per year ----------------------------------------
theta <- as.data.frame(fit$theta)
names(theta) <- paste0("T", 1:K)
theta$year <- meta$year

by_year <- theta %>%
  group_by(year) %>%
  summarise(speeches = n(), across(starts_with("T"), mean), .groups = "drop") %>%
  arrange(year)

long <- by_year %>%
  pivot_longer(starts_with("T"), names_to = "topic", values_to = "share") %>%
  mutate(topic = factor(topic, levels = paste0("T", 1:K)),
         thin = speeches < MIN_SPEECHES)

print(as.data.frame(mutate(by_year, across(starts_with("T"), ~ round(.x, 3)))))
write_excel_csv(mutate(by_year, across(starts_with("T"), ~ round(.x, 4))),
                "topic_share_by_year.csv")

# ---- 2. Heat map: topics x years ---------------------------------------------
p_heat <- ggplot(long, aes(x = factor(year), y = forcats::fct_rev(topic), fill = share)) +
  geom_tile(color = "white") +
  geom_text(aes(label = ifelse(share >= 0.05, round(share * 100), "")), size = 2.8) +
  scale_fill_gradient(low = "#f7f7f7", high = "#08519c", name = "Share") +
  labs(title = "Topic share by year",
       subtitle = "Average share of each topic across that year's speeches (number = %, shown if 5% or more)",
       x = NULL, y = NULL) +
  theme_minimal(base_family = FONT) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5), panel.grid = element_blank())
ggsave("topic_heatmap_by_year.png", p_heat, width = 12, height = 5, dpi = 200, bg = "white")

# ---- 3. Lines, one panel per topic -------------------------------------------
p_line <- ggplot(long, aes(x = year, y = share)) +
  geom_line(color = "#08519c") +
  geom_point(aes(shape = thin), color = "#08519c", size = 1.8) +
  scale_shape_manual(values = c(`FALSE` = 16, `TRUE` = 1),
                     labels = c("enough speeches", paste("fewer than", MIN_SPEECHES)),
                     name = NULL) +
  facet_wrap(~ topic, ncol = 2) +
  scale_x_continuous(breaks = seq(1948, 1979, 4)) +
  labs(title = "Topic share by year", x = NULL, y = "Average share") +
  theme_minimal(base_family = FONT) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5), legend.position = "bottom")
ggsave("topic_lines_by_year.png", p_line, width = 11, height = 10, dpi = 200, bg = "white")

# ---- 4. (Optional) Does a topic change over time? STM's own test -------------
# Does each topic change over time? (smooth year effect, ignoring republic)
eff_year <- estimateEffect(1:K ~ s(year), fit, meta = meta, uncertainty = "Global")

for (k in 1:K) {
  png(paste0("topic", k, "_over_time.png"), width = 1600, height = 1000,
      res = 200, bg = "white")
  plot(eff_year, covariate = "year", method = "continuous", topics = k,
       model = fit, printlegend = FALSE, xlab = "Year",
       main = paste("Topic", k))
  dev.off()
}