"""Offline unit and localhost integration checks. Run after rebuilding the bank."""

import io, json, threading, urllib.request
import numpy as np
import soundfile as sf
from bank import Sampler, sfz, sample
from synth import Rack
from dsp import effects
from studio import Desk, HTTPServer, FX
from render import meter, CACHE, events


def timing():
    from synth import fundamental_phase
    from dsp import block, TAU, gain
    from render import PRESETS, RATE

    t = np.arange(10000) / RATE
    for f in (58.27, 73.416, 110.0):
        for phase in np.linspace(-0.48, 0.48, 17):
            ref = np.sin(TAU * (f * (t + 1 / RATE) + phase))
            est = fundamental_phase(np.column_stack([ref, ref]), np.full(len(t), f))
            assert abs(phase - est) < 0.00025, (phase, est)

    for chain in PRESETS["buses"]["tracks"].values():
        for settings in chain:
            if settings["type"] != "compress" or not settings.get("lookahead_ms"):
                continue
            x = np.zeros((RATE, 2))
            x[RATE // 2] = [1, 0.5]
            y = block(x, settings, 128)
            assert np.all(np.argmax(abs(y), axis=0) == RATE // 2)
            expected = gain(settings["db"] * (1 - 1 / settings["ratio"]))
            assert np.allclose(y[RATE // 2], expected * x[RATE // 2])
    print("Bass phase and stereo compressor timing OK")


def tests():
    rows, unsupported = sfz("<group> lovel=20 hivel=62 <region> sample=a key=64 arbitrary=3")
    assert unsupported == ["arbitrary"] and rows[0]["vel"] == [20, 62] and rows[0]["root"] == 64
    s = Sampler()
    original = [z for z in s.zones if z["source"] != "VSCO2CE-interface"]
    assert len(original) == 395 and len({z["path"] for z in original}) == 391
    assert not any(json.loads((CACHE / "ignored.json").read_text()).values())
    for inst in {z["instrument"] for z in s.zones}:
        z = s.search(instrument=inst)[0]
        assert s.search(
            instrument=inst,
            articulation=z["articulation"],
            material=z["material"],
            register=z["register"],
            usage=z["usage"],
        )
        for v in (1, 45, 91, 127):
            x = s.play(inst, z["root"], v, 0.055, 0.05)
            assert np.isfinite(x).all() and abs(x).max() > 0, (inst, v)
    violin = s.search(instrument="violin")[0]
    n = violin["root"]
    takes = [next(s.choose("violin", n, 10))[0]["path"] for _ in range(3)]
    assert takes[0] != takes[1] and takes[2] == takes[0], takes
    a = list(s.choose("violin", n, violin["vel"][1]))
    assert len(a) > 1 and abs(sum(y[1] for y in a) - 1) < 1e-6
    z = s.search(instrument="nylon")[0]
    loop = sample(z | {"loop": [z["start"] + 650, z["start"] + 2400], "cutoff": 900}, z["root"], 1, 0.1)
    assert len(loop) == 52800 and np.isfinite(loop).all()
    seq = [
        dict(id="paper", at=i * 0.035, note=m, duration=0.19, velocity=90)
        for i, m in enumerate([62, 64, 69, 76])
    ]
    for mode in ("poly", "mono", "legato"):
        x = Rack().track(seq, 0.6, 128, False, edit={"mode": mode, "poly": 2})
        assert np.isfinite(x).all() and np.count_nonzero(x) > 3000
    assert np.array_equal(Rack(5).voice("bass", 38, 0.3), Rack(5).voice("bass", 38, 0.3))
    r = Rack()
    edit = {
        "osc": [o | {"sync": True, "wave": "saw"} for o in r.presets["bass"]["osc"]],
        "noise_type": "pink",
        "noise": 0.03,
        "routes": [
            [l, m, -0.01, 1] for l in ["lfo1", "lfo2", "lfo3"] for m in ["amp", "pan", "cutoff", "pitch"]
        ],
    }
    x = r.voice("bass", 42, 0.28, edit=edit)
    assert np.isfinite(x).all()
    test = np.random.default_rng(42).normal(0, 0.27, (28000, 2))
    test[123] = 2.0
    for mode in FX:
        b = dict(type=mode, db=-22, feedback=1.5, depth=0.6, beats=0.18, drive=2, mix=0.8, amount=0.1)
        y = effects(test, [b], side=test[::-1])
        assert y.shape == test.shape and np.isfinite(y).all() and not np.allclose(test, y), mode
        assert np.array_equal(test, effects(test, [b | {"enabled": False}]))
        assert np.array_equal(test, effects(test, [b | {"mix": 0}]))
    assert [a["note"] for a in events("bass", 0)[:6]] == [38, 45, 42, 35, 37, 38]
    print(
        f"SFZ / {len(s.zones)} zones / velocity layers / alternation / loop / 4 engines / 12 routes /",
        len(FX),
        "effects OK",
    )


def http():
    server = HTTPServer(("127.0.0.1", 0), Desk)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    url = "http://127.0.0.1:" + str(server.server_port)

    def fetch(path, body=None):
        obj = urllib.request.Request(
            url + path,
            data=json.dumps(body).encode() if body else None,
            headers={"Content-Type": "application/json"},
        )
        return urllib.request.urlopen(obj, timeout=30).read()

    try:
        assert b"ATELIER SONORE" in fetch("/")
        bank = json.loads(fetch("/bank"))
        assert bank["zones"] == Sampler().zones

        def render(**opts):
            b = fetch("/render", opts)
            x, sr = sf.read(io.BytesIO(b), always_2d=True)
            assert 44100 <= sr <= 48000 and abs(x).max() <= 1
            return x

        for mode in ["raw", "zone"]:
            render(mode=mode, zone=20)
        render(mode="zone", zone=280, context=True)
        x = render(id="piano", note=64)
        y = render(id="piano", note=64, bypass=True)
        assert not np.array_equal(x, y) and abs(meter(x) - meter(y)) < 0.2
        print(
            "HTTP, solo, bypass, raw/processed/context, A/B difference LU",
            round(float(abs(meter(x) - meter(y))), 4),
        )
        # Leave the original offline bank useful without the optional takes.
        from studio import CC_DIR, CC_TAKES, take_path
        interface = bank["interface"]
        assert interface["id"] == "chasse-croise" and interface["bpm"] == 115.2
        assert set(interface["takes"]) == {"full", "settings", "B", "P", "H", "M"}
        assert "cc.keys" in interface["patches"] and "piano" not in interface["patches"]
        assert bank["patches"]["cc.keys"]["parent"] == "piano"
        assert not any(key.startswith("cc.") for key in Rack().presets)
        test = dict(id="cc.keys", note=70, seconds=.22, match=False)
        isolated = render(**test)
        assert np.array_equal(isolated, render(**test))
        assert not np.array_equal(isolated, render(**test, edit={"cutoff": 220}))
        if any(z["source"] == "VSCO2CE-interface" for z in bank["zones"]):
            for key in interface["patches"]:
                assert abs(render(id=key, seconds=.16)).max() > .001, key
        try:
            fetch("/render", dict(mode="master", take="../zones.json"))
            raise AssertionError("Unexpected mix name accepted")
        except urllib.error.HTTPError as error:
            assert error.code == 422
        if not (CC_DIR / "Chasse-croise_Complet.wav").is_file():
            print("Interface masters not rendered, skipping context and mix checks")
            return
        for key in CC_TAKES:
            request = urllib.request.Request(url + "/render",
                data=json.dumps(dict(mode="master", take=key)).encode(),
                headers={"Content-Type": "application/json"})
            with urllib.request.urlopen(request, timeout=30) as reply:
                assert float(reply.headers["X-Peak-DBFS"]) < 0
                assert -65 < float(reply.headers["X-LUFS"]) < 0
                assert reply.read() == take_path(key).read_bytes()
        for key in ("full", "settings"):
            mixed = render(**test, context=True, mix=key, bar=48)
            assert mixed.shape == (192000, 2)
            # Verify the passage crosses the end of bar 48 and wraps to bar 1.
            left = sf.read(take_path(key), start=4_700_000)[0]
            right = sf.read(take_path(key), frames=92000)[0]
            expected = np.concatenate([left, right])
            expected[:len(isolated)] += isolated
            # The isolated note and mix each have their own 12 ms release.
            assert np.max(abs(mixed[:len(isolated)-576]-expected[:len(isolated)-576])) < 1e-6
        print("Interface studio: solo, edits, two contexts across the loop, six masters OK")
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    timing()
    tests()
    http()
