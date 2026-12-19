"""Loopback-only production desk. No uploaded files, shell commands or server-side writes."""

from http.server import BaseHTTPRequestHandler, HTTPServer
import io, json
from functools import lru_cache
import numpy as np
import soundfile as sf
from render import PRESETS, OUT, CACHE, ROOT, RATE as R, gain, meter, Rack, effects
from bank import sample

ZONES = json.loads((CACHE / "zones.json").read_text())
FX = "lowpass highpass bandpass notch eq saturation compress transient chorus phaser flanger tremolo vibrato autopan delay pingpong room plate hall width duck limit".split()


def wave(x, rate=R, bits="PCM_24"):
    out = io.BytesIO()
    sf.write(out, x, rate, format="WAV", subtype=bits)
    return out.getvalue()


@lru_cache(maxsize=1)
def backing():
    return sf.read(OUT / "A.wav", frames=4 * R, dtype="float32")[0]


def preview(req):
    mode = req.get("mode", "patch")
    note = int(np.clip(req.get("note", 62), 24, 96))
    duration = float(np.clip(req.get("seconds", 0.72), 0.04, 3))
    velocity = int(np.clip(req.get("velocity", 82), 1, 127))
    bpm = int(np.clip(req.get("bpm", 128), 40, 240))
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
        patch = req["id"]
        p = rack.presets[patch] | req.get("edit", {})
        for key, (_, a, b, _) in PRESETS["schema"].items():
            if key in p:
                p[key] = float(np.clip(p[key], a, b))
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
        back = backing().copy()
        back[: len(x)] += x
        x = back
    if not np.isfinite(x).all():
        raise ValueError("Silence ou réglage invalide")
    x *= min(1, 0.86 / max(1e-8, abs(x).max()))
    x[-576:] *= np.linspace(1, 0, 576)[:, None]
    return wave(x)


class Desk(BaseHTTPRequestHandler):
    def output(self, mime, data):
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/":
            return self.output("text/html; charset=utf-8", (ROOT / "studio.html").read_bytes())
        if self.path == "/bank":
            return self.output(
                "application/json", json.dumps(PRESETS | dict(zones=ZONES, effects=FX)).encode()
            )
        self.send_error(404)

    def do_POST(self):
        if self.path != "/render" or self.headers.get("Content-Type") != "application/json":
            return self.send_error(400)
        try:
            n = int(self.headers.get("Content-Length", 0))
            if not 0 < n <= 65536:
                raise ValueError("Taille")
            data = preview(json.loads(self.rfile.read(n)))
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
