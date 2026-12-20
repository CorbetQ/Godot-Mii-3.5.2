"""48 kHz offline DSP. Envelopes in seconds, frequencies in Hz, gains in dB."""

import numpy as np
from scipy import ndimage, signal
from bank import RATE as R
from functools import lru_cache

TAU = 2 * np.pi
clip = np.clip


def gain(db):
    return 10 ** (np.asarray(db) / 20)


def clean(x):
    if not np.isfinite(x).all():
        raise FloatingPointError("Non-finite audio")
    return np.clip(x, -32, 32)


def stereo(x, pan=0):
    if x.ndim == 1:
        x = np.column_stack([x, x])
    return x * np.sqrt(np.maximum(0, [1 - pan, 1 + pan]))


def filt(x, cut=10000, kind="lowpass", order=2, q=0.707):
    cut = float(clip(cut, 15, R * 0.47))
    theta = TAU * cut / R
    alpha = np.sin(theta) / (2 * clip(q, 0.35, 12))
    c = np.cos(theta)
    a = [1 + alpha, -2 * c, 1 - alpha]
    b = {
        "lowpass": [(1 - c) / 2, 1 - c, (1 - c) / 2],
        "highpass": [(1 + c) / 2, -1 - c, (1 + c) / 2],
        "bandpass": [alpha, 0, -alpha],
        "notch": [1, -2 * c, 1],
    }[kind]
    y = signal.lfilter(b, a, x, axis=0)
    return signal.lfilter(b, a, y, axis=0) if order == 4 else y


def dynamic(x, cut, p):
    x = np.tanh(x * p.get("drive", 1.0)) / np.tanh(max(0.5, p.get("drive", 1)))
    # Interpolate a log-spaced SVF response bank to avoid coefficient zipper noise.
    steps = 4 if p.get("slope") == 24 else 2
    mode = p.get("filter", "lowpass")
    q = p.get("resonance", 0.707)
    pos = np.log2(clip(cut, 25, 22000))
    low = float(pos.min())
    high = float(pos.max())
    if high - low < 0.05:
        return filt(x, 2**low, mode, steps, q)
    grid = np.linspace(low, high, min(20, 2 + int((high - low) * 3)))
    return sum(
        filt(x, 2**f, mode, steps, q) * np.maximum(0, 1 - np.abs(pos - f) / (grid[1] - grid[0]))
        for f in grid
    )


def envelope(t, gate, conf):
    a, d, s, r, curve = conf
    a = clip(a, 0.0001, 10)
    d = clip(d, 0.0001, 20)
    r = clip(r, 0.0001, 20)
    s = clip(s, 0, 1)
    curve = clip(curve, 0.15, 6)
    v = np.minimum(gate, t)
    return (
        np.where(
            v < a, (np.minimum(v / a, 1)) ** curve, s + (1 - s) * clip(1 - (v - a) / d, 0, 1) ** curve
        )
        * clip(1 - (t - gate) / r, 0, 1) ** curve
    )


def lfo(t, p, rng, bpm):
    rate = clip(bpm / 60 / max(0.01, p["sync"]) if p.get("sync") else p.get("rate", 1), 0.01, 30)
    a = t * rate + p.get("phase", 0)
    mode = p.get("shape", "sine")
    if mode == "random":
        knots = np.arange(np.floor(a.min()), np.ceil(a.max()) + 1)
        y = np.interp(a, knots, rng.uniform(-1, 1, len(knots)))
    elif mode == "square":
        y = np.sign(np.sin(TAU * a))
    elif mode == "triangle":
        y = 4 * abs(a % 1 - 0.5) - 1
    elif mode == "saw":
        y = a % 1 * 2 - 1
    else:
        y = np.sin(TAU * a)
    return y * clip((t - p.get("delay", 0)) / max(0.0001, p.get("fade", 0)), 0, 1)


def delayed(x, samples):
    i = np.arange(len(x))
    if x.ndim == 1:
        return np.interp(i - samples, i, x, left=0, right=0)
    return np.column_stack([delayed(ch, samples) for ch in x.T])


def pan_width(x, width):
    m = x.mean(axis=1, keepdims=True)
    return m + (x - m) * clip(width, 0, 2)


@lru_cache(maxsize=32)
def impulse(mode, decay, pre):
    rng = np.random.default_rng(180)
    n = round(R * clip(decay, 0.08, 6))
    t = np.arange(n) / R
    ir = rng.normal(size=(n, 2)) * np.exp(-6.91 * t[:, None] / decay)
    ir *= np.minimum(1, t[:, None] / (0.003 if mode == "plate" else 0.016))
    ir /= np.linalg.norm(ir, axis=0)
    if mode != "plate":
        for k, ms in enumerate((5, 11, 19, 27, 42)):
            for c in range(2):
                ir[round(0.001 * R * (ms + c * 2)), c] += (0.31 if mode == "room" else 0.18) * (-1) ** k
    return np.pad(ir, ((round(R * pre), 0), (0, 0)))


def block(x, b, bpm, side=None):
    mode = b["type"]
    rate = b.get("rate", 0.35)
    depth = b.get("depth", 0.4)
    hz = b.get("hz", 1500)
    q = b.get("q", 0.707)
    t = np.arange(len(x)) / R
    if mode in ("lowpass", "highpass", "bandpass", "notch"):
        return filt(x, hz, mode, 4 if b.get("slope") == 24 else 2, q)
    if mode == "eq":
        A = gain(b.get("db", 0) / 2)
        w = TAU * clip(hz, 20, 22000) / R
        c = -2 * np.cos(w)
        v = np.sin(w) / (2 * max(0.35, q))
        return signal.lfilter([1 + v * A, c, 1 - v * A], [1 + v / A, c, 1 - v / A], x, axis=0)
    if mode == "saturation":
        k = clip(b.get("drive", 1.35), 0.1, 10)
        return np.tanh(k * x) / k
    if mode in ("compress", "transient", "duck", "limit"):
        level = np.max(np.abs(side if mode == "duck" and side is not None else x), axis=1)

        def track(ms):
            c = np.exp(-1 / (R * max(0.0001, ms * 0.001)))
            return signal.lfilter([1 - c], [1, -c], level)

        if mode == "transient":
            f = clip(1 + depth * (track(2) - track(24)) / (0.01 + track(24)), 0.1, 3)
        else:
            threshold = gain(b.get("db", -2 if mode == "limit" else -16))
            ratio = clip(b.get("ratio", 2), 1, 30)
            if mode == "limit":
                f = np.minimum(1, threshold / (level + 1e-8))
            elif b.get("lookahead_ms", 0) > 0:
                # Offline stereo-linked peak control. Hold the loudest nearby
                # transient, then round both shoulders of its gain envelope.
                # Symmetric filtering changes the gain, never the event position.
                lead = round(R * clip(b["lookahead_ms"], 0.1, 50) * 0.001)
                hold = round(R * clip(b.get("hold_ms", 12), 0, 100) * 0.001)
                detector = ndimage.maximum_filter1d(level, 2 * lead + 1 + hold, origin=hold // 2)
                f = np.minimum(1, (threshold / (detector + 1e-8)) ** (1 - 1 / ratio))
                for _ in range(2):
                    f = ndimage.uniform_filter1d(f, lead + 1)
            else:
                f = np.minimum(1, (threshold / (track(b.get("attack_ms", 10)) + 1e-8)) ** (1 - 1 / ratio))
        return x * f[:, None]
    if mode == "width":
        y = pan_width(x, b.get("amount", 1))
        reflection = clip(b.get("reflection", 0), 0, 0.65)
        if reflection:
            # Early side reflections, above the bass register. The centre
            # stays sample-identical when folded down to a mono speaker.
            centre = filt(filt(x.mean(axis=1), 227, "highpass"), 4900)
            for delay_ms, weight in ((8.3, 0.75), (13.7, -0.5), (21.5, 0.43)):
                lag = round(delay_ms * R / 1000)
                tap = centre[:-lag] * (reflection * weight)
                y[lag:, 0] += tap
                y[lag:, 1] -= tap
        return y
    if mode in ("room", "hall", "plate"):
        ir = impulse(
            mode,
            b.get("decay", {"room": 0.42, "hall": 2.8, "plate": 1.4}[mode]),
            b.get("pre", 0.032 if mode == "hall" else 0.012),
        )
        y = signal.oaconvolve(0.72 * x + 0.28 * x[:, ::-1], ir, axes=0)[: len(x)]
        return filt(filt(y, b.get("hp", 220), "highpass"), b.get("lp", 7000))
    if mode in ("delay", "pingpong"):
        n = max(1, int(clip(b.get("beats", 0.75), 0.03, 4) * R * 60 / bpm))
        y = np.zeros_like(x)
        fb = clip(b.get("feedback", 0.22), -0.72, 0.72)
        for j in range(1, 1 + min(len(x) // n, 26)):
            y[j * n :] += fb ** (j - 1) * (
                x[: -j * n, ::-1] if mode == "pingpong" and j % 2 else x[: -j * n]
            )
        return filt(y, 5900)
    osc = np.sin(TAU * clip(rate, 0.01, 30) * t)
    if mode == "tremolo":
        return x * (1 - depth * 0.5 * (1 + osc[:, None]))
    if mode == "autopan":
        return x * np.sqrt(clip(1 + osc[:, None] * np.array([-depth, depth]), 0, 2))
    if mode == "phaser":
        # Cascaded all-pass stages with slow interpolation.
        y = np.zeros_like(x)
        for weight, fc in [((1 + osc) * 0.5, hz), ((1 - osc) * 0.5, hz * 2.7)]:
            k = np.tan(np.pi * clip(fc, 30, 19000) / R)
            c = (k - 1) / (k + 1)
            z = x
            for _ in range(4):
                z = signal.lfilter([c, 1], [1, c], z, axis=0)
            y += z * weight[:, None]
        return y
    if mode in ("chorus", "vibrato", "flanger"):
        delay = {"chorus": 0.014, "vibrato": 0.005, "flanger": 0.0018}[mode]
        tap = np.stack(
            [
                delayed(
                    x[:, j],
                    delay * R * (1 + 0.88 * clip(depth, 0, 1) * np.sin(TAU * rate * t + j * 1.63)),
                )
                for j in (0, 1)
            ],
            axis=1,
        )
        if mode == "flanger":
            tap += clip(b.get("feedback", 0.3), -0.72, 0.72) * delayed(tap, delay * R)
        return tap
    raise ValueError(mode)


def effects(x, chain, bpm=128, side=None):
    for b in chain:
        if not b.get("enabled", True):
            continue
        mix = clip(b.get("mix", 1), 0, 1)
        if not mix:
            continue
        wet = block(x, b, bpm, side)
        x = clean(x * (1 - mix) + wet * mix)
    return x


def loop_fx(x, chain, bpm):
    # Three prints with overlap-save. Keep only the centre. The longest impulse in
    # this score is under 3 seconds. A full history is used for longer/custom delays.
    size = len(x)
    pad = min(size, round(R * 4.5))
    if any(b["type"] in ("delay", "pingpong") or b.get("decay", 0) + b.get("pre", 0) > 4 for b in chain):
        pad = size
    previous = np.zeros_like(x[-pad:])
    for index in range(3):
        # Feed the next downbeat to lookahead detectors on the verification
        # pass as well. A held note can span the last and first measures.
        ahead = x[:pad]
        wet = effects(np.concatenate([previous, x, ahead]), chain, bpm)[pad : pad + size].astype("f")
        if index == 1:
            centre = wet
        if index == 2 and all(
            b["type"] in ("eq", "highpass", "lowpass", "room", "hall", "compress", "width")
            for b in chain
        ):
            if not np.allclose(centre, wet, atol=2e-6):
                raise ValueError("Unsettled effect return")
        previous = x[-pad:]
    return centre
