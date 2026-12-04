# DH2026_Communism_Comparison
## Table of Contents





## Data 
The data for this analysis was 



## Preprocessing
Preprocessing was done with the code in file _03_tokenize_. This code had two main parts: cleaning the speeches and tokenizing them using kiwipiepy.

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
