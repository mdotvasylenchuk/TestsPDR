"""Rebuild runtime metadata from reviewed rows and the temporary Greenway catalog.

Run from the repository root with Python 3.9+. Catalog supplied separately:
python docs/reports/question-rule-references-2026-11-29/build_manifest.py tmp/rule-mapping/greenway-catalog.json
Only URL metadata and our own explanations enter the runtime manifest.
"""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
REPORT = Path(__file__).resolve().parent
LETTERS = dict(a="а", b="б", v="в", h="г", g="ґ", d="д", e="е", je="є", zh="ж", z="з", y="и", i="і", ji="ї", j="й", k="к", l="л", m="м", n="н", o="о", p="п", r="р", s="с", t="т", u="у", f="ф", kh="х")


def label(rule):
    section, slug = rule["key"].split(":")
    hint = rule["label_hint"].strip()
    text = rule["text"].strip()
    if section == "1" and (slug.startswith("10_") or slug.startswith("10-")):
        term = re.split(r"\s[-–—]\s", text, maxsplit=1)[0]
        return "ПДР 1.10 — " + term
    special = {
        "1:pishohidniy-perehid": "ПДР 1.10 — пішохідний перехід (межі)",
        "1:rozdilyuvalna-smugha": "ПДР 1.10 — розділювальна смуга (використання)",
        "11:8-1": "ПДР 11.8 — поворот із трамвайної колії",
        "11:88": "ПДР 11.8 — рух трамвайною колією",
        "11:8": "ПДР 11.8 — трамвайна колія на перехресті",
        "2:7_1": "ПДР 2.7 — примітка 1",
        "2:7_2": "ПДР 2.7 — примітка 2",
        "2:7_primitki": "ПДР 2.7 — примітки",
        "24:6-7": "ПДР 24.7 (виключено)",
        "31:d": "ПДР 31.4.1 д) — стоянкова гальмова система",
        "31:c": "ПДР 31.4.5 д) — шини автобусів",
        "31:je": "ПДР 31.4.7 є) — вогнегасник",
        "31:4-7-je": "ПДР 31.4.7 є) — обов’язкове обладнання",
        "8:b": "ПДР 8.7.6 — сигнал на залізничному переїзді",
        "9:8_d": "ПДР 9.8 — світло поза населеними пунктами",
        "8:2_2_1": "ПДР 8.2¹",
        "8:5_prim1": "ПДР 8.5¹",
    }
    if rule["key"] in special:
        return special[rule["key"]]
    if int(section) >= 33:
        # Fetcher's hint may contain a site-section prefix, unrelated to sign numbering.
        hint = re.sub(r"^" + section + r"\.[a-z0-9]+\.\s*", "", hint)
        if section == "42":
            headings = {"opis-gorizontalnoi-rozmitki-1": "горизонтальна розмітка (загальні положення)",
                        "opis-gorizontalnoi-rozmitki-2": "перетин ліній розмітки",
                        "opis-vertikalna-rozmitka-1": "вертикальна розмітка (загальні положення)"}
            return "ПДР 34 — " + headings.get(slug, "розмітка " + hint.rstrip("."))
        if not hint:
            names = {"34": "попереджувальні знаки", "35": "знаки пріоритету", "36": "заборонні знаки",
                     "37": "наказові знаки", "38": "інформаційно-вказівні знаки", "39": "знаки сервісу", "40": "таблички до знаків", "33": "дорожні знаки"}
            return "ПДР 33 — " + names[section] + " (застосування)"
        return "ПДР 33 — знак " + hint.rstrip(".")
    if section == "2" and slug.startswith("13") and slug != "13":
        category = re.split(r"\s[-–—]\s", text, maxsplit=1)[0].strip()
        return "ПДР 2.13 — " + category
    note = re.match(r"(\d+(?:_\d+)*)_pr[iy]+[my]itka_(\d+)", slug)
    if note:
        return "ПДР " + section + "." + note[1].replace("_", ".") + " — примітка " + note[2]
    # Ordinary numeric points, nested subpoints and Cyrillic letter labels.
    numeric = re.match(r"\d+(?:_\d+)*", slug)
    if numeric:
        point = section + "." + numeric[0].replace("_", ".")
        if section == "2" and numeric[0] in ["4_1", "4_2", "4_3"]:
            point = "2.4" + {"4_1": "¹", "4_2": "²", "4_3": "³"}[numeric[0]]
        if section == "12" and numeric[0] in ["10_1", "10_2"]:
            point = "12." + numeric[0].replace("_", "-")
        remainder = slug[len(numeric[0]):]
        letter = re.match(r"[_-]([a-z]+)(?:_|$)", remainder)
        if letter and letter[1] in LETTERS:
            point += " " + LETTERS[letter[1]] + ")"
        if section == "30" and "«" in text:
            title = re.search(r"«[^»]+»", text)
            point += " " + title[0]
        return "ПДР " + point
    raise ValueError("Unknown label: " + rule["key"])


if __name__ == "__main__":
    catalog = json.loads(Path(sys.argv[1]).read_text())
    raw = (ROOT / "data/pdr_anki_deck/data/questions.json").read_bytes()
    base = json.loads(raw)
    source = json.loads((ROOT / "data/pdr_anki_deck/manifest.json").read_text())
    rows = [row for path in sorted((REPORT / "reviews").glob("*-output.json")) for row in json.loads(path.read_text())]
    assert len({row["id"] for row in rows}) == len(rows), "Duplicate review IDs"
    assert {row["id"] for row in rows} == {row["id"] for row in base["questions"]}, "Incomplete coverage"
    indexed = {row["id"]: row for row in rows}
    entries = {}
    for question in base["questions"]:
        row = dict(indexed[question["id"]])
        row.pop("id")
        row["body_sha256"] = hashlib.sha256(" ".join(question["text"].split()).encode()).hexdigest()
        entries[question["id"]] = row
    used = sorted({key for row in rows for key in row["refs"]})
    alternatives = json.loads((REPORT / "alternative-rules.json").read_text())
    rules = {key: alternatives[key] if key in alternatives else {
        "label": label(catalog["rules"][key]), "url": catalog["rules"][key]["url"], "publisher": "Greenway"} for key in used}
    manifest = {"schema_version": 1, "reviewed_on": "2026-11-29", "source": {
        "repository": source["repository"], "revision": source["revision"], "dataset_sha256": hashlib.sha256(raw).hexdigest()},
        "rules": rules, "questions": entries}
    (ROOT / "data/question_rule_references.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    provenance = {"fetched_on": catalog["fetched_on"], "sections": [
        {key: section[key] for key in ["site_section", "title", "source_url", "html_sha256"]} for section in catalog["sections"]]}
    (REPORT / "greenway-provenance.json").write_text(json.dumps(provenance, ensure_ascii=False, indent=2) + "\n")
    print(f"Built {len(entries)} questions, {len(rules)} referenced pages")
