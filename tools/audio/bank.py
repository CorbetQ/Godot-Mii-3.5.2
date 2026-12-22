"""Reproducible, offline-first sample bank. Native sources are never rewritten."""

from pathlib import Path, PurePosixPath
import os, json, re, subprocess, hashlib, math, collections
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
import numpy as np
from scipy import signal
import soundfile as sf
from fractions import Fraction
import py7zr
from intonation import calibrate

ROOT = Path(__file__).resolve().parent
CACHE = Path(os.environ.get("PLAZA_BANK", Path.home() / ".cache/plaza-instruments")).resolve()
if CACHE.is_relative_to(ROOT.parents[1] / "mobile"):
    raise ValueError("Keep samples outside mobile")
RAW = CACHE / "raw"
BANK = CACHE / "native"
RATE = 48000


def save(p, data):
    p.write_text(json.dumps(data, ensure_ascii=False, indent=2, allow_nan=False) + "\n")


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def interface_presets(catalogue):
    """Expand ID-based variants without updating the source patches."""
    entry = json.loads((ROOT / "chasse/patches.json").read_text())
    if entry["inherits"] != catalogue["version"]:
        raise ValueError("Check inherited instrument versions")
    result = {}
    for key, patch in entry["patches"].items():
        if key in catalogue["patches"]:
            raise ValueError(key)
        result[key] = catalogue["patches"][patch["parent"]] | patch
    return result


def dance_presets():
    """Local multisamples have their own namespace, independent of SFZ indexing."""
    from bal.voices import CATALOG
    if CATALOG["version"] != 1 or CATALOG["rate"] != RATE:
        raise ValueError("Check Place HD patch format")
    mix = json.loads((ROOT / "bal/mix.json").read_text())
    desk = mix["desk"]
    return {
        "bal." + key: patch | {
            "engine": "bal", "pan": desk[key]["pan"], "db": desk[key]["db"],
            "fx": [{"type": "room", "mix": desk[key]["send"], "decay": mix["room_s"], "pre": .012}],
        } for key, patch in CATALOG["patches"].items()
    }


def sources(interface):
    """The extra VSCO selection is optional for existing offline projects."""
    records = json.loads((ROOT / "manifest.json").read_text())
    if interface:
        records.append(json.loads((ROOT / "chasse/manifest.json").read_text()))
    return records


def acquire(offline=False, interface=False):
    records = sources(interface)
    RAW.mkdir(parents=True, exist_ok=True)
    BANK.mkdir(exist_ok=True)

    def verify_members(row):
        for name in row["extract"]:
            path = BANK / name
            if not path.resolve().is_relative_to(BANK) or sha(path) != row["member_sha256"][name]:
                raise ValueError("Invalid extracted sample " + name)

    def get(row):
        name = row["name"]
        if name != Path(name).name:
            raise ValueError(name)
        dest = RAW / name
        if not dest.exists() and not offline:
            tmp = dest.with_suffix(".part")
            subprocess.run(
                [
                    "curl",
                    "-fsSL",
                    "--retry",
                    "3",
                    "--proto",
                    "=https",
                    "--proto-redir",
                    "=https",
                    row["url"],
                    "-o",
                    tmp,
                ],
                check=True,
            )
            if sha(tmp) != row["sha256"]:
                raise ValueError(name)
            tmp.replace(dest)
        # An offline pack can contain just the approved members, without pictures.
        if not dest.exists() and offline and "extract" in row:
            verify_members(row)
            return
        if not dest.exists() or sha(dest) != row["sha256"]:
            raise ValueError("Missing or incorrect SHA-256 " + name)
        if "extract" in row:
            with py7zr.SevenZipFile(dest) as arc:
                targets = row["extract"]
                for path in targets:
                    p = PurePosixPath(path)
                    if (
                        p.is_absolute()
                        or ".." in p.parts
                        or "\\" in path
                        or p.suffix.lower() not in (".txt", ".sfz", ".flac", ".wav")
                    ):
                        raise ValueError(path)
                if any(f.is_symlink for f in arc.list()):
                    raise ValueError(name)
                subprocess.run(
                    ["7za", "x", "-y", "-bso0", "-o" + str(BANK), str(dest), *targets], check=True
                )
            verify_members(row)

    for record in records:
        if record["license"] != "CC0-1.0":
            raise ValueError(record["id"])
        for proof in record["proof"]:
            if sha(ROOT / "proofs" / proof["name"]) != proof["sha256"]:
                raise ValueError("licence")
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(get, [r for s in records for r in s["downloads"]]))
    print("SHA-256 OK for all files or verified offline members")


def sfz(text):
    known = set(
        "key pitch_keycenter lokey hikey lovel hivel seq_length seq_position lorand hirand sample ampeg_release loop_mode tune volume pan offset end loop_start loop_end group off_by cutoff ampeg_attack".split()
    )
    scope = {}
    ignored = set()
    rows = []
    for kind, body in re.findall(r"<(\w+)>([^<]*)", re.sub(r"//[^\n]*", "", text)):
        values = dict(re.findall(r"(\w+)\s*=\s*(.*?)(?=\s+\w+\s*=|$)", body.strip(), re.S))
        ignored.update(values.keys() - known)
        if kind == "global":
            scope = {"global": values}
        elif kind == "group":
            scope["group"] = values
        elif kind == "region":
            d = scope.get("global", {}) | scope.get("group", {}) | values
            if "sample" not in d:
                continue
            root = int(d.get("pitch_keycenter", d.get("key", 60)))
            rows.append(
                dict(
                    sample=d["sample"].strip(),
                    root=root,
                    low=int(d.get("lokey", d.get("key", 0))),
                    high=int(d.get("hikey", d.get("key", 127))),
                    vel=[int(d.get("lovel", 1)), int(d.get("hivel", 127))],
                    rr=int(d.get("seq_position", 1)),
                    sequence=int(d.get("seq_length", 1)),
                    random_window=[float(d.get("lorand", 0)), float(d.get("hirand", 1))],
                    release=float(d.get("ampeg_release", 0.3)),
                    fine=float(d.get("tune", 0)),
                    gain=float(d.get("volume", 0)),
                    pan=float(d.get("pan", 0)) / 100,
                    start=int(d.get("offset", 0)),
                    end=int(d.get("end", -1)),
                    loop=[int(d.get("loop_start", 0)), int(d.get("loop_end", 0))],
                    attack=float(d.get("ampeg_attack", 0.001)),
                    cutoff=float(d.get("cutoff", 19500)),
                    choke=int(d.get("group", 0)),
                    off_by=int(d.get("off_by", 0)),
                )
            )
        else:
            ignored.add("<" + kind + ">")
    return rows, sorted(ignored)


def inspect(path, root, hit=False):
    data, rate = sf.read(path, dtype="float32", always_2d=True)
    if not np.isfinite(data).all() or len(data) < 64:
        raise ValueError(path)
    a = np.abs(data).max(axis=1)
    peak = float(a.max())
    mono = data.mean(axis=1)
    active = np.flatnonzero(a > max(0.0001, 0.008 * peak))
    first = int(active[0]) if len(active) else 0
    flags = []
    if peak >= 0.9999:
        flags.append("clip")
    if abs(mono.mean()) > 0.003:
        flags.append("dc")
    if first > rate * 0.12:
        flags.append("lead")
    if a[-1] > 0.005:
        flags.append("cut")
    if abs(np.diff(mono)).max() > 0.45 * peak:
        flags.append("edge")
    if data.shape[1] == 2 and np.corrcoef(data.T)[0, 1] < -0.1:
        flags.append("phase")
    cents = None
    if not hit:
        t = mono[first + int(0.045 * rate) : first + int(0.55 * rate)]
        if len(t) > 512:
            freq = 440 * 2 ** ((root - 69) / 12)
            spec = np.abs(np.fft.rfft(t * np.hanning(len(t)), rate * 2))
            bins = np.arange(max(1, round(freq * 1.72)), round(freq * 2.28))
            f = bins[np.argmax(spec[bins])] / 2
            cents = round(float(1200 * np.log2(f / freq)), 1)
            if abs(cents) > 40:
                flags.append("pitch")
    return dict(
        rate=rate,
        pcm=sf.info(path).subtype,
        channels=data.shape[1],
        frames=len(data),
        peak=round(peak, 5),
        rms=round(float(np.mean(mono**2) ** 0.5), 6),
        dc=float(mono.mean()),
        first=first,
        cents=cents,
        flags=flags,
    )


def catalogue(interface=False):
    records = sources(interface)
    zones = []
    report = {}
    unsupported = {}

    def add(path, z, instrument, art, material, use, source):
        rel = str(path.relative_to(CACHE))
        if rel not in report:
            report[rel] = inspect(path, z["root"], use == "rhythm")
        info = report[rel]
        if z.get("end", -1) == -1:
            z["end"] = info["frames"] - 1
        if not z.get("start"):
            z["start"] = max(0, info["first"] - int(0.003 * info["rate"]))
        z.update(
            path=rel,
            instrument=instrument,
            articulation=art,
            material=material,
            usage=use,
            source=source,
            register="low" if z["root"] < 48 else "mid" if z["root"] < 72 else "high",
        )
        zones.append(z)

    for rec in records[:3]:
        file = BANK / next(n for n in rec["downloads"][0]["extract"] if n.endswith(".sfz"))
        rows, ignored = sfz(file.read_text())
        unsupported[file.name] = ignored
        for z in rows:
            path = file.parent / z.pop("sample")
            if str(path.relative_to(BANK)) not in rec["downloads"][0]["extract"]:
                raise ValueError(path)
            tag = rec["id"]
            if tag == "WorldPercussion":
                info = (
                    path.parent.name,
                    "hit",
                    (
                        "wood"
                        if "Clav" in str(path) or "Cajon" in str(path)
                        else "skin" if "Bongo" in str(path) else "mixed"
                    ),
                    "rhythm",
                )
            elif tag == "FingerBassYR":
                info = "bass", "finger", "metal", "bass"
            else:
                info = "nylon", "finger", "nylon", "harmony"
            add(path, z, *info, tag)
    for item in (item for rec in records[3:] for item in rec["downloads"]):
        name = item["name"]
        path = RAW / name
        note = re.search(r"_([A-G]#?)(\d)_", name)
        pc, octave = note.groups()
        # VSCO uses C3 as MIDI 60.
        root = 12 * (int(octave) + 2) + [
            "C",
            "C#",
            "D",
            "D#",
            "E",
            "F",
            "F#",
            "G",
            "G#",
            "A",
            "A#",
            "B",
        ].index(pc)
        if "instrument" in item:
            root = item["root"]
            info = (item["instrument"], item["articulation"], item["material"], "lead")
        elif name.startswith("Vln"):
            info = ("violin", "pizz", "string", "lead")
        elif name.startswith("sus"):
            info = ("cello", "bow", "string", "harmony")
        elif name.startswith("LD"):
            info = ("flute", "sustain", "metal", "lead")
        else:
            info = ("marimba", "hit", "wood", "lead")
        vel = re.search(r"_v(\d)", name)
        rr = re.search(r"_rr(\d)", name, re.I)
        z = sfz(f"<region> key={root} sample=x")[0][0]
        z.pop("sample")
        z.update(
            low=max(0, root - 4),
            high=min(127, root + 4),
            rr=int(rr[1]) if rr else 1,
            layer=int(vel[1]) if vel else 1,
        )
        add(path, z, *info, "VSCO2CE-interface" if "instrument" in item else "VSCO2CE")
    for z in zones:
        if "layer" not in z:
            continue
        layers = sorted(
            set(
                a["layer"] for a in zones if a["instrument"] == z["instrument"] and a["root"] == z["root"]
            )
        )
        i = layers.index(z["layer"])
        z["vel"] = [1 + 127 * i // len(layers), 127 * (i + 1) // len(layers)]
    calibration = {}
    for z in zones:
        details = calibrate(z, *read(z["path"]))
        if details is not None:
            calibration[z["path"]] = details
    save(CACHE / "intonation.json", calibration)
    save(CACHE / "zones.json", zones)
    save(CACHE / "audit.json", report)
    save(CACHE / "ignored.json", unsupported)
    print(
        len(zones),
        "zones",
        len(report),
        "recordings",
        collections.Counter(f for d in report.values() for f in d["flags"]),
        unsupported,
    )


@lru_cache(maxsize=96)
def read(path):
    x, rate = sf.read(CACHE / path, dtype="float32", always_2d=True)
    return x - x.mean(axis=0), rate


def sample(z, n, duration, release=None, detune=0):
    x, rate = read(z["path"])
    x = x[z["start"] : z["end"] + 1].copy()
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    ratio = Fraction(
        RATE / rate * 2 ** ((z["root"] - n - (z["fine"] + detune) / 100) / 12)
    ).limit_denominator(512)
    if ratio != 1:
        x = signal.resample_poly(x, ratio.numerator, ratio.denominator, axis=0, window=("kaiser", 9.0))
    rel = float(np.clip(z["release"] if release is None else release, 0.002, 20))
    size = int((duration + rel) * RATE)
    a, b = [round((q - z["start"]) * float(ratio)) for q in z["loop"]]
    if 0 <= a < b - 128 and b <= len(x) and size > b:
        fade = min(512, (b - a) // 4)
        chunk = x[a:b].copy()
        blend = np.linspace(0, 1, fade)[:, None]
        chunk[-fade:] = chunk[-fade:] * (1 - blend) + chunk[:fade] * blend
        x = np.vstack([x[:a], chunk, np.tile(chunk[fade:], (1 + size // (b - a - fade), 1))])
    x = x[:size]
    t = np.arange(len(x)) / RATE
    env = (
        np.minimum(1, t / max(0.0001, z["attack"]))
        * np.clip(1 - (t - duration) / rel, 0, 1) ** 2
        * np.minimum(1, (t[-1] - t) / 0.012)
    )
    if z["cutoff"] < 19500:
        x = signal.sosfilt(signal.butter(2, max(40, z["cutoff"]), fs=RATE, output="sos"), x, axis=0)
    return x * (env * 10 ** (z["gain"] / 20))[:, None] * np.sqrt([1 - z["pan"], 1 + z["pan"]])


class Sampler:
    def __init__(self):
        self.zones = json.loads((CACHE / "zones.json").read_text())
        self.rr = collections.Counter()
        self.used = set()

    def search(self, **criteria):
        return [
            z for z in self.zones if all(str(v).lower() in str(z[k]).lower() for k, v in criteria.items())
        ]

    def choose(self, inst, n, velocity, preferred=None):
        group = [z for z in self.zones if z["instrument"] == inst]
        matched = [z for z in group if z["low"] <= n <= z["high"]]
        # A patch can pick a cleaner neighbouring multisample for a short
        # articulation. Never stretch it outside the recorded zone's range.
        if preferred is not None:
            matched = [z for z in matched if z["root"] == preferred]
            if not matched:
                raise ValueError((inst, n, preferred))
        zone = min(matched or group, key=lambda z: abs(n - z["root"]))
        group = [z for z in matched or group if z["root"] == zone["root"]]
        layers = sorted(set(tuple(z["vel"]) for z in group))
        weights = [max(0, 1 - max(lo - velocity, velocity - hi, 0) / 13) for lo, hi in layers]
        if sum(weights) == 0:
            weights[min(range(len(layers)), key=lambda i: abs(sum(layers[i]) * 0.5 - velocity))] = 1
        for bounds, w in zip(layers, weights):
            if not w:
                continue
            choices = sorted(
                [z for z in group if tuple(z["vel"]) == bounds],
                key=lambda z: (z["rr"], z["random_window"][0]),
            )
            key = (inst, zone["root"], bounds)
            z = choices[self.rr[key] % len(choices)]
            self.rr[key] += 1
            self.used.add(z["path"])
            yield z, w / sum(weights)

    def play(self, inst, n, vel, duration, release=None, detune=0, edit=None, preferred=None):
        result = []
        for z, w in self.choose(inst, n, vel, preferred):
            zone = z | (edit or {})
            result.append(sample(zone, n, duration, release, detune) * w)
        out = np.zeros((max(map(len, result)), 2))
        for x in result:
            out[: len(x)] += x
        return out * (vel / 100) ** 0.76


if __name__ == "__main__":
    import sys

    # Refresh the whole shared catalogue when the extra takes are already
    # installed. A checkout with only the original library stays offline-safe.
    optional = sources(True)[-1]["downloads"]
    interface = "--chasse" in sys.argv or all((RAW / sample["name"]).is_file() for sample in optional)
    acquire("--offline" in sys.argv, interface)
    catalogue(interface)
