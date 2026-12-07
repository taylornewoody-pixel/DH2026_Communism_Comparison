# DH2026_Communism_Comparison
## Table of Contents





## Data 
The speeches for this study were taken from the Presidential Archives speech page of the Minister of Interior and Safety website. I utilized Claude to conduct web-scraping on this website to obtain the speeches and organize them into readable files. 

The first step of collecting these speeches was to collect the list of speech records, including the metadate and links. This was a semiautomatic process, as I set the required filters [i.e., speech type, president name] and then the script saved the matching speeches. 

As mentioned in the introduction, the presidents I focused on were President Syngman Rhee and President Chung-hee Park. The speech type chosen was 성명/담화 or "(find good translation)". In this case, statements can be defined as (Define w/ citation).

The script for this process is in file _01_collect_index.py_. A section of the script can be found below.

        LIST_URL = "https://www.pa.go.kr/research/contents/speech/index.jsp"
        OUT = "speech_index.csv"
        FIELDS = ["artid", "catid", "number", "leader", "form", "type", "title", "date", "url"]
        
        
        def first_href(page):
            link = page.locator("a[href*='artid=']").first
            return link.get_attribute("href") if link.count() else None
        
        
        def read_rows(page):
            rows = []
            for tr in page.locator("tr:has(a[href*='artid='])").all():
                cells = [c.strip() for c in tr.locator("td").all_inner_texts()]
                if len(cells) < 6:
                    continue
                href = tr.locator("a[href*='artid=']").first.get_attribute("href")
                url = urljoin(page.url, href)
                q = parse_qs(urlparse(url).query)
                rows.append(
                    dict(
                        artid=q.get("artid", [""])[0],
                        catid=q.get("catid", [""])[0],
                        number=cells[0],
                        leader=cells[1],
                        form=cells[2],
                        type=cells[3],
                        title=cells[4],
                        date=cells[5],
                        url=url,
                    )
                )
            return rows        

After this process finished, I then utilized the script found in file  _02_fetch_texts.py_, which opened each of the links found in the previous step and saves the full speech text in the form of a JSON file. The script also collates all of the speeches into an untagged csv file. A section of the script can be found below.

        def value_after(cells, label):
    for i, c in enumerate(cells[:-1]):
        if c.strip() == label:
            return cells[i + 1].strip()
    return ""


        def parse_view_page(page):
            """Return dict(text, place, source), or None if this is not a speech page."""
            if page.get_by_text("목록보기").count() == 0:
                return None
            cells = page.locator("th, td").all_inner_texts()
            # The body is the longest cell that is not the header row.
            candidates = [c for c in cells if "연설일자" not in c and "연설장소" not in c]
            if not candidates:
                return None
            text = max(candidates, key=len).strip()
            if len(text) < 30:
                return None
            return dict(
                text=text,
                place=value_after(cells, "연설장소"),
                source=value_after(cells, "출처").replace("원문보기", "").strip(),
            )


## Preprocessing
Preprocessing was done with the script in file _03_tokenize_. This code had two main parts: cleaning the speeches and tokenizing them using kiwipiepy.

The cleaning process was done by removing all words except for **common and proper nouns**. The decision to focus on just nouns was made for ease of analysis with the Structural Topic Modeling code. Focusing on just nouns will allow me to more easily see what context communism was discussed in by each leader. Additionally, when organizing topics, by only looking at nouns, it will be easier to group similar concepts and subjects within a topic, rather than also having to account for commonly occurring adjectives and verbs. During the secondary analysis step of collocation, the potential influence of adjectives and verbs can be analyzed in conjunction with the nouns. 

Stop words, such as "것", "수", "등", "때", "바", etc., were removed in the preprocessing step. In addition, any Hanja glosses were also removed so only the Hangul speech is left in the speeches. An example of this removal is as follows: 공산당(共産黨) -> 공산당. 

Tokens that were one syllable were also dropped in the preprocessing step. The tokens would include pronouns such as '너', '나',, grammar particles such as '을/를', '은/는', '이/가', and other single-syllable tokens. 


        import re
        
        import pandas as pd
        from kiwipiepy import Kiwi

        KEEP_TAGS = {"NNG", "NNP"}  # common nouns and proper nouns
        MIN_LEN = 2  # drop one-syllable tokens 

        def clean(text):
            text = text.strip()
            # trailing source line, e.g. (『대통령이승만박사담화집』, 공보처, 1953)
            text = re.sub(r"\(『[^)]*\)\s*$", "", text)
            # Hanja glosses in parentheses, e.g. 공산당(共産黨) -> 공산당
            text = re.sub(r"\([\u4e00-\u9fff\u3400-\u4dbf\s·,]+\)", "", text)
            text = re.sub(r"[ \t]+", " ", text)
            return text.strip()


        def main():
            df = pd.read_csv("speeches_raw.csv", dtype=str).fillna("")
            kiwi = Kiwi()
            for w in USER_WORDS:
                kiwi.add_user_word(w, "NNG")

    df["text_clean"] = df["text"].map(clean)

    def tokenize(text):
        toks = [
            t.form
            for t in kiwi.tokenize(text)
            if t.tag in KEEP_TAGS and len(t.form) >= MIN_LEN and t.form not in STOPWORDS
        ]
        return " ".join(toks)

    df["tokens"] = df["text_clean"].map(tokenize)
    df["year"] = df["date"].str[:4].astype(int)

    keep = ["artid", "leader", "type", "title", "date", "year", "place", "source",
            "text_clean", "tokens"]
    df[keep].to_csv("speeches_tokenized.csv", index=False, encoding="utf-8-sig")

    n_tokens = df["tokens"].str.split().str.len()
    print(f"Saved {len(df)} speeches to speeches_tokenized.csv")
    print(df.groupby("leader").size().to_string())
    print(f"Tokens per speech: median {int(n_tokens.median())}, "
          f"min {n_tokens.min()}, max {n_tokens.max()}")


        if __name__ == "__main__":
            main()

## Methodology
Structural Topic Modeling (STM) and collocation were the two main methods utilized in this study. 


In the 








_Collocation_

The collocation process was done __________. 


A section of the script that determined the KWIC collocation window can be found below. The full code is in the _09_collocation_ file. 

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
