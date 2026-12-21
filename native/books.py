"""Bundle only screenshots taken with the native application, without a network dependency."""
from pathlib import Path
import shutil
import sys

CAPTURES = ("atelier", "bibliotheque", "reprise", "graphismes", "Place-duo",
            "tier-0", "tier-1", "tier-2", "light-night", "light-sunset")

if __name__ == "__main__":
    stage = Path(sys.argv[1]).absolute()
    if stage.is_symlink() or stage.name != "stage" or stage.parent.name != "build":
        raise ValueError("Expected build/stage")
    dest = stage / "art/book"
    dest.mkdir(exist_ok=True, parents=True)
    source = Path(__file__).resolve().parents[1] / "docs/3.0.0"
    for key in CAPTURES:
        shutil.copyfile(source / (key + ".png"), dest / (key + ".png"))
