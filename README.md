# DH2026_Communism_Comparison
## Table of Contents





## Data 
The speeches for this study were taken from the Presidential Archives speech page of the Minister of Interior and Safety website. I utilized Claude to conduct web-scraping on this website to obtain the speeches and organize them into readable files. The following three steps were all conducted with Python version 3.14.

The first step of collecting these speeches was to collect the list of speech records, including the metadate and links. This was a semiautomatic process, as I set the required filters [i.e., speech type, president name] and then the script saved the matching speeches. 

The presidents I focused on were President Syngman Rhee and President Chung-hee Park. The speech type chosen was 성명/담화 or "statement/address".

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

The cleaning process was done by removing all words except for **common and proper nouns**. Stop words, such as "것", "수", "등", "때", "바", etc., were removed in the preprocessing step. In addition, any Hanja glosses were also removed so only the Hangul speech is left in the speeches. An example of this removal is as follows: 공산당(共産黨) -> 공산당. 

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


Additionally, speeches that do not contain at least one of the following target words were removed: 공산주의, 공산주의자, 공산당, 반공, 괴뢰, 북괴, 좌익, 우익, 빨갱이, 불순부자, 자유민주주의, 국가보안법 and 유신. Additionally, any speeches matching the following criteria were removed. :

Speeches containing less than 20 tokens or any rare terms (terms that appear in fewer than 5 speeches)
Any speeches that fall outside of the 1945-1979 time period 
Any speeches made between 1960 and 1961 as they are in the Second Republic. 

Thus the data set was reduced to 2,958 terms across 322 speeches, with 177 from President Syngman Rhee and 145 from Park Chung-Hee. A table showing the reduction in speeches can be found below in 

<img width="632" height="246" alt="image" src="https://github.com/user-attachments/assets/d4d0b87d-417c-4463-99bb-8414dd438eea" />


## Methodology
Structural Topic Modeling (STM) and collocation were the two main methods utilized in this study. Both the STM and collocation process were conducted using the programming language R version 4.4.2.

The script for determing the K-value can be found in the file _04_stm_ specific_ and a portion of the script can be found below.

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
        
As a result of the script above and the value diagnostics, a k-value of 8 was chosen for this study. The image titled _searchK.png_ displayed the four diagnsotic values that determine the K-value. This image has been provided below. In the image, the semantic coherence value peaks at 8, which shows that more probable words would frequently co-occur when there are 8 topics. 

<img width="1600" height="1200" alt="searchK" src="https://github.com/user-attachments/assets/9a858d13-9007-429a-bf9d-3ed1e8e423c6" />






_Collocation_

The collocation process was done  using KWIC (Key Word in Context) in a computer-assisted collocation task.  A window of two was chosen, meaning that the model displayed two words before and two words after the target word, showing five words in total. The collocation model also displayed the frequency of collocates coming before and after the target word, as well as displaying these words organized by  republic and by president.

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


## Results

### _Topics_
The 8 Topics generated in this study are presented in the table below, along with a topic title and the four most distinctive words that appear in each topic. 

<img width="742" height="422" alt="image" src="https://github.com/user-attachments/assets/1e78d968-0b8a-4d07-bdcc-5b887fb4f084" />

To find which topics had the most mentions of terms related to communism, specifically any of the target words used in the study, a script was written that counted total times any target word was mentioned, as well as how many times each target word was mentioned in speech within each topic. A section of this script has been displyed below.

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



A table showing the top three topics and their accompanying totals can be found below. 
<img width="695" height="415" alt="image" src="https://github.com/user-attachments/assets/c55fcef3-5f04-4a79-a9aa-db8f829c570c" />



### _Results by Republic_
Using the metadata from the Presidential Archives website, the computer- assisted STM model applied both the President, the year, and the Republic to each speech. This resulted in the First Republic (R1) having 177 speeches, the Third Republic (R3) having 110 speeches and the Fourth Republic (R4) having 35 speeches. This distribution can be seen in the graph below.

<img width="674" height="332" alt="image" src="https://github.com/user-attachments/assets/c2723c26-4cd0-4fee-9679-edc8f8333201" />

Something worth noting is that R4 had significantly fewer speeches than the prior two Republics, likely in part due to its shorter period. This was considered during the analysis and discussion section of this paper. 

In the coefficient plot below, the topic differences between each Republic are shown. A more in-depth analysis of these topic differences is provided in the section for each republic. 

<img width="1440" height="1440" alt="Full R Plot showing differences between all 3 Republics" src="https://github.com/user-attachments/assets/8ba30312-c7df-45e3-ab62-e09907f22847" />

The main thing to note is orange dots on the plot, as they indicate clear differences between topics in each republic. In this plot, the more positve a percentage point is, the more it appears in the Republic listed first in the pair. 

### _First Republic (1945-1960)_
The most common topics in R1 were Topic 2 (Communism as an Asian Conquest) and Topic 5 (The People Against Factions and Subversive Elements). 

<img width="1440" height="1440" alt="Topic Prevalence R4 vs R1" src="https://github.com/user-attachments/assets/be8f49ec-d7c8-42d2-a4b2-e7f4d2175149" />

<img width="1440" height="1440" alt="Topic Prevalence R3 vs R1" src="https://github.com/user-attachments/assets/def43056-cc16-461e-a3e1-08b54153c7a9" />
<img width="1440" height="1440" alt="Topic Prevalence R4 vs R1" src="https://github.com/user-attachments/assets/3b91a551-9824-4468-ab47-cc4bb10d51a5" />


I also found the term frequency of the target words in each republic and have displayed those in graphs, beginning with the graph for R1. 

<img width="752" height="448" alt="image" src="https://github.com/user-attachments/assets/3e3a9777-7aa0-4ded-842a-6b9ea4f49cc0" />




The top collocations from the First Republic have been organized into the table below.

<img width="917" height="341" alt="image" src="https://github.com/user-attachments/assets/af725af8-076c-4592-b403-c855fd464bae" />






### _Third Republic (1962-1972)_
The most common topics in R3 were Topic 3 (Economic Development Planning), Topic 4 (State Visits and Diplomatic Toasts), Topic 7 (Addresses to Soldiers and Reservists: National Mission), and Topic 8 (Campaign-style Talks on the Opposition and Development). 


<img width="1440" height="1440" alt="Topic Prevalence R3 vs R1" src="https://github.com/user-attachments/assets/acf7e5b7-786e-4cc9-80f2-e65bac20d692" />

<img width="1440" height="1440" alt="Topic Prevalence R4 vs R3" src="https://github.com/user-attachments/assets/d47a455c-ec50-4772-b8f0-e79b426dd2e8" />

<img width="1440" height="1440" alt="Topic Prevalence R4 vs R1" src="https://github.com/user-attachments/assets/55310136-3887-42c8-8ed6-c4f6fab8b0d1" />
<img width="1440" height="1440" alt="Topic Prevalence R4 vs R3" src="https://github.com/user-attachments/assets/3c48fd19-8ffd-4dad-a759-bf2e20393fc0" />


Below is the graph displaying the term frequency of target words in R3. 

<img width="752" height="448" alt="image" src="https://github.com/user-attachments/assets/de923997-fed7-4681-b5fe-53f071b661a7" />

R3 had the highest term frequency of the three republics, with a total of 665 mentions of the target words, followed by R1 with 597 mentions and R4 with 523 mentions. 

The collocations from the Third Republic have been organized into the table below.  Collocates that are specific to each target word have been italicized. 

<img width="660" height="317" alt="image" src="https://github.com/user-attachments/assets/914348d9-1130-4ebd-9e07-73f1a81f4828" />

The most common topics in R3 were Topic 2 (Communism as an Asian Conquest) and Topic 5 (The People Against Factions and Subversive Elements). 






### _Fourth Republic (1973-1979)_
The most common topics in R4 were Topic 1 (Campus Unrest and Public Order Under Emergency), Topic 6 (Annual Review of Achievements and Welfare) and Topic 7 (Addresses to Soldiers and Reservists: National Mission). 


<img width="1440" height="1440" alt="Topic Prevalence R4 vs R1" src="https://github.com/user-attachments/assets/c6a2f5b8-8bbd-49cb-bc51-1d5f202b29fc" />

<img width="1440" height="1440" alt="Topic Prevalence R4 vs R3" src="https://github.com/user-attachments/assets/cd28ae25-5593-4b6b-b127-bfa83ede3c78" />


Below is the graph displaying the term frequency of target words in R4.

<img width="751" height="448" alt="image" src="https://github.com/user-attachments/assets/9c22550b-5002-4d7f-b55c-17b365acae50" />


The collocations from the Fourth Republic have been organized into the table below.  Collocates that are specific to each target word have been italicized. 

<img width="696" height="337" alt="image" src="https://github.com/user-attachments/assets/4e20f5fe-74f0-4ab8-a6ce-8e1ea6604c32" />


