"""One performance in sample time. Save isolated, unmastered float tracks."""
import json, os, sys
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from bank import CACHE, RATE, interface_presets, save
from render import PRESETS, Rack, meter

S = json.loads((HERE / "score.json").read_text())
N, R, BPM = S["frames"], S["rate"], S["bpm"]
assert N == 4_800_000 and R == RATE == 48000
WORK = CACHE / S["id"]
ASSETS = HERE.parents[2] / "mobile/art/chasse"
PATCHES = interface_presets(PRESETS)
# Envelope calibration (unmixed peak RMS at velocity 80). This only reins
# in recording-to-recording jumps. Notes keep their score dynamics.
REFERENCE = {"bass":.12, "clarinet":.06, "violin":.035, "viola":.035, "cello":.04,
             "shaker":.009, "skin":.025}


def play(rack, name, e):
    n, v, art, var = e["note"], e["velocity"], e["art"], e["variant"]
    dur = e["duration"] / R
    patch = name
    changes = {}
    if name == "pad":
        # Overlap the release with the onset of the next harmony.
        dur += .063 if art == "short" else .123
        if art == "short":
            changes["amp"] = [.16, .43, .85, .253, 1.15]
    elif name == "rim":
        n = 60   # damped shell, < 15 ms
    elif name == "kick":
        n = 34
    elif name == "shaker":
        n = (54, 55, 56)[var]
    elif name == "brush":
        changes.update(cutoff=(1160,1520,1720)[var],
                       amp=[(.016,.032,.011)[var],.162,.014,.042,1.52])
    elif name == "skin":
        n = (51,52,53)[var]
    elif name == "clarinet":
        if art == "legato":
            changes["amp"] = [.015,.33,.79,.073,1.08]
        changes["breath"] = .01 + (74-n) * .0009
    elif name == "violin":
        patch = "pizz"
    elif name == "viola":
        patch = "legato" if art == "bow" else "alto"
    elif name == "cello" and art == "bow":
        patch = "bow"
    key = "cc." + patch
    y = rack.voice(key, n, dur, v, BPM, overrides=changes)
    if name in REFERENCE:
        # RMS of the strongest 40 ms overlap, no noise gate or compression
        # shared across families. Preserve some natural round-robin variance.
        window = min(len(y), R//25)
        energy = np.cumsum(np.r_[0, np.mean(y*y,axis=1)])
        level = np.sqrt(np.max(energy[window:] - energy[:-window]) / window)
        target = REFERENCE[name] * (v/80)**1.35
        y *= np.clip((target/max(1e-8,level))**.81, .12, 14.)
    if name in ("violin","viola","cello") and not e["lead"]:
        y *= .69
    return y


def perform(name):
    rack = Rack(S["seed"] + 1009 * list(S["tracks"]).index(name))
    rack.presets.update(PATCHES)
    track = np.zeros((N,2),dtype="f")
    for e in S["tracks"][name]:
        note = play(rack, name, e)
        pos = e["start"]
        assert 0 <= pos < N and len(note) < N and np.isfinite(note).all()
        count = min(N-pos,len(note))
        track[pos:pos+count] += note[:count]
        track[:len(note)-count] += note[count:]
    np.savez_compressed(WORK / (name + ".npz"), audio=track)
    save(WORK / (name + ".json"), sorted(rack.sampler.used))
    print("%10s  %6.2f LUFS   %.5f peak" % (name,meter(track),np.max(abs(track))),flush=True)


def session(tracks):
    WORK.mkdir(exist_ok=True,parents=True)
    with ProcessPoolExecutor(max_workers=int(os.environ.get("PLAZA_WORKERS",2))) as pool:
        list(pool.map(perform,tracks))


if __name__ == "__main__":
    session(sys.argv[1:] or list(S["tracks"]))
