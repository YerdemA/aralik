"""Check tools/curated/selection.txt against Wikipedia and append it to the bank.

Usage:  python tools/import_curated.py [--reviewed] [--dry-run] [--report PATH]

Selection line: difficulty|answer|unit|lang:Article|keywords|question text.
Keywords (comma-separated, case-insensitive, all required) say what the
number is about: "hours,sleep" for "Bir koala günde kaç saat uyur?". The
answer counts as found only in a sentence that also contains every keyword,
so a "20" in a list of subspecies no longer passes for twenty hours of sleep
(2026-11-06: 16 of 34 animal candidates matched like that). Older lines
without keywords are only accepted if already in the bank.

The tool does not decide alone. It prints the evidence sentence of every new
question, flagged when the number is part of a range ("25–30 years"); a
person reads them, fixes or removes wrong lines in
selection.txt, and only then writes with --reviewed. Without --reviewed
nothing is written. --report writes the evidence of every question.

Dropped automatically: article not found, no keywords, answer not in a
sentence with the keywords, the same Wikidata item already asked in the bank
with that kind and unit, and repeats of an article + kind + unit
(validate_questions.py forbids them).

The bank stays append-only. Fetched articles are cached in tools/raw/wikipedia/
(git-ignored); only the numbers are used, no text is copied.
"""

from __future__ import annotations

import argparse
import json
import random
import re
import sys
import time
import urllib.parse
import urllib.request
from collections import Counter
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SELECTION = ROOT / "tools" / "curated" / "selection.txt"
BANK = ROOT / "assets" / "questions" / "questions.json"
CACHE = ROOT / "tools" / "raw" / "wikipedia"
USER_AGENT = "KabacaContentCheck/1.0 (https://github.com/YerdemA/aralik)"
LEAD_CHARS = 1500
SEED = 20261102


def parse_selection(path: Path = SELECTION) -> list[dict]:
    rows: list[dict] = []
    dataset = category = None
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        if line.startswith("#"):
            header = re.fullmatch(r"#\s*(\w+)\|(\S+)", line)
            if header:
                dataset, category = header.groups()
            continue
        parts = line.split("|")
        if len(parts) == 6:
            difficulty, answer, unit, article, keywords, text = parts
        elif len(parts) == 5:  # older lines, before keywords (2026-11-06)
            difficulty, answer, unit, article, text = parts
            keywords = ""
        else:
            sys.exit(f"HATA: satır biçimi bozuk: {line}")
        lang, title = article.split(":", 1)
        rows.append(
            {
                "text": text,
                "answer": float(answer) if "." in answer else int(answer),
                "unit": unit,
                "kind": "magnitude" if unit else "year",
                "category": category,
                "difficulty": int(difficulty),
                "dataset": dataset,
                "lang": lang,
                "title": title,
                "keywords": [k.strip().casefold() for k in keywords.split(",") if k.strip()],
            }
        )
    return rows


def fetch(lang: str, title: str) -> dict | None:
    """{title, text, qid} of an article, following redirects; None if missing."""
    path = CACHE / lang / (re.sub(r'[\\/:*?"<>|]', "_", title) + ".json")
    if path.exists():
        return json.loads(path.read_text(encoding="utf-8")) or None
    query = urllib.parse.urlencode(
        {
            "action": "query",
            "format": "json",
            "prop": "extracts|pageprops",
            "explaintext": 1,
            "redirects": 1,
            "titles": title,
        }
    )
    request = urllib.request.Request(
        f"https://{lang}.wikipedia.org/w/api.php?{query}", headers={"User-Agent": USER_AGENT}
    )
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                pages = json.load(response)["query"]["pages"]
            break
        except OSError:
            time.sleep(3 * (attempt + 1))
    else:
        sys.exit(f"HATA: indirilemedi: {lang}:{title}")
    page = next(iter(pages.values()))
    result = None
    if "missing" not in page and page.get("extract"):
        result = {
            "title": page["title"],
            "text": page["extract"],
            "qid": page.get("pageprops", {}).get("wikibase_item"),
        }
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(result or {}, ensure_ascii=False), encoding="utf-8")
    time.sleep(0.1)
    return result


def number_pattern(answer: int | float) -> re.Pattern:
    """The answer as written in an article: 1280, 1,280, 1.280, 1 280, 43,3."""
    whole, _, fraction = str(answer).partition(".")
    if len(whole) > 3:
        groups = re.findall(r"\d{1,3}(?=(?:\d{3})*$)", whole)
        whole = "(?:" + whole + "|" + r"[,.\s ]".join(groups) + ")"
    tail = rf"[.,]{fraction}" if fraction else r"(?![.,]?\d)"
    # Leading zeros: plate codes are written "01", "06" (2026-12-08).
    return re.compile(rf"(?<![\d.,])0*{whole}{tail}")


def find_evidence(text: str, answer: int | float) -> tuple[str, str] | None:
    """(where, sentence) of the first mention of the answer (older lines)."""
    match = number_pattern(answer).search(text)
    if not match:
        return None
    start = max(text.rfind(". ", 0, match.start()) + 2, match.start() - 110)
    end = min(match.end() + 70, len(text))
    sentence = " ".join(text[start:end].split())
    return ("giriş" if match.start() < LEAD_CHARS else "gövde", sentence)


# A sentence ends at . ! ? followed by space and a capital or digit, or at a
# line break; "3.05 m" and "c. 26 mi" stay in one sentence.
SENTENCE_END = re.compile(r"(?<=[.!?])\s+(?=[A-ZÇĞİÖŞÜ0-9\"“(])|\n+")
# The number next to a dash or "to"/"ile": "25–30", "2 to 3", "35 ila 40".
RANGE_AFTER = re.compile(r"^\s*(?:[–—-]|to\b|and\b|ila\b|ile\b)\s*[\d.,]+")
RANGE_BEFORE = re.compile(r"[\d.,]+\s*(?:[–—-]|to|and|ila|ile)\s*$")


def sentences(text: str) -> list[tuple[int, str]]:
    """(start offset, sentence) pairs."""
    out, start = [], 0
    for m in SENTENCE_END.finditer(text):
        out.append((start, text[start : m.start()]))
        start = m.end()
    out.append((start, text[start:]))
    return out


def find_keyed_evidence(
    text: str, answer: int | float, keywords: list[str]
) -> tuple[str, str, list[str]] | None:
    """(where, sentence, flags) of the first sentence that has the answer and
    every keyword. Flags: "ARALIK" when the number is one end of a range."""
    pattern = number_pattern(answer)
    for offset, sentence in sentences(text):
        folded = sentence.casefold()
        if not all(k in folded for k in keywords):
            continue
        match = pattern.search(sentence)
        if not match:
            continue
        flags = []
        if RANGE_AFTER.match(sentence[match.end() :]) or RANGE_BEFORE.search(sentence[: match.start()]):
            flags.append("ARALIK")
        where = "giriş" if offset + match.start() < LEAD_CHARS else "gövde"
        return where, " ".join(sentence.split()), flags
    return None


def source_url(lang: str, title: str) -> str:
    quoted = urllib.parse.quote(title.replace(" ", "_"), safe="_(),'!-.~")
    return f"https://{lang}.wikipedia.org/wiki/{quoted}"


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="bankaya yazma")
    parser.add_argument(
        "--reviewed",
        action="store_true",
        help="yeni soruların kanıt cümleleri bir insan tarafından okundu; bankaya yaz",
    )
    parser.add_argument("--report", type=Path, help="kanıt cümlelerini bu dosyaya yaz")
    parser.add_argument("--selection", type=Path, default=SELECTION, help="seçim dosyası (deneme için)")
    args = parser.parse_args(argv)

    bank = json.loads(BANK.read_text(encoding="utf-8"))
    bank_keys = {(q["source"], q["kind"], q["unit"]) for q in bank}
    bank_texts = {" ".join(q["text"].casefold().split()) for q in bank}
    wikidata_keys = {
        (q["source"].rsplit("/", 1)[-1], q["kind"], q["unit"])
        for q in bank
        if "wikidata.org" in q["source"]
    }

    rows = parse_selection(args.selection)
    dropped: list[str] = []
    accepted: list[dict] = []
    seen: set[tuple[str, str, str]] = set()
    report: list[str] = []
    to_read: list[str] = []
    for row in rows:
        page = fetch(row["lang"], row["title"])
        label = f"{row['text']} = {row['answer']} [{row['lang']}:{row['title']}]"
        if page is None:
            dropped.append(f"MADDE YOK: {label}")
            continue
        source = source_url(row["lang"], page["title"])
        key = (source, row["kind"], row["unit"])
        if key in bank_keys and key not in seen:  # imported earlier
            seen.add(key)
            old = (
                find_keyed_evidence(page["text"], row["answer"], row["keywords"])
                if row["keywords"]
                else find_evidence(page["text"], row["answer"])
            )
            if old:
                report.append(f"{old[0]}|{row['answer']}|{row['text']}|{old[1]}")
            continue
        if key in seen:
            dropped.append(f"AYNI MADDE: {label}")
            continue
        if not row["keywords"]:
            dropped.append(f"ANAHTAR KELİME YOK: {label}")
            continue
        evidence = find_keyed_evidence(page["text"], row["answer"], row["keywords"])
        if evidence is None:
            dropped.append(f"KANIT YOK ({', '.join(row['keywords'])}): {label}")
            continue
        if (page["qid"], row["kind"], row["unit"]) in wikidata_keys:
            dropped.append(f"BANKADA VAR ({page['qid']}): {label}")
            continue
        seen.add(key)
        report.append(f"{evidence[0]}|{row['answer']}|{row['text']}|{evidence[1]}")
        if " ".join(row["text"].casefold().split()) in bank_texts:
            dropped.append(f"AYNI METİN: {label}")
            continue
        flags = evidence[2]
        to_read.append(f"{label}{'  ⚠ ' + ', '.join(flags) if flags else ''}\n      {evidence[1]}")
        accepted.append(
            {
                "text": row["text"],
                "answer": row["answer"],
                "unit": row["unit"],
                "kind": row["kind"],
                "category": row["category"],
                "source": source,
                "data_year": date.today().year,
                "fun_fact": None,
                "difficulty": row["difficulty"],
                "dataset": row["dataset"],
            }
        )

    for line in dropped:
        print(f"  - {line}")
    print(f"{len(rows)} seçili, {len(accepted)} yeni, {len(dropped)} düşürüldü.")
    print("Yeni, kategori:", dict(Counter(q["category"] for q in accepted)))
    print("Yeni, zorluk:", dict(sorted(Counter(q["difficulty"] for q in accepted).items())))
    if args.report:
        args.report.write_text("\n".join(report) + "\n", encoding="utf-8")
    if accepted:
        print("\nYeni soruların kanıtları (sayı gerçekten sorulan şey mi? aralık mı?):")
        for item in to_read:
            print(f"  * {item}")
    if args.dry_run or not accepted:
        return 0
    if not args.reviewed:
        print(
            "\nYazılmadı. Kanıt cümlelerini okuyun, yanlışları selection.txt içinde "
            "düzeltin ya da silin, sonra --reviewed ile tekrar çalıştırın."
        )
        return 1

    # Like build_questions.py: the order is no ranking.
    random.Random(f"{SEED}:{len(bank)}").shuffle(accepted)
    next_number = max(int(q["id"][1:]) for q in bank) + 1
    new = [{"id": f"q{next_number + i:04d}", **q} for i, q in enumerate(accepted)]
    BANK.write_text(json.dumps(bank + new, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"Yazıldı: {BANK.relative_to(ROOT)} ({len(bank)} + {len(new)} soru)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
