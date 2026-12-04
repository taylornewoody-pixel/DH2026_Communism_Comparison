"""
Step 1: collect the list of speech records (metadata + links) from the
Presidential Archives speech page.

Semi-automatic: YOU set the filters in the browser window that opens
(유형 = 성명/담화문, 대통령 = 이승만 or 박정희, 100건 per page, then press 검색).
The script then reads every result page and saves the rows.

Run:  python 01_collect_index.py
Output: speech_index.csv
"""
import csv
import os
import re
import time
from urllib.parse import parse_qs, urljoin, urlparse

from playwright.sync_api import sync_playwright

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


def wait_for_change(page, before, seconds=15):
    for _ in range(int(seconds / 0.5)):
        time.sleep(0.5)
        if first_href(page) != before:
            return True
    return False


def go_to_page(page, n):
    """Click page number n; if it is not visible, use the 'next group' arrow."""
    before = first_href(page)
    link = page.locator("a").filter(has_text=re.compile(rf"^\s*{n}\s*$"))
    if link.count() > 0:
        link.first.click()
    else:
        nxt = page.locator("a:has(img[alt*='다음페이지'])")
        if nxt.count() == 0:
            return False
        nxt.first.click()
    return wait_for_change(page, before)


def load_existing():
    if not os.path.exists(OUT):
        return {}
    with open(OUT, encoding="utf-8-sig", newline="") as f:
        return {r["artid"]: r for r in csv.DictReader(f)}


def save(seen):
    with open(OUT, "w", encoding="utf-8-sig", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(seen.values())


def main():
    seen = load_existing()
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=False)
        page = browser.new_page()
        page.goto(LIST_URL)
        while True:
            cmd = input(
                "\nIn the browser: set 유형=성명/담화문, 대통령=(one president), "
                "100건, then click 검색.\nPress Enter here to collect "
                "(or type q + Enter to finish): "
            )
            if cmd.strip().lower() == "q":
                break
            m = re.search(r"총\s*([\d,]+)\s*건", page.inner_text("body"))
            total = int(m.group(1).replace(",", "")) if m else None
            collected, n = 0, 1
            while True:
                for row in read_rows(page):
                    seen[row["artid"]] = row
                    collected += 1
                print(f"  page {n}: {collected} rows so far")
                if not go_to_page(page, n + 1):
                    break
                n += 1
            print(f"Collected {collected} rows; the site says {total} in total.")
            save(seen)
        browser.close()
    save(seen)
    print(f"\nSaved {len(seen)} records to {OUT}")


if __name__ == "__main__":
    main()

    