"""
Step 2: download the full text of every speech listed in speech_index.csv.

Run:  python 02_fetch_texts.py
Input:  speech_index.csv (from step 1)
Output: texts/<artid>.json  (one file per speech), then speeches_raw.csv

Safe to stop and re-run: speeches already downloaded are skipped.
Be polite to the archive's server: keep DELAY at 1.5 seconds or more.
"""
import json
import os
import time

import pandas as pd
from playwright.sync_api import sync_playwright

LIST_URL = "https://www.pa.go.kr/research/contents/speech/index.jsp"
INDEX = "speech_index.csv"
TEXT_DIR = "texts"
DELAY = 1.5
MAX_CONSECUTIVE_FAILS = 5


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


def main():
    os.makedirs(TEXT_DIR, exist_ok=True)
    idx = pd.read_csv(INDEX, dtype=str).fillna("")
    # c_pa02062 = text records (audio/video use other category codes)
    idx = idx[idx["catid"] == "c_pa02062"].drop_duplicates("artid")
    print(f"{len(idx)} speeches in the index")

    fails = 0
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page()
        page.goto(LIST_URL)  # start a normal browsing session first
        for i, (_, r) in enumerate(idx.iterrows(), 1):
            path = os.path.join(TEXT_DIR, f"{r['artid']}.json")
            if os.path.exists(path):
                continue
            page.goto(r["url"], referer=LIST_URL, wait_until="domcontentloaded")
            time.sleep(DELAY)
            result = parse_view_page(page)
            if result is None:
                fails += 1
                print(f"  could not read {r['artid']} ({r['title'][:30]})")
                if fails >= MAX_CONSECUTIVE_FAILS:
                    print("Too many failures in a row - stopping. Tell me what you see.")
                    break
                continue
            fails = 0
            result["artid"] = r["artid"]
            with open(path, "w", encoding="utf-8") as f:
                json.dump(result, f, ensure_ascii=False)
            if i % 25 == 0:
                print(f"  {i}/{len(idx)}")
        browser.close()

    # Combine index + texts into one table
    rows = []
    for _, r in idx.iterrows():
        path = os.path.join(TEXT_DIR, f"{r['artid']}.json")
        if not os.path.exists(path):
            continue
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
        rows.append({**r.to_dict(), "place": d["place"], "source": d["source"], "text": d["text"]})
    pd.DataFrame(rows).to_csv("speeches_raw.csv", index=False, encoding="utf-8-sig")
    print(f"Saved {len(rows)} speeches to speeches_raw.csv")


if __name__ == "__main__":
    main()
