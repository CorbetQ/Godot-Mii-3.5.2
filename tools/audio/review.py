"""Signal tests and reproducible offline audition of the runtime gain law."""

import numpy as np
from scipy import signal
import soundfile as sf
from render import (
    NAMES,
    MOBILE,
    CACHE,
    OUT,
    PRESETS,
    SCORE,
    RATE as R,
    Rack,
    gain,
    editor_meter,
    meter,
    events,
    wav,
    decode,
    peak,
    metrics,
    save,
    effects,
)
from cues import CUES

NORMAL = [
    (0, "A", ""),
    (7.5, "B", "channel"),
    (15, "C", "qr"),
    (25, "B", "back"),
    (32.5, "A", "back"),
    (37.5, "C", "guide"),
]
RAPID = [
    (0, "C", "guide"),
    (1.3, "A", "back"),
    (1.38, "B", ""),
    (1.49, "C", "qr"),
    (2, "B", "back"),
    (2.37, "A", "adjust"),
    (2.42, "B", ""),
    (4, "C", "qr"),
    (4.09, "A", ""),
    (5, "B", "channel"),
    (6.6, "C", "success"),
    (7.95, "B", "back"),
    (8.82, "C", "failure"),
    (10, "A", "back"),
]
MIX = {"A": [1, 1, 0, 0], "B": [1, 1, 1, 0], "C": [0, 0, 0, 1]}


def listen(stems, timeline, length, name):
    result = np.zeros((length * R, 2), "f")
    gains = np.array(MIX[timeline[0][1]], float)
    clocks = [0, 0]
    live = [False, False]
    prev = timeline[0][1]
    for k, (time, state, cue) in enumerate(timeline):
        at = round(time * R)
        count = (round(timeline[k + 1][0] * R) if k + 1 < len(timeline) else len(result)) - at
        slow = int(state == "C")
        old = int(prev == "C")
        dest = np.array(MIX[state])
        stamp = clocks[old]
        delay = 0
        stop = 3840
        if old != slow or live[1]:
            span = 7680
            if not live[slow]:
                clocks[slow] = round((stamp + 3840) * (60 + 20 * slow) / (60 + 20 * old)) - 3840
            if slow:
                stop = min(stop, max(1, 5625 - stamp % 5625 - 512))
                if stop < 1024:
                    gains[0] = 0
        else:
            delay = 11250 - stamp % 11250
            span = 45000 if state == "B" else 22500
        t = np.clip((np.arange(count) - delay) / span, 0, 1)
        g = gains + (dest - gains) * (t * t * (3 - 2 * t))[:, None]
        if slow:
            g[:, 0] = gains[0] * np.maximum(0, 1 - np.arange(count) / stop)
        live[slow] = True
        for i, s in enumerate(stems):
            if not live[int(i == 3)]:
                continue
            ix = (clocks[int(i == 3)] + np.arange(count)) % len(s)
            result[at : at + count] += s[ix] * g[:, i, None] * gain(-1.1)
        if cue:
            s, _ = sf.read(MOBILE / (cue + ".wav"))
            result[at : at + len(s)] += s[:, None]
        clocks = [v + count for v in clocks]
        if count >= delay + span:
            live[1 - slow] = False
        gains = g[-1].copy()
        prev = state
    wav(name, result)
    data = metrics(result)
    assert data["true_peak"] <= -2, data
    energy = (
        (signal.sosfilt(editor_meter.K, result, axis=0) ** 2)
        .sum(axis=1)
        .reshape(-1, R // 10)
        .mean(axis=1)
    )
    short = -0.691 + 10 * np.log10(np.convolve(energy, np.ones(30) / 30, "valid"))
    data.update(
        timeline=timeline,
        short_max=round(float(short.max()), 2),
        short_min=round(float(short.min()), 2),
        short_max_step_100ms=round(float(abs(np.diff(short)).max()), 3),
    )
    return data


def solos():
    dest = OUT / "presets"
    dest.mkdir(exist_ok=True)
    rack = Rack()
    for patch, p in PRESETS["patches"].items():
        notes = {
            "bass": [38, 45, 42],
            "guitar": [50, 57, 61, 66],
            "piano": [54, 61, 64, 69],
            "strings": [62, 62, 69, 69],
            "kick": [46],
            "wood": [79],
            "flute": [66, 69, 76],
            "reply": [74, 73, 71],
            "pad": [54, 57, 61, 64],
        }.get(patch, [69])
        stride = {"guitar": 0.012, "piano": 0.013, "pad": 0.023, "strings": 0.26}.get(patch, 0.49)
        duration = {
            "bass": 0.24,
            "strings": 0.115,
            "guitar": 1,
            "piano": 1.3,
            "pad": 1.6,
            "wood": 0.055,
            "kick": 0.155,
        }.get(patch, 0.36)
        seq = [
            dict(id=patch, at=i * stride, note=n, duration=duration, velocity=65 + i * 8)
            for i, n in enumerate(notes)
        ]
        if patch == "glass":
            seq.append(seq[0] | {"id": "resonator", "duration": 0.18})
        x = rack.track(seq, 4, 128, loop=False)
        assert np.isfinite(x).all() and abs(x).max() > 1e-5, patch
        x *= 0.32 / abs(x).max()
        wav("presets/" + p["name"], x)
        if patch == "flute":
            wav("presets/Hall Lecture", effects(np.pad(x, ((0, R), (0, 0))), [PRESETS["buses"]["hall"]]))


def proof():
    def read(id):
        path = OUT / (id + ".wav")
        assert sf.info(path).subtype == "PCM_24" and sf.info(path).samplerate == R
        return sf.read(path, dtype="float32")[0]

    def group(k):
        return np.load(CACHE / f"{k}1.npy") * float(gain(SCORE["mix"][k]))

    tonal = [k for k in SCORE["tracks"] if k not in ("drums", "bass")]
    slow = sum(group(k) for k in tonal) + 0.68 * group("bass")
    slow *= float(gain(-23 - meter(slow)))
    delta = [
        abs(read("A") - read(NAMES[0]) - read(NAMES[1])).max(),
        abs(read("B") - read("A") - read(NAMES[2])).max(),
        abs(read("C") - read(NAMES[3])).max(),
        abs(read("C") - slow).max(),
    ]
    assert max(delta) < 1e-6, delta
    percussion = {e["id"] for e in events("drums", 0)}
    assert not events("drums", 1) and {e["id"] for e in events("bass", 0)} == {"bass"}
    notes = 0
    for track in tonal + ["bass"]:
        before, after = events(track, 0), events(track, 1)
        assert [e["note"] for e in before] == [e["note"] for e in after], track
        assert not percussion.intersection(e["id"] for e in after)
        # Keep the optional string library available for the studio only.
        for note in before + after:
            preset = PRESETS["patches"][note["id"]] | note.get("patch", {})
            assert preset.get("sample") not in {"violin", "cello"}, (track, note)
        notes += len(before)
    stems = [decode(MOBILE / (n + ".ogg")) for n in NAMES]
    assert [len(x) for x in stems] == [2880000] * 3 + [3840000]
    assert all(np.isfinite(s).all() for s in stems)
    for cue, (ms, _) in CUES.items():
        info = sf.info(MOBILE / (cue + ".wav"))
        assert info.subtype == "PCM_16" and info.frames == ms * 48
    data = dict(
        tonal_notes=notes,
        residuals=list(map(float, delta)),
        seams=[float(abs(x[0] - x[-1]).max()) for x in stems],
    )
    a = stems[0] + stems[1]
    data["decoded"] = {k: metrics(x) for k, x in zip("ABC", [a, a + stems[2], stems[3]])}
    # Conservative peak bound at maximum slider values, including coincident SFX.
    sfx = max(peak(sf.read(MOBILE / (c + ".wav"), always_2d=True)[0]) for c in CUES)
    music = max(v["true_peak"] for v in data["decoded"].values())
    data["static_bound_db"] = float(20 * np.log10(gain(music - 1.1) + gain(sfx)))
    assert data["static_bound_db"] <= -2, data
    for name, tl, d in [("Demo", NORMAL, 45), ("Rapide", RAPID, 12)]:
        data[name] = listen(stems, tl, d, name)
    save(OUT / "review.json", data)
    print("Signal tests passed", data["decoded"], data["static_bound_db"])


if __name__ == "__main__":
    proof()
    solos()
