"""Audit PCM deliverables and test all 36 half-transition pairs after Vorbis decoding."""

import argparse
import json
from itertools import combinations
from pathlib import Path
import subprocess as sp
import wave
import numpy as np
from scipy import signal
from instruments import CYCLE, RATE
from score import STEMS
from render import meter


def pcm(file, n=CYCLE):
    with wave.open(str(file), "rb") as f:
        assert (f.getnchannels(), f.getsampwidth(), f.getframerate(), f.getnframes()) == (
            2,
            3,
            RATE,
            n,
        ), file
        b = np.frombuffer(f.readframes(n), dtype="u1").reshape(-1, 3)
        return (
            b[:, 0].astype("i4") + (b[:, 1].astype("i4") << 8) + (b[:, 2].view("i1").astype("i4") << 16)
        ).reshape(-1, 2)


def check_wav(folder):
    base = pcm(folder / "00_CORE.wav")
    for name in STEMS[1:]:
        data = pcm(folder / (name + ".wav"))
        x = base + data
        if name == "09_PROFILE":
            assert np.array_equal(x, pcm(folder / "PREVIEW_PROFILE.wav"))
        edge = np.abs(x[0] - x[-1]).max()
        assert edge < np.abs(np.diff(x, axis=0)).max()
        print(name, "join delta", round(edge / 2**23, 6), flush=True)
    for cue in ["SAVE_F", "SAVE_Ab"]:
        x = pcm(folder / (cue + ".wav"), round(RATE * 2.78))
        assert np.any(x[:48]) and np.abs(x[-480:]).max() < 32
    print("13 files and exact sum OK", flush=True)


def decoded(file):
    data = sp.check_output(["ffmpeg", "-v", "error", "-i", file, "-f", "f32le", "-"])
    x = np.frombuffer(data, "<f").reshape(-1, 2)
    assert len(x) == CYCLE
    return x


def transitions(folder):
    tracks = [decoded(folder / (n + ".ogg")) for n in STEMS]
    # Check all midpoints over all bars. Inspect the loudest samples with a
    # 4x oversampled reconstruction on each channel, including block boundaries.
    pairs = list(combinations(range(1, 10), 2))
    grid = Path(__file__).resolve().parents[2] / "mobile/scripts/score_grid.gd"
    if not grid.exists():
        grid = Path(__file__).with_name("score_grid.gd")
    trims = {
        tuple(row[:2]): row[2]
        for row in json.loads(grid.read_text().split("const TRIMS=")[1].splitlines()[0])
    }
    mid = {pair: np.float32(0.5**0.5 * 10 ** (-trims.get(pair, 0) / 20)) for pair in pairs}
    peak = np.zeros(len(pairs))
    for ch in range(2):
        for start in range(0, CYCLE, 96000):
            indices = np.arange(start - 64, min(CYCLE, start + 96000) + 64) % CYCLE
            y = [signal.resample_poly(x[indices, ch], 4, 1)[256:-256] for x in tracks]
            for k, (i, j) in enumerate(pairs):
                peak[k] = max(peak[k], np.max(np.abs(y[0] + (y[i] + y[j]) * mid[i, j])))
    for k, (i, j) in enumerate(pairs):
        loudness = meter(tracks[0] + (tracks[i] + tracks[j]) * mid[i, j])
        print(
            "%s / %s   %.2f LUFS   %.2f dBTP" % (STEMS[i], STEMS[j], loudness, 20 * np.log10(peak[k])),
            flush=True,
        )
    assert np.max(peak) < 10 ** (-3 / 20)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("output", type=Path)
    p.add_argument("--mobile", type=Path)
    a = p.parse_args()
    check_wav(a.output)
    if a.mobile:
        transitions(a.mobile)
