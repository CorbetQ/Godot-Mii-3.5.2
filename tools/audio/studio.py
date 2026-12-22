"""Loopback-only production desk. No uploaded files, shell commands or server-side writes."""

from http.server import BaseHTTPRequestHandler, HTTPServer
import io, json
from functools import lru_cache
import numpy as np
import soundfile as sf
from render import PRESETS, OUT, MOBILE, CACHE, ROOT, RATE as R, gain, meter, Rack, effects
from bank import sample, interface_presets

ZONES = json.loads((CACHE / "zones.json").read_text())
FX = "lowpass highpass bandpass notch eq saturation compress transient chorus phaser flanger tremolo vibrato autopan delay pingpong room plate hall width duck limit".split()


# Resolve published IDs against the common library. Only known mix names can
# map to a file. Loading the desk does not require either project's masters.
CC = json.loads((ROOT / "chasse/patches.json").read_text())
CC_ID = CC["id"]
CC_DIR = CACHE / CC_ID
CC_PATCHES = interface_presets(PRESETS)
CC_TAKES = {
    "full": ("Complet", "Chasse-croise_Complet"),
    "settings": ("Réglages", "Chasse-croise_Reglages"),
    "B": ("B · Basse", "B-Basse"),
    "P": ("P · Percussions", "P-Percussions"),
    "H": ("H · Nappe", "H-Nappe"),
    "M": ("M · Couleur", "M-Couleur"),
}
SCHEMA = PRESETS["schema"] | {
    "sample_gain": ["×", 0, 3, 1],
    "synth_gain": ["×", 0, 2, 1],
    "noise": ["×", 0, 1, 0],
    "sweep": ["demi-tons", -24, 24, 0],
    "sweep_s": ["s", .002, .5, .042],
    "drift": ["cycle", 0, .05, .006],
}
for patch in CC_PATCHES.values():
    if "sample" in patch:
        patch.setdefault("sample_gain", 1)


def catalogue():
    return PRESETS | dict(
        patches=PRESETS["patches"] | CC_PATCHES, schema=SCHEMA, zones=ZONES, effects=FX,
        interface=dict(id=CC_ID, name=CC["name"], version=CC["version"],
                       patches=list(CC_PATCHES), bpm=115.2,
                       takes={key: label for key, (label, _) in CC_TAKES.items()}),
    )


def take_path(key):
    if key not in CC_TAKES:
        raise ValueError("Mix inconnu")
    return CC_DIR / (CC_TAKES[key][1] + ".wav")


@lru_cache(maxsize=6)
def levels(key, modified):
    # Recalculate measures after a new bounce, retaining only two numbers.
    x, rate = sf.read(take_path(key), dtype="float32", always_2d=True)
    if rate != R or x.shape != (4_800_000, 2):
        raise ValueError("Master invalide")
    return float(meter(x)), 20 * np.log10(max(float(np.max(abs(x))), 1e-10))


def passage(key, bar):
    if key not in ("full", "settings") or not 1 <= bar <= 48:
        raise ValueError("Contexte invalide")
    with sf.SoundFile(take_path(key)) as src:
        if src.samplerate != R or src.channels != 2 or len(src) != 4_800_000:
            raise ValueError("Master invalide")
        src.seek((bar - 1) * 100_000)
        start = src.read(4 * R, dtype="float32")
        if len(start) == 4 * R:
            return start
        src.seek(0)
        return np.concatenate([start, src.read(4 * R - len(start), dtype="float32")])


def wave(x, rate=R, bits="PCM_24"):
    out = io.BytesIO()
    sf.write(out, x, rate, format="WAV", subtype=bits)
    return out.getvalue()


@lru_cache(maxsize=1)
def backing():
    if (OUT / "A.wav").is_file():
        return sf.read(OUT / "A.wav", frames=4 * R, dtype="float32")[0]
    # An interface-only rebuild leaves the other project's WAVs untouched.
    # Its two committed, synchronous A stems remain available offline.
    return sum(sf.read(MOBILE / name, frames=4 * R, dtype="float32")[0]
               for name in ("share_drums.ogg", "share_bass.ogg"))


def preview(req):
    mode = req.get("mode", "patch")
    note = int(np.clip(req.get("note", 62), 24, 96))
    duration = float(np.clip(req.get("seconds", 0.72), 0.04, 3))
    velocity = int(np.clip(req.get("velocity", 82), 1, 127))
    interface = req.get("project") == CC_ID or req.get("id") in CC_PATCHES
    bpm = float(np.clip(req.get("bpm", 115.2 if interface else 128), 40, 240))
    if mode in ("raw", "zone"):
        index = int(req["zone"])
        if not 0 <= index < len(ZONES):
            raise ValueError("zone")
        z = ZONES[index]
        if mode == "raw":
            path = CACHE / z["path"]
            return wave(*sf.read(path), sf.info(path).subtype)
        x = sample(z, z["root"], duration) * velocity / 100
    else:
        rack = Rack()
        rack.presets.update(CC_PATCHES)
        patch = req["id"]
        p = rack.presets[patch] | req.get("edit", {})
        if "path" in (p.get("zone") or {}):
            raise ValueError("Fichier fourni par la banque uniquement")
        for key, (_, a, b, _) in SCHEMA.items():
            if key in p:
                p[key] = float(np.clip(p[key], a, b))
        if patch in CC_PATCHES:
            # Expose modal frequencies, weights and damping with bounds.
            if p.get("model") == "modal":
                modes = np.asarray(p["modes"], dtype=float)
                if modes.ndim != 2 or not (1 <= len(modes) <= 12) or modes.shape[1] != 3:
                    raise ValueError("Modes invalides")
                p["modes"] = np.clip(modes, [.1, 0, .002], [16, 2, 2]).tolist()
        if len(p.get("routes", [])) > 48 or len(p.get("fx", [])) > 16 or len(p.get("lfo", [])) > 3:
            raise ValueError("Trop de modules")
        for fx in p["fx"]:
            if fx["type"] not in FX:
                raise ValueError("Effet inconnu")
            fx["pre"] = float(np.clip(fx.get("pre", 0.032 if fx["type"] == "hall" else 0.012), 0, 0.3))
            if "decay" in fx:
                fx["decay"] = float(np.clip(fx["decay"], 0.08, 8))
        # Leave room for returns after key-up.
        x = rack.voice(patch, note, duration, velocity, bpm, edit=p, bypass=True)
        x = np.pad(x, ((0, 3 * R), (0, 0)))
        if not req.get("bypass"):
            x = effects(x, p["fx"], bpm)
    x = x[: 4 * R]
    if len(x) < R:
        x = np.pad(x, ((0, R - len(x)), (0, 0)))
    if req.get("match", True):
        x *= gain(-26 - float(meter(x)))
    if req.get("context"):
        back = (passage(req.get("mix", "full"), int(req.get("bar", 1)))
                if interface else backing().copy())
        back[: len(x)] += x
        x = back
    if not np.isfinite(x).all():
        raise ValueError("Silence ou réglage invalide")
    x *= min(1, 0.86 / max(1e-8, abs(x).max()))
    x[-576:] *= np.linspace(1, 0, 576)[:, None]
    return wave(x)


class Desk(BaseHTTPRequestHandler):
    def output(self, mime, data, headers=None):
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        for name, value in (headers or {}).items():
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/":
            return self.output("text/html; charset=utf-8", (ROOT / "studio.html").read_bytes())
        if self.path == "/bank":
            return self.output(
                "application/json", json.dumps(catalogue()).encode()
            )
        self.send_error(404)

    def do_POST(self):
        if self.path != "/render" or self.headers.get("Content-Type") != "application/json":
            return self.send_error(400)
        try:
            n = int(self.headers.get("Content-Length", 0))
            if not 0 < n <= 65536:
                raise ValueError("Taille")
            req = json.loads(self.rfile.read(n))
            if req.get("mode") == "master":
                key = req["take"]
                path = take_path(key)
                lu, peak = levels(key, path.stat().st_mtime_ns)
                return self.output("audio/wav", path.read_bytes(), {
                    "X-LUFS": f"{lu:.2f}", "X-Peak-DBFS": f"{peak:.2f}"})
            data = preview(req)
        except FileNotFoundError:
            return self.send_error(404, "Rendu indisponible")
        except Exception as e:
            return self.send_error(422, str(e)[:120].encode("ascii", "replace").decode())
        self.output("audio/wav", data)


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8750)
    server = HTTPServer(("127.0.0.1", parser.parse_args().port), Desk)
    print("http://127.0.0.1:%s/" % server.server_port, flush=True)
    server.serve_forever()
