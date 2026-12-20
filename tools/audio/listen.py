"""Write a second audition with the actual Godot players and their real buffer granularity."""

from pathlib import Path
import os, subprocess
import numpy as np
from continuity import verify, locate
import soundfile as sf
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
off = locate(x[: R * 2, 0], dry[:, 0])
x = x[off : off + 45 * R]
assert len(x) == 45 * R and np.isfinite(x).all()
info = metrics(x)
info["longest_zero_run"] = int(np.diff(np.flatnonzero(abs(x).max(axis=1) > 0)).max()) - 1
info["matched_rests"] = verify(x)
assert info["true_peak"] <= -2, info
# Locate a second of the actual bus inside each matching master. This detects
# drift or a restart even if the state machine reports the expected position.
alignment = []
for name, segments in {
    "A": [(2, 2), (34, 31.5)],
    "B": [(10, 10), (26, 23.5), (31, 28.5)],
    "C": [(16, 21), (23, 28), (38, 47 + 1 / 6), (43, 52 + 1 / 6)],
}.items():
    ref = sf.read(OUT / (name + ".wav"), dtype="float32")[0].mean(axis=1)
    for sec, expected in segments:
        block = x[sec * R : (sec + 1) * R].mean(axis=1)
        p = round(expected * R)
        window = ref[p - R // 2 : p + 3 * R // 2]
        ix = locate(window, block)
        corr = float(np.corrcoef(window[ix : ix + R], block)[0, 1])
        lag = ix - R // 2
        alignment.append(dict(at=sec, mix=name, frame_offset=lag, correlation=round(corr, 5)))
        assert corr > 0.97 and abs(lag) < R * 0.10, alignment[-1]
# Once entered, phase should stay constant to the sample until tempo changes.
for a, b in [(2, 10), (16, 23), (26, 31), (31, 34), (38, 43)]:
    frame = {row["at"]: row["frame_offset"] for row in alignment}
    assert abs(frame[a] - frame[b]) <= 1, (a, b, alignment)
info["alignment"] = sorted(alignment, key=lambda row: row["at"])
wav("Godot", x)
save(OUT / "capture.json", info)
print(info)
