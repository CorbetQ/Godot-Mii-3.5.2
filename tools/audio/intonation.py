"""Non-destructive calibration for the plucked and bowed samples, A4 = 440 Hz."""

import numpy as np


def onset(x, rate):
    """First sustained attack, in native frames. Reject fret noise and isolated peaks."""
    hop = round(rate * 0.001)
    count = min(len(x) // hop, 220)
    energy = np.mean(x[: count * hop].reshape(count, -1).astype(float) ** 2, axis=1)
    rms = np.sqrt(np.convolve(energy, np.ones(3) / 3, mode="valid"))
    above = rms > 0.21 * rms.max()
    stable = np.convolve(above.astype(int), np.ones(5), mode="valid")
    hits = np.flatnonzero(stable >= 4)
    return int(hits[0] if len(hits) else np.argmax(above)) * hop


def estimate(x, rate, root):
    """Return local pitch in cents relative to the written note.

    Combine the first five partials. A missing or weak fundamental is common
    on a bass. Reject bins without a resolved peak or outside a semitone.
    """
    hz = 440 * 2 ** ((root - 69) / 12)
    if len(x) < rate * 4 / hz:
        return None
    size = 1 << (max(rate, len(x) * 4) - 1).bit_length()
    if x.ndim == 1:
        x = x[:, None]
    mag = np.linalg.norm(np.fft.rfft(x * np.hanning(len(x))[:, None], size, axis=0), axis=1)
    points = []
    for h in range(1, 6):
        center = hz * h * size / rate
        lo, hi = round(center * 0.94), round(center * 1.06)
        if hi >= len(mag) or lo < 1:
            continue
        i = lo + int(mag[lo:hi].argmax())
        if i == lo or i == hi - 1 or mag[i] < 0.07 * mag.max():
            continue
        a, b, c = np.log(np.maximum(1e-12, mag[i - 1 : i + 2]))
        peak = i + 0.5 * (a - c) / min(-1e-12, a - 2 * b + c)
        points.append((1200 * np.log2(peak / center), mag[i] / np.sqrt(h)))
    if not points:
        return None
    offsets, weights = np.array(sorted(points)).T
    mid = offsets[np.searchsorted(weights.cumsum(), weights.sum() * 0.5)]
    return float(np.average(offsets, weights=weights * (abs(offsets - mid) < 6)))


def calibrate(z, x, rate):
    """Adjust a zone once, leaving archival data and unrelated mappings intact."""
    # Similar attack classes share windows, not sample data or tuning.
    inst = {"viola": "violin", "cello_pizz": "violin", "viola_bow": "cello",
            "clarinet": "cello"}.get(z["instrument"], z["instrument"])
    if inst not in ("nylon", "bass", "violin", "cello", "EggShaker", "HandClap"):
        return None
    start = z["start"]
    x = x[start : z["end"] + 1]
    arrival = onset(x, rate)
    # Bowed notes enter from the steady part of the bow, with a new soft attack.
    if inst == "cello":
        skip = arrival + round(0.138 * rate)
        z["attack"] = max(0.018, z["attack"])
    else:
        skip = max(0, arrival - round(0.004 * rate))
    z["start"] += skip
    details = dict(arrival_ms=round(1000 * arrival / rate, 2), skip=skip)
    if z["usage"] == "rhythm":
        return details
    spans = dict(
        nylon=[(0.014, 0.19), (0.03, 0.25), (0.065, 0.29)],
        bass=[(0.02, 0.24), (0.04, 0.31), (0.06, 0.38)],
        # Ensemble attacks are noisy and vibrato sweeps through the nominal note.
        # Integrate the ring of the pizzicato and several vibrato cycles of the bow.
        violin=[(0.022, 0.23), (0.025, 0.28), (0.03, 0.32)],
        cello=[(0.026, 0.42), (0.03, 0.50), (0.035, 0.55)],
    )
    pitches = []
    for a, b in spans[inst]:
        t = x[skip + round(a * rate) : skip + round(b * rate)]
        if inst in ("violin", "cello"):
            t = t.mean(axis=1)
        pitch = estimate(t, rate, z["root"])
        if pitch is not None:
            pitches.append(round(pitch, 2))
    if len(pitches) < 2 or abs(np.median(pitches)) > 50:
        raise ValueError((z["path"], pitches))
    # Replace the original SFZ tune, since measurements use the native recording.
    z["fine"] = round(float(-np.median(pitches)), 2)
    return dict(details, windows_cents=pitches, tune=z["fine"])
