"""Questions whose answer is computed from facts the bank already has.

Usage:  python tools/import_computed.py [--dry-run] [--report PATH]

Three families (2026-12-25), so that variety no longer depends on finding
new facts one by one:

* distance_tr / distance_world: great-circle distance of two cities, from
  the coordinates in assets/data/places.json. The app makes the same
  questions on the device in free play; these are in the bank so that duels
  and tournaments, which only draw from the bank, have some too.
* gap_modern / gap_history: years between two events, from two year
  questions of the bank.
* ratio_area / ratio_population: how many times one country is another, from
  two country questions of the bank.

No answer is typed in: the lists below only name which pairs to ask, picked
by hand so that both sides are well known. The fun fact shows the two values
behind the answer. The source holds both sources, "https://…, https://…".

Rules, checked on every run:
* A gap is at least MIN_GAP years. It counts as modern when the older event
  is from MODERN_FROM or later (narrower slider, tools/scales.json).
* A ratio is between MIN_RATIO and MAX_RATIO and is rounded to a whole
  number from 10 up, to one decimal below. The slider takes whole numbers.
* Population figures compared are at most MAX_YEAR_SPREAD years apart.
* A withdrawn (retired) question cannot be used.

When adding pairs, leave out facts whose own question comes up in the daily
sets of the next 60 days, unless everyone knows them (1453): the fun fact
would give the answer away.

The bank stays append-only: pairs already in it are skipped.
"""

from __future__ import annotations

import argparse
import json
import math
import random
import re
import sys
from collections import Counter
from datetime import date
from pathlib import Path

from rounding import half_up, turkish_decimal

ROOT = Path(__file__).resolve().parent.parent
BANK = ROOT / "assets" / "questions" / "questions.json"
PLACES = ROOT / "assets" / "data" / "places.json"
SEED = 20261225

MIN_GAP = 20
MODERN_FROM = 1800
MIN_RATIO, MAX_RATIO = 3, 100
MAX_YEAR_SPREAD = 2
EARTH_RADIUS_KM = 6371.0088  # lib/core/geo.dart

# --- Distances: difficulty, city, city -------------------------------------

DISTANCES_TR = """
1|İstanbul|Ankara
1|İstanbul|İzmir
1|Ankara|İzmir
1|Ankara|Antalya
1|İstanbul|Antalya
1|Ankara|Konya
1|İstanbul|Bursa
1|İstanbul|Trabzon
1|İzmir|Antalya
1|Ankara|Adana
2|İzmir|Van
2|Edirne|Kars
2|İstanbul|Van
2|İstanbul|Gaziantep
2|Ankara|Erzurum
2|Ankara|Diyarbakır
2|Sinop|Antakya
2|Samsun|Mersin
2|İzmir|Trabzon
2|Antalya|Trabzon
2|Çanakkale|Iğdır
2|Bursa|Kayseri
2|Konya|Şanlıurfa
2|Muğla|Artvin
2|Eskişehir|Sivas
"""

DISTANCES_WORLD = """
1|İstanbul|Londra
1|İstanbul|Paris
1|İstanbul|Berlin
1|Ankara|Moskova
1|İstanbul|Atina
1|Londra|Paris
1|İstanbul|Roma
2|İstanbul|Tokyo
2|İstanbul|Washington
2|Ankara|Bakü
2|Ankara|Tahran
2|İstanbul|Madrid
2|İstanbul|Kahire
2|Ankara|Pekin
2|İzmir|Amsterdam
2|Trabzon|Tiflis
2|Antalya|Stockholm
2|Gaziantep|Bağdat
2|İstanbul|Viyana
2|Ankara|Riyad
2|İstanbul|Singapur
2|Londra|Washington
2|Paris|Roma
2|Berlin|Moskova
2|Londra|Tokyo
2|Madrid|Moskova
2|Atina|Kahire
2|Pekin|Tokyo
2|Paris|Berlin
2|Lizbon|Moskova
2|Roma|Londra
2|Kahire|Tahran
3|Tokyo|Cakarta
3|Bangkok|Pekin
3|Washington|Moskova
"""

# --- Events: key | question id | noun phrase | fact ------------------------
# The phrase ends in a possessive vowel; code adds "…nden" / "…ne". A final
# apostrophe marks a proper name ("Muharebesi'nden").

EVENTS = """
istanbul|q0715|İstanbul'un fethi|İstanbul'un fethi
malazgirt|q0860|Malazgirt Meydan Muharebesi'|Malazgirt
ankara_m|q0273|Ankara Muharebesi'|Ankara Muharebesi
viyana|q0203|II. Viyana Kuşatması'|II. Viyana Kuşatması
ihtilal|q0557|Fransız İhtilali'nin başlaması|Fransız İhtilali
newton|q1987|Newton'un Principia'yı yayımlaması|Principia
galileo|q2030|Galileo'nun Jüpiter'in uydularını keşfi|Galileo'nun keşfi
darwin|q1990|Darwin'in Türlerin Kökeni'ni yayımlaması|Türlerin Kökeni
eyfel|q0057|Eyfel Kulesi'nin açılışı|Eyfel Kulesi
metro|q4070|Londra Metrosu'nun açılışı|Londra Metrosu
tunel|q4067|İstanbul'daki Tünel'in hizmete girmesi|Tünel
telefon|q2166|Graham Bell'in telefon için patent başvurusu|Telefonun patent başvurusu
ampul|q4100|Edison'un ampul için patent başvurusu|Ampulün patent başvurusu
ucus|q0624|Wright kardeşlerin ilk motorlu uçuşu|İlk motorlu uçuş
titanic|q0505|Titanic'in batışı|Titanic'in batışı
titanik|q2207|James Cameron'ın Titanik filminin vizyona girmesi|Titanik filmi
dunya1|q0982|I. Dünya Savaşı'nın başlaması|I. Dünya Savaşı
dunya2|q0790|II. Dünya Savaşı'nın başlaması|II. Dünya Savaşı
canakkale|q0813|Çanakkale Deniz Zaferi'|Çanakkale Deniz Zaferi
tbmm|q0984|TBMM'nin açılışı|TBMM'nin açılışı
cumhuriyet|+|Cumhuriyet'in ilanı|Cumhuriyet'in ilanı
ataturk|q0682|Atatürk'ün vefatı|Atatürk'ün vefatı
ay|q0623|Ay'a ilk kez ayak basılması|Ay'a ilk ayak basış
gagarin|q2025|Gagarin'in uzaya çıkışı|Gagarin'in uçuşu
sputnik|q0653|Sputnik 1'in fırlatılışı|Sputnik 1
gezeravci|q0840|Alper Gezeravcı'nın uzaya gidişi|Gezeravcı'nın uçuşu
hubble|q2034|Hubble Uzay Teleskobu'nun fırlatılışı|Hubble
webb|q0590|James Webb Uzay Teleskobu'nun fırlatılışı|James Webb
duvar|q0862|Berlin Duvarı'nın yıkılışı|Berlin Duvarı'nın yıkılışı
sscb_k|q0620|Sovyetler Birliği'nin kuruluşu|Sovyetler Birliği'nin kuruluşu
sscb_d|q0687|dağılması|Sovyetler Birliği'nin dağılması
cernobil|q0925|Çernobil kazası|Çernobil kazası
dolly|q1976|koyun Dolly'nin doğumu|Dolly'nin doğumu
dna|q1966|DNA'nın çift sarmal yapısının açıklanması|DNA'nın yapısı
penisilin|q4074|penisilinin keşfi|Penisilinin keşfi
modelt|q4091|Ford Model T'nin piyasaya çıkması|Ford Model T
devrim|q0786|ilk yerli otomobil Devrim'in üretilmesi|Devrim
microsoft|q2116|Microsoft'un kuruluşu|Microsoft
apple|q2100|Apple'ın kuruluşu|Apple
iphone|q0807|ilk iPhone'un tanıtılması|İlk iPhone
google|q2108|Google'ın kuruluşu|Google
facebook|q0504|Facebook'un kuruluşu|Facebook
besiktas|q0362|Beşiktaş'ın kuruluşu|Beşiktaş
galatasaray|q0252|Galatasaray'ın kuruluşu|Galatasaray
fenerbahce|q0367|Fenerbahçe'nin kuruluşu|Fenerbahçe
trabzonspor|q0123|Trabzonspor'un kuruluşu|Trabzonspor
uefa|q2137|UEFA Kupası'nı kazanması|UEFA Kupası
dkupa1|q2143|ilk FIFA Dünya Kupası'|İlk Dünya Kupası
dkupa3|q2150|Türkiye'nin Dünya Kupası'nda üçüncü olması|Türkiye'nin üçüncülüğü
olimpiyat|q2145|ilk modern Olimpiyat Oyunları'|İlk modern Olimpiyatlar
kopru1|q0070|İstanbul'daki ilk Boğaz köprüsünün açılışı|İlk köprü
kopru3|q4086|Yavuz Sultan Selim Köprüsü'nün açılışı|Yavuz Sultan Selim Köprüsü
marmaray|q2136|Marmaray'ın açılışı|Marmaray
starwars|q2078|ilk Star Wars filminin vizyona girmesi|İlk Star Wars
jurassic|q2203|Jurassic Park filminin vizyona girmesi|Jurassic Park
matrix|q2204|Matrix filminin vizyona girmesi|Matrix
potter|q2069|ilk Harry Potter kitabının yayımlanması|İlk Harry Potter
panama|q4051|Panama Kanalı'nın açılışı|Panama Kanalı
suveys|q0883|Süveyş Kanalı'nın açılışı|Süveyş Kanalı
mans|q4101|Manş Tüneli'nin açılışı|Manş Tüneli
thy|q0178|Türk Hava Yolları'nın kuruluşu|Türk Hava Yolları
havalimani|q4037|İstanbul Havalimanı'nın açılışı|İstanbul Havalimanı
nato|q0711|NATO'nun kuruluşu|NATO
monalisa|q0476|Mona Lisa'nın yapımına başlanması|Mona Lisa
dolmabahce|q4028|Dolmabahçe Sarayı'nın tamamlanması|Dolmabahçe Sarayı
galata|q4084|Galata Kulesi'nin yapılışı|Galata Kulesi
hicret|q0783|Hicret'in gerçekleşmesi|Hicret
"""

# Events the bank has no year question for: key → (year, source).
EXTRA_EVENTS = {
    "cumhuriyet": (1923, "https://tr.wikipedia.org/wiki/T%C3%BCrkiye%27de_cumhuriyetin_ilan%C4%B1"),
}

# difficulty | earlier event | later event
GAPS = """
2|istanbul|cumhuriyet
2|malazgirt|istanbul
2|malazgirt|cumhuriyet
2|istanbul|viyana
3|malazgirt|ankara_m
2|ankara_m|istanbul
2|istanbul|ihtilal
2|hicret|istanbul
3|galata|eyfel
2|dolmabahce|cumhuriyet
3|viyana|dunya1
2|ihtilal|cumhuriyet
3|monalisa|eyfel
3|galileo|hubble
3|newton|darwin
2|ihtilal|sscb_k
1|titanic|ay
1|titanic|titanik
2|titanic|dunya2
1|ucus|ay
2|ucus|gagarin
2|telefon|iphone
2|ampul|iphone
2|metro|marmaray
2|tunel|marmaray
2|suveys|panama
2|panama|mans
2|eyfel|ay
2|eyfel|dunya2
1|dunya1|dunya2
1|canakkale|ataturk
2|tbmm|kopru1
2|cumhuriyet|kopru1
1|cumhuriyet|ay
2|ataturk|kopru1
1|dunya2|ay
1|dunya2|duvar
2|nato|duvar
1|sscb_k|sscb_d
2|sputnik|webb
2|gagarin|gezeravci
1|ay|gezeravci
2|hubble|webb
2|ay|iphone
2|dna|dolly
2|penisilin|dna
2|cernobil|havalimani
2|modelt|devrim
2|apple|iphone
2|microsoft|facebook
2|thy|havalimani
1|kopru1|kopru3
2|fenerbahce|trabzonspor
2|besiktas|cumhuriyet
1|galatasaray|uefa
1|dkupa1|dkupa3
2|olimpiyat|dkupa1
2|starwars|matrix
2|starwars|potter
2|jurassic|marmaray
2|cumhuriyet|dkupa3
2|telefon|facebook
2|kopru1|marmaray
2|besiktas|trabzonspor
2|ihtilal|dunya1
3|monalisa|titanic
2|darwin|dna
2|sputnik|hubble
2|google|webb
2|olimpiyat|dkupa3
3|galata|dolmabahce
2|istanbul|titanic
2|starwars|titanik
"""

# --- Ratios: difficulty | bigger | smaller (names as in the bank) ----------

RATIOS_AREA = """
1|Rusya|Türkiye
1|Amerika Birleşik Devletleri|Türkiye
2|Çin Halk Cumhuriyeti|Türkiye
2|Kanada|Türkiye
2|Cezayir|Türkiye
2|Türkiye|Yunanistan
2|Türkiye|Belçika
2|Türkiye|Portekiz
2|Türkiye|Ermenistan
2|Türkiye|Birleşik Krallık
2|Türkiye|Güney Kore
2|Fransa|Belçika
2|Rusya|Almanya
2|Rusya|Fransa
2|Amerika Birleşik Devletleri|Almanya
2|Amerika Birleşik Devletleri|Meksika
2|Amerika Birleşik Devletleri|Birleşik Krallık
3|Çin Halk Cumhuriyeti|Vietnam
3|Kanada|Norveç
3|Meksika|Küba
2|İran|Yunanistan
3|Nijerya|Portekiz
3|Venezuela|Küba
3|İsveç|Belçika
2|Çin Halk Cumhuriyeti|Tayland
"""
RATIOS_POPULATION = """
2|Çin Halk Cumhuriyeti|Türkiye
1|Amerika Birleşik Devletleri|Türkiye
2|Türkiye|Bulgaristan
2|Türkiye|Gürcistan
2|Türkiye|İsviçre
2|Türkiye|Arnavutluk
2|Almanya|İsviçre
2|Çin Halk Cumhuriyeti|Rusya
2|Çin Halk Cumhuriyeti|Japonya
2|Amerika Birleşik Devletleri|Fransa
2|Amerika Birleşik Devletleri|Almanya
2|Japonya|Avustralya
3|Rusya|Avustralya
2|Endonezya|Portekiz
2|Pakistan|Afganistan
2|Fransa|İsveç
2|Almanya|Çekya
3|Rusya|Finlandiya
2|Almanya|Finlandiya
3|Brezilya|Venezuela
2|Mısır|Lübnan
3|İran|Birleşik Arap Emirlikleri
2|İtalya|Arnavutluk
"""


def rows(block: str) -> list[list[str]]:
    return [line.split("|") for line in block.strip().splitlines()]


def capitalized(text: str) -> str:
    """Upper-cases the first letter the Turkish way (i → İ)."""
    return ("İ" if text[0] == "i" else text[0].upper()) + text[1:]


def suffixed(phrase: str, front: str, back: str) -> str:
    """[phrase] with a case ending: [front] after e/i/ö/ü, [back] after
    a/ı/o/u in the last syllable. Every phrase ends in a vowel."""
    if phrase.rstrip("'")[-1] not in "aıoueiöü":
        sys.exit(f"HATA: olay sesli harfle bitmeli: {phrase}")
    return phrase + (front if phrase.rstrip("'")[-1] in "eiöü" else back)


# Shorter than in the bank: a duel leaves 15 seconds to read and answer.
SHORT_NAMES = {"Amerika Birleşik Devletleri": "ABD", "Çin Halk Cumhuriyeti": "Çin"}


def genitive(name: str) -> str:
    if name == "ABD":
        return "ABD'nin"
    vowel = [c for c in name.casefold().replace("i̇", "i") if c in "aıoueiöü"][-1]
    ending = {"a": "ın", "ı": "ın", "o": "un", "u": "un", "e": "in", "i": "in", "ö": "ün", "ü": "ün"}[vowel]
    return f"{name}'{'n' if name[-1] in 'aıoueiöü' else ''}{ending}"


def distance_questions() -> list[dict]:
    data = json.loads(PLACES.read_text(encoding="utf-8"))
    places = {p["name"]: p for p in [*data["world"], *data["tr"]]}  # Ankara: the province row
    result = []
    for block, dataset, category in (
        (DISTANCES_TR, "distance_tr", "türkiye"),
        (DISTANCES_WORLD, "distance_world", "coğrafya"),
    ):
        for difficulty, a, b in rows(block):
            if a not in places or b not in places:
                sys.exit(f"HATA: places.json içinde yok: {a} / {b}")
            pa, pb = places[a], places[b]
            lat1, lon1, lat2, lon2 = map(math.radians, (pa["lat"], pa["lon"], pb["lat"], pb["lon"]))
            h = (
                math.sin((lat2 - lat1) / 2) ** 2
                + math.cos(lat1) * math.cos(lat2) * math.sin((lon2 - lon1) / 2) ** 2
            )
            km = half_up(2 * EARTH_RADIUS_KM * math.asin(min(1, math.sqrt(h))))
            result.append(
                {
                    "text": f"{a} ile {b} arası kuş uçuşu kaç kilometredir?",
                    "answer": km,
                    "unit": "km",
                    "category": category,
                    "sources": [f"https://www.wikidata.org/wiki/{p['id']}" for p in (pa, pb)],
                    "data_year": data["data_year"],
                    "fun_fact": "Mesafe, iki şehrin Wikidata koordinatlarından hesaplandı.",
                    "difficulty": int(difficulty),
                    "dataset": dataset,
                }
            )
    return result


def gap_questions(by_id: dict[str, dict]) -> list[dict]:
    events = {}
    for key, qid, phrase, fact in rows(EVENTS):
        if key in EXTRA_EVENTS:
            year, source = EXTRA_EVENTS[key]
        else:
            q = by_id[qid]
            if q.get("retired") or q["kind"] != "year":
                sys.exit(f"HATA: {qid} kullanılamaz (çıkarılmış ya da yıl sorusu değil).")
            year, source = q["answer"], q["source"]
        events[key] = (year, source, phrase, fact)
    result = []
    for difficulty, first, second in rows(GAPS):
        (y1, s1, p1, f1), (y2, s2, p2, f2) = events[first], events[second]
        if y2 - y1 < MIN_GAP:
            sys.exit(f"HATA: {first} → {second}: aralık {y2 - y1} yıl, en az {MIN_GAP} olmalı.")
        modern = y1 >= MODERN_FROM
        result.append(
            {
                "text": f"{capitalized(suffixed(p1, 'nden', 'ndan'))} {suffixed(p2, 'ne', 'na')} kadar kaç yıl geçmiştir?",
                "answer": y2 - y1,
                "unit": "yıl",
                "category": "tarih",
                "sources": [s1, s2],
                "data_year": date.today().year,
                "fun_fact": f"{f1}: {y1}. {f2}: {y2}.",
                "difficulty": int(difficulty),
                "dataset": "gap_modern" if modern else "gap_history",
            }
        )
    return result


def ratio_questions(bank: list[dict]) -> list[dict]:
    result = []
    for block, facts, dataset, noun, of, unit in (
        (RATIOS_AREA, "countries_area", "ratio_area", "yüzölçümü", "nün", "km²"),
        (RATIOS_POPULATION, "countries_population", "ratio_population", "nüfusu", "nun", "kişi"),
    ):
        countries = {}
        for q in bank:
            if q.get("dataset") == facts and not q.get("retired"):
                match = re.fullmatch(rf"(?:(\d{{4}}) verilerine göre )?(.+)'\w+ {noun} .+", q["text"])
                if match is None:
                    sys.exit(f"HATA: ülke adı okunamadı: {q['text']}")
                year, name = match.groups()
                countries[name] = (q, int(year) if year else None)
        for difficulty, big, small in rows(block):
            (qa, ya), (qb, yb) = countries[big], countries[small]
            if ya and abs(ya - yb) > MAX_YEAR_SPREAD:
                sys.exit(f"HATA: {big} ({ya}) ile {small} ({yb}): veri yılları fazla ayrı.")
            ratio = qa["answer"] / qb["answer"]
            if not MIN_RATIO <= ratio <= MAX_RATIO:
                sys.exit(f"HATA: {big} / {small} = {ratio:.2f}, {MIN_RATIO}–{MAX_RATIO} dışında.")

            answer = half_up(ratio) if ratio >= 10 else half_up(ratio, 1)
            if answer == int(answer):
                answer = int(answer)
            big, small = SHORT_NAMES.get(big, big), SHORT_NAMES.get(small, small)

            def fact(name: str, q: dict, year: int | None) -> str:
                value = turkish_decimal(q["answer"], 0, grouping=True)
                return f"{name}: {value} {unit}" + (f" ({year})" if year else "")

            result.append(
                {
                    "text": f"{genitive(big)} {noun}, {genitive(small)} {noun}{of} yaklaşık kaç katıdır?",
                    "answer": answer,
                    "unit": "kat",
                    "category": "coğrafya",
                    "sources": [qa["source"], qb["source"]],
                    "data_year": max(qa["data_year"], qb["data_year"]),
                    "fun_fact": f"{fact(big, qa, ya)}. {fact(small, qb, yb)}.",
                    "difficulty": int(difficulty),
                    "dataset": dataset,
                }
            )
    return result


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="bankaya yazma")
    parser.add_argument("--report", type=Path, help="soruları bu dosyaya listele")
    args = parser.parse_args(argv)

    bank = json.loads(BANK.read_text(encoding="utf-8"))
    built = distance_questions() + gap_questions({q["id"]: q for q in bank}) + ratio_questions(bank)
    texts = [q["text"] for q in built]
    if repeated := [t for t, n in Counter(texts).items() if n > 1]:
        sys.exit(f"HATA: iki kez yazılmış: {repeated}")
    known = {q["text"] for q in bank}
    new = [q for q in built if q["text"] not in known]
    if args.report:
        args.report.write_text(
            "".join(f"{q['dataset']}|{q['difficulty']}|{q['answer']}|{q['text']}|{q['fun_fact']}\n" for q in built),
            encoding="utf-8",
        )

    random.Random(SEED).shuffle(new)
    number = max(int(q["id"][1:]) for q in bank)
    for q in new:
        number += 1
        bank.append(
            {
                "id": f"q{number:04d}",
                "text": q["text"],
                "answer": q["answer"],
                "unit": q["unit"],
                "kind": "magnitude",
                "category": q["category"],
                "source": ", ".join(q["sources"]),
                "data_year": q["data_year"],
                "fun_fact": q["fun_fact"],
                "difficulty": q["difficulty"],
                "dataset": q["dataset"],
            }
        )
    print(f"{len(built)} soru kuruldu, {len(new)} yeni: {dict(Counter(q['dataset'] for q in new))}")
    print(f"Zorluk: {dict(sorted(Counter(q['difficulty'] for q in new).items()))}")
    if args.dry_run or not new:
        return 0
    BANK.write_text(json.dumps(bank, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"Yazıldı: {BANK.relative_to(ROOT)}. Sırada: publish_content.py")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
