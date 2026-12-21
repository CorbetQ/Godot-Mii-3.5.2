"""Contrôle des palettes et du canal alpha des rendus GLES sur Mesa.

Après préparation des assets Android, depuis la racine du dépôt avec Pillow
et Mesa EGL installés, lancer python3 native/tests/retro.py
Pour réutiliser un binaire, ajouter --capture native/target/debug/examples/capture
"""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

from PIL import Image

NATIVE = Path(__file__).resolve().parents[1]
STYLES = ("nes", "snes", "n64", "gb", "vb")
VIEWS = {
    "portrait": dict(quality=2, view="head", yaw=-17),
    "transparent": dict(quality=2, view="head", transparent=True),
    "plage": dict(quality=0, background="art/set0.webp"),
}
FIVE_BITS = {round(i * 255 / 31) for i in range(32)}
DMG = {(11, 37, 27), (62, 99, 52), (147, 174, 59), (222, 240, 128)}
VB = {(red, 0, 0) for red in (0, 85, 170, 255)}


def verify(path, style, view):
    with Image.open(path) as image:
        if image.mode != "RGBA" or image.size != (420, 350):
            raise AssertionError(f"{path.name} format inattendu")
        pixels = {rgba for _, rgba in image.getcolors(image.width * image.height)}
    # La palette ne s'applique qu'aux pixels opaques. Le compositeur Android
    # exige un RGB prémultiplié, nul jusque dans les coins transparents.
    colors = {(r, g, b) for r, g, b, a in pixels if a == 255}
    if not colors or any(max(r, g, b) > a for r, g, b, a in pixels):
        raise AssertionError(f"{path.name} erreur de prémultiplication")
    if view == "transparent":
        if (0, 0, 0, 0) not in pixels:
            raise AssertionError(f"{path.name} fond opaque")
    elif len(colors) != len(pixels):
        raise AssertionError(f"{path.name} transparence inattendue")
    if style in ("snes", "n64") and any(x not in FIVE_BITS for rgb in colors for x in rgb):
        raise AssertionError(f"{path.name} valeur hors grille 5 bits")
    if style in ("gb", "vb") and colors != (DMG if style == "gb" else VB):
        raise AssertionError(f"{path.name} palette incorrecte {colors}")
    if not 4 <= len(colors) <= {"nes": 25, "snes": 8 * 15}.get(style, 32768):
        raise AssertionError(f"{path.name} nombre de couleurs incorrect {len(colors)}")
    print(f"{style:4} {view:11} {len(colors):4} couleurs opaques")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assets", type=Path, default=NATIVE.parent / "android/build/stage")
    parser.add_argument("--capture", type=Path)
    args = parser.parse_args()
    command = [args.capture.resolve()] if args.capture else [
        "cargo", "run", "--locked", "--manifest-path", NATIVE / "Cargo.toml",
        "--example", "capture", "--",
    ]
    cases = [(style, view) for view in VIEWS for style in STYLES]
    with tempfile.TemporaryDirectory(prefix="retro-") as directory:
        out = Path(directory)
        scene = out / "retro.json"
        scenes = [dict(avatar={}, style=style, **VIEWS[view]) for style, view in cases]
        scene.write_text(json.dumps(scenes), encoding="utf-8")
        subprocess.run(
            command + ["--assets", args.assets, "--scene", scene, "--out", out,
                       "--size", "420x350", "--verify"],
            env=dict(os.environ, EGL_PLATFORM="surfaceless", LIBGL_ALWAYS_SOFTWARE="1"),
            check=True,
        )
        for i, (style, view) in enumerate(cases):
            verify(out / f"retro-{i}.png", style, view)


if __name__ == "__main__":
    main()
