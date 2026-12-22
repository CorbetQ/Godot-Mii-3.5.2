"""Deterministic polyphonic instrument rack. Float64 until stem summation."""

import json
from functools import lru_cache
import numpy as np
from scipy import signal
from bank import Sampler, RATE as R, ROOT
from dsp import clean, stereo, TAU, clip, envelope, lfo, pan_width, dynamic, effects, filt, gain


@lru_cache(maxsize=256)
def table(mode, partials, duty=0.5):
    t = np.arange(2048) / 2048
    if mode == "sine":
        a = np.sin(TAU * t)
    elif mode == "air":
        a = sum(
            np.sin(TAU * k * t + 0.11 * k) * v
            for k, v in enumerate([0, 1, 0.17, 0.115, 0.028, 0.052, 0.015])
            if k <= partials
        )
    elif mode == "reed":
        a = sum(
            np.sin(TAU * k * t) * v
            for k, v in enumerate([0, 1, 0.38, 0.09, 0.19, 0.04, 0.05, 0.024])
            if k <= partials
        )
    elif mode == "saw":
        a = sum(-np.sin(TAU * k * t) / k for k in range(1, partials + 1))
    elif mode == "triangle":
        a = sum(np.cos(TAU * k * t) / k**2 for k in range(1, partials + 1, 2))
    elif mode == "square":
        a = sum(
            np.cos(TAU * k * (t - duty / 2)) * np.sin(np.pi * k * duty) / k
            for k in range(1, partials + 1)
        )
    else:
        raise ValueError(mode)
    return np.r_[a, a[0]] / max(1e-8, np.max(np.abs(a)))


def osc(w, phase, hz, duty=0.5):
    n = max(1, min(96, int(21500 / max(10, hz))))
    u = phase % 1 * 2048
    i = u.astype(int)
    frac = u - i
    tab = table(w, n, round(float(clip(duty, 0.05, 0.95)), 3))
    return tab[i] + (tab[i + 1] - tab[i]) * frac


def fundamental_phase(y, hz):
    """Estimate the sine phase in cycles from the body of a recorded attack."""
    end = min(len(y), round(0.135 * R))
    window = np.hanning(end)
    ref = np.exp(-1j * TAU * np.cumsum(hz[:end] / R))
    # A sine of zero phase projects onto the negative imaginary axis.
    return np.angle(1j * np.sum(window * y[:end].mean(axis=1) * ref)) / TAU


def analog(p, hz, t, m, rng, phase_offset=0):
    # Two-times oversampling for oscillator sync followed by a polyphase filter.
    sync = any(a.get("sync") for a in p["osc"])
    rate = R * (2 if sync else 1)
    f = np.repeat(hz, 2) if sync else hz
    time = np.arange(len(f)) / rate
    root = np.cumsum(f / rate) + phase_offset
    x = np.zeros_like(f)
    for a in p["osc"][:3]:
        ratio = 2 ** ((a.get("semi", 0) + a.get("cents", 0) / 100) / 12)
        phase = root * ratio + a.get("phase", 0)
        if a.get("sync"):
            phase = root % 1 * ratio + a.get("phase", 0)
        phase += p.get("drift", 0.006) * np.sin(TAU * time * 0.37 + rng.random() * 6)
        x += a["level"] * osc(a["wave"], phase, f.max() * ratio, a.get("pw", 0.5))
    x += p.get("sub", 0) * np.sin(np.pi * root)
    if sync:
        x = signal.resample_poly(x, 1, 2)
    noise = rng.normal(size=len(t))
    if p.get("noise_type") == "pink":
        noise = sum(filt(noise, fc) * np.sqrt(R / fc) for fc in (80, 320, 1280, 5120, 15000)) / 5
    return x + noise * (p.get("noise", 0) + m("noise"))


def fm(p, hz, t, m, n, v, d):
    # Operators 4 to 1. Self-feedback uses the preceding sample with a
    # bounded three-pass expansion, not an unbounded algebraic loop.
    waves = [None] * 4
    for i in reversed(range(4)):
        a = p["ops"][i]
        f = a.get("fixed", 0) or hz * a.get("ratio", 1)
        phase = TAU * (f * t if np.ndim(f) == 0 else np.cumsum(f / R))
        for j in range(i + 1, 4):
            phase += waves[j] * a.get("from", [0] * 4)[j] * (1 + m("index"))
        y = np.sin(phase)
        if a.get("feedback"):
            for _ in range(3):
                y = np.sin(phase + np.r_[0, y[:-1]] * clip(a["feedback"], -0.79, 0.79))
        waves[i] = (
            y
            * envelope(t, d, a["env"])
            * a["level"]
            * (v / 100) ** a.get("velocity", 0.45)
            * 2 ** (a.get("track", 0) * (n - 60) / 12)
        )
    return sum(y * a.get("out", 0) for y, a in zip(waves, p["ops"]))


def physical(p, hz, t, rng):
    if p.get("model") == "modal":
        return sum(
            vol * np.sin(TAU * np.cumsum(hz * multiple / R)) * np.exp(-t / tau)
            for multiple, vol, tau in p["modes"]
            if multiple * hz.max() < 21500
        )
    length = int(clip(round(R / hz[0] - 0.5), 4, 4000))
    pulse = rng.normal(0, 0.35, length)
    pulse -= np.roll(pulse, max(1, int(length * p.get("pluck", 0.22))))
    # Delay loop with two-tap damping. Feed the string's bridge into body modes.
    x = np.zeros(len(t) + length)
    x[:length] = pulse
    fb = clip(p.get("damping", 0.986), 0, 0.9997)
    for pos in range(length, len(x) - length, length):
        s = x[pos - length : pos]
        x[pos : pos + length] = fb * 0.5 * (s + np.roll(s, 1))
    x = x[: len(t)]
    return x + 0.32 * filt(x, 280, "bandpass", 2, 1.3) + 0.21 * filt(x, 690, "bandpass", 2, 1.6)


def wave(p, hz, t, m, rng):
    u = np.cumsum(hz / R)
    a = osc(p["tables"][0], u, hz.max())
    b = osc(p["tables"][1], u, hz.max())
    breath = filt(rng.standard_normal(len(t)), 2900, "bandpass")
    return (
        a
        + (b - a) * clip(p.get("morph", 0.23) + m("morph"), 0, 1)
        + breath * clip(p.get("breath", 0.035) + m("noise"), 0, 0.3)
    )


class Rack:
    def __init__(self, seed=5107):
        self.sampler = Sampler()
        self.seed = seed
        self.count = 0
        self.presets = json.loads((ROOT / "presets.json").read_text())["patches"]

    def voice(self, id, n, d, v=85, bpm=128, slide=0, edit=None, bypass=False, overrides=None):
        p = self.presets[id] | (edit or {})
        if overrides:
            p.update(overrides)
        rng = np.random.default_rng(self.seed + self.count)
        self.count += 1
        d = float(clip(d, 0.005, 20))
        v = float(clip(v, 1, 127))
        n = int(clip(n, 0, 127))
        length = round((d + clip(p["amp"][3], 0.005, 20)) * R)
        t = np.arange(length) / R
        envs = {k: envelope(t, d, p[k]) for k in ("amp", "tone", "pitch")}
        sources = envs | dict(velocity=v / 127, key=(n - 60) / 60, random=rng.uniform(-1, 1))
        for i, spec in enumerate(p["lfo"]):
            sources["lfo" + str(i + 1)] = lfo(t, spec, rng, bpm)
        mods = {}
        for source, dest, depth, curve in p["routes"]:
            val = sources[source]
            mods[dest] = mods.get(dest, 0) + np.sign(val) * np.abs(val) ** clip(curve, 0.12, 6) * depth

        def m(k):
            return mods.get(k, 0)

        cents = clip(p.get("fine", 0), -100, 100)
        trans = clip(p.get("semi", 0), -24, 24)
        bend = m("pitch") + slide * np.exp(-t / max(0.002, p.get("glide", 0.026)))
        if p.get("sweep"):
            bend += p["sweep"] * clip(1 - t / p.get("sweep_s", 0.042), 0, 1) ** 2
        f = clip(440 * 2 ** ((n + trans - 69 + cents * 0.01 + bend) / 12), 15, 19500)
        dry = np.zeros((length, 2))
        if "sample" in p:
            y = self.sampler.play(
                p["sample"],
                n + int(trans),
                v,
                d,
                p.get("sample_release", p["amp"][3]),
                cents,
                p.get("zone"),
                p.get("roots", {}).get(str(n + int(trans))),
            )
            if np.any(bend):
                position = np.r_[0, np.cumsum(2 ** (bend[:-1] / 12))]
                y = np.stack(
                    [np.interp(position, np.arange(len(y)), c, left=0, right=0) for c in y.T], axis=1
                )
            dry[: min(length, len(y))] = y[:length] * p.get("sample_gain", 1)
        voices = int(clip(p.get("unison", 1), 1, 8))
        phase = fundamental_phase(dry, f) if p.get("align_phase") and "sample" in p else 0
        for det in np.linspace(-1, 1, voices) if voices > 1 else [0]:
            hz = f * 2 ** (det * p.get("spread", 0) / 1200)
            kind = p["engine"]
            if kind == "analog":
                y = analog(p, hz, t, m, rng, phase)
            elif kind == "wave":
                y = wave(p, hz, t, m, rng)
            elif kind == "fm":
                y = fm(p, hz, t, m, n, v, d)
            elif kind == "physical":
                y = physical(p, hz, t, rng)
            elif kind == "sample":
                break
            else:
                raise ValueError(kind)
            dry += stereo(y, det * 0.54) * p.get("synth_gain", 1) / voices
        cutoff = p["cutoff"] * 2 ** (m("cutoff") + p.get("tracking", 0.15) * (n - 60) / 12)
        dry = np.column_stack([dynamic(ch, cutoff, p) for ch in dry.T])
        dry *= ((envs["amp"] * clip(1 + m("amp"), 0, 2)) * gain(p["db"]) * (v / 100) ** 0.69)[:, None]
        dry *= np.minimum(1, np.maximum(0, (t[-1] - t) / 0.004))[:, None]
        pan = clip(p.get("pan", 0) + m("pan"), -1, 1)
        dry = pan_width(dry, p.get("width", 1)) * np.sqrt(np.stack([1 - pan, 1 + pan], axis=-1))
        return clean(dry if bypass else effects(dry, p.get("fx", []), bpm))

    def track(self, events, seconds, bpm, loop=True, bypass=False, edit=None):
        out = np.zeros((round(seconds * R), 2), "f")

        def place(x, pos):
            end = min(len(out) - pos, len(x))
            if end <= 0:
                return
            out[pos : pos + end] += x[:end]
            if loop and end < len(x):
                out[: len(x) - end] += x[end:]

        for id in sorted({e["id"] for e in events}):
            patch = self.presets[id] | (edit or {})
            voices = []
            mode = patch.get("mode", "poly")
            limit = 1 if mode != "poly" else int(clip(patch.get("poly", 12), 1, 32))
            for e in sorted((e for e in events if e["id"] == id), key=lambda e: e["at"]):
                pos = round(e["at"] * R)
                keep = []
                for voice in voices:
                    if voice[0] + len(voice[1]) <= pos:
                        place(voice[1], voice[0])
                    else:
                        keep.append(voice)
                voices = keep
                slide = e.get("slide", 0)
                if mode == "legato" and voices:
                    slide = voices[-1][2] - e["note"]
                off = e.get("off_by", patch.get("off_by", 0))

                def cut(voice):
                    start, y, _n, _g = voice
                    end = min(pos - start + round(R * 0.009), len(y))
                    y[pos - start : end] *= np.linspace(1, 0, end - (pos - start))[:, None]
                    place(y[:end], start)

                for k in reversed(range(len(voices))):
                    if off and voices[k][3] == off:
                        cut(voices.pop(k))
                if len(voices) >= limit:
                    policy = patch.get("priority", "oldest")
                    idx = min(
                        range(len(voices)),
                        key=lambda k: (
                            voices[k][2] if policy == "low" else -voices[k][2] if policy == "high" else k
                        ),
                    )
                    cut(voices.pop(idx))
                y = self.voice(
                    id, e["note"], e["duration"], e["velocity"], bpm, slide, edit, bypass, e.get("patch")
                )
                voices.append(
                    (
                        pos,
                        stereo(y, e.get("pan", 0)) * e.get("level", 1),
                        e["note"],
                        e.get("group", patch.get("group", 0)),
                    )
                )
            for start, y, _, _ in voices:
                place(y, start)
        return out
