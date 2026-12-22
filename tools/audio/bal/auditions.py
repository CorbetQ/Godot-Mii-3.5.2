"""Generate the seven solo listening cards and validate the native multisamples."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
import soundfile as sf

from voices import ARTS, CATALOG, HERE, PATCHES, RATE, sample, soft_layer

ORIGINS = {
    "whistle": "Sinus et triangle doux, souffle filtré, vibrato retardé",
    "tuba": "Pavillon à deux résonances, battement des lèvres et saturation",
    "accordion": "Deux anches inégales, soufflet et bruit de touche filtré",
    "clarinet": "Tuyau fermé, partiels impairs dominants et fuite des évents",
    "bassoon": "Anche double à formant mobile et résonance de tube",
    "brass": "Partiels de pavillon, inflexion des lèvres et attaque liée ou marquée",
    "bell": "FM à deux opérateurs, partiel inharmonique et amortissement rapide",
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def manifest(directory):
    return {
        "id": CATALOG["id"],
        "version": CATALOG["version"],
        "origin": "Synthèse originale pour Mii Plaza. Aucun enregistrement externe.",
        "license": "Aucune licence audio tierce. Aucune licence distincte accordée ici.",
        "seed": CATALOG["seed"],
        "articulations": list(ARTS),
        "soft_layer": CATALOG["soft_layer"],
        "source_sha256": {file: digest(HERE / file)
                          for file in ("voices.py", "presets.json", "auditions.py")},
        "preview": {"format": "FLAC PCM_24", "hz": RATE, "channels": 1, "frames": 156000},
        "instruments": [
            {"id": "bal." + name, "name": patch["name"], "method": ORIGINS[name],
             "key": patch["key"], "file": name + ".flac", "sha256": digest(directory / (name + ".flac"))}
            for name, patch in PATCHES.items()
        ],
    }


def audition(name):
    key = PATCHES[name]["key"]
    phrase = np.zeros(round(RATE * 3.25))
    # Two little taps, a lifted note, a longer question and its response.
    for beat, shift, art, hold, gain in [
        (0, 0, "short", .137, .83), (.50, 0, "short", .135, .72),
        (1, 3, "accent", .22, .97), (1.75, 5, "long", .64, .90),
        (3.5, 3, "short", .16, .69), (4.0, -2, "short", .18, .77),
        (4.5, 0, "long", .60, .87),
    ]:
        pos = round(beat * RATE / 2)
        release = .19 if name == "bell" else .092
        n = round((hold + release) * RATE)
        wave = sample(name, key + shift, art, soft=soft_layer(name, round(gain * 100)))[:n]
        gate = np.minimum(1, (n - np.arange(n)) / (release * RATE)) ** 2
        phrase[pos:pos+n] += wave * gate * gain
    return phrase


def tests(directory):
    assert json.loads((directory / "manifest.json").read_text()) == manifest(directory)
    for name, cfg in PATCHES.items():
        key = cfg["key"]
        assert not soft_layer(name, 73)
        if name in ("clarinet", "brass"):
            assert soft_layer(name, 72)
            assert not np.array_equal(sample(name, key, "long"), sample(name, key, "long", soft=True))
        else:
            assert not soft_layer(name, 1)
        for art in ARTS:
            a = sample(name, key, art)
            assert a.shape == (112800 if art == "long" else 48000,)
            assert a.dtype == np.float32
            assert np.array_equal(a, sample(name, key, art))
            assert np.sqrt(np.mean(a[:9600] ** 2)).round(5) == np.float32(.12)
            assert np.max(np.abs(a)) <= .86
            assert a[0] == 0 and a[-1] == 0
            assert abs(a.mean()) < .0005
        a = audition(name)
        assert np.isfinite(a).all() and .06 < np.max(abs(a)) < .8
        path = directory / (name + ".flac")
        clip, rate = sf.read(path)
        assert rate == RATE and clip.shape == (156000,) and sf.info(path).subtype == "PCM_24"
        assert np.max(np.abs(clip - a)) <= 2 ** -23
        print(name, "OK")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=HERE / "previews")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.check:
        tests(args.out)
    else:
        args.out.mkdir(parents=True, exist_ok=True)
        for name in PATCHES:
            path = args.out / (name + ".flac")
            sf.write(path, audition(name), RATE, subtype="PCM_24")
            print(digest(path), path.name)
        (args.out / "manifest.json").write_text(
            json.dumps(manifest(args.out), ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )


if __name__ == "__main__":
    main()
