"""Write a second audition with the actual Godot players and their real buffer granularity."""

from pathlib import Path
import os, subprocess
import numpy as np
from scipy import signal
from render import CACHE, MOBILE, RATE as R, decode, wav, metrics, save, OUT

subprocess.run(
    [
        "godot",
        "--headless",
        "--path",
        "mobile",
        "-s",
        str(Path(__file__).with_name("listen.gd").resolve()),
    ],
    env=os.environ | {"PLAZA_BANK": str(CACHE)},
    check=True,
)
x = np.fromfile(CACHE / "listen.f32", "<f").reshape(-1, 2)
dry = sum(decode(MOBILE / ("share_" + k + ".ogg"))[:R] for k in ["drums", "bass"]) * 10 ** (-1.1 / 20)
off = np.argmax(signal.correlate(x[: R * 2, 0], dry[:, 0], "valid", method="fft"))
x = x[off : off + 45 * R]
assert len(x) == 45 * R and np.isfinite(x).all()
info = metrics(x)
info["longest_zero_run"] = int(np.diff(np.flatnonzero(abs(x).max(axis=1) > 0)).max()) - 1
assert info["longest_zero_run"] < 48 and info["true_peak"] <= -2, info
wav("Godot", x)
save(OUT / "capture.json", info)
print(info)
