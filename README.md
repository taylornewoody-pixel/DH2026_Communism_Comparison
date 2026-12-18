# DH2026_Communism_Comparison
## Table of Contents

## Final Code Explanations [Codes that were not used in the final analysis have been italicized]
**01_collect_index.py**: collects the index of 성명/담화문 speeches from the Presidential Archives.

**02_fetch_texts.py**: downloads the full text of each speech.

**03_tokenize.py**: tokenizes the speeches with kiwipiepy (nouns only) and saves speeches_tokenized.csv.

**04_stm.R**: filters speeches by the 13 target words and fits the STM (prevalence = republic).

_05_show_examples.R: prints example speeches for each topic._

_06_wordclouds.R: makes word clouds for the whole corpus._

_07_wordclouds_by_republic.R: makes word clouds for R1, R3 and R4._

**08_readable_contrasts.R**: makes readable topic-contrast plots between republics.

**09_collocation.R**: runs KWIC and collocation statistics around the target words.

**10_contrast_plot_pvalues.R**: makes contrast plots with p-values.

**11_term_frequency_by_year.R**: counts the 13 target words by year and leader, as CSVs, a heatmap and line charts.

**12_speeches_and_terms_by_year.R**: counts speeches and terms per year and leader, with bar charts.

**13_topics_by_year.R**: plots average topic share by year (CSV, heatmap, line charts), with an optional smoothed trend block.



## Data 
The speeches for this study were taken from the Presidential Archives speech page of the Minister of Interior and Safety website. I utilized Claude Sonnet 5.5 to conduct web-scraping on this website to obtain the speeches and organize them into readable files. The following three steps were all conducted with Python version 3.14.

The first step of data collection was to collect the list of speech records, including the metadate and links. This was a semiautomatic process, as I set the required filters [i.e., speech type, president name] and then the script saved the matching speeches. 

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
Any speeches that fall outside of the 1948-1979 time period 
Any speeches made between 1960 and 1961 as they are in the Second Republic. 

Thus the data set was reduced to 2,958 terms across 322 speeches, with 177 from President Syngman Rhee and 145 from Park Chung-Hee. A table showing the reduction in speeches can be found below. 

<img width="875" height="340" alt="image" src="https://github.com/user-attachments/assets/3c24f6ce-ac5b-4358-bd71-21f85d2966f0" />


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
        
As a result of the script above and the value diagnostics, a k-value of 8 was chosen for this study. The image titled _searchK.png_ displayed the four diagnsotic values that determine the K-value. This image has been provided below. 

<img width="1600" height="1200" alt="searchK" src="https://github.com/user-attachments/assets/9a858d13-9007-429a-bf9d-3ed1e8e423c6" />

In this study, semantic coherence and residuals were considered the most for assigning the k-value. 
Semantic coherence measures how closely related mutual information in documents is and the more 
frequently probable words occur within a topic, the higher the semantic coherence score becomes22. In the image below, the semantic coherence score peaks at 8, which shows that the k-value would be the best suited for this dataset. Residuals show the difference between the observed word frequencies in a document and the frequencies predicted by fitted topic model. If the dispersion of the residuals is over 1  ( σ² = 1), this suggests that the number of topics is set too low. As shown in the image above, the lowest residual value is at 10 topics and the second lowest is at 8 topics but in the semantic coherence graph, the semantic coherence drops at 10 topics. Therefore, the k-value was set to 8 because it satisfies semantic coherence and partially satisfies residuals.  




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

### _Speeches and Terms per Year_
The following graph shows the final set of speeches for the analysis divided by year.  
<img width="2400" height="1000" alt="speeches_per_year" src="https://github.com/user-attachments/assets/ab62e870-73e4-4c29-9b01-3d1043e2cb73" />

As shown above, the years with the highest number of speeches were 1950 with 26 speeches, 1954 
with 24 speeches, 1956 with 21 speeches and 1971 with 19 speeches.


The heatmap below shows the appearance of target words separated by year. 

<img width="2400" height="1200" alt="term_heatmap_by_year" src="https://github.com/user-attachments/assets/39fa53bd-628f-4b07-a43a-94b837158883" />

In the heatmap above, each row is a target word and each column is a year. The number in each 
cell represents the raw count of the word in the corresponding year and a blank cell means that the word was used zero times in that year. The color in the cell shows the rate of target word use per 1,000 tokens. The darker red squares show that the word makes up more of the text in that year. In other words, the darker the square, the more often that term appeared in the speeches in that year.  
Below is a line chart that represents the same target words shown in the heatmap above, focusing 
on only those with meaningful results. Therefore, the words that had few or zero instances have been excluded. 

<img width="2400" height="1000" alt="term_lines_by_year" src="https://github.com/user-attachments/assets/08746197-3d77-447b-88f5-846da9df9454" />


### _Topics_
The 8 Topics generated in this study are presented in the table below, along with a topic title and the four most distinctive words that appear in each topic. 

<img width="840" height="516" alt="image" src="https://github.com/user-attachments/assets/ebb9b910-0572-4014-8859-dad03dd8300c" />

The two images below show the distribution of the topics across the years. The first graph is a heatmap, like the one displayed in the previous section. In this heatmap, however, the number in each box represents a percentage of the topic’s average share in each year’s speeches. The darker the blue in a square is, the larger share it has in the speeches in that year. 

<img width="2400" height="1000" alt="topic_heatmap_by_year" src="https://github.com/user-attachments/assets/c28a91ef-dcae-486c-a53b-9476c3b41cc1" />

As shown in the heatmap, the distribution of each topic varies greatly, with very few peaks overlapping. One note of interest is that none of the topics span across all three republics. This may be due to the difference in topics discussed among the republics, but this fact may skew the results. 

<img width="2200" height="2000" alt="topic_lines_by_year" src="https://github.com/user-attachments/assets/ec6b00f5-0de2-418c-a18b-58ff79850445" />

The topics here are represented with two types of circles, filled and empty, with filled representing a year with more than three speeches in the final set and empty representing a year with fewer than three speeches. This means that an open circle can represent a year where only one or two speeches were present, which can result in a point being skewed up or done more drastically than it would with a year with three or more speeches. This is likely the case in 1978, where the share circle spikes at 0.42 in Topic 3 and 0.44 in Topic 6. These results cannot be considered as a trend but other results with filled circles can be considered. 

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

### _First Republic (1948-1960)_
The most common topics in R1 were Topic 2 (Communism as an Asian Conquest) and Topic 5 (The People Against Factions and Subversive Elements). 

<img width="1440" height="1440" alt="Topic Prevalence R3 vs R1" src="https://github.com/user-attachments/assets/def43056-cc16-461e-a3e1-08b54153c7a9" />


<img width="1440" height="1440" alt="Topic Prevalence R4 vs R1" src="https://github.com/user-attachments/assets/3b91a551-9824-4468-ab47-cc4bb10d51a5" />


I also found the term frequency of the target words in each republic and have displayed those in graphs, beginning with the graph for R1. 

<img width="752" height="448" alt="image" src="https://github.com/user-attachments/assets/3e3a9777-7aa0-4ded-842a-6b9ea4f49cc0" />




The top collocations from the First Republic have been organized into the table below.

<img width="792" height="250" alt="image" src="https://github.com/user-attachments/assets/13a6c7fe-1c8e-4d0c-bdeb-92626d6248e9" />







### _Third Republic (1962-1972)_
The most common topics in R3 were Topic 3 (Economic Development Planning), Topic 4 (State Visits and Diplomatic Toasts), Topic 7 (Addresses to Soldiers and Reservists: National Mission), and Topic 8 (Campaign-style Talks on the Opposition and Development). 


<img width="1440" height="1440" alt="Topic Prevalence R3 vs R1" src="https://github.com/user-attachments/assets/acf7e5b7-786e-4cc9-80f2-e65bac20d692" />

<img width="1440" height="1440" alt="Topic Prevalence R4 vs R3" src="https://github.com/user-attachments/assets/d47a455c-ec50-4772-b8f0-e79b426dd2e8" />



Below is the graph displaying the term frequency of target words in R3. 

<img width="752" height="452" alt="image" src="https://github.com/user-attachments/assets/405df827-8ef3-479c-80bc-f09af5fa32dc" />


R3 had the highest term frequency of the three republics, with a total of 665 mentions of the target words, followed by R1 with 597 mentions and R4 with 523 mentions. 

The collocations from the Third Republic have been organized into the table below.  Collocates that are specific to each target word have been italicized. 

<img width="787" height="312" alt="image" src="https://github.com/user-attachments/assets/3967fe8a-195c-4c60-92be-39df8bffccfb" />





### _Fourth Republic (1973-1979)_
The most common topics in R4 were Topic 1 (Campus Unrest and Public Order Under Emergency), Topic 6 (Annual Review of Achievements and Welfare) and Topic 7 (Addresses to Soldiers and Reservists: National Mission). 


<img width="1440" height="1440" alt="Topic Prevalence R4 vs R1" src="https://github.com/user-attachments/assets/c6a2f5b8-8bbd-49cb-bc51-1d5f202b29fc" />

<img width="1440" height="1440" alt="Topic Prevalence R4 vs R3" src="https://github.com/user-attachments/assets/cd28ae25-5593-4b6b-b127-bfa83ede3c78" />


Below is the graph displaying the term frequency of target words in R4.

<img width="751" height="448" alt="image" src="https://github.com/user-attachments/assets/9c22550b-5002-4d7f-b55c-17b365acae50" />


The collocations from the Fourth Republic have been organized into the table below.  Collocates that are specific to each target word have been italicized. 

<img width="785" height="305" alt="Collocation from R4" src="https://github.com/user-attachments/assets/313bd8d2-b5fe-4471-9228-770197115626" />
