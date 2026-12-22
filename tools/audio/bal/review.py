"""Verify the Android mix, print reviews and blinded extracts from the actual score."""
import hashlib
import json
import re
import subprocess as sp

import numpy as np
import soundfile as sf
from scipy import signal

from build import BANK, HERE, LABELS, MIX, N, R, WORK, meter, prepare, render

DEST = HERE / "ecoutes"


def levels(path):
    report = sp.check_output([
        "ffmpeg", "-nostats", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"
    ], stderr=sp.STDOUT).decode().split("Summary:")[-1]
    lufs, peak = (float(re.search(pattern, report)[1])
                  for pattern in (r"\bI:\s*(-?[\d.]+)", r"Peak:\s*(-?[\d.]+)"))
    assert peak <= -1, path
    return {"LUFS": lufs, "dBTP": peak}


def audio(tag):
    path = WORK / (tag + ".flac")
    info = sf.info(path)
    assert (info.frames, info.channels, info.samplerate, info.subtype) == (N, 2, R, "PCM_24")
    return sf.read(path, dtype="float32")[0]


def save(title, x, equal=False):
    # Very short ramps affect the listening excerpts only, never a master.
    x = x.copy()
    edge = np.sin(np.linspace(0, np.pi / 2, 960))[:, None] ** 2
    x[:960] *= edge
    x[-960:] *= edge[::-1]
    if equal:
        x *= 10 ** ((-22 - meter(x)) / 20)
    assert np.abs(x).max() < .9
    path = DEST / (title + ".mp3")
    sp.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "2",
            "-i", "-", "-c:a", "libmp3lame", "-b:a", "192k", "-metadata",
            "album=Le Bal des voisins", "-metadata", "title=" + title, str(path)],
           input=x.astype("<f4", copy=False).tobytes(), check=True)
    return levels(path)


def cycles(pop, k):
    x, stats, log = render(BANK, pop, skip=2*N, frames=3*N)
    metrics = {}
    for j in range(3):
        part = x[j*N:(j+1)*N]
        tag = LABELS[k if k < 6 else 6 + (k-6)*2 + j % 2]
        ref = audio(tag)
        error = float(abs(ref-part).max())
        assert error < 1e-6, (tag, error)
        if tag in metrics:
            continue
        mono = ref.mean(axis=1)
        phone = signal.sosfilt(signal.butter(3, (250, 6000), "band", fs=R, output="sos"), mono)
        metrics[tag] = {
            **levels(WORK / (tag + ".flac")),
            "mono_LUFS": round(float(meter(np.repeat(mono[:, None], 2, axis=1))), 2),
            "mono_250_6000_LUFS": round(float(meter(np.repeat(phone[:, None], 2, axis=1))), 2),
            "rest_peak_dBFS": round(float(20*np.log10(max(1e-10, abs(part[int(63.5*R):64*R]).max()))), 2)
        }
    steps = [float(abs(x[t]-x[t-1]).max()) for t in (N, 2*N)]
    assert max(steps) < .01
    print("P", k, log, stats, metrics, flush=True)
    return metrics, {**stats, "seam_step_max": max(steps), "log": log}


def live():
    changes = [(7, 1), (15, 6), (23, 16), (31, 31), (39, 51), (47, 101),
               (55, 500), (127, 40), (131, 2), (135, 0)]
    x, stats, log = render(BANK, 0, skip=160*R, frames=144*R, changes=changes)
    print("Démo", log, stats, flush=True)
    assert log == [f"{s:.3f} > {v}" for s, v in zip(
        [0, 8, 16, 24, 32, 40, 48, 56, 128, 132, 136], [0, 1, 2, 3, 4, 5, 6, 8, 4, 1, 0])]
    path = WORK / "demo.flac"
    sf.write(path, x, R, subtype="PCM_24")
    return {"schedule": log, "master": levels(path), "mp3": save("Bal-des-voisins", x)}


def listen():
    out = {}
    for tag in LABELS:
        ref = audio(tag)
        out[tag] = save(tag, ref[16*R:48*R], equal=True)
        if tag.startswith("P7"):
            out[tag+"-final"] = save(tag+"-final", ref[80*R:], equal=True)
    blind = []
    for tag in ("P3", "P0", "P7A", "P1"):
        clip = audio(tag)[:8*R].copy()
        clip *= 10 ** ((-22 - meter(clip)) / 20)
        clip[:480] *= np.linspace(0, 1, 480)[:, None]
        clip[-480:] *= np.linspace(1, 0, 480)[:, None]
        blind.append(clip)
    out["blind"] = save("Quatre-places", np.concatenate(blind))
    return out


if __name__ == "__main__":
    prepare()
    DEST.mkdir(exist_ok=True)
    measurements, timing = {}, {}
    for k, population in enumerate(MIX["thresholds"]):
        data, timing[k] = cycles(population, k)
        measurements.update(data)
    for left, right in zip([["P0"], ["P1"], ["P2"], ["P3"], ["P4"], ["P5"], ["P6A", "P6B"]],
                           [["P1"], ["P2"], ["P3"], ["P4"], ["P5"], ["P6A", "P6B"], ["P7A", "P7B"]]):
        assert all(abs(measurements[a]["LUFS"] - measurements[b]["LUFS"]) <= 2
                   for a in left for b in right)
    report = {"bank_sha256": hashlib.sha256(BANK.read_bytes()).hexdigest(),
              "masters": measurements, "three_cycles": timing, "demo": live(), "mp3": listen()}
    (WORK / "measurements.json").write_text(json.dumps(report, indent=2) + "\n")
    print("OK", WORK/"measurements.json")
