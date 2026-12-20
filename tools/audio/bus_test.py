import os, subprocess, resource, json
from pathlib import Path
import numpy as np
from continuity import verify, locate
from render import CACHE, MOBILE, decode, peak, RATE as R

subprocess.run(
    [
        "godot",
        "--headless",
        "--path",
        "mobile",
        "-s",
        str(Path(__file__).with_name("playtest.gd").resolve()),
    ],
    env=os.environ | {"PLAZA_BANK": str(CACHE)},
    check=True,
)
res = resource.getrusage(resource.RUSAGE_CHILDREN)
x = np.fromfile(CACHE / "bus.f32", "<f").reshape(-1, 2)
print("Host CPU s", round(res.ru_utime + res.ru_stime, 3), "RSS KiB", res.ru_maxrss)
dry = sum(decode(MOBILE / ("share_" + k + ".ogg"))[:R] for k in ["drums", "bass"]) * 10 ** (-1.1 / 20)
off = locate(x[: R * 2, 0], dry[:, 0])
print("Signal starts ms", off / 48, "peak dBTP", peak(x))
snr = 10 * np.log10(np.mean(dry**2) / np.mean((dry - x[off : off + R]) ** 2))
print("First second SNR vs bass and drums", snr)
print("Matched rests", verify(x[off:]))
b = sum(
    decode(MOBILE / ("share_" + k + ".ogg"))[: 3 * R] for k in ["drums", "bass", "ensemble"]
) * 10 ** (-1.1 / 20)
lo, hi = round(R * 2.59), round(R * 2.69)
full = 10 * np.log10(np.mean(b[lo:hi] ** 2) / np.mean((b[lo:hi] - x[lo + off : hi + off]) ** 2))
print("B SNR against full take", full)
assert snr > 25 and full > 25 and peak(x) < -2
