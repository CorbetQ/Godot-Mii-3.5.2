"""Contrôle des pixels carrés, des palettes et du canal alpha sur Mesa GLES.

Après préparation des assets Android, depuis la racine du dépôt avec Pillow
et Mesa EGL installés, lancer python3 native/tests/retro.py
Pour réutiliser un binaire, ajouter --capture native/target/debug/examples/capture
"""
import argparse
import json
from math import gcd
import os
from pathlib import Path
import subprocess
import tempfile

from PIL import Image

NATIVE = Path(__file__).resolve().parents[1]
# Pas attendus en pixels physiques, fixés indépendamment du moteur.
# 449 lignes permettent notamment de distinguer 224 lignes NTSC de 239/240 PAL.
SPRITE = {"nes": 6, "snes": 4, "n64": 3, "gb": 7, "vb": 5}
PAL = {  # Mini, Sprite, Écran
    "nes": (9, 6, 2), "snes": (6, 5, 2), "n64": (5, 3, 2),
    "gb": (12, 9, 4), "vb": (9, 6, 3),
}
VIEWS = {
    "portrait": dict(quality=2, view="head", yaw=-17),
    "transparent": dict(quality=2, view="head", transparent=True),
    "plage": dict(quality=0, background="art/set0.webp"),
}
FIVE_BITS = {round(i * 255 / 31) for i in range(32)}
DMG = {(11, 37, 27), (62, 99, 52), (147, 174, 59), (222, 240, 128)}
VB = {(red, 0, 0) for red in (0, 85, 170, 255)}


def check_grid(image, pitch, name):
    # Chaque transition RGBA doit coïncider avec une frontière de la grille.
    # Le PNG est retourné verticalement par rapport à l'origine basse de GLES.
    w, h = image.size
    left = (-w % pitch) // 2
    top = ((-h % pitch) + 1) // 2
    pixels = image.load()
    step_x = step_y = 0
    for y in range(h):
        for x in range(w):
            color = pixels[x, y]
            if x and color != pixels[x - 1, y]:
                step_x = gcd(step_x, x + left)
            if y and color != pixels[x, y - 1]:
                step_y = gcd(step_y, y + top)
    # Le PGCD détecte aussi un rendu deux fois trop grossier, dans lequel
    # les cellules attendues seraient toutes uniformes mais regroupées.
    if (step_x, step_y) != (pitch, pitch):
        raise AssertionError(f"{name} pas {step_x}×{step_y}, attendu {pitch}×{pitch}")


def verify(path, size, style, view, pitch):
    with Image.open(path) as image:
        if image.mode != "RGBA" or image.size != size:
            raise AssertionError(f"{path.name} format inattendu")
        check_grid(image, pitch, f"{path.name} {style} {view}")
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
    print(f"{style:4} {view:11} pas {pitch:2}×{pitch:2}, {len(colors):4} couleurs opaques")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assets", type=Path, default=NATIVE.parent / "android/build/stage")
    parser.add_argument("--capture", type=Path)
    args = parser.parse_args()
    command = [args.capture.resolve()] if args.capture else [
        "cargo", "run", "--locked", "--manifest-path", NATIVE / "Cargo.toml",
        "--example", "capture", "--",
    ]
    standard = [
        (style, view, pitch, params)
        for view, params in VIEWS.items() for style, pitch in SPRITE.items()
    ]
    odd = [
        (style, label, pitches[level], dict(VIEWS["portrait"], region=1, retro_scale=level))
        for style, pitches in PAL.items()
        for level, label in enumerate(("Mini", "Sprite", "Écran"))
    ]
    for size, cases in [((420, 350), standard), ((319, 449), odd)]:
        with tempfile.TemporaryDirectory(prefix="retro-") as directory:
            run_batch(command, args.assets, size, cases, Path(directory))


def run_batch(command, assets, size, cases, out):
    scene = out / "retro.json"
    scenes = [dict(avatar={}, style=style, **params) for style, _, _, params in cases]
    scene.write_text(json.dumps(scenes), encoding="utf-8")
    subprocess.run(
        command + ["--assets", assets, "--scene", scene, "--out", out,
                   "--size", f"{size[0]}x{size[1]}", "--verify"],
        env=dict(os.environ, EGL_PLATFORM="surfaceless", LIBGL_ALWAYS_SOFTWARE="1"),
        check=True,
    )
    for i, (style, view, pitch, _) in enumerate(cases):
        verify(out / f"retro-{i}.png", size, style, view, pitch)


if __name__ == "__main__":
    main()
