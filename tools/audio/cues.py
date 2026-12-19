"""One-shot UI gestures. Voice start and duration are in seconds."""

from synth import Rack
from dsp import filt
from bank import RATE, ROOT, CACHE, save
import numpy as np
import soundfile as sf
from scipy import signal

CUES = {
    "channel": (68, [(0, "wood", 79, 0.052, 84), (0.005, "paper", 61, 0.036, 45)]),
    "adjust": (51, [(0, "wood", 72, 0.039, 72)]),
    "back": (124, [(0, "reply", 74, 0.09, 78)]),
    "qr": (
        256,
        [(0, "ask", 73, 0.088, 66), (0.091, "glass", 81, 0.128, 77), (0.092, "resonator", 81, 0.075, 72)],
    ),
    "guide": (202, [(0, "flute", 69, 0.11, 67)]),
    "success": (
        563,
        [
            (0, "glass", 66, 0.13, 74),
            (0.109, "reply", 69, 0.12, 65),
            (0.228, "piano", 76, 0.198, 87),
            (0.232, "resonator", 76, 0.173, 84),
        ],
    ),
    "cancel": (178, [(0, "glass", 69, 0.074, 71), (0.066, "piano", 64, 0.086, 77)]),
    "failure": (294, [(0, "piano", 62, 0.107, 75), (0.122, "glass", 57, 0.114, 80)]),
}


def render():
    rack = Rack()
    folder = ROOT.parents[1] / "mobile/art/hand"
    folder.mkdir(exist_ok=True, parents=True)
    dest = CACHE / "masters" / "cues"
    dest.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(116)
    for name, (ms, notes) in CUES.items():
        x = np.zeros(ms * 48)
        for start, id, n, d, v in notes:
            a = round(start * RATE)
            patch = (
                {"sweep": 4, "sweep_s": 0.096}
                if name == "back"
                else {"breath": 0.22, "amp": [0.064, 0.108, 0.43, 0.09, 1.4]} if name == "guide" else {}
            )
            y = rack.voice(id, n, d, v, edit=patch).mean(axis=1)[: len(x) - a]
            x[a : a + len(y)] += y
        t = np.arange(len(x)) / RATE
        x = filt(x, 2500 if name in ["adjust", "failure", "cancel"] else 5900)
        x *= np.minimum(1, (t[-1] - t) / (ms * 0.00036)) ** 1.5
        x *= (0.063 if name in ["adjust", "channel"] else 0.093) / max(abs(x))
        for path, bits in [(dest, 24), (folder, 16)]:
            lsb = 2 ** (1 - bits)
            sf.write(
                path / (name + ".wav"),
                x + lsb * (rng.random(len(x)) - rng.random(len(x)) + 0.5),
                RATE,
                subtype="PCM_" + str(bits),
            )
    save(dest / "recipe.json", CUES)


if __name__ == "__main__":
    render()
