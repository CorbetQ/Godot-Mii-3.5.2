"""Measure the same written notes through the rack with and without calibration."""

from collections import defaultdict
import json
import numpy as np
from render import CACHE, RATE, OUT, SCORE, Rack, events, save


def measure(stereo, note):
    y = stereo.mean(axis=1)
    step = RATE // 500
    power = np.mean(y[: len(y) // step * step].reshape(-1, step) ** 2, axis=1)
    assert power.max() > 0
    attack = int(np.argmax(power >= 0.04 * power.max())) * 2
    # Independent check on mono output. Use the strongest of the first four
    # partials (not the multi-window weighted estimate on the stereo source).
    x = y[round(RATE * (attack / 1000 + 0.020)) : RATE // 2]
    hz = 440 * 2 ** ((note - 69) / 12)
    size = 65536
    spec = abs(np.fft.rfft(x * np.hanning(len(x)) ** 0.48, n=size))
    peaks = []
    for h in range(1, 5):
        center = hz * h * size / RATE
        a, b = round(center * 0.85), round(center * 1.15)
        k = a + int(np.argmax(spec[a:b]))
        l, m, r = spec[k - 1 : k + 2]
        p = k + 0.5 * (l - r) / (l + r - 2 * m)
        peaks.append((m, p / center))
    return attack, float(1200 * np.log2(max(peaks)[1]))


def collect(flat):
    performance = defaultdict(list)
    audit = json.loads((CACHE / "audit.json").read_text())
    for slow in (0, 1):
        for i, k in enumerate(SCORE["tracks"]):
            rack = Rack(SCORE["seed"] + i)
            if flat:
                for z in rack.sampler.zones:
                    a = audit[z["path"]]
                    z.update(fine=0, start=max(0, a["first"] - int(0.003 * a["rate"])), attack=0.001)
            for e in sorted(events(k, slow), key=lambda e: (e["id"], e["at"])):
                key = e["id"]
                if key not in ("strings", "bow", "guitar", "bass"):
                    continue
                x = rack.voice(
                    key,
                    e["note"],
                    e["duration"],
                    e["velocity"],
                    SCORE["tempo"][slow],
                    e.get("slide", 0),
                    overrides=e.get("patch"),
                )
                # Keep the round robin sequence, but do not penalize intentional slides.
                if e.get("slide"):
                    continue
                performance[key].append(measure(x, e["note"]))
    return performance


def report():
    data = {}
    for flat in (True, False):
        for name, rows in collect(flat).items():
            ms, cents = np.abs(rows).T
            values = dict(
                n=len(ms),
                onset_p95_ms=float(np.percentile(ms, 95)),
                onset_max_ms=float(max(ms)),
                median_abs_cents=round(float(np.median(cents)), 2),
                p95_abs_cents=round(float(np.percentile(cents, 95)), 2),
                max_abs_cents=round(float(max(cents)), 2),
            )
            data.setdefault(name, {})["raw" if flat else "tuned"] = values
    save(OUT / "tuning.json", data)
    for name, pair in data.items():
        print(name, pair)
    return data


if __name__ == "__main__":
    for instrument, pair in report().items():
        tuned = pair["tuned"]
        assert tuned["p95_abs_cents"] < 10, (instrument, tuned)
        assert tuned["median_abs_cents"] < 5, (instrument, tuned)
        assert tuned["onset_max_ms"] <= {"bow": 32, "bass": 20}.get(instrument, 12), (instrument, tuned)
