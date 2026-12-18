"""Render, meter and optionally pack the editor score. No external audio inputs."""

import argparse
import subprocess as sp
import wave
from pathlib import Path
import numpy as np
from scipy import signal
from instruments import CYCLE, RATE
from score import STEMS, render, save

# BS.1770 K weighting at 48 kHz, stereo, 400 ms windows at 100 ms hop.
K = [
    [1.53512485958697, -2.69169618940638, 1.19839281085285, 1, -1.69065929318241, 0.73248077421585],
    [1, -2, 1, 1, -1.99004745483398, 0.99007225036621],
]


def meter(x):
    y = signal.sosfilt(K, x, axis=0)
    hop = RATE // 10
    energy = np.sum(y[: len(y) // hop * hop].reshape(-1, hop * 2) ** 2, axis=1) / hop
    w = np.convolve(energy, np.ones(4) / 4, "valid")
    w = w[w > 10 ** ((-70 + 0.691) / 10)]
    return -0.691 + 10 * np.log10(w[w > w.mean() * 0.1].mean())


def gain(db):
    return 10 ** (db / 20)


def report(k, x):
    oversampled = max(np.max(np.abs(signal.resample_poly(ch, 4, 1))) for ch in x.T)
    stereo = meter(x)
    mono = meter(np.mean(x, axis=1, keepdims=True).repeat(2, axis=1))
    print(
        "%-16s %6.2f LUFS    %6.2f dBTP    %+.2f LU mono"
        % (k, stereo, 20 * np.log10(oversampled), mono - stereo),
        flush=True,
    )
    assert oversampled < gain(-3)


def write(folder, name, x):
    assert np.abs(x).max() < 1
    with wave.open(str(folder / (name + ".wav")), "wb") as f:
        f.setparams((2, 3, RATE, 0, "NONE", ""))
        pcm = quantize(x)
        f.writeframes(pcm.view("u1").reshape(-1, 4)[:, :3].tobytes())


def quantize(x):
    return np.rint(x * (1 << 23)).astype("<i4")


def encode(folder, name, destination):
    dst = destination / (name + ".ogg")
    sp.run(
        [
            "ffmpeg",
            "-loglevel",
            "error",
            "-y",
            "-i",
            folder / (name + ".wav"),
            "-map_metadata",
            "-1",
            "-c:a",
            "libvorbis",
            "-b:a",
            "160k",
            "-f",
            "ogg",
            dst,
        ],
        check=True,
    )
    raw = sp.check_output(["ffmpeg", "-loglevel", "error", "-i", dst, "-f", "f32le", "-"])
    with wave.open(str(folder / (name + ".wav"))) as f:
        assert len(raw) == 8 * f.getnframes(), (name, len(raw) // 8, f.getnframes())
    return np.frombuffer(raw, "<f").reshape(-1, 2)


def build(folder, destination):
    folder.mkdir(parents=True, exist_ok=True)
    if destination:
        destination.mkdir(parents=True, exist_ok=True)
    bed = render(0)
    bus = gain(-22.60 - meter(bed))
    bed *= bus
    write(folder, STEMS[0], bed)
    report(STEMS[0], bed)
    if destination:
        mobile = encode(folder, STEMS[0], destination)
    for i, name in enumerate(STEMS[1:], 1):
        layer = render(i) * bus
        # Fader automation is calibrated against the full duet only.
        lo, hi = 0.2, 2.4
        for _ in range(8):
            fader = (lo + hi) / 2
            if meter(bed + fader * layer) < -21:
                lo = fader
            else:
                hi = fader
        print("fader", name, round(fader, 3), flush=True)
        layer *= fader
        report("core + " + name, bed + layer)
        write(folder, name, layer)
        if i == 9:
            write(folder, "PREVIEW_PROFILE", (quantize(bed) + quantize(layer)).astype("f") / (1 << 23))
        if destination:
            report("ogg + " + name, mobile + encode(folder, name, destination))
    for k, transpose in [("SAVE_F", 0), ("SAVE_Ab", 3)]:
        x = save(transpose)
        x *= gain(-21.8 - meter(x))
        report(k, x)
        write(folder, k, x)
        if destination:
            report("ogg " + k, encode(folder, k, destination))


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("output", type=Path)
    p.add_argument("--mobile", type=Path)
    a = p.parse_args()
    build(a.output, a.mobile)
