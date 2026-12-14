"""Reconcile the user-supplied project with the Plaza catalog. No network."""
import csv
import hashlib
from pathlib import Path
import re
import struct
from collections import Counter

root = Path(__file__).resolve().parents[2]
src = root / "mods/Timimimi.Mii/Assets/Mii"
catalog = (root / "mobile/scripts/catalog.gd").read_text()
expected = dict(re.findall(r'"([^"]+)":"([a-f0-9]{64})"', catalog))
seen = set()
usage = Counter()
with (root / "docs/audit/inventaire.csv").open("w", newline="") as stream:
    writer = csv.writer(stream, lineterminator="\n")
    writer.writerow(["Fichier", "Famille", "Index", "Octets", "Dimensions PNG", "Usage", "SHA-256 vérifié"])
    for directory, ext in [("shape", ".glb"), ("texture", ".png")]:
        for path in sorted((src / ("AFLResHigh_2_3_" + directory)).glob("*" + ext)):
            content = path.read_bytes()
            digest = hashlib.sha256(content).hexdigest()
            if expected.get(path.name) != digest:
                raise ValueError(f"Unknown or different asset: {path}")
            seen.add(path.name)
            family, index = path.stem.rsplit("_", 1)
            status = "Portrait"
            if family in ("Hair2", "Forehead2", "Cap2"):
                status = "Variante non sélectionnée"
            elif int(index) > 131:
                status = "Hors plage"
            elif path.name in ("Glass_0.png", "Mole_0.png", "Mustache_0.png"):
                status = "Option vide"
            usage[status] += 1
            size = "%d × %d" % struct.unpack(">II", content[16:24]) if ext == ".png" else ""
            writer.writerow([path.name, family, index, len(content), size, status, digest])
if seen != set(expected):
    raise ValueError(sorted(set(expected) - seen))
print(usage)
