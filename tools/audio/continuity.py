"""Differentiate a decoded musical rest from an audio underrun."""

import numpy as np
from scipy import signal
from render import MOBILE, RATE, decode


def locate(window, excerpt):
    """Match by normalized correlation, independent of local bass dynamics."""
    signal_in = np.asarray(window, dtype=float)
    n = len(excerpt)
    total = np.r_[0, np.cumsum(signal_in)]
    energy = np.r_[0, np.cumsum(signal_in**2)]
    centered = energy[n:] - energy[:-n] - (total[n:] - total[:-n]) ** 2 / n
    ref = excerpt.astype(float) - np.mean(excerpt, dtype=float)
    dot = signal.correlate(signal_in, ref, mode="valid", method="fft")
    return int(np.argmax(dot / np.sqrt(np.maximum(centered, 1.0e-16))))


def silent_runs(x):
    active = np.flatnonzero(abs(x).max(axis=1) > 0)
    assert len(active), "Empty signal"
    return [
        (int(active[i] + 1), int(active[i + 1] - active[i] - 1))
        for i in np.flatnonzero(np.diff(active) > 48)
    ]


def verify(capture, references=None):
    # A written rest can be completely silent after encoding. Only accept
    # zeros present in the encoded music, at the exact same sample after a
    # matched 1/6 s of stereo context. A transition can shorten that silence.
    assert np.any(capture[-48:]), "Capture ended early"
    runs = silent_runs(capture)
    if not runs:
        return []

    def stem(id):
        return decode(MOBILE / f"share_{id}.ogg")

    if references is None:
        a = stem("drums") + stem("bass")
        references = (("A", a), ("B", a + stem("ensemble")))
    width = RATE // 6
    refs = [
        (name, at, size, y[at - width : at]) for name, y in references for at, size in silent_runs(y)
    ]
    matches = []
    for pos, length in runs:
        assert pos >= width
        ctx = capture[pos - width : pos]
        candidates = [
            (float(np.corrcoef(ctx.ravel(), ref.ravel())[0, 1]), name, at, size)
            for name, at, size, ref in refs
            if size >= length
        ]
        best = max(candidates, default=None)
        assert best and best[0] > 0.995, ("Unexpected PCM gap", pos, length, best)
        matches.append(
            dict(
                start=pos,
                frames=length,
                ref=best[1],
                ref_frame=best[2],
                available=best[3],
                corr=round(best[0], 6),
            )
        )
    return matches


if __name__ == "__main__":
    # Raw cross-correlation would select the much louder, wrong phrase.
    rng = np.random.default_rng(42)
    test = rng.normal(size=512)
    louder = 4 * (test + rng.normal(size=len(test)))
    assert locate(np.r_[louder, test], test) == len(test)
    a = np.random.default_rng(358).normal(0, 0.1, size=(3 * RATE, 2))
    a[RATE : RATE + 4352] = 0
    references = [("rest", a)]
    assert verify(a, references)[0]["frames"] == 4352
    for begin in (5000, RATE * 2, RATE - 512):
        drop = a.copy()
        drop[begin : begin + 1024] = 0
        try:
            verify(drop, references)
        except AssertionError:
            continue
        raise AssertionError("Undetected dropout")
    print("Written rest matched, 3 injected dropouts rejected")
