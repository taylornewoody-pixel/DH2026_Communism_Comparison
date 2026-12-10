# Show which speeches are the best examples of a topic: leader, date, republic, title.
#
# Run this in the SAME R session, after sections 1-5 of 04_stm.R have run
# (it needs fit, speeches, meta, kept_rows and texts_kept to exist).

show_examples <- function(topic, n = 5, chars = 400) {
  th <- findThoughts(fit, texts = texts_kept, n = n, topics = topic)
  idx <- th$index[[1]]    # positions of the best-matching speeches in the model
  rows <- kept_rows[idx]  # the same speeches' rows in the `speeches` table

  info <- data.frame(
    leader   = speeches$leader[rows],
    date     = speeches$date[rows],
    republic = as.character(meta$republic[idx]),
    share    = round(fit$theta[idx, topic], 2),  # how much of the speech is this topic
    title    = speeches$title[rows]
  )

  cat("\n=== Topic", topic, "===\n")
  print(info)

  # The opening of each speech, so you can read what the topic is picking up
  for (i in seq_along(idx)) {
    cat("\n[", i, "] ", info$leader[i], " ", info$date[i], "\n",
        substr(speeches$text_clean[rows[i]], 1, chars), "...\n", sep = "")
  }
  invisible(info)
}

# Examples: run one line at a time, change the number to the topic you want.
show_examples(7)
show_examples(11)
show_examples(12)
show_examples(10)

# Want more speeches or longer excerpts?
# show_examples(8, n = 10, chars = 800)
