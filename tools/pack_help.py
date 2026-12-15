"""Bundle unmodified Godot QA captures, first source directory wins."""
import argparse
import json
from pathlib import Path
import struct
from zipfile import ZipFile, ZipInfo

root = Path(__file__).resolve().parents[1] / "mobile"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("sources", nargs="+", type=Path)
sources = parser.parse_args().sources
topics = (root / "scripts/help_topics.gd").read_text(encoding="utf-8")
chapters = json.loads(topics.split("const CHAPTERS=", 1)[1])
lessons = [row for _, _, _, rows in chapters for row in rows]
assert len(lessons) == len({row[0] for row in lessons}), "duplicate lesson"
keys = sorted({card[0] for row in lessons for card in row[4:]})
target = root / "art/collection/help.pack"
temp = target.with_suffix(".tmp")
missing = []
with ZipFile(temp, "w") as archive:
    for key in keys:
        name = f"{key}.png"
        path = next((p / name for p in sources if (p / name).is_file()), None)
        if not path:
            missing.append(name)
            continue
        data = path.read_bytes()
        if not data.startswith(b"\x89PNG") or struct.unpack(">II", data[16:24]) != (432, 768):
            print("Wrong capture size", path, struct.unpack(">II", data[16:24]))
            missing.append(name)
            continue
        archive.writestr(ZipInfo(name), data)
if missing:
    temp.unlink()
    raise SystemExit(f"Missing screenshots: {missing}")
temp.replace(target)
print(f"{len(lessons)} guides, {len(keys)} screenshots, {target.stat().st_size} bytes")
