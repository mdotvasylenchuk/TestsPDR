#!/usr/bin/env python3
"""Recover dataset images from the official PDF using Poppler, without OCR.

JPEGs are matched against upstream Git blob hashes. Non-JPEG images are
losslessly encoded as PNG and matched in order on their source PDF page.
This script deliberately refuses incomplete or ambiguous page mappings.
Usage: python3 script/extract_pdr_images.py 'POLOTNO-NAKAZ_04_09_2025 (1).pdf'
"""
import argparse
import collections
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


def recover(pdf, root):
    manifest = json.loads((root / "manifest.json").read_text())
    questions = json.loads((root / "data/questions.json").read_text())["questions"]
    expected = [row for row in manifest["files"] if row["path"].startswith("data/images/")]
    table = subprocess.check_output(["pdfimages", "-list", str(pdf)], text=True)
    png_by_page = collections.defaultdict(list)
    for line in table.splitlines()[2:]:
        cells = line.split()
        if cells[2] == "image" and cells[8] == "image":
            png_by_page[int(cells[0])].append(int(cells[1]))

    with tempfile.TemporaryDirectory() as temp:
        prefix = Path(temp) / "img"
        subprocess.run(["pdfimages", "-all", str(pdf), str(prefix)], check=True)
        by_hash = {}
        for path in Path(temp).iterdir():
            blob = path.read_bytes()
            sha = hashlib.sha1(b"blob " + str(len(blob)).encode() + b"\0" + blob).hexdigest()
            by_hash[sha] = path

        copies = []
        missing_by_page = collections.defaultdict(list)
        for row in expected:
            if row["sha"] in by_hash:
                copies.append((by_hash[row["sha"]], root / row["path"]))
                continue
            if not row["path"].endswith(".png"):
                raise ValueError(f"JPEG does not match the upstream revision: {row['path']}")
            matching = [q for q in questions if row["path"][5:] in q["images"]]
            if len(matching) != 1:
                raise ValueError(f"Ambiguous question mapping: {row['path']}")
            question = matching[0]
            missing_by_page[question["page"]].append((question["number"], row))

        recovered = []
        for page, rows in missing_by_page.items():
            rows.sort(key=lambda pair: pair[0])
            indices = png_by_page[page]
            if len(rows) != len(indices):
                raise ValueError(f"Ambiguous PNG mapping on page {page}")
            for (_, row), index in zip(rows, indices):
                image = Path(temp) / f"img-{index:03d}.png"
                copies.append((image, root / row["path"]))
                recovered.append({
                    "path": row["path"], "pdf_page": page, "pdf_image_index": index,
                    "upstream_git_sha1": row["sha"],
                    "sha256": hashlib.sha256(image.read_bytes()).hexdigest(),
                    "note": "PNG losslessly re-encoded by Poppler from the local official PDF; image order on the source page matches the dataset."
                })

        for source, destination in copies:
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, destination)
        (root / "recovered_images.json").write_text(json.dumps(recovered, ensure_ascii=False, indent=2) + "\n")
        print(f"Recovered {len(copies)} images; {len(recovered)} PNGs re-encoded.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pdf", type=Path)
    arguments = parser.parse_args()
    recover(arguments.pdf, Path(__file__).resolve().parents[1] / "data/pdr_anki_deck")
