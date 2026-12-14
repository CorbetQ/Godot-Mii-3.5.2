"""Reproduce the 39-portrait comparison in temporary projects on a Linux desktop."""
from pathlib import Path
import csv
import os
import subprocess
import tempfile

import numpy as np
from PIL import Image

here = Path(__file__).resolve().parent
repo = here.parents[1]
g3 = os.environ.get("GODOT3", "godot3")
g4 = os.environ.get("GODOT4", "godot")
args = ["--audio-driver", "Dummy", "--resolution", "256x256", "--script", "render.gd"]

def snapshot(rev, path):
    path.mkdir()
    with tempfile.TemporaryFile() as archive:
        subprocess.run(["git", "archive", rev], cwd=repo, stdout=archive, check=True)
        archive.seek(0)
        subprocess.run(["tar", "-xf", "-"], cwd=path, stdin=archive, check=True)

def errors(directory, output):
    rows = []
    for path in sorted((directory / "godot3").glob("*.png")):
        ref = np.asarray(Image.open(path).convert("RGB"), dtype=float)
        mask = np.max(abs(ref-ref[0, 0]), axis=2) > 12
        if mask.sum() < 5000:
            raise ValueError(f"Empty or incomplete image: {path}")
        def difference(version):
            image = np.asarray(Image.open(directory / version / path.name).convert("RGB"), dtype=float)
            return abs(ref[mask]-image[mask]).mean()
        a, b = difference("before"), difference("after")
        rows.append((path.stem, round(a, 2), round(b, 2), round(100*(a-b)/a, 1)))
    if len(rows) != 39:
        raise ValueError("Expected 39 profiles")
    with output.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["Profil", "Erreur RVB avant", "Erreur RVB après", "Réduction (%)"])
        writer.writerows(rows)

def compare(directory):
    upstream = directory / "source"
    snapshot("b6b930e52239d2b481ee58d3dc158b78873e7b0f", upstream)
    paths = sorted(str(path.relative_to(upstream)) for path in (upstream / "mods").rglob("*.charinfo"))
    (directory / "list").write_text("\n".join(paths)+"\n")
    script = upstream / "mods/Timimimi.Mii/Assets/Mii/node/mii_head_plus.gd"
    # Isolate the head preview from the unavailable host game in this copy only.
    raw = script.read_text().split("func ToggleBoneAnimFace")[0]
    unused = ("FurTex", "AmiiMouthSprite", "$TexSet/Mouth/MouthSprite")
    preview = "\n".join(line for line in raw.splitlines() if not any(term in line for term in unused))
    script.write_text(preview + "\nvar CharData=null\nfunc _Amiimal_Check(): return false\nfunc _Amiimal_Features(_data): pass\n")
    (upstream / "render.gd").write_text((here / "reference.gd.txt").read_text())
    (directory / "godot3").mkdir()
    env = dict(os.environ, AUDIT_DIR=str(directory), XDG_DATA_HOME=str(directory / "user"))
    subprocess.run([g3, *args], cwd=upstream, env=env, check=True, timeout=180)
    for version, rev in [("before", "070458b83aa2fb61bd3956ec637de671f654bd6a"), ("after", "HEAD")]:
        project = directory / (version+"-source")
        snapshot(rev, project)
        mobile = project / "mobile"
        (directory / version).mkdir()
        renderer = (here / "portrait.gd.txt").read_text()
        if "static func open(" not in (mobile / "scripts/portrait.gd").read_text():
            renderer = renderer.replace("\tP.open()\n", "")
        (mobile / "render.gd").write_text(renderer)
        subprocess.run([g4, "--headless", "--import"], cwd=mobile, env=env, check=True, timeout=180)
        subprocess.run([g4, *args], cwd=mobile, env=dict(env, DEST=version), check=True, timeout=180)
    errors(directory, Path("mesures.csv"))

if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        compare(Path(work))
