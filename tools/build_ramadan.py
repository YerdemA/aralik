"""Build assets/questions/ramadan.json, Ramazan's own daily sets.

Usage:  python tools/build_ramadan.py            approved files only
        python tools/build_ramadan.py --draft OUT  every file, for previews

Reads tools/curated/ramadan_week*.json: {"approved": bool, "questions":
[{day, text, answer, unit, kind, scale, source, fun_fact}]}, five questions a day.
The days must follow each other from 1, as the app picks the set by the day
of Ramazan. Each has its own slider scale, {"half": N} or {"factor": F} as in
scales.json; unlike in the bank a year has one too, always a half. They stay out of the bank, so no other mode asks them.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "questions" / "ramadan.json"
PER_DAY = 5
MAX_HALF, MAX_FACTOR = 1000, 20  # as QuestionScale in question.dart


def scale_of(path: Path, q: dict) -> dict:
    scale = q.get("scale", {})
    half, factor = scale.get("half"), scale.get("factor")
    good = len(scale) == 1 and (
        (isinstance(half, int) and 1 <= half <= MAX_HALF)
        or (factor is not None and 1 < factor <= MAX_FACTOR and q["kind"] == "magnitude")
    )
    if not good:
        sys.exit(f"{path.name}: bad scale: {q['text']}")
    return scale


def build(draft: bool) -> dict:
    days: dict[int, list[dict]] = {}
    bank = json.loads((ROOT / "assets/questions/questions.json").read_text(encoding="utf-8"))
    texts = {q["text"] for q in bank}
    for path in sorted((ROOT / "tools/curated").glob("ramadan_week*.json")):
        part = json.loads(path.read_text(encoding="utf-8"))
        if not (draft or part["approved"]):
            continue
        for q in part["questions"]:
            if q["text"] in texts:
                sys.exit(f"{path.name}: twice: {q['text']}")
            texts.add(q["text"])
            if q["kind"] not in ("magnitude", "year") or not q["source"].startswith("https://"):
                sys.exit(f"{path.name}: bad kind or source: {q['text']}")
            # "Kaçıncı …" asks for a place in a row: a bare number.
            bare = q["kind"] == "year" or "kaçıncı" in q["text"]
            if bare != (q["unit"] == ""):
                sys.exit(f"{path.name}: unit does not fit: {q['text']}")
            day = days.setdefault(q["day"], [])
            entry = {
                # The colon keeps the whole question in the answer history.
                "id": f"ram:{q['day']:02d}{len(day) + 1}",
                "text": q["text"],
                "answer": q["answer"],
                "unit": q["unit"],
                "kind": q["kind"],
                "category": "islam",
                "source": q["source"],
                "data_year": 2026,
            }
            if q["fun_fact"]:
                entry["fun_fact"] = q["fun_fact"]
            entry["scale"] = scale_of(path, q)
            day.append(entry)
    if sorted(days) != list(range(1, len(days) + 1)):
        sys.exit(f"days are not 1…n: {sorted(days)}")
    for day, questions in days.items():
        if len(questions) != PER_DAY:
            sys.exit(f"day {day} has {len(questions)} questions")
    return {"days": [days[d] for d in sorted(days)]}


if __name__ == "__main__":
    draft = len(sys.argv) == 3 and sys.argv[1] == "--draft"
    if len(sys.argv) > 1 and not draft:
        sys.exit(__doc__)
    out = Path(sys.argv[2]) if draft else OUT
    data = build(draft)
    out.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"{out}: {len(data['days'])} days")
