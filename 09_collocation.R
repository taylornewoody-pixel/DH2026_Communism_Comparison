# Collocation and KWIC tool for the speeches (an AntConc-style workflow in R)
#
# Two ways to use it:
#   A) Point-and-click app: run the whole file, then run  run_collocation_app()
#   B) Functions: pick speeches, then call kwic_window() / collocates()
#
# Needs  speeches_tokenized.csv  (from 03_tokenize.py) in your working directory.
# Install once:  install.packages(c("readr", "dplyr", "shiny", "DT"))
#
# TWO KINDS OF OUTPUT, built from different text:
#   - KWIC lines use the original running text, split on spaces (like AntConc).
#     Korean particles stay attached (공산주의를, 공산주의의), so you see the
#     real words around each hit: 2 words before, the target, 2 words after.
#   - Collocate statistics use the noun-only token list from step 3, so a
#     neighbour means "within 2 nouns", not "within 2 words of running text".
#     This avoids splitting one word into many forms (위협을, 위협은, 위협이).

library(readr)
library(dplyr)

# ---- 1. Load the speeches ---------------------------------------------------------
YUSHIN_CUTOFF <- as.Date("1972-12-27")           # same boundary as 04_stm.R

# Only speeches that mention at least one of these terms are searched.
# Keep this list the same as KEYWORDS in 04_stm.R so both use the same speeches.
KEYWORDS <- c(
  "공산주의", "공산주의자", "공산당", "반공", "괴뢰", "북괴", "좌익", "우익",
  "빨갱이", "불순분자", "자유민주주의", "국가보안법", "유신"
)
MIN_MENTIONS <- 1   # same setting as in 04_stm.R
MIN_TOKENS <- 20     # set to 20 to also drop very short speeches, as 04_stm.R does
PUNCT <- "[[:punct:]“”‘’『』「」〈〉《》…·ㆍ]"

corpus <- read_csv("speeches_tokenized.csv", show_col_types = FALSE,
                   col_types = cols(artid = col_character(), .default = col_guess())) |>
  mutate(
    tokens = coalesce(tokens, ""),
    text_clean = coalesce(text_clean, ""),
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
    ),
    republic = coalesce(republic, "other"),
    label = paste0(date, " | ", leader, " | ", title)
  ) |>
  arrange(date)

# Keep only the speeches that mention the search terms
keyword_pattern <- paste(KEYWORDS, collapse = "|")
corpus$n_keywords <- lengths(regmatches(corpus$text_clean,
                                        gregexpr(keyword_pattern, corpus$text_clean)))
corpus$n_tokens <- lengths(strsplit(corpus$tokens, " ", fixed = TRUE))
cat("Speeches in the file:", nrow(corpus), "\n")
corpus <- corpus[corpus$n_keywords >= MIN_MENTIONS & corpus$n_tokens >= MIN_TOKENS, ]
cat("Speeches kept (mention the search terms at least", MIN_MENTIONS, "time(s)):",
    nrow(corpus), "\n")
print(table(corpus$republic))

# ---- 2. Choose which speeches to search ------------------------------------------
# Examples:
#   pick_speeches(corpus)                                  all speeches
#   pick_speeches(corpus, leader = "박정희")               one leader
#   pick_speeches(corpus, republic = c("R3", "R4"))        one or more republics
#   pick_speeches(corpus, artid = "1310444")               one speech by its artid
#   pick_speeches(corpus, title_contains = "신년")         titles containing a word
# To look up a speech's artid:
#   corpus |> filter(grepl("취임", title)) |> select(artid, date, leader, title)
pick_speeches <- function(data, leader = NULL, republic = NULL, artid = NULL,
                          title_contains = NULL) {
  if (!is.null(artid)) {
    return(data[as.character(data$artid) %in% as.character(artid), ])
  }
  if (!is.null(leader)) data <- data[data$leader %in% leader, ]
  if (!is.null(republic)) data <- data[data$republic %in% republic, ]
  if (!is.null(title_contains)) {
    data <- data[grepl(title_contains, data$title, fixed = TRUE), ]
  }
  data
}

# How a word counts as a hit. Korean attaches particles to words, so the
# default is "starts": 공산주의 also finds 공산주의를 and 공산주의자들은.
#   "starts"   word begins with the target
#   "contains" target appears anywhere inside the word
#   "exact"    word is exactly the target (misses forms with particles)
is_hit <- function(words, target, match) {
  switch(match,
    starts = startsWith(words, target),
    contains = grepl(target, words, fixed = TRUE),
    exact = words == target,
    stop("match must be \"starts\", \"contains\" or \"exact\"")
  )
}

# ---- 3. KWIC lines: `span` words before, the target, `span` words after ----------
kwic_window <- function(data, target, span = 2, match = "starts") {
  out <- lapply(seq_len(nrow(data)), function(r) {
    words <- strsplit(data$text_clean[r], "[[:space:]\u3000]+")[[1]]
    words <- words[nzchar(words)]
    idx <- which(is_hit(gsub(PUNCT, "", words), target, match))
    if (length(idx) == 0) return(NULL)
    n <- length(words)
    tibble(
      artid = data$artid[r], leader = data$leader[r], republic = data$republic[r],
      date = data$date[r], title = data$title[r],
      left = vapply(idx, function(i) {
        if (i > 1) paste(words[max(1, i - span):(i - 1)], collapse = " ") else ""
      }, character(1)),
      target = words[idx],
      right = vapply(idx, function(i) {
        if (i < n) paste(words[(i + 1):min(n, i + span)], collapse = " ") else ""
      }, character(1))
    )
  })
  res <- bind_rows(out)
  if (nrow(res) == 0) {
    return(tibble(artid = character(), leader = character(), republic = character(),
                  date = character(), title = character(), left = character(),
                  target = character(), right = character(), window = character()))
  }
  mutate(res, window = paste(left, "[", target, "]", right))
}

# ---- 4. Collocates: nouns within `span` nouns of the target ------------------------
# freq = total co-occurrences, freq_left / freq_right = on each side,
# range = number of speeches it appears in, MI = mutual information (log2 of
# observed / expected; it favours rare words, so keep min_freq at 3 or more).
collocates <- function(data, target, span = 2, match = "starts", min_freq = 3) {
  per_speech <- lapply(seq_len(nrow(data)), function(r) {
    toks <- strsplit(data$tokens[r], " ", fixed = TRUE)[[1]]
    toks <- toks[nzchar(toks)]
    n <- length(toks)
    h <- which(is_hit(toks, target, match))
    L <- as.character(unlist(lapply(h, function(i) {
      if (i > 1) toks[max(1, i - span):(i - 1)] else character(0)
    })))
    R <- as.character(unlist(lapply(h, function(i) {
      if (i < n) toks[(i + 1):min(n, i + span)] else character(0)
    })))
    L <- L[!is_hit(L, target, match)]   # do not count other hits as collocates
    R <- R[!is_hit(R, target, match)]
    list(
      tokens = toks,
      win = tibble(
        speech = rep(data$artid[r], length(L) + length(R)),
        word = c(L, R),
        side = c(rep("L", length(L)), rep("R", length(R)))
      )
    )
  })

  win <- bind_rows(lapply(per_speech, `[[`, "win"))
  if (nrow(win) == 0) {
    return(tibble(word = character(), freq = integer(), freq_left = integer(),
                  freq_right = integer(), range = integer(),
                  corpus_freq = integer(), MI = numeric()))
  }
  all_tokens <- unlist(lapply(per_speech, `[[`, "tokens"))
  tok_freq <- table(all_tokens)
  N <- length(all_tokens)
  S <- nrow(win)

  win |>
    group_by(word) |>
    summarise(freq = n(), freq_left = sum(side == "L"), freq_right = sum(side == "R"),
              range = n_distinct(speech), .groups = "drop") |>
    filter(freq >= min_freq) |>
    mutate(corpus_freq = as.integer(tok_freq[word]),
           MI = round(log2(freq / (S * corpus_freq / N)), 2)) |>
    arrange(desc(freq), desc(MI))
}

# Quick use without the app (edit and run):
# chosen <- pick_speeches(corpus, leader = "이승만")
# kw <- kwic_window(chosen, "공산주의")
# View(kw)
# collocates(chosen, "공산주의")
# write_excel_csv(kw, "kwic_results.csv")

# ---- 5. Point-and-click app ---------------------------------------------------------
# Run  run_collocation_app()  in the Console. A window opens where you type the
# target word, choose a leader, republic or one single speech, and see the KWIC
# lines and the collocates. Sort or search any column; download the KWIC lines.
run_collocation_app <- function() {
  library(shiny)
  library(DT)

  speech_choices <- c("(use the filters above)" = "",
                      setNames(corpus$artid, corpus$label))

  ui <- fluidPage(
    titlePanel("Speeches: KWIC lines and collocates"),
    sidebarLayout(
      sidebarPanel(
        textInput("target", "Target word", value = "공산주의"),
        radioButtons("match", "Match",
                     choices = c("starts with" = "starts", "contains" = "contains",
                                 "exact" = "exact"), selected = "starts"),
        numericInput("span", "Words on each side", value = 2, min = 1, max = 10),
        selectInput("leader", "Leader", c("All", sort(unique(corpus$leader)))),
        selectInput("republic", "Republic", c("All", sort(unique(corpus$republic)))),
        selectizeInput("speech", "Or one single speech", choices = speech_choices,
                       selected = ""),
        numericInput("min_freq", "Minimum collocate frequency", value = 3, min = 1),
        downloadButton("dl", "Download KWIC lines (CSV)")
      ),
      mainPanel(
        tabsetPanel(
          tabPanel("KWIC lines", br(), textOutput("summary"), br(), DTOutput("kwic")),
          tabPanel("Collocates", br(), DTOutput("colloc"))
        )
      )
    )
  )

  server <- function(input, output, session) {
    selected <- reactive({
      if (nzchar(input$speech)) return(pick_speeches(corpus, artid = input$speech))
      pick_speeches(
        corpus,
        leader = if (input$leader == "All") NULL else input$leader,
        republic = if (input$republic == "All") NULL else input$republic
      )
    })
    kwic_res <- reactive({
      req(nzchar(input$target))
      kwic_window(selected(), input$target, input$span, input$match)
    })
    colloc_res <- reactive({
      req(nzchar(input$target))
      collocates(selected(), input$target, input$span, input$match, input$min_freq)
    })

    output$summary <- renderText({
      r <- kwic_res()
      paste(nrow(r), "hits in", n_distinct(r$artid), "speech(es), out of",
            nrow(selected()), "speeches searched")
    })
    output$kwic <- renderDT({
      datatable(select(kwic_res(), date, leader, republic, title, left, target, right),
                filter = "top", rownames = FALSE,
                options = list(pageLength = 25, scrollX = TRUE))
    })
    output$colloc <- renderDT({
      datatable(colloc_res(), filter = "top", rownames = FALSE,
                options = list(pageLength = 25))
    })
    output$dl <- downloadHandler(
      filename = function() "kwic_results.csv",
      content = function(file) write_excel_csv(kwic_res(), file)
    )
  }

  shinyApp(ui, server)
}

                        
