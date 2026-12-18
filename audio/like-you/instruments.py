"""Small original instrument bank. All oscillators, resonances and noise are local."""

import numpy as np
from scipy import signal
from math import pi
from functools import lru_cache

RATE = 48000
BEAT = 60 / 132
CYCLE = round(RATE * BEAT * 192)
TAU = 2 * pi


def filt(x, freq, kind="low", order=2):
    return signal.sosfilt(signal.butter(order, freq, kind, fs=RATE, output="sos"), x)


def noise(t, rng, lo, hi):
    z = filt(rng.standard_normal(len(t)), [lo, hi], "band")
    return z / (z.std() + 1.0e-8)


def strike(t, a=0.002):
    return -np.expm1(-t / a)


def gate(t, d, r):
    return np.exp(-np.maximum(t - d, 0) / r)


@lru_cache(maxsize=256)
def percussion(name, variant):
    rng = np.random.default_rng(1320 + variant)
    t = (
        np.arange(
            int(
                RATE
                * dict(kick=0.37, snare=0.31, clap=0.24, hat=0.18, shake=0.16, stick=0.14, bongo=0.28)[
                    name
                ]
            )
        )
        / RATE
    )
    ex = np.exp
    if name == "kick":
        u = TAU * (67 * t + 1.12 * strike(t, 0.011) + 0.38 * strike(t, 0.002))
        x = np.tanh(1.6 * np.sin(u)) * ex(-t / 0.063) * strike(t, 0.0013)
        x += 0.065 * ex(-t / 0.004) * noise(t, rng, 480, 2500)
    if name == "snare":
        u = TAU * (183 * t + 0.2 * strike(t, 0.006))
        x = 0.50 * np.sin(u) * ex(-t / 0.041) + 0.18 * np.sin(1.72 * u) * ex(-t / 0.023)
        x = x + 0.36 * noise(t, rng, 550, 6600) * ex(-t / 0.049)
    if name == "clap":
        x = sum(
            ex(-np.maximum(0, t - a) / r) * (t >= a) * b
            for a, r, b in [(0, 0.004, 0.8), (0.008, 0.003, 0.6), (0.015, 0.006, 1), (0.025, 0.037, 0.7)]
        )
        x *= noise(t, rng, 950, 2450) * 0.4
    if name == "hat":
        u = TAU * t
        metal = sum(np.sin(u * f0) for f0 in (4528, 6312, 7451, 8764, 9345)) * 0.17
        x = (noise(t, rng, 4900, 11400) * 0.47 + metal) * ex(-t / (0.019 + 0.002 * (variant % 4)))
    if name == "shake":
        x = noise(t, rng, 3200, 9000) * strike(t, 0.011) * ex(-t / 0.027)
    if name in ("bongo", "stick"):
        f = (355 if name == "bongo" else 871) * (1 + 0.12 * (variant % 3))
        u = TAU * (t * f + 0.21 * strike(t, 0.006))
        x = (np.sin(u) + 0.32 * np.sin(1.55 * u) + 0.25 * np.sin(2.42 * u) * ex(-t / 0.015)) * ex(
            -t / (0.043 if name == "bongo" else 0.019)
        )
        x += 0.18 * noise(t, rng, 800, 5500) * ex(-t / 0.003)
    return (x * strike(t, 0.0005) * np.minimum(1, (t[-1] - t) * 120)).astype("f")


def voice(kind, n, duration, variant, slide):
    rng = np.random.default_rng(4031 + variant + n * 21)
    f = 440 * 2 ** ((n - 69) / 12)
    d = duration * BEAT
    r = {"bell": 1.1, "keys": 0.8, "whistle": 0.28, "bass": 0.24, "brass": 0.34, "bubble": 0.21}.get(
        kind, 0.46
    )
    t = np.arange(round((d + r) * RATE)) / RATE
    sin = np.sin
    ex = np.exp

    # A pitch gesture is the integral of a short exponential glide.
    def sweep(semi, time):
        return (2 ** (semi / 12) - 1) * time * strike(t, time)

    u = TAU * f * (t + sweep(slide, 0.038))
    if kind == "bass":
        u += TAU * f * sweep(0.45, 0.019)
        edge = ex(-t / 0.05)
        x = (
            sin(u)
            + (0.31 + 0.30 * edge) * sin(2 * u + 0.16)
            + (0.10 + 0.15 * edge) * sin(3 * u)
            + 0.086 * edge * sin(5 * u)
        )
        x = np.tanh(x * 1.1) * strike(t, 0.004) * (0.24 + 0.78 * ex(-t / 0.111)) * gate(t, d, 0.029)
    elif kind == "keys":
        # Tine, tone bar and modulated third partial.
        x = (
            0.87 * sin(u + 0.44 * ex(-t / 0.15) * sin(2 * u))
            + 0.18 * sin(2.001 * u + 0.18)
            + 0.057 * sin(3.008 * u) * ex(-t / 0.28)
        )
        x += 0.095 * ex(-t / 0.042) * sin(5.04 * u) + 0.035 * sin(6.91 * u) * ex(-t / 0.016)
        x *= strike(t, 0.003) * ex(-t / 0.67) * gate(t, d, 0.103)
    elif kind in ("pizz", "cello", "funk", "pluck"):
        tau = {"pizz": 0.168, "cello": 0.217, "funk": 0.118, "pluck": 0.147}[kind]
        u += TAU * f * sweep({"pizz": 0.14, "cello": 0.23, "funk": 0.55, "pluck": 1.4}[kind], 0.028)
        if kind in ("pizz", "cello"):
            point = 0.18 + 0.014 * variant
            x = 0
            for k in range(1, 11):
                if k * f > 9000:
                    break
                g = sin(pi * point * k) / (sin(pi * point) * k**1.48)
                x += g * sin(k * u * (1 + 0.000052 * k * k) + 0.1 * k) * ex(-t * (k - 1) * 2.65)
            x += 0.072 * noise(t, rng, 850, 5600) * ex(-t / 0.009)
            # Bridge and soundboard resonances
            x = 0.86 * x + 0.15 * filt(x, [310, 640], "band", 1) + 0.14 * filt(x, [720, 1630], "band", 1)
        elif kind == "funk":
            color = 0.76 * ex(-t / 0.052)
            x = np.tanh(1.2 * sin(u + (0.32 + color) * sin(u)) + 0.25 * sin(2 * u) + 0.12 * sin(3 * u))
            x += 0.15 * sin(5 * u) * ex(-t / 0.047) + 0.08 * noise(t, rng, 410, 2330) * ex(-t / 0.012)
        else:
            x = sin(u + 0.75 * ex(-t / 0.09) * sin(u)) + 0.24 * sin(2 * u + 0.2)
        x *= strike(t, 0.0019) * ex(-t / tau) * gate(t, d, 0.046)
    elif kind in ("marimba", "xylo", "bell"):
        modes = {
            "marimba": [(1, 1, 0.273), (4.014, 0.29, 0.068), (9.98, 0.077, 0.022)],
            "xylo": [(1, 1, 0.156), (3.015, 0.345, 0.033), (6.22, 0.16, 0.017)],
            "bell": [
                (1, 1, 0.37),
                (2.014, 0.38, 0.27),
                (2.738, 0.18, 0.17),
                (4.23, 0.09, 0.13),
                (5.56, 0.042, 0.08),
            ],
        }
        x = sum(
            vol * sin(u * multiple) * ex(-t / decay)
            for multiple, vol, decay in modes[kind]
            if f * multiple < 11000
        )
        x += 0.056 * noise(t, rng, 490, 3250) * ex(-t / 0.008)
        x *= strike(t, 0.0013) * gate(t, d, 0.122 if kind == "bell" else 0.061)
    elif kind == "bubble":
        u += TAU * f * sweep(-2.2, 0.012)
        x = (sin(u) + 0.065 * sin(2 * u)) * strike(t, 0.00165) * ex(-t / 0.099) * gate(t, d, 0.023)
    elif kind == "brass":
        u += TAU * f * sweep(-0.48, 0.028)
        x = (
            sin(u)
            + 0.53 * sin(2 * u + 0.37)
            + 0.33 * sin(3 * u + 0.54)
            + 0.23 * sin(4 * u - 0.1) * ex(-t / 0.13)
            + 0.074 * sin(5 * u)
        )
        x = np.tanh(x * 0.88) * strike(t, 0.012) * (0.49 + 0.52 * ex(-t / 0.135)) * gate(t, d, 0.037)
    elif kind == "whistle":
        u += TAU * f * sweep(-0.76, 0.020) + 0.0023 * f / 5.15 * strike(
            np.maximum(t - 0.068, 0), 0.11
        ) * sin(TAU * 5.15 * t)
        x = sin(u) + 0.083 * sin(u * 2) + 0.034 * sin(u * 3 + 0.4)
        x += noise(t, rng, 1350, 6200) * (0.018 + 0.025 * ex(-t / 0.039))
        x *= strike(t, 0.017) * (0.72 + 0.23 * ex(-t / 0.16)) * gate(t, d, 0.039)
    else:
        raise ValueError(kind)
    x *= np.minimum(1, (t[-1] - t) * 100)
    return x.astype("f")


class Take:
    def __init__(self, length=CYCLE, seed=12):
        self.n = length
        self.loop = length == CYCLE
        self.rng = np.random.default_rng(seed)
        self.dry = np.zeros((length, 2), dtype="f")

    def write(self, beat, x, v, pan):
        pos = round(beat * BEAT * RATE)
        if self.loop:
            pos %= self.n
        assert pos >= 0
        count = min(len(x), self.n - pos)
        gains = (np.sqrt(0.5 * (1 - pan)), np.sqrt(0.5 * (1 + pan)))
        for ch, g in enumerate(gains):
            self.dry[pos : pos + count, ch] += x[:count] * (v * g)
            if self.loop and count < len(x):
                self.dry[: len(x) - count, ch] += x[count:] * (v * g)

    def hit(self, beat, kind, vol, pan=0):
        self.write(
            beat, percussion(kind, int(self.rng.integers(6))), vol * self.rng.uniform(0.945, 1.055), pan
        )

    def play(self, beat, kind, n, dur, vol, pan=0, slide=0, echo=False):
        x = voice(kind, n, dur, int(self.rng.integers(5)), slide)
        level = vol * self.rng.uniform(0.963, 1.037)
        self.write(beat, x, level, pan)
        if echo:
            # Print the dotted-eighth reflections on the same stem.
            self.write(beat + 0.75, x, level * 0.17, -pan)
            self.write(beat + 1.5, x, level * 0.041, pan * 0.5)

    def print_fx(self, level):
        # A finite impulse response shorter than a pass: the first block
        # of this convolution includes the tail of the preceding full pass.
        ir = np.random.default_rng(580)
        N = int(RATE * 0.60)
        result = self.dry.copy()
        for ch in range(2):
            t = np.arange(N) / RATE
            h = filt(ir.standard_normal(N), 5250)
            h *= np.exp(-t * 12) * strike(np.maximum(t - 0.019, 0), 0.016)
            h *= 0.68 / np.linalg.norm(h)
            for ms, g in [(17, 0.55), (31, 0.33), (47, -0.28), (59, 0.22)]:
                h[int((ms + ch * 4) * RATE / 1000)] += g
            sig = self.dry[:, ch] + 0.32 * self.dry[:, 1 - ch]
            wrap = N if self.loop else 0
            padded = np.pad(sig, (wrap, 0), mode="wrap")
            wet = signal.oaconvolve(padded, h.astype("f"))[wrap : wrap + self.n]
            result[:, ch] += wet * level
            x = result[:, ch]
            cut = filt(np.r_[x[-RATE:] if self.loop else np.zeros(RATE), x], 26, "high")
            result[:, ch] = cut[RATE:]
        return result
