"""Loopback tests. Use --full after rendering all ten masters."""
import argparse
from http.server import HTTPServer
import io
import json
from pathlib import Path
import sys
import threading
from urllib.error import HTTPError
from urllib.request import Request, urlopen

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from studio import BAL_FILES, BAL_ID, BAL_TAKES, Desk, passage, take_path


def verify(url, full):
    def fetch(path, body=None):
        data = json.dumps(body).encode() if body is not None else None
        req = Request(url + path, data=data, headers={"Content-Type": "application/json"})
        with urlopen(req, timeout=60) as response:
            return response.read(), response.headers

    def render(**options):
        data, headers = fetch("/render", options)
        assert headers.get_content_type() == "audio/wav"
        x, rate = sf.read(io.BytesIO(data), dtype="float32", always_2d=True)
        assert rate == 48000 and .0001 < abs(x).max() < 1
        return x

    home = fetch("/")[0]
    assert b'href="/bal"' in home and b'id="solos"' in home
    for route, (mime, path) in BAL_FILES.items():
        if full or path.exists():
            data, headers = fetch(route)
            assert headers["Content-Type"] == mime and data == path.read_bytes()
    for path, body, expected in [
        ("/bal/../presets.json", None, 404),
        ("/render", {"mode": "master", "take": "../P0"}, 422),
        ("/render", {"id": "bal.whistle", "art": "unknown"}, 422),
    ]:
        try:
            fetch(path, body)
        except HTTPError as error:
            assert error.code == expected
        else:
            raise AssertionError((path, body))
    bank = json.loads(fetch("/bank")[0])
    project = bank["dance"]
    assert project["id"] == BAL_ID and project["bpm"] == 120
    assert len(project["patches"]) == 7 and project["takes"] == BAL_TAKES
    for key in project["patches"]:
        assert render(id=key, mode="solo").shape == (156000, 1)
        patch = bank["patches"][key]
        opts = dict(id=key, note=patch["key"], seconds=.18, bypass=True)
        a = render(**opts, art="short")
        assert np.array_equal(a, render(**opts, art="short"))
        assert not np.array_equal(a, render(**opts, art="accent"))
        assert not np.array_equal(a, render(**opts, art="short", edit={"attack_ms": 54}))
    assert not np.array_equal(render(id=key), render(id=key, bypass=True))
    print("7 instruments, solos, articulations, A/B, bypass OK")
    if not full:
        return
    for key in BAL_TAKES:
        with sf.SoundFile(take_path(key)) as src:
            start = src.read(96000, dtype="float32")
        assert np.array_equal(passage(key, 48)[96000:], start)
        data, headers = fetch("/render", {"mode": "master", "take": key})
        assert -32 < float(headers["X-LUFS"]) < -13 and float(headers["X-Peak-DBFS"]) < 0
        with sf.SoundFile(io.BytesIO(data)) as pcm:
            assert (pcm.channels, pcm.samplerate, pcm.frames) == (2, 48000, 4608000)
            assert np.array_equal(pcm.read(96000, dtype="float32"), start)
        del data
    context = render(id="bal.clarinet", project=BAL_ID, context=True, mix="P7B", bar=48)
    assert context.shape == (192000, 2)
    assert not np.array_equal(context, passage("P7B", 48))
    print("Simulateur, 10 masters, niveaux, contexte mesures 48 → 1 OK")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--full", action="store_true")
    args = parser.parse_args()
    with HTTPServer(("127.0.0.1", 0), Desk) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            verify("http://127.0.0.1:" + str(server.server_port), args.full)
        finally:
            server.shutdown()
            thread.join()
