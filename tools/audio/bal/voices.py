"""Seven original, deterministic wind / glass multisamples for the Plaza HD score.

Offline only. The Android sampler gates the sustained recordings and supplies
their release, pan and shared room. The glass's decay is intrinsic.
"""
from pathlib import Path
import json

import numpy as np
from scipy import signal

HERE = Path(__file__).resolve().parent
CATALOG = json.loads((HERE / "presets.json").read_text(encoding="utf-8"))
PATCHES = CATALOG["patches"]
RATE = CATALOG["rate"]
TAU = np.pi * 2
ARTS = ("short", "long", "accent")


def _rise(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def _wind(name, p, f, t, art, rng):
    # A different tongue, embouchure and opening response for each articulation.
    linked = art == "long"
    a = {"short": 1.0, "long": 0.68, "accent": 1.34}[art]
    flutter = np.sin(TAU * p["vibrato_hz"] * t + 0.13 * np.sin(TAU * 1.7 * t))
    vibrato = _rise((t - 0.127) / 0.185) * flutter * p["vibrato_ct"]
    scoop = p["bend_ct"] * a * np.exp(-t / 0.017)
    if name in ("tuba", "brass", "bassoon"):
        scoop += 8 * a * np.exp(-((t - .048) / .025)**2)
    wobble = np.interp(t, np.arange(64) / 25, rng.standard_normal(64))
    phase = (TAU * f / RATE) * np.cumsum(np.exp2((scoop + vibrato + 0.95 * wobble) / 1200))
    breath = signal.sosfilt(signal.butter(2, [780, 4300], "band", fs=RATE, output="sos"),
                            rng.standard_normal(t.size))
    breath = breath * p["breath"] * (1 + 5.4 * a * np.exp(-t / 0.043))
    pressure = 1 + np.exp(-t / 0.092) * (a - .56) + .032 * flutter + .012 * wobble
    bright = p["brightness"] * pressure * (0.32 + .68 * _rise(t / .026))
    sound = np.zeros_like(phase)
    if name == "whistle":
        # A soft triangle colours the sine. Even harmonics speak momentarily
        # while the wind builds, then the tone settles into an almost pure F5.
        sound = np.sin(phase)
        for k in (3, 5, 7):
            sound += (.52 / k ** 2) * (-1)**(k//2) * bright * np.sin(k * phase)
        sound += (.076 + .126 * np.exp(-t/.037)) * bright * np.sin(2 * phase + .34)
    elif name == "clarinet":
        # Rounded square wave of a closed pipe with weak even partials
        # leaking through the holes. The open register is paler.
        for k in range(1, 16):
            if k * f > 11500:
                break
            tone = (1 if k % 2 else .098) / k
            if k > 1:
                tone *= np.exp(-((k*f) / 2700) ** 2) * bright
            sound += tone * np.sin(k * phase + .26 * k ** .62)
    elif name == "accordion":
        # Unequal reeds prevent complete cancellation on long notes. The
        # bellows swell into a song but close quickly for short offbeats.
        for side, weight in ((-1, .63), (1, .37)):
            phi = phase * 2 ** (side * p["reeds_ct"] / 2400)
            for k, level in enumerate((1, .35, .29, .235, .21, .19, .115, .085, .072, .051, .041, .041, .033, .027), 1):
                level *= np.exp(-((k*f) / 3850) ** 2)
                if k > 1:
                    level *= bright
                sound += weight * level * np.sin(k * phi + .19 * k**1.67 + side * (.12 - .16 * k))
        if linked:
            sound *= .93 + .14 * _rise(t / .18) + .072 * np.sin(TAU * 1.6 * t)
        else:
            sound *= .63 + .37 * np.exp(-t / .134)
        # Short, felt-damped key noise, derived from bellows motion.
        mechanism = signal.sosfilt(signal.butter(2, [320, 2200], "band", fs=RATE, output="sos"), rng.standard_normal(t.size))
        sound += (1.25 * p["breath"]) * mechanism * np.exp(-((t - .015) / .009)**2)
    else:
        # Measured in hertz, not multiples of the key. Fixed bell resonances
        # and a moving double-reed formant keep the instruments distinct.
        for k in range(1, 20):
            hz = k * f
            if hz > 7200:
                break
            if name == "bassoon":
                center = 436 + 112 * np.exp(-t / .055) * a + 15 * flutter
                tube = np.exp(-((hz - center) / 168) ** 2)
                reed = .42 * np.exp(-((hz - 1080) / 275) ** 2)
                colour = (.51 + p["resonance"] * (1.81 * tube + reed)) / k ** .94
            elif name == "tuba":
                horn = 1.18 * np.exp(-((hz - 238) / 143) ** 2) + .5 * np.exp(-((hz - 508) / 210) ** 2)
                colour = (.91 + p["resonance"] * horn) / k ** 1.07
            elif name == "brass":
                horn = 1.05 * np.exp(-((hz - 785) / 335) ** 2) + .49 * np.exp(-((hz - 1450) / 480) ** 2)
                colour = (.79 + p["resonance"] * horn) / k ** .89
            else:
                raise ValueError(name)
            if k > 1:
                colour *= bright * ((.84 if linked else 1.0) ** min(3, k * .6))
            sound += colour * np.sin(k * phase + .31 * k ** .7)
    if name in ("tuba", "brass"):
        # Slightly lag the bell resonance behind the first lip buzz.
        sound += .24 * a * np.sin(2 * phase + .6) * np.exp(-((t - .049) / .026)**2)
    body = (.86 if linked else .73) + (.36 if linked else .58) * np.exp(-t / .118)
    return (sound + breath) * body * (1 + .015 * wobble + .016 * flutter)


def soft_layer(name, velocity):
    layer = CATALOG["soft_layer"]
    return name in layer["instruments"] and velocity <= layer["max_velocity"]


def sample(name, root, art, edit=None, *, soft=False):
    """Mono float32 at 48 kHz. 'long' = 112800 frames, the others = 48000."""
    index = tuple(PATCHES).index(name)
    if not 24 <= root <= 96 or art not in ARTS:
        raise ValueError((root, art))
    p = PATCHES[name].copy()
    if edit:
        for key, (_, lo, hi, _) in CATALOG["schema"].items():
            if key in p and key in edit:
                p[key] = float(np.clip(edit[key], lo, hi))
    if soft:
        # The desk edits both layers by the same amount.
        for key, base in CATALOG["soft_layer"]["edit"].items():
            _, lo, hi, _ = CATALOG["schema"][key]
            p[key] = float(np.clip(base + (p[key] - PATCHES[name][key]), lo, hi))
    rng = np.random.default_rng(CATALOG["seed"] + index * 1000 + root * 4 + ARTS.index(art))
    t = np.arange(round(RATE * (2.35 if art == "long" else 1))) / RATE
    f = 440 * 2 ** ((root - 69) / 12)
    if name == "bell":
        phase = TAU * f * t
        index = p["fm"] * np.exp(-t / .047) * p["brightness"]
        wave = np.sin(phase + index * np.sin(2.707 * phase))
        wave += .14 * p["brightness"] * np.exp(-t / .087) * np.sin(2.39 * phase)
        wave *= np.exp(-1000 * t / p["decay_ms"])
    else:
        wave = _wind(name, p, f, t, art, rng)
    attack = p["attack_ms"] * {"short": .88, "accent": .7, "long": 1.12}[art]
    x = np.tanh(p["drive"] * wave) * _rise(t * 1000 / attack)
    x = signal.sosfilt(signal.butter(2, [24, p["cutoff_hz"]], "band", fs=RATE, output="sos"), x)
    scale = .12 / max(1e-8, np.sqrt(np.mean(x[:RATE // 5] ** 2)))
    x *= min(scale, .86 / max(abs(x).max(), 1e-8))
    # A safety ramp after the longest played release, not an instrument decay.
    x[-240:] *= _rise(np.linspace(1, 0, 240))
    if not np.isfinite(x).all():
        raise ValueError(name)
    return x.astype(np.float32)
