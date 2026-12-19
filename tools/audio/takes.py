"""Per-take provenance and peak/phase review of the samples actually played."""

import json
import numpy as np
import soundfile as sf
from bank import CACHE, save
from render import SCORE, OUT


def take_report():
    audit = json.loads((CACHE / "audit.json").read_text())
    buses = {}
    for track in SCORE["tracks"]:
        for k in (0, 1):
            if track == "drums" and k:
                continue
            buses[track + str(k)] = json.loads((CACHE / f"{track}{k}.json").read_text())
    used = set().union(*buses.values())
    review = {}
    for path in sorted(used):
        x = sf.read(CACHE / path, always_2d=True)[0]
        full = abs(x).max(axis=1) >= 0.9999
        edges = np.diff(np.r_[0, full.astype(int), 0])
        longest = int(max(np.where(edges == -1)[0] - np.where(edges == 1)[0], default=0))
        mono_power = np.mean(x.mean(axis=1) ** 2)
        review[path] = {
            "flags": audit[path]["flags"],
            "full_scale_run": longest,
            "mono_loss_db": round(float(10 * np.log10(mono_power / np.mean(x * x))), 2),
        }
    save(OUT / "takes.json", dict(buses=buses, used=review))
    print(
        len(used),
        "takes, longest consecutive full-scale sample run",
        max(v["full_scale_run"] for v in review.values()),
        "worst fold",
        min(v["mono_loss_db"] for v in review.values()),
    )


if __name__ == "__main__":
    take_report()
