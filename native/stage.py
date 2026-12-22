"""Public build uses a closed asset list, including only original scores."""
from pathlib import Path
import shutil
import sys
import cairosvg
from pack import pack, MOBILE

stage = Path(sys.argv[1]).absolute()
if stage.is_symlink() or stage.name != "stage" or stage.parent.name != "build":
    raise ValueError("Expected build/stage")
if stage.is_dir():
    shutil.rmtree(stage)
pack(stage)
art = MOBILE / "art"
for rule in ("Bold.ttf", "Regular.ttf", "OFL.txt", "materials/*.png", "hand/*.ogg", "hand/*.wav",
             "like_you/*.ogg", "set?.webp", "meme_?.png","vistas.png"):
    for path in art.glob(rule):
        dst = stage / "art" / path.relative_to(art)
        dst.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(path, dst)
# Only the two programme streams. Masters, notes and the HD bank stay off-device.
(stage / "audio").mkdir(exist_ok=True)
for name in ("chasse_base.ogg", "chasse_theme.ogg"):
    shutil.copyfile(art / "chasse" / name, stage / "audio" / name)
icons = stage / "art/rouge"
icons.mkdir()
for path in (art / "rouge").glob("*.svg"):
    cairosvg.svg2png(bytestring=path.read_bytes(),output_width=128,output_height=128,
                     write_to=str(icons / (path.stem + ".png")))
