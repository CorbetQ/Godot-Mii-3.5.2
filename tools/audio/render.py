"""Rebuild stems from score.json. Render work buses individually, never per-mix takes."""

import sys, json, subprocess, os, time
from pathlib import Path
import numpy as np
from scipy import signal
import soundfile as sf
from bank import ROOT, CACHE, RATE, save
from dsp import gain, loop_fx, effects
from synth import Rack
from concurrent.futures import ProcessPoolExecutor
import mido

# Use the existing editor's K-weighted programme meter unchanged.
sys.path.insert(0, str(ROOT.parents[1] / "audio/like-you"))
import importlib.util

spec = importlib.util.spec_from_file_location(
    "editor_meter", ROOT.parents[1] / "audio/like-you/render.py"
)
editor_meter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(editor_meter)
meter = editor_meter.meter
SCORE = json.loads((ROOT / "score.json").read_text())
PRESETS = json.loads((ROOT / "presets.json").read_text())
OUT = CACHE / "masters"
MOBILE = ROOT.parents[1] / "mobile/art/hand"
NAMES = ["share_drums", "share_bass", "share_ensemble", "share_reading"]


def events(track, slow):
    bpm = SCORE["tempo"][slow]
    if slow and track == "drums":
        return []
    result = []
    for e in SCORE["tracks"][track]:
        data = e | (e.get("reading", {}) if slow else {})
        data["at"] = data["beat"] * 60 / bpm + data.get("strum_ms", 0) * 0.001
        data["duration"] = data["duration_beats"] * 60 / bpm
        result.append(data)
    return result


def midi(slow):
    tempo = SCORE["tempo"][slow]
    song = mido.MidiFile(ticks_per_beat=960)
    for i, track in enumerate(SCORE["tracks"]):
        notes = events(track, slow)
        if not notes:
            continue
        t = mido.MidiTrack()
        song.tracks.append(t)
        t.append(mido.MetaMessage("track_name", name=track))
        t.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(tempo)))
        t.append(mido.MetaMessage("key_signature", key="D"))
        chan = 9 if track == "drums" else i
        changes = []
        for e in notes:
            start = round(e["at"] * 16 * tempo)
            end = round((e["at"] + e["duration"]) * 16 * tempo)
            for at, is_on in [(start, True), (end, False)]:
                changes.append((at, is_on, e["id"], e["note"], e["velocity"]))
        prev = 0
        for at, is_on, id, n, v in sorted(changes):
            if is_on:
                t.append(mido.MetaMessage("marker", text=id, time=at - prev))
                prev = at
            t.append(
                mido.Message(
                    "note_on" if is_on else "note_off",
                    note=n,
                    velocity=v if is_on else 0,
                    channel=chan,
                    time=at - prev,
                )
            )
            prev = at
        t.append(mido.MetaMessage("end_of_track", time=max(0, 128 * 960 - prev)))
    song.save(OUT / f"De-main-en-main-{tempo}.mid")


def bus(item):
    track, slow = item
    rack = Rack(SCORE["seed"] + list(SCORE["tracks"]).index(track))
    bpm = SCORE["tempo"][slow]
    x = rack.track(events(track, slow), [60, 80][slow], bpm)
    fx = PRESETS["buses"]
    wet = fx["hall" if slow else "room"] | {"mix": SCORE["wet"][track][slow]}
    chain = [*fx["mix"], *fx.get("tracks", {}).get(track, []), wet]
    x = loop_fx(x, chain, bpm)
    print(track, bpm, round(float(meter(x)), 2), round(float(abs(x).max()), 4), flush=True)
    np.save(CACHE / f"{track}{slow}.npy", x)
    save(CACHE / f"{track}{slow}.json", sorted(rack.sampler.used))


def wav(name, x):
    assert abs(x).max() < 1, name
    r = np.random.default_rng(6881)
    # TPDF at 1 LSB applied only at the final depth reduction. libsndfile truncates.
    sf.write(
        OUT / (name + ".wav"),
        x + (r.uniform(size=x.shape) - r.uniform(size=x.shape) + 0.5) / 8388608,
        RATE,
        subtype="PCM_24",
    )


def decode(path):
    raw = subprocess.check_output(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-"])
    return np.frombuffer(raw, "<f").reshape(-1, 2)


def peak(x):
    return float(20 * np.log10(max(abs(signal.resample_poly(ch, 4, 1)).max() for ch in x.T)))


def metrics(x):
    return dict(
        lufs=round(float(meter(x)), 2),
        true_peak=round(peak(x), 2),
        mono=round(float(meter(x.mean(axis=1, keepdims=True).repeat(2, axis=1))), 2),
    )


def finish():
    def group(track, slow=0):
        return np.load(CACHE / f"{track}{slow}.npy") * float(gain(SCORE["mix"][track]))

    drums = group("drums")
    bass = group("bass")
    harmony = [k for k in SCORE["tracks"] if k not in ("drums", "bass")]
    other = sum(group(k) for k in harmony)
    slow = sum(group(k, 1) for k in harmony) + 0.68 * group("bass", 1)
    # Leave space for the nylon and high mids to come forward in B. Apply
    # the same gain once for both rhythm tracks in both arrangements.
    fast_gain = float(gain(-22.9 - meter(drums + bass)))
    drums *= fast_gain
    bass *= fast_gain
    a = drums + bass
    low = 0.0
    high = 4.0
    for i in range(9):
        f = (low + high) / 2
        if meter(a + f * other) < -20:
            low = f
        else:
            high = f
    other *= f
    slow *= float(gain(-23 - meter(slow)))
    mixes = [a, a + other, slow]
    stats = {"mixes": {id: metrics(x) for id, x in zip("ABC", mixes)}, "encoding": {}}
    print(stats, flush=True)
    MOBILE.mkdir(exist_ok=True, parents=True)
    for name, x in zip(NAMES + list("ABC"), [drums, bass, other, slow] + mixes):
        wav(name, x)
        if name not in NAMES:
            continue
        rows = {}
        for bitrate in [160, 192]:
            dest = CACHE / f"{name}-{bitrate}.ogg"
            subprocess.run(
                [
                    "ffmpeg",
                    "-y",
                    "-v",
                    "error",
                    "-i",
                    OUT / (name + ".wav"),
                    "-c:a",
                    "libvorbis",
                    "-b:a",
                    str(bitrate) + "k",
                    dest,
                ],
                check=True,
            )
            y = decode(dest)
            assert y.shape == x.shape, (name, y.shape)
            rows[bitrate] = dict(
                bytes=dest.stat().st_size,
                snr_db=round(float(10 * np.log10((x * x).mean() / ((x - y) ** 2).mean())), 2),
            )
        stats["encoding"][name] = rows
        (MOBILE / (name + ".ogg")).write_bytes((CACHE / f"{name}-192.ogg").read_bytes())
    print(stats["encoding"], flush=True)
    save(OUT / "meters.json", stats)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    if "--mix" not in sys.argv:
        with ProcessPoolExecutor(max(1, min(3, int(os.getenv("PLAZA_WORKERS", "2"))))) as pool:
            list(
                pool.map(
                    bus, [(k, s) for s in [0, 1] for k in SCORE["tracks"] if not (s and k == "drums")]
                )
            )
    for slow in (0, 1):
        midi(slow)
    finish()
