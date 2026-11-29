"""Build guarded runtime guidance from reviewed outcomes. Run from repository root."""
import hashlib
import json
from pathlib import Path

REPORT = Path(__file__).resolve().parent
ROOT = REPORT.parents[2]


if __name__ == "__main__":
    raw = (ROOT / "data/pdr_anki_deck/data/questions.json").read_bytes()
    dataset = json.loads(raw)
    bank = json.loads((ROOT / "data/pdr_anki_deck/manifest.json").read_text())
    rules = json.loads((ROOT / "data/question_rule_references.json").read_text())
    expected = {key for key, entry in rules["questions"].items() if entry["status"] != "mapped"}
    sources, entries = {}, {}
    for path in sorted((REPORT / "reviews").glob("*-output.json")):
        batch = json.loads(path.read_text())
        assert not sources.keys() & batch["sources"].keys(), f"Duplicate source key: {path}"
        sources.update(batch["sources"])
        for row in batch["entries"]:
            assert row["id"] not in entries, f"Duplicate question: {row['id']}"
            entries[row["id"]] = {key: row[key] for key in ["explanation", "source_keys", "warning", "coverage"]}
    adjustments = json.loads((REPORT / "root-adjustments.json").read_text())
    sources.update(adjustments["sources"])
    for row in adjustments["entries"]:
        assert row["id"] in entries, row["id"]
        entries[row["id"]].update({key: row[key] for key in ["explanation", "source_keys", "warning", "coverage"]})
    assert entries.keys() == expected, {"missing": sorted(expected - entries.keys()), "extra": sorted(entries.keys() - expected)}
    ordered = {}
    for question in dataset["questions"]:
        key = question["id"]
        if key not in entries:
            continue
        row = entries[key]
        assert all(key in sources for key in row["source_keys"]), key
        row["body_sha256"] = hashlib.sha256(" ".join(question["text"].split()).encode()).hexdigest()
        # Preserve the educational warning; implementation notes belong in the report.
        if row["warning"]:
            row["warning"] = row["warning"].replace(" Оцінювання не змінено.", "")
        ordered[key] = row
    used = {key for entry in ordered.values() for key in entry["source_keys"]}
    manifest = {"schema_version": 1, "source": {"repository": bank["repository"], "revision": bank["revision"],
        "dataset_sha256": hashlib.sha256(raw).hexdigest()}, "sources": {key: sources[key] for key in sorted(used)}, "entries": ordered}
    (ROOT / "data/question_guidance.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    print(f"Built {len(ordered)} reviewed question outcomes and {len(used)} sources")
