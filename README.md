# DH2026_Communism_Comparison
## Table of Contents





## Data 




## Preprocessing
### This step 
Step 3: clean the speeches and tokenize them with Kiwi.

Run:  python 03_tokenize.py
Input:  speeches_raw.csv (from step 2)
Output: speeches_tokenized.csv
        columns: artid, leader, type, title, date, year, place, source,
                 text_clean (for BERTopic), tokens (space-separated, for STM)

Install first:  pip install kiwipiepy pandas
"""
import re

import pandas as pd
from kiwipiepy import Kiwi

KEEP_TAGS = {"NNG", "NNP"}  # common nouns and proper nouns
MIN_LEN = 2  # drop one-syllable tokens (change to 1 to keep them)

# Terms Kiwi might split or miss. Edit freely - this is your research vocabulary.
USER_WORDS = [
    "공산주의", "공산주의자", "공산당", "반공", "괴뢰", "북괴", "좌익", "우익",
    "빨갱이", "불순분자", "자유민주주의", "국가보안법", "유신",
]
STOPWORDS = {"것", "수", "등", "때", "바", "점", "분", "중", "때문", "가지", "데", "곳"}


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

